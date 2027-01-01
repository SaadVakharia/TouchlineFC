import {
  ClubPayload,
  CommandType,
  LineInstruction,
  MatchAgent,
  MatchCommand,
  MatchPhase,
  MatchSoundKind,
  MatchStatsSnapshot,
  PenaltyStyle,
  PenaltyZone,
  PlayerPosition,
  PlayerSpec,
  PlayStyle,
  RoleStyle,
  SetPieceType,
  ShotType,
  TacklingIntensity,
  TacticsConfig,
  VarReason,
  clamp,
  dist,
  dist2,
  lerp,
} from './types.js';
import { DeterministicRandom } from './rng.js';
import {
  buildPlayerFromPayloadItem,
  getFormationOrDefault,
  parseTacticsFromPayload,
} from './formations.js';

export interface MatchEventSink {
  onSound?: (kind: MatchSoundKind) => void;
  onCallout?: (x: number, y: number, text: string, colorHex: string) => void;
  onCommentary?: (line: string) => void;
  onGoal?: (homeScored: boolean, scorerIdx: number, assisterIdx: number) => void;
  onSub?: (agentIdx: number, inPlayerId: string, outName: string) => void;
  onHalfTime?: () => void;
  onSecondHalf?: () => void;
  onAddedTime?: (extra: number) => void;
  onVarStart?: (reason: VarReason, forHome: boolean, subjectName: string) => void;
  onVarResolved?: (reason: VarReason, forHome: boolean, outcome: string, overturned: boolean) => void;
  onPenaltyStart?: (attHome: boolean, shooterIdx: number, gkIdx: number) => void;
  onPenaltyLock?: (isAttacker: boolean) => void;
  onPenaltyResolved?: (aimZone: number, shotStyle: number, diveZone: number, outcome: string) => void;
  onFullTime?: (homeGoals: number, awayGoals: number) => void;
}

export class MatchSimulationEngine {
  static readonly PITCH_WIDTH = 960.0;
  static readonly PITCH_HEIGHT = 560.0;
  static readonly GOAL_HALF_HEIGHT = 54.0;
  static readonly PLAY_MARGIN_X = 24.0;
  static readonly PLAY_MARGIN_Y = 18.0;
  static readonly HALF_DURATION_SECONDS = 45.0;
  static readonly TOTAL_MATCH_PLAY_SECONDS = 90.0;
  static readonly HALF_TIME_INTERVAL_SECONDS = 15.0;
  static readonly GOAL_CELEBRATION_SECONDS = 1.45;
  static readonly PENALTY_DECISION_SECONDS = 5.0;
  static readonly VAR_DURATION_SECONDS = 2.15;
  static readonly MAX_SUBS_PER_MATCH = 5;

  homeClubName = 'Host FC';
  awayClubName = 'Guest FC';
  homeTactics!: TacticsConfig;
  awayTactics!: TacticsConfig;
  homeSpecialistRoles: Record<string, string> = {};
  awaySpecialistRoles: Record<string, string> = {};

  agents: MatchAgent[] = [];
  homeBench: PlayerSpec[] = [];
  awayBench: PlayerSpec[] = [];
  homeSubsUsed = 0;
  awaySubsUsed = 0;
  pendingSubs: MatchCommand[] = [];
  pendingCommands: MatchCommand[] = [];

  phase: MatchPhase = MatchPhase.FIRST_HALF;
  elapsedPlaySeconds = 0.0;
  firstHalfAddedMinutes = 0;
  secondHalfAddedMinutes = 0;
  inAddedTime = false;
  activeAddedMinutes = 0;
  halfTimeRemaining = 0.0;
  goalCelebrationTimer = 0.0;
  setPieceTimer = 0.0;
  varTimer = 0.0;
  penaltyTimer = 0.0;

  ballX = 480.0;
  ballY = 280.0;
  ballVx = 0.0;
  ballVy = 0.0;
  ballHeight = 0.0;
  ballVz = 0.0;
  ballCurve = 0.0;
  ballOwner: MatchAgent | null = null;
  lastTouchHome = true;
  lastTouchAgent: MatchAgent | null = null;
  prevTouchAgent: MatchAgent | null = null;
  lastGoalHome = true;
  shotInFlight = false;
  private shotGkChecked = false;
  activeShotType: ShotType = ShotType.LOW_DRIVE;
  gkHoldingBall = false;
  gkHoldTimer = 0.0;
  throwInHoldingBall = false;

  setPieceType: SetPieceType = SetPieceType.NONE;
  setPieceForHome = true;
  setPiecePos = { x: 480.0, y: 280.0 };
  setPieceTaker: MatchAgent | null = null;
  setPieceReadyTimer = 0.0;
  throwInImmuneTimer = 0.0;
  cornerFlightTimer = 0.0;
  cornerTarget = { x: 480.0, y: 280.0 };

  penaltyAttHome = true;
  penaltyShooter: MatchAgent | null = null;
  penaltyGk: MatchAgent | null = null;
  penaltyAttLocked = false;
  penaltyDefLocked = false;
  penaltyAimZone = PenaltyZone.TOP_RIGHT;
  penaltyShotStyle = PenaltyStyle.PLACED;
  penaltyDiveZone = PenaltyZone.LOW_RIGHT;
  penaltyRemotePvp = true;

  varReason: VarReason = VarReason.POSSIBLE_PENALTY;
  varForHome = true;
  varSubject: MatchAgent | null = null;
  varOverturn = false;

  stats: MatchStatsSnapshot = this.freshStats();
  refereeStrictness = 3;

  private rng!: DeterministicRandom;
  private sink: MatchEventSink;
  private kickoffFreezeTimer = 0.0;
  private halfTimeTriggered = false;
  private firstHalfAddedAnnounced = false;
  private secondHalfAddedAnnounced = false;
  private firstHalfStoppageAccum = 0.8;
  private secondHalfStoppageAccum = 1.2;
  private passCooldown = 0.0;
  private lastStatsSig = '';

  constructor(sink: MatchEventSink = {}) {
    this.sink = sink;
  }

  get isRunning(): boolean {
    return this.phase !== MatchPhase.FULL_TIME;
  }

  get matchMinute(): number {
    if (!this.halfTimeTriggered) return clamp(Math.floor(this.elapsedPlaySeconds), 0, 45);
    return clamp(Math.floor(this.elapsedPlaySeconds), 45, 90);
  }

  get formattedClock(): string {
    if (this.phase === MatchPhase.HALF_TIME) return 'HT';
    if (this.phase === MatchPhase.FULL_TIME) return 'FT';
    if (this.phase === MatchPhase.VAR_CHECK) return 'VAR';
    if (!this.halfTimeTriggered) {
      if (this.elapsedPlaySeconds >= MatchSimulationEngine.HALF_DURATION_SECONDS) {
        const extra = clamp(
          Math.floor(this.elapsedPlaySeconds - MatchSimulationEngine.HALF_DURATION_SECONDS) + 1,
          1,
          Math.max(1, this.firstHalfAddedMinutes)
        );
        return `45+${extra}'`;
      }
      return `${String(clamp(Math.floor(this.elapsedPlaySeconds), 0, 45)).padStart(2, '0')}'`;
    }
    if (this.elapsedPlaySeconds >= MatchSimulationEngine.TOTAL_MATCH_PLAY_SECONDS) {
      const extra = clamp(
        Math.floor(this.elapsedPlaySeconds - MatchSimulationEngine.TOTAL_MATCH_PLAY_SECONDS) + 1,
        1,
        Math.max(1, this.secondHalfAddedMinutes)
      );
      return `90+${extra}'`;
    }
    return `${String(clamp(Math.floor(this.elapsedPlaySeconds), 45, 90)).padStart(2, '0')}'`;
  }

  private freshStats(): MatchStatsSnapshot {
    return {
      homeGoals: 0,
      awayGoals: 0,
      homePasses: 0,
      awayPasses: 0,
      homeShots: 0,
      awayShots: 0,
      homeShotsOnTarget: 0,
      awayShotsOnTarget: 0,
      homeSaves: 0,
      awaySaves: 0,
      homeTackles: 0,
      awayTackles: 0,
      homeFouls: 0,
      awayFouls: 0,
      homeCorners: 0,
      awayCorners: 0,
      homeThrowIns: 0,
      awayThrowIns: 0,
      homeFreeKicks: 0,
      awayFreeKicks: 0,
      homePenalties: 0,
      awayPenalties: 0,
      homePossessionTime: 0,
      awayPossessionTime: 0,
    };
  }

  startMatchFromPayloads(seed: number, hostPayload: ClubPayload, guestPayload: ClubPayload): void {
    this.rng = new DeterministicRandom(seed || 1337);
    this.stats = this.freshStats();
    this.agents = [];
    this.pendingSubs = [];
    this.pendingCommands = [];
    this.homeSubsUsed = 0;
    this.awaySubsUsed = 0;
    this.phase = MatchPhase.FIRST_HALF;
    this.elapsedPlaySeconds = 0.0;
    this.firstHalfAddedMinutes = 0;
    this.secondHalfAddedMinutes = 0;
    this.inAddedTime = false;
    this.activeAddedMinutes = 0;
    this.halfTimeTriggered = false;
    this.firstHalfAddedAnnounced = false;
    this.secondHalfAddedAnnounced = false;
    this.firstHalfStoppageAccum = this.rng.nextRange(0.7, 1.8);
    this.secondHalfStoppageAccum = this.rng.nextRange(1.0, 2.4);
    this.refereeStrictness = this.rng.nextInt(2, 5);
    this.lastStatsSig = '';

    const hc = (hostPayload.club ?? {}) as Record<string, unknown>;
    const gc = (guestPayload.club ?? {}) as Record<string, unknown>;
    this.homeClubName = typeof hc.ClubName === 'string' && hc.ClubName ? hc.ClubName : 'Host FC';
    this.awayClubName = typeof gc.ClubName === 'string' && gc.ClubName ? gc.ClubName : 'Guest FC';
    this.homeTactics = parseTacticsFromPayload(hostPayload);
    this.awayTactics = parseTacticsFromPayload(guestPayload);
    this.homeSpecialistRoles = { ...(hostPayload.specialist_roles ?? {}) };
    this.awaySpecialistRoles = { ...(guestPayload.specialist_roles ?? {}) };

    const homeForm = getFormationOrDefault(hostPayload.formation_id);
    const guestForm = getFormationOrDefault(guestPayload.formation_id);
    const hStarters = Array.isArray(hostPayload.starters) ? hostPayload.starters : [];
    const gStarters = Array.isArray(guestPayload.starters) ? guestPayload.starters : [];

    for (let i = 0; i < homeForm.slots.length; i++) {
      const sl = homeForm.slots[i];
      const p = buildPlayerFromPayloadItem(hStarters[i], `H-P${i}`, sl.position, i + 1);
      this.agents.push(this.createAgent(i, true, p, sl.label, sl.position, sl.normX, sl.normY));
    }
    for (let i = 0; i < guestForm.slots.length; i++) {
      const sl = guestForm.slots[i];
      const p = buildPlayerFromPayloadItem(gStarters[i], `A-P${i}`, sl.position, i + 1);
      this.agents.push(this.createAgent(i, false, p, sl.label, sl.position, sl.normX, sl.normY));
    }

    const hSubs = Array.isArray(hostPayload.subs) ? hostPayload.subs : [];
    const gSubs = Array.isArray(guestPayload.subs) ? guestPayload.subs : [];
    this.homeBench = hSubs.map((s, idx) =>
      buildPlayerFromPayloadItem(s, `H-SUB${idx}`, PlayerPosition.MID, 12 + idx)
    );
    this.awayBench = gSubs.map((s, idx) =>
      buildPlayerFromPayloadItem(s, `A-SUB${idx}`, PlayerPosition.MID, 12 + idx)
    );

    this.resetKickoff(true, 0.85);
    this.sink.onCommentary?.(
      `0' Kick-off! ${this.homeClubName} vs ${this.awayClubName} (Ref strictness ${this.refereeStrictness}/5)`
    );
  }

  private createAgent(
    index: number,
    isHome: boolean,
    player: PlayerSpec,
    slotLabel: string,
    slotRole: PlayerPosition,
    normX: number,
    normY: number
  ): MatchAgent {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;
    const depth = 1.0 - normY; // 0.10 for GK -> 0.84 for ST
    const anchorX = isHome ? 48.0 + depth * (W * 0.44) : W - 48.0 - depth * (W * 0.44);
    const anchorY = 44.0 + normX * (H - 88.0);
    const fit = player.position === slotRole ? 1.0 : 0.84;
    return {
      index,
      isHome,
      player,
      slotLabel,
      slotRole,
      roleStyle: player.roleStyle,
      roleFit: fit,
      baseAnchor: { x: anchorX, y: anchorY },
      anchorYRatio: normX,
      x: anchorX,
      y: anchorY,
      vx: 0,
      vy: 0,
      stamina: 100.0,
      kickAnimTimer: 0,
      tackleCooldown: 0,
      yellowCards: 0,
      sentOff: false,
      matchGoals: 0,
      matchAssists: 0,
      matchSaves: 0,
      matchPasses: 0,
      matchTackles: 0,
      matchShots: 0,
    };
  }

  queueCommand(cmd: MatchCommand): void {
    this.pendingCommands.push(cmd);
  }

  private processPendingCommands(): void {
    if (this.pendingCommands.length === 0) return;
    const batch = this.pendingCommands.splice(0, this.pendingCommands.length);
    for (const cmd of batch) {
      const t = cmd.isHome ? this.homeTactics : this.awayTactics;
      switch (cmd.type) {
        case CommandType.SET_MENTALITY:
          t.mentality = clamp(cmd.intValue, 10, 95);
          break;
        case CommandType.SET_PRESSING:
          t.pressing = clamp(cmd.intValue, 10, 95);
          break;
        case CommandType.TEAM_TALK:
          if (this.phase === MatchPhase.HALF_TIME) {
            if (cmd.intValue === 0) t.mentality = clamp(t.mentality - 12, 20, 90);
            else if (cmd.intValue === 2) t.mentality = clamp(t.mentality + 12, 20, 90);
          }
          break;
        case CommandType.SUBSTITUTE: {
          const used = cmd.isHome ? this.homeSubsUsed : this.awaySubsUsed;
          const queued = this.pendingSubs.filter((s) => s.isHome === cmd.isHome).length;
          if (used + queued < MatchSimulationEngine.MAX_SUBS_PER_MATCH) {
            if (
              this.phase === MatchPhase.HALF_TIME ||
              this.phase === MatchPhase.SET_PIECE ||
              this.phase === MatchPhase.GOAL_CELEBRATION
            ) {
              this.executeSubstitution(cmd);
            } else {
              this.pendingSubs.push(cmd);
              const club = cmd.isHome ? this.homeClubName : this.awayClubName;
              this.sink.onCommentary?.(`${this.formattedClock} ${club} substitution queued for next stoppage.`);
            }
          }
          break;
        }
        case CommandType.PENALTY_AIM:
          if (this.phase === MatchPhase.PENALTY_DUEL && cmd.isHome === this.penaltyAttHome && !this.penaltyAttLocked) {
            this.penaltyAimZone = clamp(cmd.intValue % 6, 0, 5);
            this.penaltyShotStyle = clamp(Math.floor(cmd.intValue / 6), 0, 2);
            this.penaltyAttLocked = true;
            this.sink.onPenaltyLock?.(true);
            if (this.penaltyAttLocked && this.penaltyDefLocked) this.resolvePenaltyDuel();
          }
          break;
        case CommandType.GK_DIVE:
          if (this.phase === MatchPhase.PENALTY_DUEL && cmd.isHome !== this.penaltyAttHome && !this.penaltyDefLocked) {
            this.penaltyDiveZone = clamp(cmd.intValue, 0, 5);
            this.penaltyDefLocked = true;
            this.sink.onPenaltyLock?.(false);
            if (this.penaltyAttLocked && this.penaltyDefLocked) this.resolvePenaltyDuel();
          }
          break;
      }
    }
  }

  private flushPendingSubs(): void {
    if (this.pendingSubs.length === 0) return;
    const batch = this.pendingSubs.splice(0, this.pendingSubs.length);
    for (const cmd of batch) this.executeSubstitution(cmd);
  }

  private executeSubstitution(cmd: MatchCommand): void {
    const used = cmd.isHome ? this.homeSubsUsed : this.awaySubsUsed;
    if (used >= MatchSimulationEngine.MAX_SUBS_PER_MATCH) return;
    const bench = cmd.isHome ? this.homeBench : this.awayBench;
    const outAgent = this.agents.find(
      (a) => a.isHome === cmd.isHome && !a.sentOff && a.player.playerId === cmd.outPlayerId
    );
    const inIdx = bench.findIndex((p) => p.playerId === cmd.inPlayerId);
    if (!outAgent || inIdx < 0) return;

    const prevPlayer = outAgent.player;
    const incoming = bench.splice(inIdx, 1)[0];
    outAgent.player = incoming;
    outAgent.roleStyle = incoming.roleStyle;
    outAgent.roleFit = incoming.position === outAgent.slotRole ? 1.0 : 0.84;
    outAgent.stamina = 100.0;
    if (cmd.isHome) this.homeSubsUsed++;
    else this.awaySubsUsed++;

    const club = cmd.isHome ? this.homeClubName : this.awayClubName;
    this.sink.onSound?.(MatchSoundKind.WHISTLE);
    this.sink.onSub?.(this.agents.indexOf(outAgent), incoming.playerId, prevPlayer.displayName);
    this.sink.onCommentary?.(
      `${this.formattedClock} SUB (${club}): ${incoming.displayName} replaces ${prevPlayer.displayName}.`
    );
  }

  step(dt: number): void {
    if (this.phase === MatchPhase.FULL_TIME) return;
    this.processPendingCommands();

    for (const a of this.agents) {
      if (a.kickAnimTimer > 0) a.kickAnimTimer = Math.max(0, a.kickAnimTimer - dt);
      if (a.tackleCooldown > 0) a.tackleCooldown = Math.max(0, a.tackleCooldown - dt);
    }
    if (this.passCooldown > 0) this.passCooldown = Math.max(0, this.passCooldown - dt);
    if (this.throwInImmuneTimer > 0) this.throwInImmuneTimer = Math.max(0, this.throwInImmuneTimer - dt);

    if (this.phase === MatchPhase.HALF_TIME) {
      this.halfTimeRemaining = Math.max(0, this.halfTimeRemaining - dt);
      if (this.halfTimeRemaining <= 0) this.beginSecondHalf();
      return;
    }

    if (this.phase === MatchPhase.GOAL_CELEBRATION) {
      this.goalCelebrationTimer -= dt;
      this.updateGoalCelebration(dt);
      if (this.goalCelebrationTimer <= 0) {
        this.flushPendingSubs();
        this.phase = this.halfTimeTriggered ? MatchPhase.SECOND_HALF : MatchPhase.FIRST_HALF;
        this.resetKickoff(!this.lastGoalHome, 0.75);
      }
      return;
    }

    if (this.phase === MatchPhase.VAR_CHECK) {
      this.varTimer -= dt;
      if (this.varTimer <= 0) this.resolveVarCheck();
      return;
    }

    if (this.phase === MatchPhase.PENALTY_DUEL) {
      this.penaltyTimer -= dt;
      if (this.penaltyTimer <= 0) {
        if (!this.penaltyAttLocked) {
          this.penaltyAimZone = this.rng.nextInt(0, 6);
          this.penaltyShotStyle = this.rng.nextInt(0, 3);
          this.penaltyAttLocked = true;
        }
        if (!this.penaltyDefLocked) {
          this.penaltyDiveZone = this.rng.nextInt(0, 6);
          this.penaltyDefLocked = true;
        }
        this.resolvePenaltyDuel();
      }
      return;
    }

    if (this.phase === MatchPhase.SET_PIECE) {
      this.updateSetPiece(dt);
      return;
    }

    // Active play (FIRST_HALF or SECOND_HALF)
    if (this.kickoffFreezeTimer > 0) {
      this.kickoffFreezeTimer -= dt;
      return;
    }

    this.elapsedPlaySeconds += dt;
    this.checkMatchClock();
    if (this.phase !== MatchPhase.FIRST_HALF && this.phase !== MatchPhase.SECOND_HALF) return;

    if (this.ballOwner) {
      if (this.ballOwner.isHome) this.stats.homePossessionTime += dt;
      else this.stats.awayPossessionTime += dt;
    }

    if (this.cornerFlightTimer > 0) {
      this.cornerFlightTimer = Math.max(0, this.cornerFlightTimer - dt);
      if (this.tryResolveCornerAerialDuel()) return;
    }

    this.updateAgents(dt);
    this.updateBall(dt);
  }

  private checkMatchClock(): void {
    const HALF = MatchSimulationEngine.HALF_DURATION_SECONDS;
    const FULL = MatchSimulationEngine.TOTAL_MATCH_PLAY_SECONDS;

    if (!this.halfTimeTriggered && !this.firstHalfAddedAnnounced && this.elapsedPlaySeconds >= HALF) {
      this.firstHalfAddedAnnounced = true;
      this.firstHalfAddedMinutes = clamp(Math.ceil(this.firstHalfStoppageAccum), 1, 4);
      this.activeAddedMinutes = this.firstHalfAddedMinutes;
      this.inAddedTime = true;
      this.sink.onAddedTime?.(this.firstHalfAddedMinutes);
      this.sink.onCommentary?.(`45' +${this.firstHalfAddedMinutes} min added time.`);
    }

    if (!this.halfTimeTriggered && this.elapsedPlaySeconds >= HALF + this.firstHalfAddedMinutes) {
      this.halfTimeTriggered = true;
      this.inAddedTime = false;
      this.activeAddedMinutes = 0;
      this.phase = MatchPhase.HALF_TIME;
      this.halfTimeRemaining = MatchSimulationEngine.HALF_TIME_INTERVAL_SECONDS;
      this.flushPendingSubs();
      for (const a of this.agents) {
        if (!a.sentOff) a.stamina = Math.min(100.0, a.stamina + 8.0);
      }
      this.sink.onHalfTime?.();
      this.sink.onCommentary?.(
        `HT ${this.homeClubName} ${this.stats.homeGoals} - ${this.stats.awayGoals} ${this.awayClubName}`
      );
      return;
    }

    if (this.halfTimeTriggered && !this.secondHalfAddedAnnounced && this.elapsedPlaySeconds >= FULL) {
      this.secondHalfAddedAnnounced = true;
      this.secondHalfAddedMinutes = clamp(Math.ceil(this.secondHalfStoppageAccum), 1, 6);
      this.activeAddedMinutes = this.secondHalfAddedMinutes;
      this.inAddedTime = true;
      this.sink.onAddedTime?.(this.secondHalfAddedMinutes);
      this.sink.onCommentary?.(`90' +${this.secondHalfAddedMinutes} min added time.`);
    }

    if (this.halfTimeTriggered && this.elapsedPlaySeconds >= FULL + this.secondHalfAddedMinutes) {
      this.inAddedTime = false;
      this.activeAddedMinutes = 0;
      this.phase = MatchPhase.FULL_TIME;
      this.sink.onCommentary?.(
        `FT ${this.homeClubName} ${this.stats.homeGoals} - ${this.stats.awayGoals} ${this.awayClubName}`
      );
      this.sink.onFullTime?.(this.stats.homeGoals, this.stats.awayGoals);
    }
  }

  private beginSecondHalf(): void {
    this.elapsedPlaySeconds = MatchSimulationEngine.HALF_DURATION_SECONDS;
    this.inAddedTime = false;
    this.activeAddedMinutes = 0;
    this.halfTimeRemaining = 0;
    this.phase = MatchPhase.SECOND_HALF;
    this.resetKickoff(false, 0.85);
    this.sink.onSecondHalf?.();
    this.sink.onCommentary?.("45' Second half kicks off!");
  }

  private resetKickoff(homeStarts: boolean, freezeSec: number): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;
    this.ballX = W * 0.5;
    this.ballY = H * 0.5;
    this.ballVx = 0;
    this.ballVy = 0;
    this.ballHeight = 0;
    this.ballVz = 0;
    this.ballCurve = 0;
    this.shotInFlight = false;
    this.gkHoldingBall = false;
    this.throwInHoldingBall = false;
    this.cornerFlightTimer = 0;

    let starter: MatchAgent | null = null;
    for (const a of this.agents) {
      a.x = a.baseAnchor.x;
      a.y = a.baseAnchor.y;
      a.vx = 0;
      a.vy = 0;
      if (a.isHome === homeStarts && !a.sentOff && a.slotRole === PlayerPosition.ATT) {
        starter = a;
      }
    }
    if (!starter) {
      starter = this.agents.find((a) => a.isHome === homeStarts && !a.sentOff && a.slotRole !== PlayerPosition.GK) ?? null;
    }
    if (starter) {
      starter.x = W * 0.5 + (homeStarts ? -10 : 10);
      starter.y = H * 0.5;
    }
    this.ballOwner = starter;
    this.lastTouchHome = homeStarts;
    this.lastTouchAgent = starter;
    this.prevTouchAgent = null;
    this.kickoffFreezeTimer = freezeSec;
  }

  private updateGoalCelebration(dt: number): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;
    const cornerX = this.lastGoalHome ? W - 95 : 95;
    const cornerY = H * 0.25;
    for (const a of this.agents) {
      if (a.sentOff) continue;
      if (a.isHome === this.lastGoalHome) {
        this.moveToward(a, cornerX + this.rng.nextRange(-24, 24), cornerY + this.rng.nextRange(-24, 24), 115, dt);
      } else {
        this.moveToward(a, a.baseAnchor.x, a.baseAnchor.y, 70, dt);
      }
    }
  }

  private updateAgents(dt: number): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;

    // GK holding ball countdown & distribution
    if (this.gkHoldingBall && this.ballOwner && this.ballOwner.slotRole === PlayerPosition.GK) {
      this.gkHoldTimer -= dt;
      const gk = this.ballOwner;
      const boxTargetX = gk.isHome ? 102 : W - 102;
      this.moveToward(gk, boxTargetX, clamp(gk.y, H * 0.36, H * 0.64), 68, dt);
      this.ballX = gk.x + (gk.isHome ? 6 : -6);
      this.ballY = gk.y;
      if (this.gkHoldTimer <= 0) {
        this.distributeFromGkHands(gk);
      }
    }

    // Pick closest presser on defending team
    let nearestDef: MatchAgent | null = null;
    let bestDefD2 = 1e12;
    const attHome = this.ballOwner ? this.ballOwner.isHome : this.lastTouchHome;
    for (const a of this.agents) {
      if (a.sentOff || a.isHome === attHome || a.slotRole === PlayerPosition.GK) continue;
      const d2 = dist2(a.x, a.y, this.ballX, this.ballY);
      if (d2 < bestDefD2) {
        bestDefD2 = d2;
        nearestDef = a;
      }
    }

    for (const a of this.agents) {
      if (a.sentOff) continue;
      const tac = a.isHome ? this.homeTactics : this.awayTactics;
      const stamFactor = 0.68 + 0.32 * clamp(a.stamina / 100.0, 0, 1);
      const paceStat = a.slotRole === PlayerPosition.GK ? a.player.gkSpeed : a.player.pace;
      const maxSpeed = (118 + (paceStat - 50) * 1.45) * stamFactor * a.roleFit;

      if (this.ballOwner === a) {
        if (!this.gkHoldingBall) {
          this.handleBallCarrier(a, tac, maxSpeed, dt);
        }
        continue;
      }

      if (a.slotRole === PlayerPosition.GK) {
        this.updateGoalkeeperOffBall(a, maxSpeed, dt);
        continue;
      }

      // Respect GK holding buffer
      if (this.gkHoldingBall && this.ballOwner && a.isHome !== this.ballOwner.isHome) {
        const dGk = dist(a.x, a.y, this.ballOwner.x, this.ballOwner.y);
        if (dGk < 64) {
          const pushX = a.isHome ? this.ballOwner.x - 72 : this.ballOwner.x + 72;
          this.moveToward(a, clamp(pushX, 40, W - 40), a.y, maxSpeed * 0.65, dt);
          continue;
        }
      }

      if (this.ballOwner === null) {
        // Loose ball chase for closest players
        const dBall = dist(a.x, a.y, this.ballX, this.ballY);
        if (dBall < 210 && (a === nearestDef || dBall < 120)) {
          this.moveToward(a, this.ballX, this.ballY, maxSpeed * 1.05, dt);
          continue;
        }
      } else if (a === nearestDef && !this.gkHoldingBall) {
        // Primary presser closes down carrier
        const pressBoost = 0.88 + (tac.pressing / 100.0) * 0.24;
        this.moveToward(a, this.ballOwner.x, this.ballOwner.y, maxSpeed * pressBoost, dt);
        if (
          a.tackleCooldown <= 0 &&
          dist(a.x, a.y, this.ballOwner.x, this.ballOwner.y) < 22.0
        ) {
          this.attemptTackle(a, this.ballOwner, tac);
        }
        continue;
      }

      // Positional off-ball movement with mentality & ball shift
      const dir = a.isHome ? 1 : -1;
      const teamHasBall = this.ballOwner ? this.ballOwner.isHome === a.isHome : this.lastTouchHome === a.isHome;
      const mentShift = ((tac.mentality - 50) / 50.0) * 78.0 * dir;
      const ballShiftX = (this.ballX - W * 0.5) * (teamHasBall ? 0.42 : 0.34);
      const ballShiftY = (this.ballY - H * 0.5) * 0.28;
      const attPush = teamHasBall ? (a.slotRole === PlayerPosition.ATT ? 92 : a.slotRole === PlayerPosition.MID ? 52 : 22) * dir : 0;

      const tx = clamp(a.baseAnchor.x + mentShift + ballShiftX + attPush, 44, W - 44);
      const ty = clamp(a.baseAnchor.y + ballShiftY, 34, H - 34);
      this.moveToward(a, tx, ty, maxSpeed * 0.86, dt);
    }

    // Soft separation so players don't stack
    for (let i = 0; i < this.agents.length; i++) {
      const a = this.agents[i];
      if (a.sentOff) continue;
      for (let j = i + 1; j < this.agents.length; j++) {
        const b = this.agents[j];
        if (b.sentOff) continue;
        const dx = b.x - a.x;
        const dy = b.y - a.y;
        const d = Math.hypot(dx, dy);
        if (d > 0.1 && d < 22.0) {
          const push = (22.0 - d) * 0.32;
          const nx = dx / d;
          const ny = dy / d;
          a.x = clamp(a.x - nx * push, 26, W - 26);
          a.y = clamp(a.y - ny * push, 22, H - 22);
          b.x = clamp(b.x + nx * push, 26, W - 26);
          b.y = clamp(b.y + ny * push, 22, H - 22);
        }
      }
    }
  }

  private updateGoalkeeperOffBall(gk: MatchAgent, maxSpeed: number, dt: number): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;
    const baseX = gk.isHome ? 40 : W - 40;
    const sweep = gk.roleStyle === RoleStyle.SWEEPER_KEEPER ? 24 : 8;
    const targetX = gk.isHome
      ? clamp(baseX + (this.ballX > W * 0.5 ? sweep : 0), 34, 118)
      : clamp(baseX - (this.ballX < W * 0.5 ? sweep : 0), W - 118, W - 34);
    const targetY = clamp(H * 0.5 + (this.ballY - H * 0.5) * 0.32, H * 0.5 - 48, H * 0.5 + 48);
    this.moveToward(gk, targetX, targetY, maxSpeed * 0.92, dt);
  }

  private handleBallCarrier(carrier: MatchAgent, tac: TacticsConfig, maxSpeed: number, dt: number): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;
    const goalX = carrier.isHome ? W - 24 : 24;
    const goalY = H * 0.5;
    const dir = carrier.isHome ? 1 : -1;

    // Drive toward goal with slight lane weaving
    const dGoal = dist(carrier.x, carrier.y, goalX, goalY);
    const targetY = lerp(carrier.y, goalY, dGoal < 240 ? 0.55 : 0.25);
    this.moveToward(carrier, goalX, targetY, maxSpeed * 0.92, dt);
    this.ballX = carrier.x + dir * 10;
    this.ballY = carrier.y;
    this.ballVx = carrier.vx;
    this.ballVy = carrier.vy;

    // GK with ball at feet passes quickly
    if (carrier.slotRole === PlayerPosition.GK) {
      if (this.passCooldown <= 0) {
        this.passToBestTeammate(carrier, tac, true);
      }
      return;
    }

    // Shoot if in range!
    const shootRange = tac.style === PlayStyle.SHOOT_ON_SIGHT ? 320 : 255;
    if (dGoal < shootRange && carrier.slotRole !== PlayerPosition.DEF) {
      const shootChance = (dGoal < 165 ? 3.8 : 1.7) * (0.75 + (carrier.player.shooting / 100.0) * 0.65);
      if (this.rng.chance(shootChance * dt)) {
        this.takeShot(carrier, tac, dGoal);
        return;
      }
    }

    if (this.passCooldown > 0) return;

    // Attacking-third open-lane driving check (matches our latest Godot fix!)
    let nearbyOpps = 0;
    let oppInFront = false;
    for (const o of this.agents) {
      if (o.sentOff || o.isHome === carrier.isHome) continue;
      const od = dist(o.x, o.y, carrier.x, carrier.y);
      if (od < 68) nearbyOpps++;
      const ahead = (o.x - carrier.x) * dir;
      if (od < 88 && ahead > -8 && Math.abs(o.y - carrier.y) < 52) {
        oppInFront = true;
      }
    }

    const inAttThird = dGoal < 340;
    if (inAttThird && carrier.slotRole !== PlayerPosition.DEF && !oppInFront && nearbyOpps === 0) {
      return; // Keep driving at goal!
    }

    let passRate = (0.78 + (tac.tempo / 100.0) * 0.55) * (nearbyOpps > 0 ? 1.85 : 0.95);
    if (inAttThird && !oppInFront) passRate *= 0.35;
    if (this.rng.chance(passRate * dt)) {
      this.passToBestTeammate(carrier, tac, false);
    }
  }

  private passToBestTeammate(carrier: MatchAgent, tac: TacticsConfig, fromGk: boolean): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const dir = carrier.isHome ? 1 : -1;
    const inAttZone = carrier.isHome ? carrier.x > W * 0.62 : carrier.x < W * 0.38;

    let nearOpp = 999;
    for (const o of this.agents) {
      if (o.sentOff || o.isHome === carrier.isHome) continue;
      const od = dist(o.x, o.y, carrier.x, carrier.y);
      if (od < nearOpp) nearOpp = od;
    }

    let best: MatchAgent | null = null;
    let bestScore = -1e9;
    let bestAdv = 0;

    for (const mate of this.agents) {
      if (mate === carrier || mate.sentOff || mate.isHome !== carrier.isHome) continue;
      if (fromGk && mate.slotRole === PlayerPosition.GK) continue;
      const d = dist(carrier.x, carrier.y, mate.x, mate.y);
      if (d < 46 || d > (fromGk ? 560 : 380)) continue;

      const adv = (mate.x - carrier.x) * dir;
      let score = adv * 0.72 - Math.abs(d - 165) * 0.18;
      if (mate.slotRole === PlayerPosition.GK) score -= 140;
      if (inAttZone && adv < -30) score -= -adv * 0.95;

      // Space around receiver
      let minDef = 200;
      for (const o of this.agents) {
        if (o.sentOff || o.isHome === carrier.isHome) continue;
        minDef = Math.min(minDef, dist(o.x, o.y, mate.x, mate.y));
      }
      score += minDef * 0.55;
      if (tac.style === PlayStyle.LONG_BALL && adv > 120) score += 65;

      if (score > bestScore) {
        bestScore = score;
        best = mate;
        bestAdv = adv;
      }
    }

    if (!best) return;
    // Hard backward-pass guard in attacking third when not tightly pressed
    if (
      !fromGk &&
      inAttZone &&
      best.slotRole !== PlayerPosition.GK &&
      bestAdv < -45 &&
      nearOpp > 54 &&
      carrier.slotRole !== PlayerPosition.DEF
    ) {
      return;
    }

    const d = dist(carrier.x, carrier.y, best.x, best.y);
    const leadX = clamp(best.x + best.vx * 0.25, 32, W - 32);
    const leadY = clamp(best.y + best.vy * 0.25, 24, MatchSimulationEngine.PITCH_HEIGHT - 24);
    const err = (1.0 - carrier.player.passing / 115.0) * 18.0;
    const tx = leadX + this.rng.nextRange(-err, err);
    const ty = leadY + this.rng.nextRange(-err, err);
    const dx = tx - carrier.x;
    const dy = ty - carrier.y;
    const len = Math.max(1, Math.hypot(dx, dy));
    const speed = clamp(245 + d * 0.55, 250, 440);

    this.ballOwner = null;
    this.prevTouchAgent = this.lastTouchAgent;
    this.lastTouchAgent = carrier;
    this.lastTouchHome = carrier.isHome;
    this.ballVx = (dx / len) * speed;
    this.ballVy = (dy / len) * speed;
    this.ballVz = d > 240 ? 95 : 0;
    this.ballCurve = 0;
    this.shotInFlight = false;
    carrier.kickAnimTimer = 0.22;
    carrier.matchPasses++;
    if (carrier.isHome) this.stats.homePasses++;
    else this.stats.awayPasses++;
    this.passCooldown = 0.36;

    this.sink.onSound?.(d > 240 ? MatchSoundKind.LONG_KICK : MatchSoundKind.PASS);
    if (d > 240) {
      this.sink.onCallout?.(carrier.x, carrier.y - 18, 'LONG BALL', '#93C5FD');
    }
  }

  private distributeFromGkHands(gk: MatchAgent): void {
    this.gkHoldingBall = false;
    this.gkHoldTimer = 0;
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const dir = gk.isHome ? 1 : -1;
    const punt = this.rng.chance(0.45);
    let target: MatchAgent | null = null;
    let bestScore = -1e9;
    for (const m of this.agents) {
      if (m === gk || m.sentOff || m.isHome !== gk.isHome) continue;
      const d = dist(gk.x, gk.y, m.x, m.y);
      const score = punt ? d : -Math.abs(d - 180);
      if (score > bestScore) {
        bestScore = score;
        target = m;
      }
    }
    const tx = target ? target.x + dir * 24 : W * 0.5 + dir * 120;
    const ty = target ? target.y : MatchSimulationEngine.PITCH_HEIGHT * 0.5;
    const dx = tx - gk.x;
    const dy = ty - gk.y;
    const len = Math.max(1, Math.hypot(dx, dy));
    const spd = punt ? 430 : 300;
    this.ballOwner = null;
    this.lastTouchAgent = gk;
    this.lastTouchHome = gk.isHome;
    this.ballVx = (dx / len) * spd;
    this.ballVy = (dy / len) * spd;
    this.ballVz = punt ? 145 : 42;
    this.ballCurve = 0;
    this.passCooldown = 0.45;
    this.sink.onSound?.(punt ? MatchSoundKind.LONG_KICK : MatchSoundKind.PASS);
    this.sink.onCallout?.(gk.x, gk.y - 20, punt ? 'GK PUNT!' : 'GK THROW!', '#67E8F9');
  }

  private takeShot(shooter: MatchAgent, tac: TacticsConfig, dGoal: number, forcedType?: ShotType): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;
    const goalX = shooter.isHome ? W - 12 : 12;
    const oppGk = this.agents.find((a) => !a.sentOff && a.isHome !== shooter.isHome && a.slotRole === PlayerPosition.GK);

    let stype: ShotType = forcedType ?? ShotType.LOW_DRIVE;
    if (forcedType === undefined) {
      if (oppGk && dist(oppGk.x, oppGk.y, goalX, H * 0.5) > 68 && dGoal < 210 && this.rng.chance(0.42)) {
        stype = ShotType.CHIP;
      } else if (dGoal > 195 && this.rng.chance(0.40)) {
        stype = ShotType.POWER;
      } else if (Math.abs(shooter.y - H * 0.5) > 55 && this.rng.chance(0.55)) {
        stype = this.rng.chance(0.7) ? ShotType.FINESSE : ShotType.TRIVELA;
      } else {
        stype = ShotType.LOW_DRIVE;
      }
    }

    const aimTop = oppGk ? oppGk.y > H * 0.5 : this.rng.chance(0.5);
    const cornerY = H * 0.5 + (aimTop ? -36 : 36);
    const spread = (1.0 - shooter.player.shooting / 115.0) * (stype === ShotType.POWER ? 30 : 18);
    const targetY = cornerY + this.rng.nextRange(-spread, spread);
    const dx = goalX - shooter.x;
    const dy = targetY - shooter.y;
    const len = Math.max(1, Math.hypot(dx, dy));

    const spdMap: Record<ShotType, number> = {
      [ShotType.LOW_DRIVE]: 520,
      [ShotType.FINESSE]: 455,
      [ShotType.POWER]: 595,
      [ShotType.CHIP]: 340,
      [ShotType.TRIVELA]: 485,
      [ShotType.VOLLEY]: 555,
      [ShotType.HEADER]: 460,
    };
    const spd = spdMap[stype] * (0.92 + (shooter.player.shooting / 100.0) * 0.16);

    this.ballOwner = null;
    this.prevTouchAgent = this.lastTouchAgent === shooter ? this.prevTouchAgent : this.lastTouchAgent;
    this.lastTouchAgent = shooter;
    this.lastTouchHome = shooter.isHome;
    this.ballVx = (dx / len) * spd;
    this.ballVy = (dy / len) * spd;
    this.ballVz = stype === ShotType.CHIP ? 185 : stype === ShotType.POWER ? 68 : 42;
    this.ballCurve =
      stype === ShotType.FINESSE ? (aimTop ? -75 : 75) : stype === ShotType.TRIVELA ? (aimTop ? 80 : -80) : 0;
    this.shotInFlight = true;
    this.shotGkChecked = false;
    this.activeShotType = stype;
    shooter.kickAnimTimer = 0.28;
    shooter.matchShots++;
    if (shooter.isHome) this.stats.homeShots++;
    else this.stats.awayShots++;
    this.passCooldown = 0.45;

    const labelMap: Record<ShotType, [string, string]> = {
      [ShotType.LOW_DRIVE]: ['LOW DRIVE!', '#FDE047'],
      [ShotType.FINESSE]: ['FINESSE!', '#67E8F9'],
      [ShotType.POWER]: ['THUNDERBOLT!', '#FB923C'],
      [ShotType.CHIP]: ['CHIP!', '#C084FC'],
      [ShotType.TRIVELA]: ['TRIVELA!', '#F472B6'],
      [ShotType.VOLLEY]: ['VOLLEY!', '#FACC15'],
      [ShotType.HEADER]: ['HEADER!', '#86EFAC'],
    };
    const [lbl, col] = labelMap[stype];
    this.sink.onSound?.(MatchSoundKind.SHOT);
    this.sink.onCallout?.(shooter.x, shooter.y - 20, lbl, col);
    void tac;
  }

  private attemptTackle(defender: MatchAgent, carrier: MatchAgent, tac: TacticsConfig): void {
    defender.tackleCooldown = 0.95;
    const aggBonus =
      tac.tackling === TacklingIntensity.RECKLESS
        ? 0.14
        : tac.tackling === TacklingIntensity.AGGRESSIVE
          ? 0.07
          : tac.tackling === TacklingIntensity.CAREFUL
            ? -0.07
            : 0;
    const foulBase =
      (tac.tackling === TacklingIntensity.RECKLESS
        ? 0.26
        : tac.tackling === TacklingIntensity.AGGRESSIVE
          ? 0.16
          : tac.tackling === TacklingIntensity.CAREFUL
            ? 0.05
            : 0.10) *
      (0.75 + this.refereeStrictness * 0.12);

    if (this.rng.chance(foulBase)) {
      this.onFoul(defender, carrier);
      return;
    }

    const winProb = clamp(
      0.42 + (defender.player.defending - carrier.player.dribbling) * 0.008 + aggBonus,
      0.18,
      0.82
    );
    if (this.rng.chance(winProb)) {
      this.ballOwner = defender;
      this.prevTouchAgent = null;
      this.lastTouchAgent = defender;
      this.lastTouchHome = defender.isHome;
      defender.matchTackles++;
      if (defender.isHome) this.stats.homeTackles++;
      else this.stats.awayTackles++;
      this.passCooldown = 0.25;
      this.sink.onSound?.(MatchSoundKind.TACKLE);
      this.sink.onCallout?.(defender.x, defender.y - 18, 'TACKLE!', '#4ADE80');
    }
  }

  private onFoul(fouler: MatchAgent, victim: MatchAgent): void {
    if (fouler.isHome) this.stats.homeFouls++;
    else this.stats.awayFouls++;
    this.sink.onSound?.(MatchSoundKind.WHISTLE);
    this.firstHalfStoppageAccum += 0.35;
    this.secondHalfStoppageAccum += 0.35;

    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;
    const inBox = fouler.isHome
      ? victim.x < 156 && Math.abs(victim.y - H * 0.5) < 132
      : victim.x > W - 156 && Math.abs(victim.y - H * 0.5) < 132;

    if (this.rng.chance(0.24)) {
      fouler.yellowCards++;
      if (fouler.yellowCards >= 2) {
        fouler.sentOff = true;
        this.sink.onCallout?.(fouler.x, fouler.y - 22, 'RED CARD!', '#EF4444');
        this.sink.onCommentary?.(`${this.formattedClock} RED CARD! ${fouler.player.displayName} is sent off!`);
      } else {
        this.sink.onCallout?.(fouler.x, fouler.y - 22, 'YELLOW CARD', '#FACC15');
        this.sink.onCommentary?.(`${this.formattedClock} Yellow card for ${fouler.player.displayName}.`);
      }
    }

    if (inBox) {
      if (this.rng.chance(0.28)) {
        this.beginVarCheck(VarReason.POSSIBLE_PENALTY, !fouler.isHome, victim);
      } else {
        this.beginPenaltyDuel(!fouler.isHome);
      }
      return;
    }

    this.beginSetPiece(SetPieceType.FREE_KICK, !fouler.isHome, victim.x, victim.y);
  }

  private beginVarCheck(reason: VarReason, forHome: boolean, subject: MatchAgent): void {
    this.phase = MatchPhase.VAR_CHECK;
    this.varReason = reason;
    this.varForHome = forHome;
    this.varSubject = subject;
    this.varTimer = MatchSimulationEngine.VAR_DURATION_SECONDS;
    this.varOverturn = this.rng.chance(0.25);
    this.sink.onVarStart?.(reason, forHome, subject.player.displayName);
    this.sink.onCommentary?.(`${this.formattedClock} VAR CHECK: reviewing penalty claim...`);
  }

  private resolveVarCheck(): void {
    const overturned = this.varOverturn;
    const outcome = overturned ? 'NO PENALTY — PLAY ON' : 'PENALTY AWARDED!';
    this.sink.onVarResolved?.(this.varReason, this.varForHome, outcome, overturned);
    this.sink.onCommentary?.(`${this.formattedClock} VAR: ${outcome}`);
    if (!overturned && this.varReason === VarReason.POSSIBLE_PENALTY) {
      this.beginPenaltyDuel(this.varForHome);
    } else {
      this.phase = this.halfTimeTriggered ? MatchPhase.SECOND_HALF : MatchPhase.FIRST_HALF;
      this.ballOwner = this.varSubject;
    }
  }

  private beginPenaltyDuel(attHome: boolean): void {
    this.phase = MatchPhase.PENALTY_DUEL;
    this.penaltyAttHome = attHome;
    this.penaltyTimer = MatchSimulationEngine.PENALTY_DECISION_SECONDS;
    this.penaltyAttLocked = false;
    this.penaltyDefLocked = false;
    this.penaltyAimZone = PenaltyZone.TOP_RIGHT;
    this.penaltyShotStyle = PenaltyStyle.PLACED;
    this.penaltyDiveZone = PenaltyZone.LOW_RIGHT;
    if (attHome) this.stats.homePenalties++;
    else this.stats.awayPenalties++;

    this.penaltyShooter = this.pickBestTaker(attHome, 'penalty', 'shooting');
    this.penaltyGk =
      this.agents.find((a) => !a.sentOff && a.isHome !== attHome && a.slotRole === PlayerPosition.GK) ??
      this.agents.find((a) => !a.sentOff && a.isHome !== attHome) ??
      null;

    this.sink.onPenaltyStart?.(
      attHome,
      this.penaltyShooter ? this.agents.indexOf(this.penaltyShooter) : -1,
      this.penaltyGk ? this.agents.indexOf(this.penaltyGk) : -1
    );
    this.sink.onCommentary?.(
      `${this.formattedClock} PENALTY! ${this.penaltyShooter?.player.displayName ?? 'Striker'} steps up!`
    );
  }

  private resolvePenaltyDuel(): void {
    const aim = this.penaltyAimZone;
    const style = this.penaltyShotStyle;
    const dive = this.penaltyDiveZone;
    const sameZone = aim === dive;
    const sameCol = aim % 3 === dive % 3;
    const shooter = this.penaltyShooter;
    const gk = this.penaltyGk;
    const sho = shooter ? shooter.player.shooting : 75;
    const ref = gk ? gk.player.gkReflexes : 75;

    let outcome = 'GOAL';
    if (style === PenaltyStyle.POWER && this.rng.chance(0.14 - (sho - 70) * 0.002)) {
      outcome = this.rng.chance(0.5) ? 'CROSSBAR' : 'WIDE';
    } else if (style === PenaltyStyle.PANENKA) {
      if (sameCol && dive % 3 === 1) outcome = 'SAVED';
      else outcome = 'PANENKA';
    } else if (sameZone) {
      outcome = this.rng.chance(clamp(0.68 + (ref - sho) * 0.008, 0.35, 0.90)) ? 'SAVED' : 'GOAL';
    } else if (sameCol && this.rng.chance(0.22 + (ref - sho) * 0.004)) {
      outcome = 'PARRIED';
    }

    this.sink.onPenaltyResolved?.(aim, style, dive, outcome);

    if (outcome === 'GOAL' || outcome === 'PANENKA') {
      if (shooter) this.recordGoal(this.penaltyAttHome, shooter, null);
    } else {
      if ((outcome === 'SAVED' || outcome === 'PARRIED') && gk) {
        gk.matchSaves++;
        if (gk.isHome) this.stats.homeSaves++;
        else this.stats.awaySaves++;
      }
      this.sink.onCommentary?.(`${this.formattedClock} PENALTY ${outcome}!`);
      this.phase = this.halfTimeTriggered ? MatchPhase.SECOND_HALF : MatchPhase.FIRST_HALF;
      this.ballOwner = gk;
      if (gk) {
        this.gkHoldingBall = true;
        this.gkHoldTimer = 1.05;
      }
    }
  }

  private updateBall(dt: number): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;

    if (this.ballOwner) {
      const dir = this.ballOwner.isHome ? 1 : -1;
      this.ballX = this.ballOwner.x + dir * (this.gkHoldingBall ? 6 : 10);
      this.ballY = this.ballOwner.y;
      this.ballHeight = 0;
      this.ballVz = 0;
      return;
    }

    // Apply lateral curve
    if (Math.abs(this.ballCurve) > 0.5) {
      const spd = Math.hypot(this.ballVx, this.ballVy);
      if (spd > 20) {
        const nx = -this.ballVy / spd;
        const ny = this.ballVx / spd;
        this.ballVx += nx * this.ballCurve * dt;
        this.ballVy += ny * this.ballCurve * dt;
      }
      this.ballCurve *= Math.max(0, 1.0 - dt * 1.4);
    }

    this.ballX += this.ballVx * dt;
    this.ballY += this.ballVy * dt;
    const drag = this.shotInFlight ? 0.22 : this.ballHeight > 2 ? 0.55 : 1.55;
    this.ballVx *= Math.max(0, 1.0 - drag * dt);
    this.ballVy *= Math.max(0, 1.0 - drag * dt);

    if (this.ballHeight > 0 || this.ballVz !== 0) {
      this.ballHeight += this.ballVz * dt;
      this.ballVz -= 340.0 * dt;
      if (this.ballHeight <= 0) {
        this.ballHeight = 0;
        this.ballVz = Math.abs(this.ballVz) > 55 ? -this.ballVz * 0.42 : 0;
      }
    }

    // Goal check
    const inGoalMouth = Math.abs(this.ballY - H * 0.5) <= MatchSimulationEngine.GOAL_HALF_HEIGHT;
    if (this.ballX <= MatchSimulationEngine.PLAY_MARGIN_X - 8) {
      if (inGoalMouth && this.ballHeight < 42) {
        this.recordGoal(false, this.lastTouchAgent, this.prevTouchAgent);
        return;
      }
      if (this.lastTouchHome) {
        this.beginSetPiece(SetPieceType.CORNER, false, MatchSimulationEngine.PLAY_MARGIN_X + 4, this.ballY < H * 0.5 ? 24 : H - 24);
      } else {
        this.beginSetPiece(SetPieceType.GOAL_KICK, true, 72, H * 0.5);
      }
      return;
    }

    if (this.ballX >= W - MatchSimulationEngine.PLAY_MARGIN_X + 8) {
      if (inGoalMouth && this.ballHeight < 42) {
        this.recordGoal(true, this.lastTouchAgent, this.prevTouchAgent);
        return;
      }
      if (!this.lastTouchHome) {
        this.beginSetPiece(SetPieceType.CORNER, true, W - MatchSimulationEngine.PLAY_MARGIN_X - 4, this.ballY < H * 0.5 ? 24 : H - 24);
      } else {
        this.beginSetPiece(SetPieceType.GOAL_KICK, false, W - 72, H * 0.5);
      }
      return;
    }

    // Touchline throw-in
    if (
      this.throwInImmuneTimer <= 0 &&
      (this.ballY <= MatchSimulationEngine.PLAY_MARGIN_Y - 2 ||
        this.ballY >= H - MatchSimulationEngine.PLAY_MARGIN_Y + 2)
    ) {
      const ty = this.ballY < H * 0.5 ? MatchSimulationEngine.PLAY_MARGIN_Y + 3 : H - MatchSimulationEngine.PLAY_MARGIN_Y - 3;
      this.beginSetPiece(SetPieceType.THROW_IN, !this.lastTouchHome, clamp(this.ballX, 55, W - 55), ty);
      return;
    }

    // Interception / GK save / pickup
    for (const a of this.agents) {
      if (a.sentOff) continue;
      if (a === this.lastTouchAgent && this.passCooldown > 0.15) continue;
      const reach = a.slotRole === PlayerPosition.GK ? 28 : 19;
      if (dist(a.x, a.y, this.ballX, this.ballY) > reach) continue;
      if (this.ballHeight > (a.slotRole === PlayerPosition.GK ? 32 : 20)) continue;

      if (this.shotInFlight && a.slotRole === PlayerPosition.GK && a.isHome !== this.lastTouchHome) {
        if (this.shotGkChecked) continue;
        this.shotGkChecked = true;
        const chipOver = this.activeShotType === ShotType.CHIP && this.ballHeight > 18;
        const saveProb = chipOver
          ? 0.18
          : clamp(
              0.42 + (a.player.gkReflexes - (this.lastTouchAgent?.player.shooting ?? 75)) * 0.008,
              0.18,
              0.76
            );
        if (this.rng.chance(saveProb)) {
          this.shotInFlight = false;
          a.matchSaves++;
          if (a.isHome) {
            this.stats.homeSaves++;
            this.stats.awayShotsOnTarget++;
          } else {
            this.stats.awaySaves++;
            this.stats.homeShotsOnTarget++;
          }
          if (this.rng.chance(0.68)) {
            this.ballOwner = a;
            this.gkHoldingBall = true;
            this.gkHoldTimer = 1.15;
            this.lastTouchAgent = a;
            this.lastTouchHome = a.isHome;
            this.sink.onSound?.(MatchSoundKind.SAVE);
            this.sink.onCallout?.(a.x, a.y - 20, 'SAVED!', '#38BDF8');
          } else {
            const deflectDir = a.isHome ? (this.rng.chance(0.40) ? -1 : 1) : (this.rng.chance(0.40) ? 1 : -1);
            this.ballVx = deflectDir * 240;
            this.ballVy = this.rng.nextRange(-240, 240);
            this.ballVz = 45;
            this.lastTouchAgent = a;
            this.lastTouchHome = a.isHome;
            this.sink.onSound?.(MatchSoundKind.PARRY);
            this.sink.onCallout?.(a.x, a.y - 20, 'PARRIED!', '#38BDF8');
          }
          return;
        }
        continue;
      }

      if (this.shotInFlight) {
        // Outfielders only block ~20% of blistering shots in flight (deflecting for corners/loose balls)
        if (a.isHome === this.lastTouchHome) continue;
        if (!this.rng.chance(0.20)) continue;
        this.shotInFlight = false;
        const outDir = a.isHome ? -1 : 1;
        this.ballVx = outDir * 240;
        this.ballVy = this.rng.nextRange(-260, 260);
        this.ballVz = 55;
        this.lastTouchAgent = a;
        this.lastTouchHome = a.isHome;
        this.sink.onSound?.(MatchSoundKind.TACKLE);
        this.sink.onCallout?.(a.x, a.y - 18, 'BLOCKED!', '#94A3B8');
        return;
      }

      // Clean pickup
      this.shotInFlight = false;
      this.ballOwner = a;
      this.ballCurve = 0;
      const isOwnBox = a.isHome ? a.x < 156 : a.x > W - 156;
      if (a.slotRole === PlayerPosition.GK && isOwnBox && a.isHome !== this.lastTouchHome) {
        this.gkHoldingBall = true;
        this.gkHoldTimer = 1.05;
      }
      this.prevTouchAgent = this.lastTouchAgent && this.lastTouchAgent.isHome === a.isHome ? this.lastTouchAgent : null;
      this.lastTouchAgent = a;
      this.lastTouchHome = a.isHome;
      this.passCooldown = 0.22;
      return;
    }
  }

  private recordGoal(homeScored: boolean, scorer: MatchAgent | null, assister: MatchAgent | null): void {
    const sc =
      scorer && scorer.isHome === homeScored
        ? scorer
        : this.agents.find((a) => !a.sentOff && a.isHome === homeScored && a.slotRole === PlayerPosition.ATT) ??
          this.agents[0];
    const asst = assister && assister !== sc && assister.isHome === homeScored ? assister : null;

    if (homeScored) {
      this.stats.homeGoals++;
      this.stats.homeShotsOnTarget++;
    } else {
      this.stats.awayGoals++;
      this.stats.awayShotsOnTarget++;
    }
    if (sc) sc.matchGoals++;
    if (asst) asst.matchAssists++;

    this.lastGoalHome = homeScored;
    this.shotInFlight = false;
    this.ballOwner = null;
    this.phase = MatchPhase.GOAL_CELEBRATION;
    this.goalCelebrationTimer = MatchSimulationEngine.GOAL_CELEBRATION_SECONDS;

    const club = homeScored ? this.homeClubName : this.awayClubName;
    const asstTxt = asst ? ` (assist: ${asst.player.displayName})` : '';
    this.sink.onGoal?.(homeScored, sc ? this.agents.indexOf(sc) : -1, asst ? this.agents.indexOf(asst) : -1);
    this.sink.onCommentary?.(
      `${this.formattedClock} GOAL! ${sc?.player.displayName ?? 'Player'} scores for ${club}!${asstTxt}`
    );
  }

  private beginSetPiece(type: SetPieceType, forHome: boolean, x: number, y: number): void {
    this.flushPendingSubs();
    this.phase = MatchPhase.SET_PIECE;
    this.setPieceType = type;
    this.setPieceForHome = forHome;
    this.setPiecePos = { x, y };
    this.setPieceTimer = type === SetPieceType.CORNER ? 1.15 : 0.78;
    this.setPieceReadyTimer = 0;
    this.shotInFlight = false;
    this.gkHoldingBall = false;
    this.ballVx = 0;
    this.ballVy = 0;
    this.ballHeight = 0;
    this.ballVz = 0;
    this.ballCurve = 0;

    if (type === SetPieceType.CORNER) {
      if (forHome) this.stats.homeCorners++;
      else this.stats.awayCorners++;
      this.setPieceTaker = this.pickBestTaker(forHome, y < 280 ? 'corner_left' : 'corner_right', 'passing');
    } else if (type === SetPieceType.THROW_IN) {
      if (forHome) this.stats.homeThrowIns++;
      else this.stats.awayThrowIns++;
      this.setPieceTaker = this.findNearestOutfield(forHome, x, y);
      this.throwInHoldingBall = true;
    } else if (type === SetPieceType.FREE_KICK) {
      if (forHome) this.stats.homeFreeKicks++;
      else this.stats.awayFreeKicks++;
      this.setPieceTaker = this.pickBestTaker(forHome, 'fk_short', 'shooting');
    } else {
      this.setPieceTaker =
        this.agents.find((a) => !a.sentOff && a.isHome === forHome && a.slotRole === PlayerPosition.GK) ??
        this.findNearestOutfield(forHome, x, y);
    }

    this.ballOwner = this.setPieceTaker;
    this.ballX = x;
    this.ballY = y;
    const spLabel =
      type === SetPieceType.CORNER
        ? 'CORNER'
        : type === SetPieceType.THROW_IN
          ? 'THROW-IN'
          : type === SetPieceType.FREE_KICK
            ? 'FREE KICK'
            : 'GOAL KICK';
    this.sink.onSound?.(MatchSoundKind.WHISTLE);
    this.sink.onCallout?.(x, y - 20, spLabel, '#E2E8F0');
  }

  private updateSetPiece(dt: number): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;
    const taker = this.setPieceTaker;
    if (taker) {
      this.moveToward(taker, this.setPiecePos.x, this.setPiecePos.y, 300, dt);
      this.ballX = taker.x;
      this.ballY = taker.y;
    }

    // Position box attackers for corners
    if (this.setPieceType === SetPieceType.CORNER) {
      const boxX = this.setPieceForHome ? W - 108 : 108;
      let idx = 0;
      for (const a of this.agents) {
        if (a.sentOff || a === taker) continue;
        if (a.isHome === this.setPieceForHome && a.slotRole !== PlayerPosition.GK) {
          if (idx < 3) {
            this.moveToward(a, boxX + (idx - 1) * 18, H * 0.5 + (idx - 1) * 52, 260, dt);
            idx++;
          }
        }
      }
    }

    this.setPieceTimer -= dt;
    if (this.setPieceTimer <= 0) {
      this.executeSetPiece();
    }
  }

  private executeSetPiece(): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;
    const taker = this.setPieceTaker;
    this.phase = this.halfTimeTriggered ? MatchPhase.SECOND_HALF : MatchPhase.FIRST_HALF;
    this.throwInHoldingBall = false;
    if (!taker) return;

    if (this.setPieceType === SetPieceType.CORNER) {
      const boxX = this.setPieceForHome ? W - 96 : 96;
      const boxY = H * 0.5 + this.rng.nextRange(-38, 38);
      const dx = boxX - taker.x;
      const dy = boxY - taker.y;
      const len = Math.max(1, Math.hypot(dx, dy));
      this.ballOwner = null;
      this.lastTouchAgent = taker;
      this.lastTouchHome = taker.isHome;
      this.ballVx = (dx / len) * 355;
      this.ballVy = (dy / len) * 355;
      this.ballVz = 135;
      this.ballCurve = this.setPiecePos.y < H * 0.5 ? 65 : -65;
      this.cornerTarget = { x: boxX, y: boxY };
      this.cornerFlightTimer = 0.72;
      this.passCooldown = 0.4;
      this.sink.onSound?.(MatchSoundKind.LONG_KICK);
      this.sink.onCallout?.(taker.x, taker.y - 20, 'INSWINGER!', '#38BDF8');
      return;
    }

    if (this.setPieceType === SetPieceType.THROW_IN) {
      const mate = this.findNearestOutfield(taker.isHome, taker.x, taker.y, taker);
      const safeY = this.setPiecePos.y < H * 0.5 ? MatchSimulationEngine.PLAY_MARGIN_Y + 5 : H - MatchSimulationEngine.PLAY_MARGIN_Y - 5;
      this.ballX = taker.x;
      this.ballY = safeY;
      const tx = mate ? mate.x : W * 0.5;
      const ty = mate ? clamp(mate.y, 44, H - 44) : H * 0.5;
      const dx = tx - this.ballX;
      const dy = ty - this.ballY;
      const len = Math.max(1, Math.hypot(dx, dy));
      const spd = clamp(160 + len * 0.65, 165, 320);
      this.ballOwner = null;
      this.lastTouchAgent = taker;
      this.lastTouchHome = taker.isHome;
      this.ballVx = (dx / len) * spd;
      this.ballVy = (dy / len) * spd;
      this.ballHeight = 16;
      this.ballVz = 45;
      this.throwInImmuneTimer = 0.45;
      this.passCooldown = 0.35;
      this.sink.onSound?.(MatchSoundKind.PASS);
      return;
    }

    if (this.setPieceType === SetPieceType.FREE_KICK) {
      const goalX = taker.isHome ? W - 12 : 12;
      const dGoal = dist(taker.x, taker.y, goalX, H * 0.5);
      if (dGoal < 280) {
        this.takeShot(taker, taker.isHome ? this.homeTactics : this.awayTactics, dGoal, ShotType.FINESSE);
        return;
      }
    }

    this.passToBestTeammate(taker, taker.isHome ? this.homeTactics : this.awayTactics, this.setPieceType === SetPieceType.GOAL_KICK);
  }

  private tryResolveCornerAerialDuel(): boolean {
    if (dist(this.ballX, this.ballY, this.cornerTarget.x, this.cornerTarget.y) > 42) return false;
    this.cornerFlightTimer = 0;
    const att = this.findNearestOutfield(this.setPieceForHome, this.ballX, this.ballY, this.setPieceTaker ?? undefined);
    const def = this.findNearestOutfield(!this.setPieceForHome, this.ballX, this.ballY);
    if (!att) return false;
    const attScore = att.player.physical + att.player.shooting * 0.4 + this.rng.nextRange(-15, 15);
    const defScore = def ? def.player.physical + def.player.defending * 0.5 : 55;
    if (attScore >= defScore) {
      this.takeShot(att, att.isHome ? this.homeTactics : this.awayTactics, 110, ShotType.HEADER);
      return true;
    }
    if (def) {
      const dir = def.isHome ? 1 : -1;
      this.ballOwner = null;
      this.ballVx = dir * 320;
      this.ballVy = this.rng.nextRange(-120, 120);
      this.ballVz = 85;
      this.lastTouchAgent = def;
      this.lastTouchHome = def.isHome;
      this.sink.onSound?.(MatchSoundKind.LONG_KICK);
      this.sink.onCallout?.(def.x, def.y - 20, 'CLEARED!', '#94A3B8');
      return true;
    }
    return false;
  }

  private pickBestTaker(isHome: boolean, roleKey: string, stat: 'passing' | 'shooting'): MatchAgent | null {
    const roles = isHome ? this.homeSpecialistRoles : this.awaySpecialistRoles;
    const pid = roles[roleKey];
    if (pid) {
      const found = this.agents.find((a) => !a.sentOff && a.isHome === isHome && a.player.playerId === pid);
      if (found) return found;
    }
    let best: MatchAgent | null = null;
    let bestVal = -1;
    for (const a of this.agents) {
      if (a.sentOff || a.isHome !== isHome || a.slotRole === PlayerPosition.GK) continue;
      const v = a.player[stat];
      if (v > bestVal) {
        bestVal = v;
        best = a;
      }
    }
    return best;
  }

  private findNearestOutfield(isHome: boolean, x: number, y: number, exclude?: MatchAgent): MatchAgent | null {
    let best: MatchAgent | null = null;
    let bestD2 = 1e12;
    for (const a of this.agents) {
      if (a.sentOff || a.isHome !== isHome || a.slotRole === PlayerPosition.GK || a === exclude) continue;
      const d2 = dist2(a.x, a.y, x, y);
      if (d2 < bestD2) {
        bestD2 = d2;
        best = a;
      }
    }
    return best;
  }

  private moveToward(a: MatchAgent, tx: number, ty: number, speed: number, dt: number): void {
    const dx = tx - a.x;
    const dy = ty - a.y;
    const d = Math.hypot(dx, dy);
    if (d < 1.5) {
      a.vx *= 0.7;
      a.vy *= 0.7;
      return;
    }
    const stepLen = Math.min(d, speed * dt);
    const nx = dx / d;
    const ny = dy / d;
    a.x = clamp(a.x + nx * stepLen, 22, MatchSimulationEngine.PITCH_WIDTH - 22);
    a.y = clamp(a.y + ny * stepLen, 18, MatchSimulationEngine.PITCH_HEIGHT - 18);
    a.vx = nx * speed;
    a.vy = ny * speed;
    a.stamina = Math.max(25, a.stamina - (speed / 220.0) * 0.42 * dt);
  }

  buildSnapshot(forceFull = false): Record<string, unknown> {
    const ags: number[] = new Array(this.agents.length * 7);
    for (let i = 0; i < this.agents.length; i++) {
      const a = this.agents[i];
      const b = i * 7;
      ags[b] = Math.round(a.x);
      ags[b + 1] = Math.round(a.y);
      ags[b + 2] = Math.round(a.vx);
      ags[b + 3] = Math.round(a.vy);
      ags[b + 4] = Math.round(a.stamina);
      ags[b + 5] = a.kickAnimTimer > 0 ? 1 : 0;
      ags[b + 6] = a.sentOff ? 1 : 0;
    }

    const snap: Record<string, unknown> = {
      type: 'SNAPSHOT',
      eps: Math.round(this.elapsedPlaySeconds * 10) / 10,
      a1: this.firstHalfAddedMinutes,
      a2: this.secondHalfAddedMinutes,
      ph: this.phase,
      hg: this.stats.homeGoals,
      ag: this.stats.awayGoals,
      bp: [Math.round(this.ballX), Math.round(this.ballY)],
      bv: [Math.round(this.ballVx), Math.round(this.ballVy)],
      bh: Math.round(this.ballHeight),
      bo: this.ballOwner ? this.agents.indexOf(this.ballOwner) : -1,
      gkh: this.gkHoldingBall,
      tih: this.throwInHoldingBall,
      st: this.activeShotType,
      sif: this.shotInFlight,
      lth: this.lastTouchHome,
      lgh: this.lastGoalHome,
      htr: Math.round(this.halfTimeRemaining * 5) / 5,
      pt: Math.round(this.penaltyTimer * 10) / 10,
      at: this.activeAddedMinutes,
      iat: this.inAddedTime,
      ags,
    };

    // Delta-compress stats/tact/subs: only include when changed (cuts ~35% bandwidth!)
    const sig = `${this.stats.homeShots},${this.stats.awayShots},${this.stats.homeSaves},${this.stats.awaySaves},${this.stats.homeFouls},${this.stats.awayFouls},${this.stats.homePasses},${this.stats.awayPasses},${this.stats.homeTackles},${this.stats.awayTackles},${Math.round(this.stats.homePossessionTime)},${Math.round(this.stats.awayPossessionTime)}|${this.homeTactics.mentality},${this.homeTactics.pressing},${this.awayTactics.mentality},${this.awayTactics.pressing}|${this.homeSubsUsed},${this.awaySubsUsed}`;
    if (forceFull || sig !== this.lastStatsSig) {
      this.lastStatsSig = sig;
      snap.stats = [
        this.stats.homeShots,
        this.stats.awayShots,
        this.stats.homeSaves,
        this.stats.awaySaves,
        this.stats.homeFouls,
        this.stats.awayFouls,
        this.stats.homePasses,
        this.stats.awayPasses,
        this.stats.homeTackles,
        this.stats.awayTackles,
        Math.round(this.stats.homePossessionTime * 10) / 10,
        Math.round(this.stats.awayPossessionTime * 10) / 10,
      ];
      snap.tact = [
        this.homeTactics.mentality,
        this.homeTactics.pressing,
        this.awayTactics.mentality,
        this.awayTactics.pressing,
      ];
      snap.subs = [this.homeSubsUsed, this.awaySubsUsed];
    }
    return snap;
  }
}
