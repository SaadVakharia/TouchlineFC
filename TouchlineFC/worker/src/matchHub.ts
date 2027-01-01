import { MatchSimulationEngine } from './sim/matchEngine.js';
import { ClubPayload, CommandType, MatchPhase } from './sim/types.js';

const CODE_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const ROOM_IDLE_TTL_MS = 15 * 60 * 1000;
const RECONNECT_GRACE_SEC = 10;
const SNAPSHOT_INTERVAL_SEC = 1.0 / 15.0; // 15 Hz compact delta snapshots (~70% less bandwidth)

interface Room {
  code: string;
  host: WebSocket | null;
  guest: WebSocket | null;
  hostClub: ClubPayload;
  guestClub: ClubPayload | null;
  hostReady: boolean;
  guestReady: boolean;
  inMatch: boolean;
  seed: number;
  engine: MatchSimulationEngine | null;
  simAccum: number;
  snapAccum: number;
  lastActivity: number;
}

interface ClientMeta {
  roomCode: string | null;
  role: 'HOST' | 'GUEST' | null;
}

export class MatchHubDO implements DurableObject {
  private rooms = new Map<string, Room>();
  private clients = new Map<WebSocket, ClientMeta>();
  private tickHandle: ReturnType<typeof setInterval> | null = null;
  private lastTickMs = 0;

  constructor(_state: DurableObjectState, _env: unknown) {}

  async fetch(request: Request): Promise<Response> {
    const url = new URL(request.url);
    if (request.headers.get('Upgrade')?.toLowerCase() === 'websocket') {
      const pair = new WebSocketPair();
      const [client, server] = Object.values(pair);
      server.accept();
      this.registerSocket(server);
      return new Response(null, { status: 101, webSocket: client });
    }

    if (url.pathname === '/health' || url.pathname === '/') {
      return new Response(
        JSON.stringify({
          ok: true,
          runtime: 'cloudflare-workers-do',
          serverAuthoritative: true,
          rooms: this.rooms.size,
          activeMatches: this.countActiveMatches(),
        }),
        {
          headers: {
            'Content-Type': 'application/json',
            'Access-Control-Allow-Origin': '*',
          },
        }
      );
    }

    return new Response('Not Found', { status: 404 });
  }

  private countActiveMatches(): number {
    let n = 0;
    for (const r of this.rooms.values()) {
      if (r.engine && r.engine.isRunning) n++;
    }
    return n;
  }

  private registerSocket(ws: WebSocket): void {
    this.clients.set(ws, { roomCode: null, role: null });
    ws.addEventListener('message', (ev) => {
      if (typeof ev.data === 'string') {
        this.onMessage(ws, ev.data);
      }
    });
    ws.addEventListener('close', () => {
      this.cleanupClient(ws, 'disconnect');
      this.clients.delete(ws);
    });
    ws.addEventListener('error', () => {
      this.cleanupClient(ws, 'error');
      this.clients.delete(ws);
    });
  }

  private sendJson(ws: WebSocket | null, payload: Record<string, unknown>): void {
    if (!ws) return;
    try {
      ws.send(JSON.stringify(payload));
    } catch {
      // socket already closing
    }
  }

  private broadcast(room: Room, payload: Record<string, unknown>): void {
    const raw = JSON.stringify(payload);
    if (room.host) {
      try {
        room.host.send(raw);
      } catch {
        // ignore
      }
    }
    if (room.guest) {
      try {
        room.guest.send(raw);
      } catch {
        // ignore
      }
    }
  }

  private generateCode(): string {
    for (let attempt = 0; attempt < 32; attempt++) {
      let code = '';
      for (let i = 0; i < 6; i++) {
        code += CODE_ALPHABET[Math.floor(Math.random() * CODE_ALPHABET.length)];
      }
      if (!this.rooms.has(code)) return code;
    }
    return `TFC${Math.floor(100 + Math.random() * 900)}`;
  }

  private cleanupClient(ws: WebSocket, reason: string): void {
    const meta = this.clients.get(ws);
    if (!meta || !meta.roomCode) return;
    const room = this.rooms.get(meta.roomCode);
    meta.roomCode = null;
    meta.role = null;
    if (!room) return;

    if (room.host === ws) {
      room.host = null;
      room.hostReady = false;
      if (room.guest) {
        this.sendJson(room.guest, {
          type: 'OPPONENT_LEFT',
          reason,
          in_match: room.inMatch,
          grace_sec: room.inMatch ? RECONNECT_GRACE_SEC : 0,
        });
      }
    } else if (room.guest === ws) {
      room.guest = null;
      room.guestClub = null;
      room.guestReady = false;
      if (room.host) {
        this.sendJson(room.host, {
          type: 'OPPONENT_LEFT',
          reason,
          in_match: room.inMatch,
          grace_sec: room.inMatch ? RECONNECT_GRACE_SEC : 0,
        });
      }
    }

    room.lastActivity = Date.now();
    if (!room.host && !room.guest) {
      room.engine = null;
      this.rooms.delete(room.code);
      this.maybeStopTickLoop();
    } else if (!room.inMatch && !room.host) {
      if (room.guest) {
        this.sendJson(room.guest, { type: 'ERROR', message: 'Host closed the room.' });
      }
      this.rooms.delete(room.code);
      this.maybeStopTickLoop();
    }
  }

  private onMessage(ws: WebSocket, raw: string): void {
    let msg: Record<string, unknown>;
    try {
      msg = JSON.parse(raw) as Record<string, unknown>;
    } catch {
      this.sendJson(ws, { type: 'ERROR', message: 'Invalid JSON packet.' });
      return;
    }

    const type = String(msg.type ?? '');
    if (!type) return;

    if (type === 'PING') {
      this.sendJson(ws, { type: 'PONG', t: msg.t ?? Date.now() });
      return;
    }

    if (type === 'CREATE_ROOM') {
      this.cleanupClient(ws, 'switched_room');
      const code = this.generateCode();
      const room: Room = {
        code,
        host: ws,
        guest: null,
        hostClub: (msg.club as ClubPayload) ?? {},
        guestClub: null,
        hostReady: false,
        guestReady: false,
        inMatch: false,
        seed: 0,
        engine: null,
        simAccum: 0,
        snapAccum: 0,
        lastActivity: Date.now(),
      };
      this.rooms.set(code, room);
      const meta = this.clients.get(ws);
      if (meta) {
        meta.roomCode = code;
        meta.role = 'HOST';
      }
      this.sendJson(ws, { type: 'ROOM_CREATED', code, role: 'HOST' });
      return;
    }

    if (type === 'JOIN_ROOM') {
      this.cleanupClient(ws, 'switched_room');
      const code = String(msg.code ?? '')
        .toUpperCase()
        .replace(/[^A-Z0-9]/g, '')
        .slice(0, 8);
      const room = this.rooms.get(code);
      if (!room || !room.host) {
        this.sendJson(ws, { type: 'ERROR', message: `Room "${code || '???'}" not found.` });
        return;
      }
      if (room.guest) {
        this.sendJson(ws, { type: 'ERROR', message: `Room "${code}" is already full.` });
        return;
      }
      if (room.inMatch) {
        this.sendJson(ws, { type: 'ERROR', message: `Match in "${code}" has already started.` });
        return;
      }
      room.guest = ws;
      room.guestClub = (msg.club as ClubPayload) ?? {};
      room.hostReady = false;
      room.guestReady = false;
      room.lastActivity = Date.now();
      const meta = this.clients.get(ws);
      if (meta) {
        meta.roomCode = code;
        meta.role = 'GUEST';
      }
      this.sendJson(ws, { type: 'ROOM_JOINED', code, role: 'GUEST', opponent: room.hostClub });
      this.sendJson(room.host, { type: 'OPPONENT_JOINED', opponent: room.guestClub });
      return;
    }

    if (type === 'LEAVE_ROOM') {
      this.cleanupClient(ws, 'left');
      return;
    }

    const meta = this.clients.get(ws);
    const room = meta?.roomCode ? this.rooms.get(meta.roomCode) : undefined;
    if (!room) {
      this.sendJson(ws, { type: 'ERROR', message: 'Not currently in a room.' });
      return;
    }
    room.lastActivity = Date.now();

    if (type === 'SET_READY') {
      const ready = Boolean(msg.ready);
      if (ws === room.host) room.hostReady = ready;
      if (ws === room.guest) room.guestReady = ready;
      this.broadcast(room, {
        type: 'READY_STATE',
        host_ready: room.hostReady,
        guest_ready: room.guestReady,
      });

      if (room.host && room.guest && room.hostReady && room.guestReady && !room.inMatch) {
        this.startServerMatch(room);
      }
      return;
    }

    if (type === 'CMD' && room.engine) {
      const isHome = ws === room.host;
      const cmdName = String(msg.cmd ?? '');
      const data = (msg.data ?? {}) as Record<string, unknown>;
      this.routeCommand(room.engine, isHome, cmdName, data);
    }
  }

  private startServerMatch(room: Room): void {
    room.inMatch = true;
    room.seed = Math.floor(Math.random() * 2147483646) + 1;
    room.simAccum = 0;
    room.snapAccum = 0;

    const sendEv = (cmd: string, data: Record<string, unknown>) => {
      this.broadcast(room, { type: 'CMD', cmd, data });
    };

    const engine = new MatchSimulationEngine({
      onSound: (k) => sendEv('EV_SFX', { k }),
      onCallout: (x, y, t, c) => sendEv('EV_CALLOUT', { x: Math.round(x), y: Math.round(y), t, c }),
      onCommentary: (t) => sendEv('EV_COMM', { t }),
      onGoal: (h, si, ai) => sendEv('EV_GOAL', { h, si, ai }),
      onSub: (ai, in_id, out_name) => sendEv('EV_SUB', { ai, in_id, out_name }),
      onHalfTime: () => sendEv('EV_HT', {}),
      onSecondHalf: () => sendEv('EV_2H', {}),
      onAddedTime: (e) => sendEv('EV_ADDED', { e }),
      onVarStart: (r, h, s) => sendEv('EV_VAR_START', { r, h, s }),
      onVarResolved: (r, h, o, ov) => sendEv('EV_VAR_RES', { r, h, o, ov }),
      onPenaltyStart: (ah, si, gi) => sendEv('EV_PEN_START', { ah, si, gi }),
      onPenaltyLock: (a) => sendEv('EV_PEN_LOCK', { a }),
      onPenaltyResolved: (az, ss, dz, o) => sendEv('EV_PEN_RES', { az, ss, dz, o }),
      onFullTime: (hg, ag) => {
        if (room.engine) {
          this.broadcast(room, room.engine.buildSnapshot(true));
        }
        sendEv('EV_FT', { hg, ag });
        this.maybeStopTickLoop();
      },
    });

    engine.startMatchFromPayloads(room.seed, room.hostClub, room.guestClub ?? {});
    room.engine = engine;

    // 0 ms instant kickoff — notify both clients and push initial full snapshot immediately!
    this.sendJson(room.host, {
      type: 'MATCH_START',
      seed: room.seed,
      role: 'HOST',
      server_authoritative: true,
    });
    this.sendJson(room.guest, {
      type: 'MATCH_START',
      seed: room.seed,
      role: 'GUEST',
      server_authoritative: true,
    });
    this.broadcast(room, engine.buildSnapshot(true));
    this.ensureTickLoop();
  }

  private routeCommand(
    engine: MatchSimulationEngine,
    isHome: boolean,
    cmdName: string,
    data: Record<string, unknown>
  ): void {
    switch (cmdName) {
      case 'SET_MENTALITY':
        engine.queueCommand({ type: CommandType.SET_MENTALITY, isHome, intValue: Number(data.v ?? 55) });
        break;
      case 'SET_PRESSING':
        engine.queueCommand({ type: CommandType.SET_PRESSING, isHome, intValue: Number(data.v ?? 55) });
        break;
      case 'TEAM_TALK':
        engine.queueCommand({ type: CommandType.TEAM_TALK, isHome, intValue: Number(data.v ?? 1) });
        break;
      case 'SUBSTITUTE':
        engine.queueCommand({
          type: CommandType.SUBSTITUTE,
          isHome,
          intValue: 0,
          outPlayerId: String(data.out ?? ''),
          inPlayerId: String(data.in ?? ''),
        });
        break;
      case 'PENALTY_AIM':
        engine.queueCommand({ type: CommandType.PENALTY_AIM, isHome, intValue: Number(data.v ?? 0) });
        break;
      case 'GK_DIVE':
        engine.queueCommand({ type: CommandType.GK_DIVE, isHome, intValue: Number(data.v ?? 0) });
        break;
    }
  }

  private ensureTickLoop(): void {
    if (this.tickHandle !== null) return;
    this.lastTickMs = Date.now();
    this.tickHandle = setInterval(() => this.tickAllRooms(), 16);
  }

  private maybeStopTickLoop(): void {
    if (this.tickHandle === null) return;
    if (this.countActiveMatches() === 0) {
      clearInterval(this.tickHandle);
      this.tickHandle = null;
    }
  }

  private tickAllRooms(): void {
    const now = Date.now();
    const dt = Math.min(0.25, Math.max(0.001, (now - this.lastTickMs) / 1000.0));
    this.lastTickMs = now;
    const stepDt = 1.0 / 60.0;

    let anyRunning = false;
    for (const [code, room] of this.rooms.entries()) {
      if (now - room.lastActivity > ROOM_IDLE_TTL_MS && !room.inMatch) {
        this.rooms.delete(code);
        continue;
      }
      const eng = room.engine;
      if (!eng || eng.phase === MatchPhase.FULL_TIME) continue;
      anyRunning = true;
      room.lastActivity = now;

      room.simAccum += dt;
      let steps = 0;
      while (room.simAccum >= stepDt && eng.isRunning && steps < 12) {
        eng.step(stepDt);
        room.simAccum -= stepDt;
        steps++;
      }

      room.snapAccum += dt;
      if (room.snapAccum >= SNAPSHOT_INTERVAL_SEC) {
        room.snapAccum = 0;
        this.broadcast(room, eng.buildSnapshot(false));
      }
    }

    if (!anyRunning) {
      this.maybeStopTickLoop();
    }
  }
}
