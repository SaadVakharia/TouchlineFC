import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { spawn } from 'node:child_process';
import { WebSocketServer } from 'ws';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const PROJECT_DIR = path.resolve(__dirname, '..');

const PORT = Number(process.env.PORT || 8787);
const HOST = process.env.HOST || '0.0.0.0';
const CODE_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const ROOM_IDLE_TTL_MS = 15 * 60 * 1000;
const RECONNECT_GRACE_SEC = 10;

function detectGodotBin() {
  if (process.env.GODOT_BIN && fs.existsSync(process.env.GODOT_BIN)) {
    return process.env.GODOT_BIN;
  }
  const candidates = [
    'C:\\Godot\\Godot_v4.8-stable_win64_console.exe',
    'C:\\Godot\\godot.exe',
    '/usr/local/bin/godot',
    '/usr/bin/godot',
  ];
  for (const c of candidates) {
    if (fs.existsSync(c)) return c;
  }
  return null;
}

const GODOT_BIN = detectGodotBin();

/** @type {Map<string, any>} */
const rooms = new Map();

function generateRoomCode() {
  for (let attempt = 0; attempt < 32; attempt++) {
    let code = '';
    for (let i = 0; i < 6; i++) {
      code += CODE_ALPHABET[Math.floor(Math.random() * CODE_ALPHABET.length)];
    }
    if (!rooms.has(code)) return code;
  }
  return `TFC${Math.floor(100 + Math.random() * 900)}`;
}

function sendJson(ws, payload) {
  if (ws && ws.readyState === 1) {
    ws.send(JSON.stringify(payload));
  }
}

function stopRunner(room) {
  if (!room) return;
  if (room.runner) {
    sendJson(room.runner, { type: 'RUNNER_STOP' });
    room.runner = null;
  }
  if (room.runnerProc) {
    try {
      room.runnerProc.kill();
    } catch {
      // ignore
    }
    room.runnerProc = null;
  }
}

function spawnHeadlessRunner(room) {
  if (!GODOT_BIN) return false;
  const args = [
    '--headless',
    '--path',
    PROJECT_DIR,
    '--',
    '--mp-server-match',
    `--ws-url=ws://127.0.0.1:${PORT}`,
    `--room=${room.code}`,
    `--seed=${room.seed}`,
  ];
  console.log(`[Relay] Spawning headless Godot runner for room ${room.code}...`);
  const proc = spawn(GODOT_BIN, args, {
    stdio: ['ignore', 'pipe', 'pipe'],
    windowsHide: true,
  });
  room.runnerProc = proc;
  proc.stdout.on('data', (chunk) => {
    const line = chunk.toString().trim();
    if (line.includes('[HeadlessMatchRunner]') || line.includes('ERROR')) {
      console.log(`[Runner ${room.code}] ${line}`);
    }
  });
  proc.stderr.on('data', (chunk) => {
    const line = chunk.toString().trim();
    if (line) console.error(`[Runner ${room.code} ERR] ${line}`);
  });
  proc.on('exit', (code) => {
    if (room.runnerProc === proc) {
      room.runnerProc = null;
      room.runner = null;
    }
    console.log(`[Runner ${room.code}] exited (code=${code})`);
  });
  return true;
}

function cleanupClientFromRoom(ws, reason = 'disconnect') {
  const code = ws._roomCode;
  if (!code) return;
  const room = rooms.get(code);
  ws._roomCode = null;
  ws._role = null;
  if (!room) return;

  if (room.runner === ws) {
    room.runner = null;
    return;
  }

  const isHost = room.host === ws;
  const isGuest = room.guest === ws;
  if (!isHost && !isGuest) return;

  if (isHost) {
    room.host = null;
    room.hostReady = false;
    if (room.guest) {
      sendJson(room.guest, {
        type: 'OPPONENT_LEFT',
        reason,
        in_match: room.inMatch,
        grace_sec: room.inMatch ? RECONNECT_GRACE_SEC : 0,
      });
    }
  } else if (isGuest) {
    room.guest = null;
    room.guestClub = null;
    room.guestReady = false;
    if (room.host) {
      sendJson(room.host, {
        type: 'OPPONENT_LEFT',
        reason,
        in_match: room.inMatch,
        grace_sec: room.inMatch ? RECONNECT_GRACE_SEC : 0,
      });
    }
  }

  room.lastActivity = Date.now();
  if (!room.host && !room.guest) {
    stopRunner(room);
    rooms.delete(code);
  } else if (!room.inMatch && !room.host) {
    if (room.guest) {
      sendJson(room.guest, { type: 'ERROR', message: 'Host closed the room.' });
    }
    stopRunner(room);
    rooms.delete(code);
  }
}

const httpServer = http.createServer((req, res) => {
  if (req.url === '/health' || req.url === '/') {
    res.writeHead(200, {
      'Content-Type': 'application/json',
      'Access-Control-Allow-Origin': '*',
    });
    res.end(
      JSON.stringify({
        ok: true,
        service: 'touchline-fc-relay',
        serverAuthoritative: Boolean(GODOT_BIN),
        rooms: rooms.size,
        uptimeSec: Math.round(process.uptime()),
      })
    );
    return;
  }
  res.writeHead(404);
  res.end('Not Found');
});

const wss = new WebSocketServer({ server: httpServer });

wss.on('connection', (ws) => {
  ws._roomCode = null;
  ws._role = null;
  ws._alive = true;

  ws.on('pong', () => {
    ws._alive = true;
  });

  ws.on('message', (raw) => {
    let msg;
    try {
      msg = JSON.parse(raw.toString());
    } catch {
      sendJson(ws, { type: 'ERROR', message: 'Invalid JSON packet.' });
      return;
    }

    const type = msg?.type;
    if (!type) return;

    if (type === 'PING') {
      sendJson(ws, { type: 'PONG', t: msg.t ?? Date.now() });
      return;
    }

    if (type === 'RUNNER_ATTACH') {
      const code = String(msg.code || '').toUpperCase();
      const room = rooms.get(code);
      if (!room) {
        sendJson(ws, { type: 'RUNNER_STOP' });
        return;
      }
      room.runner = ws;
      ws._roomCode = code;
      ws._role = 'RUNNER';
      sendJson(ws, {
        type: 'RUNNER_INIT',
        host_club: room.hostClub,
        guest_club: room.guestClub,
        seed: room.seed,
      });
      sendJson(room.host, {
        type: 'MATCH_START',
        seed: room.seed,
        role: 'HOST',
        server_authoritative: true,
      });
      sendJson(room.guest, {
        type: 'MATCH_START',
        seed: room.seed,
        role: 'GUEST',
        server_authoritative: true,
      });
      return;
    }

    if (type === 'CREATE_ROOM') {
      cleanupClientFromRoom(ws, 'switched_room');
      const code = generateRoomCode();
      const room = {
        code,
        host: ws,
        guest: null,
        runner: null,
        runnerProc: null,
        serverAuthoritative: false,
        seed: 0,
        hostClub: msg.club || {},
        guestClub: null,
        hostReady: false,
        guestReady: false,
        inMatch: false,
        lastActivity: Date.now(),
      };
      rooms.set(code, room);
      ws._roomCode = code;
      ws._role = 'HOST';
      sendJson(ws, { type: 'ROOM_CREATED', code, role: 'HOST' });
      return;
    }

    if (type === 'JOIN_ROOM') {
      cleanupClientFromRoom(ws, 'switched_room');
      const code = String(msg.code || '')
        .toUpperCase()
        .replace(/[^A-Z0-9]/g, '')
        .slice(0, 8);
      const room = rooms.get(code);
      if (!room || !room.host) {
        sendJson(ws, { type: 'ERROR', message: `Room "${code || '???'}" not found.` });
        return;
      }
      if (room.guest) {
        sendJson(ws, { type: 'ERROR', message: `Room "${code}" is already full.` });
        return;
      }
      if (room.inMatch) {
        sendJson(ws, { type: 'ERROR', message: `Match in "${code}" has already started.` });
        return;
      }
      room.guest = ws;
      room.guestClub = msg.club || {};
      room.hostReady = false;
      room.guestReady = false;
      room.lastActivity = Date.now();
      ws._roomCode = code;
      ws._role = 'GUEST';

      sendJson(ws, {
        type: 'ROOM_JOINED',
        code,
        role: 'GUEST',
        opponent: room.hostClub,
      });
      sendJson(room.host, {
        type: 'OPPONENT_JOINED',
        opponent: room.guestClub,
      });
      return;
    }

    if (type === 'LEAVE_ROOM') {
      cleanupClientFromRoom(ws, 'left');
      return;
    }

    const code = ws._roomCode;
    const room = code ? rooms.get(code) : null;
    if (!room) {
      sendJson(ws, { type: 'ERROR', message: 'Not currently in a room.' });
      return;
    }
    room.lastActivity = Date.now();

    if (type === 'SET_READY') {
      const ready = Boolean(msg.ready);
      if (ws === room.host) room.hostReady = ready;
      if (ws === room.guest) room.guestReady = ready;

      const statePacket = {
        type: 'READY_STATE',
        host_ready: room.hostReady,
        guest_ready: room.guestReady,
      };
      sendJson(room.host, statePacket);
      sendJson(room.guest, statePacket);

      if (room.host && room.guest && room.hostReady && room.guestReady && !room.inMatch) {
        room.inMatch = true;
        room.seed = Math.floor(Math.random() * 2147483646) + 1;
        if (spawnHeadlessRunner(room)) {
          room.serverAuthoritative = true;
          // MATCH_START fires as soon as the headless Godot runner attaches (~1.5s)
        } else {
          room.serverAuthoritative = false;
          sendJson(room.host, { type: 'MATCH_START', seed: room.seed, role: 'HOST', server_authoritative: false });
          sendJson(room.guest, { type: 'MATCH_START', seed: room.seed, role: 'GUEST', server_authoritative: false });
        }
      }
      return;
    }

    if (type === 'SNAPSHOT') {
      const txt = raw.toString();
      if (room.serverAuthoritative) {
        if (ws === room.runner) {
          if (room.host && room.host.readyState === 1) room.host.send(txt);
          if (room.guest && room.guest.readyState === 1) room.guest.send(txt);
        }
      } else if (ws === room.host && room.guest && room.guest.readyState === 1) {
        room.guest.send(txt);
      }
      return;
    }

    if (type === 'CMD') {
      if (room.serverAuthoritative) {
        if (ws === room.runner) {
          const txt = raw.toString();
          if (room.host && room.host.readyState === 1) room.host.send(txt);
          if (room.guest && room.guest.readyState === 1) room.guest.send(txt);
        } else if (ws === room.host || ws === room.guest) {
          sendJson(room.runner, {
            type: 'RUNNER_CMD',
            is_home: ws === room.host,
            cmd: msg.cmd,
            data: msg.data || {},
          });
        }
      } else {
        const peer = ws === room.host ? room.guest : room.host;
        if (peer && peer.readyState === 1) {
          peer.send(raw.toString());
        }
      }
      return;
    }
  });

  ws.on('close', () => cleanupClientFromRoom(ws, 'disconnect'));
  ws.on('error', () => cleanupClientFromRoom(ws, 'error'));
});

setInterval(() => {
  const now = Date.now();
  for (const ws of wss.clients) {
    if (!ws._alive) {
      ws.terminate();
      continue;
    }
    ws._alive = false;
    ws.ping();
  }
  for (const [code, room] of rooms.entries()) {
    if (now - room.lastActivity > ROOM_IDLE_TTL_MS) {
      sendJson(room.host, { type: 'ERROR', message: 'Room expired due to inactivity.' });
      sendJson(room.guest, { type: 'ERROR', message: 'Room expired due to inactivity.' });
      stopRunner(room);
      rooms.delete(code);
    }
  }
}, 30000);

httpServer.listen(PORT, HOST, () => {
  console.log(
    `[TouchlineFC Relay] Listening on ws://${HOST}:${PORT} (serverAuthoritative=${Boolean(GODOT_BIN)}${GODOT_BIN ? ` via ${GODOT_BIN}` : ''})`
  );
});
