import {
  ClubPayload,
  CommandType,
  KeeperStyle,
  LineInstruction,
  MarkingStyle,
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
  Vec2,
  clamp,
  dist,
  dist2,
  getRoleFitMultiplier,
  getStyleMatchupModifier,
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

const P = PlayerPosition;
const RS = RoleStyle;
const KS = KeeperStyle;

function effectiveStat(a: MatchAgent, rawStat: number): number {
  const fatigueMult = lerp(0.76, 1.0, clamp(a.stamina / 100.0, 0.0, 1.0));
  return rawStat * a.roleFit * fatigueMult;
}

function surname(fullName: string): string {
  const parts = fullName.trim().split(' ');
  return parts.length > 0 ? parts[parts.length - 1] : fullName;
}

function v2(x: number, y: number): Vec2 {
  return { x, y };
}

function vNorm(x: number, y: number): Vec2 {
  const l = Math.hypot(x, y);
  return l > 1e-6 ? { x: x / l, y: y / l } : { x: 1, y: 0 };
}

function vRot(x: number, y: number, rad: number): Vec2 {
  const c = Math.cos(rad);
  const s = Math.sin(rad);
  return { x: x * c - y * s, y: x * s + y * c };
}

export class MatchSimulationEngine {
  static readonly PITCH_WIDTH = 960.0;
  static readonly PITCH_HEIGHT = 560.0;
  static readonly GOAL_CENTER_Y = 280.0;
  static readonly GOAL_HALF_WIDTH = 54.0;
  static readonly PLAY_MARGIN_X = 24.0;
  static readonly PLAY_MARGIN_Y = 18.0;
  static readonly BALL_GRAVITY = 220.0;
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
  subBreakTimer = 0.0;
  setPieceTimer = 0.0;
  varTimer = 0.0;
  penaltyTimer = 0.0;

  ballX = 480.0;
  ballY = 280.0;
  ballVx = 0.0;
  ballVy = 0.0;
  ballHeight = 0.0;
  ballVz = 0.0;
  ballCurveX = 0.0;
  ballCurveY = 0.0;
  ballOwner: MatchAgent | null = null;
  lastTouchHome = true;
  lastTouchAgent: MatchAgent | null = null;
  lastPasser: MatchAgent | null = null;
  lastGoalHome = true;
  shotInFlight = false;
  activeShotType: ShotType = ShotType.LOW_DRIVE;
  gkHoldingBall = false;
  gkHoldTimer = 0.0;
  throwInHoldingBall = false;

  currentSetPiece: SetPieceType = SetPieceType.NONE;
  setPieceForHome = true;
  setPieceSpot: Vec2 = { x: 480.0, y: 280.0 };
  setPieceTaker: MatchAgent | null = null;
  setPieceTargets = new Map<MatchAgent, Vec2>();
  cornerBoxAttackers: MatchAgent[] = [];
  cornerGkPushed = false;
  cornerFlightTimer = 0.0;
  cornerDropZone: Vec2 = { x: 480.0, y: 280.0 };
  cornerAttackingHome = true;
  cornerTakerAgent: MatchAgent | null = null;
  cornerTargetAgent: MatchAgent | null = null;

  throwInTaker: MatchAgent | null = null;
  throwInImmuneTimer = 0.0;
  throwFlightTimer = 0.0;
  throwTargetAgent: MatchAgent | null = null;
  throwDropZone: Vec2 = { x: 480.0, y: 280.0 };
  lastThrowSelfPasses = 0;

  penaltyAttHome = true;
  penaltyShooter: MatchAgent | null = null;
  penaltyGk: MatchAgent | null = null;
  penaltyAimChoice = -1;
  penaltyStyleChoice = PenaltyStyle.PLACED;
  penaltyDiveChoice = -1;
  penaltyRemotePvp = true;

  activeVarReason: VarReason = VarReason.POSSIBLE_PENALTY;
  activeVarForHome = true;
  varSubjectAgent: MatchAgent | null = null;
  varSpot: Vec2 = { x: 480.0, y: 280.0 };
  varPendingConfirmed = false;

  stats: MatchStatsSnapshot = this.freshStats();
  refereeStrictness = 3;

  private rng!: DeterministicRandom;
  private sink: MatchEventSink;
  private kickoffFreezeTimer = 0.0;
  private halfTimeTriggered = false;
  private firstHalfAddedAnnounced = false;
  private secondHalfAddedAnnounced = false;
  private firstHalfStoppageAccum = 0.0;
  private secondHalfStoppageAccum = 0.0;
  private offsideFlagActive = false;
  private offsideFlaggedReceiver: MatchAgent | null = null;

  private homePresser: MatchAgent | null = null;
  private homeCover: MatchAgent | null = null;
  private awayPresser: MatchAgent | null = null;
  private awayCover: MatchAgent | null = null;
  private supportOffsets = new Map<MatchAgent, Vec2>();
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
      homeLongBalls: 0,
      awayLongBalls: 0,
      defToGkPasses: 0,
      gkLongBalls: 0,
      homeInterceptions: 0,
      awayInterceptions: 0,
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
      homeRedCards: 0,
      awayRedCards: 0,
      homeOffsides: 0,
      awayOffsides: 0,
      varChecks: 0,
      varOverturns: 0,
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
    this.halfTimeRemaining = 0.0;
    this.goalCelebrationTimer = 0.0;
    this.subBreakTimer = 0.0;
    this.setPieceTimer = 0.0;
    this.varTimer = 0.0;
    this.penaltyTimer = 0.0;
    this.halfTimeTriggered = false;
    this.firstHalfAddedAnnounced = false;
    this.secondHalfAddedAnnounced = false;
    this.firstHalfStoppageAccum = 0.0;
    this.secondHalfStoppageAccum = 0.0;
    this.refereeStrictness = this.rng.nextInt(1, 6);
    this.lastStatsSig = '';
    this.lastThrowSelfPasses = 0;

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
      this.agents.push(this.createAgent(i, true, p, sl.label, sl.position, sl.normX));
    }
    for (let i = 0; i < guestForm.slots.length; i++) {
      const sl = guestForm.slots[i];
      const p = buildPlayerFromPayloadItem(gStarters[i], `A-P${i}`, sl.position, i + 1);
      this.agents.push(this.createAgent(i, false, p, sl.label, sl.position, sl.normX));
    }

    const hSubs = Array.isArray(hostPayload.subs) ? hostPayload.subs : [];
    const gSubs = Array.isArray(guestPayload.subs) ? guestPayload.subs : [];
    this.homeBench = hSubs.map((s, idx) =>
      buildPlayerFromPayloadItem(s, `H-SUB${idx}`, PlayerPosition.MID, 12 + idx)
    );
    this.awayBench = gSubs.map((s, idx) =>
      buildPlayerFromPayloadItem(s, `A-SUB${idx}`, PlayerPosition.MID, 12 + idx)
    );

    this.resetKickoff(true, 0.75);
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
    anchorYRatio: number
  ): MatchAgent {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;
    const bx = MatchSimulationEngine.getBaseLineX(slotRole, isHome);
    const by = lerp(64.0, H - 64.0, anchorYRatio);
    return {
      index,
      isHome,
      player,
      slotLabel,
      slotRole,
      roleStyle: player.roleStyle,
      roleFit: getRoleFitMultiplier(player.position, slotRole),
      baseAnchor: { x: bx, y: by },
      anchorYRatio,
      x: isHome ? Math.min(bx, W * 0.44) : Math.max(bx, W * 0.56),
      y: by,
      vx: 0,
      vy: 0,
      stamina: 100.0,
      actionCooldown: 0.25,
      dribbleTime: 0.0,
      kickAnimTimer: 0.0,
      yellowCards: 0,
      sentOff: false,
      matchGoals: 0,
      matchAssists: 0,
      matchSaves: 0,
      matchPasses: 0,
      matchTackles: 0,
      matchInterceptions: 0,
      matchShots: 0,
      matchShotsOnTarget: 0,
      matchFouls: 0,
      matchGoalsConceded: 0,
    };
  }

  private getTeamKeeperStyle(isHome: boolean): KeeperStyle {
    const t = isHome ? this.homeTactics : this.awayTactics;
    if (t.keeperStyle !== KS.BALANCED) return t.keeperStyle;
    for (const a of this.agents) {
      if (!a.sentOff && a.isHome === isHome && a.slotRole === P.GK) {
        if (a.roleStyle === RS.SHOT_STOPPER) return KS.SHOT_STOPPER;
        if (a.roleStyle === RS.SWEEPER_KEEPER) return KS.SWEEPER_KEEPER;
        if (a.roleStyle === RS.BALL_PLAYING_GK) return KS.BALL_PLAYING;
      }
    }
    return KS.BALANCED;
  }

  private isAgentCaptain(a: MatchAgent | null): boolean {
    if (!a || a.sentOff) return false;
    const roles = a.isHome ? this.homeSpecialistRoles : this.awaySpecialistRoles;
    const pid = roles['captain'];
    if (pid) return a.player.playerId === pid;
    return false;
  }

  private resolveRoleAgent(isHome: boolean, roleKey: string): MatchAgent | null {
    const roles = isHome ? this.homeSpecialistRoles : this.awaySpecialistRoles;
    const pid = roles[roleKey];
    if (pid) {
      const found = this.agents.find((a) => !a.sentOff && a.isHome === isHome && a.player.playerId === pid);
      if (found) return found;
    }
    const outfield = this.agents.filter((a) => !a.sentOff && a.isHome === isHome && a.slotRole !== P.GK);
    if (outfield.length === 0) return null;
    if (roleKey === 'penalty' || roleKey === 'fk_short') {
      outfield.sort((x, y) => y.player.shooting - x.player.shooting);
    } else if (roleKey.startsWith('corner') || roleKey === 'fk_long' || roleKey.startsWith('own_fk')) {
      outfield.sort((x, y) => y.player.passing - x.player.passing);
    } else {
      outfield.sort((x, y) => y.player.overall - x.player.overall);
    }
    return outfield[0];
  }

  private shouldGkTakeOwnHalfFk(forHome: boolean, spotOwnX: number): boolean {
    const t = forHome ? this.homeTactics : this.awayTactics;
    const scoreDiff = forHome
      ? this.stats.homeGoals - this.stats.awayGoals
      : this.stats.awayGoals - this.stats.homeGoals;
    if (spotOwnX < 185.0) return true;
    if (this.matchMinute >= 75 && scoreDiff < 0) return true;
    if (t.mentality >= 75) return true;
    if (t.style === PlayStyle.PASSING_GAME && t.tempo <= 45) return true;
    return false;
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
              this.phase === MatchPhase.GOAL_CELEBRATION ||
              this.phase === MatchPhase.SET_PIECE ||
              this.elapsedPlaySeconds <= 0.01
            ) {
              this.executeSubstitution(cmd, this.phase !== MatchPhase.HALF_TIME);
            } else {
              this.pendingSubs.push(cmd);
              const club = cmd.isHome ? this.homeClubName : this.awayClubName;
              this.sink.onCommentary?.(`${this.formattedClock} ${club} substitution queued for next stoppage.`);
            }
          }
          break;
        }
        case CommandType.PENALTY_AIM:
          if (this.phase === MatchPhase.PENALTY_DUEL && cmd.isHome === this.penaltyAttHome && this.penaltyAimChoice < 0) {
            this.penaltyAimChoice = clamp(cmd.intValue % 6, 0, 5);
            this.penaltyStyleChoice = clamp(Math.floor(cmd.intValue / 6), 0, 2);
            this.sink.onPenaltyLock?.(true);
            if (this.penaltyAimChoice >= 0 && this.penaltyDiveChoice >= 0) this.resolvePenaltyDuel();
          }
          break;
        case CommandType.GK_DIVE:
          if (this.phase === MatchPhase.PENALTY_DUEL && cmd.isHome !== this.penaltyAttHome && this.penaltyDiveChoice < 0) {
            this.penaltyDiveChoice = clamp(cmd.intValue, 0, 5);
            this.sink.onPenaltyLock?.(false);
            if (this.penaltyAimChoice >= 0 && this.penaltyDiveChoice >= 0) this.resolvePenaltyDuel();
          }
          break;
      }
    }
  }

  private flushPendingSubs(withBreak: boolean): void {
    if (this.pendingSubs.length === 0) return;
    const batch = this.pendingSubs.splice(0, this.pendingSubs.length);
    for (const cmd of batch) this.executeSubstitution(cmd, withBreak);
  }

  private executeSubstitution(cmd: MatchCommand, withBreak: boolean): void {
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
    outAgent.roleFit = getRoleFitMultiplier(incoming.position, outAgent.slotRole);
    outAgent.stamina = 100.0;
    outAgent.actionCooldown = 0.25;
    outAgent.dribbleTime = 0.0;
    if (cmd.isHome) this.homeSubsUsed++;
    else this.awaySubsUsed++;

    const club = cmd.isHome ? this.homeClubName : this.awayClubName;
    if (withBreak && this.phase !== MatchPhase.HALF_TIME) {
      this.subBreakTimer = Math.max(this.subBreakTimer, 1.25);
      this.recordStoppage(0.25);
    }
    this.sink.onSound?.(MatchSoundKind.WHISTLE);
    this.sink.onSub?.(this.agents.indexOf(outAgent), incoming.playerId, prevPlayer.displayName);
    this.sink.onCommentary?.(
      `${this.formattedClock} SUB (${club}): ${incoming.displayName} replaces ${prevPlayer.displayName}.`
    );
  }

  private recordStoppage(extraMinutes: number): void {
    if (!this.halfTimeTriggered) this.firstHalfStoppageAccum += extraMinutes;
    else this.secondHalfStoppageAccum += extraMinutes;
  }

  step(dt: number): void {
    if (this.phase === MatchPhase.FULL_TIME) return;
    this.processPendingCommands();

    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;
    const GY = MatchSimulationEngine.GOAL_CENTER_Y;
    const GW = MatchSimulationEngine.GOAL_HALF_WIDTH;

    if (this.phase === MatchPhase.GOAL_CELEBRATION) {
      this.goalCelebrationTimer -= dt;
      this.ballHeight = Math.max(0.0, this.ballHeight - 25.0 * dt);
      const damp = Math.pow(0.08, dt);
      this.ballVx *= damp;
      this.ballVy *= damp;
      this.ballX = clamp(this.ballX + this.ballVx * dt, 4.0, W - 4.0);
      this.ballY = clamp(this.ballY + this.ballVy * dt, GY - GW + 6.0, GY + GW - 6.0);
      if (this.goalCelebrationTimer <= 0.0) {
        this.phase = this.halfTimeTriggered ? MatchPhase.SECOND_HALF : MatchPhase.FIRST_HALF;
        this.resetKickoff(!this.lastGoalHome);
      }
      return;
    }

    if (this.phase === MatchPhase.HALF_TIME) {
      this.halfTimeRemaining = Math.max(0.0, this.halfTimeRemaining - dt);
      for (const a of this.agents) {
        if (!a.sentOff) {
          a.stamina = Math.min(100.0, a.stamina + (8.0 / MatchSimulationEngine.HALF_TIME_INTERVAL_SECONDS) * dt);
        }
      }
      if (this.halfTimeRemaining <= 0.0) this.beginSecondHalf();
      return;
    }

    if (this.phase === MatchPhase.VAR_CHECK) {
      this.varTimer = Math.max(0.0, this.varTimer - dt);
      if (this.varTimer <= 0.0) this.resolveVarCheck();
      return;
    }

    if (this.phase === MatchPhase.PENALTY_DUEL) {
      this.penaltyTimer = Math.max(0.0, this.penaltyTimer - dt);
      if (this.penaltyTimer <= 0.0 && this.phase === MatchPhase.PENALTY_DUEL) {
        this.resolvePenaltyDuel();
      }
      return;
    }

    if (this.subBreakTimer > 0.0) {
      this.subBreakTimer = Math.max(0.0, this.subBreakTimer - dt);
      const bd = Math.pow(0.08, dt);
      this.ballVx *= bd;
      this.ballVy *= bd;
      const ad = Math.pow(0.06, dt);
      for (const a of this.agents) {
        if (!a.sentOff) {
          a.vx *= ad;
          a.vy *= ad;
        }
      }
      return;
    }

    if (this.phase === MatchPhase.SET_PIECE) {
      this.updateSetPiecePhase(dt);
      return;
    }

    if (this.kickoffFreezeTimer > 0.0) {
      this.kickoffFreezeTimer -= dt;
      return;
    }

    this.elapsedPlaySeconds += dt;
    if (this.throwInImmuneTimer > 0.0) {
      this.throwInImmuneTimer = Math.max(0.0, this.throwInImmuneTimer - dt);
    }

    this.checkMatchClock();
    if (this.phase !== MatchPhase.FIRST_HALF && this.phase !== MatchPhase.SECOND_HALF) return;

    if (this.ballOwner) {
      if (this.ballOwner.isHome) this.stats.homePossessionTime += dt;
      else this.stats.awayPossessionTime += dt;
    }

    this.updateAgents(dt);
    this.updateBall(dt);
    void H;
  }

  private updateSetPiecePhase(dt: number): void {
    this.setPieceTimer -= dt;
    const isCorner = this.currentSetPiece === SetPieceType.CORNER;
    const isThrow = this.currentSetPiece === SetPieceType.THROW_IN;

    for (const a of this.agents) {
      if (a.sentOff) continue;
      const spTarget = this.setPieceTargets.get(a);
      if (!spTarget) continue;
      const dx = spTarget.x - a.x;
      const dy = spTarget.y - a.y;
      const d = Math.hypot(dx, dy);
      if (d > 3.0) {
        let jogSpeed = a === this.setPieceTaker ? 245.0 : 195.0;
        if (isCorner) {
          jogSpeed =
            a === this.setPieceTaker || (this.cornerGkPushed && a.slotRole === P.GK && a.isHome === this.setPieceForHome)
              ? 320.0
              : 285.0;
        } else if (isThrow) {
          jogSpeed = a === this.setPieceTaker ? 290.0 : 265.0;
        }
        a.vx = (dx / d) * jogSpeed;
        a.vy = (dy / d) * jogSpeed;
        a.x += a.vx * dt;
        a.y += a.vy * dt;
      } else {
        a.vx = 0.0;
        a.vy = 0.0;
      }
    }

    const takerReady = !this.setPieceTaker || dist(this.setPieceTaker.x, this.setPieceTaker.y, this.setPieceSpot.x, this.setPieceSpot.y) < 28.0;
    if (isThrow && takerReady && this.setPieceTaker) {
      this.throwInHoldingBall = true;
      this.ballX = this.setPieceTaker.x;
      this.ballY = this.setPieceTaker.y;
      this.ballHeight = 16.0;
      this.ballVz = 0.0;
    } else {
      this.throwInHoldingBall = false;
      if (dist(this.ballX, this.ballY, this.setPieceSpot.x, this.setPieceSpot.y) > 3.0) {
        const t = clamp(dt * 8.0, 0.0, 1.0);
        this.ballX = lerp(this.ballX, this.setPieceSpot.x, t);
        this.ballY = lerp(this.ballY, this.setPieceSpot.y, t);
      } else {
        this.ballX = this.setPieceSpot.x;
        this.ballY = this.setPieceSpot.y;
      }
    }

    let boxReady = true;
    if (isCorner) {
      for (const ba of this.cornerBoxAttackers) {
        if (ba.sentOff) continue;
        const tgt = this.setPieceTargets.get(ba);
        if (tgt && dist(ba.x, ba.y, tgt.x, tgt.y) > 36.0) {
          boxReady = false;
          break;
        }
      }
      if (boxReady && this.cornerGkPushed) {
        for (const a of this.agents) {
          if (!a.sentOff && a.isHome === this.setPieceForHome && a.slotRole === P.GK) {
            const tgt = this.setPieceTargets.get(a);
            if (tgt && dist(a.x, a.y, tgt.x, tgt.y) > 42.0) boxReady = false;
            break;
          }
        }
      }
    } else if (isThrow) {
      let anyLaneReady = false;
      for (const a of this.agents) {
        if (!a.sentOff && a.isHome === this.setPieceForHome && a !== this.setPieceTaker && a.slotRole !== P.GK) {
          const tgt = this.setPieceTargets.get(a);
          if (tgt && dist(a.x, a.y, tgt.x, tgt.y) < 42.0) {
            anyLaneReady = true;
            break;
          }
        }
      }
      boxReady = anyLaneReady;
    }

    const maxOvertime = isCorner ? -1.85 : isThrow ? -1.30 : -0.9;
    if (this.setPieceTimer <= 0.0 && ((takerReady && boxReady) || this.setPieceTimer < maxOvertime)) {
      this.executeSetPiece();
    }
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
      this.sink.onCommentary?.(`45' +${this.firstHalfAddedMinutes} minutes of added time indicated.`);
    }

    if (!this.halfTimeTriggered && this.elapsedPlaySeconds >= HALF + this.firstHalfAddedMinutes) {
      this.halfTimeTriggered = true;
      this.inAddedTime = false;
      this.activeAddedMinutes = 0;
      this.phase = MatchPhase.HALF_TIME;
      this.halfTimeRemaining = MatchSimulationEngine.HALF_TIME_INTERVAL_SECONDS;
      this.flushPendingSubs(false);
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
      this.sink.onCommentary?.(`90' +${this.secondHalfAddedMinutes} minutes of added time indicated.`);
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
    this.halfTimeRemaining = 0.0;
    this.phase = MatchPhase.SECOND_HALF;
    this.resetKickoff(false, 1.45);
    this.sink.onSecondHalf?.();
    this.sink.onCommentary?.("45' Second half underway!");
  }

  private chancePerSecond(ratePerSec: number, dt: number): boolean {
    if (ratePerSec <= 0.0) return false;
    return this.rng.chance(1.0 - Math.exp(-ratePerSec * dt));
  }

  static getBaseLineX(role: PlayerPosition, isHome: boolean): number {
    let xFromOwn = 410.0;
    if (role === P.GK) xFromOwn = 38.0;
    else if (role === P.DEF) xFromOwn = 245.0;
    else if (role === P.MID) xFromOwn = 410.0;
    else if (role === P.ATT) xFromOwn = 575.0;
    return isHome ? xFromOwn : MatchSimulationEngine.PITCH_WIDTH - xFromOwn;
  }

  private computeTeamLines(isHome: boolean, t: TacticsConfig, teamHasBall: boolean): [number, number, number] {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const ownBallX = isHome ? this.ballX : W - this.ballX;
    const ballRatio = clamp(ownBallX / W, 0.0, 1.0);
    const mentMod = ((t.mentality - 50.0) / 50.0) * 34.0;
    const defInstr = t.defenseLine === LineInstruction.PUSH_FORWARD ? 44.0 : t.defenseLine === LineInstruction.DROP_DEEP ? -32.0 : 0.0;
    const midInstr = t.midfieldLine === LineInstruction.PUSH_FORWARD ? 36.0 : t.midfieldLine === LineInstruction.DROP_DEEP ? -28.0 : 0.0;
    const attInstr = t.attackLine === LineInstruction.PUSH_FORWARD ? 42.0 : t.attackLine === LineInstruction.DROP_DEEP ? -32.0 : 0.0;

    const phasePush = teamHasBall ? 36.0 : -16.0;
    const attackSqueeze =
      teamHasBall && ownBallX > W * 0.52
        ? lerp(0.0, 88.0, clamp((ownBallX - W * 0.52) / (W * 0.34), 0.0, 1.0))
        : 0.0;
    const effDefInstr =
      t.defenseLine === LineInstruction.DROP_DEEP && teamHasBall && ownBallX > W * 0.55 ? -10.0 : defInstr;
    let defFromOwn = lerp(162.0, 392.0, ballRatio) + mentMod + effDefInstr + phasePush * 0.75 + attackSqueeze;
    const hardFloor = ownBallX < 215.0 ? 118.0 : teamHasBall && ownBallX > 520.0 ? 265.0 : 162.0;
    defFromOwn = clamp(defFromOwn, hardFloor, 445.0);

    const midFromOwn = clamp(defFromOwn + 148.0 + midInstr * 0.6, 275.0, 685.0);
    const attFromOwn = clamp(midFromOwn + 142.0 + attInstr * 0.6 + (teamHasBall ? 24.0 : -10.0), 425.0, 825.0);
    return isHome ? [defFromOwn, midFromOwn, attFromOwn] : [W - defFromOwn, W - midFromOwn, W - attFromOwn];
  }

  private assignRolesForTick(isLoose: boolean, looseTarget: Vec2): void {
    const focus = isLoose ? looseTarget : v2(this.ballX, this.ballY);
    this.homePresser = this.findNearestOutfield(true, focus, null);
    this.homeCover = this.findNearestOutfield(true, focus, this.homePresser);
    this.awayPresser = this.findNearestOutfield(false, focus, null);
    this.awayCover = this.findNearestOutfield(false, focus, this.awayPresser);
    this.supportOffsets.clear();

    if (this.ballOwner) {
      const ownerHome = this.ballOwner.isHome;
      const dirSign = ownerHome ? 1.0 : -1.0;
      const owner = this.ballOwner;
      const mates = this.agents.filter(
        (a) => !a.sentOff && a.isHome === ownerHome && a !== owner && a.slotRole !== P.GK
      );
      mates.sort((x, y) => dist2(x.x, x.y, owner.x, owner.y) - dist2(y.x, y.y, owner.x, owner.y));
      const GY = MatchSimulationEngine.GOAL_CENTER_Y;
      if (mates.length >= 1) {
        this.supportOffsets.set(mates[0], v2(108.0 * dirSign, owner.y > GY ? -98.0 : 98.0));
      }
      if (mates.length >= 2) {
        this.supportOffsets.set(mates[1], v2(72.0 * dirSign, owner.y > GY ? 102.0 : -102.0));
      }
    }
  }

  private updateAgents(dt: number): void {
    if (this.cornerFlightTimer > 0.0) {
      this.cornerFlightTimer = Math.max(0.0, this.cornerFlightTimer - dt);
      if (this.ballOwner !== null || this.shotInFlight) this.cornerFlightTimer = 0.0;
    }
    if (this.throwFlightTimer > 0.0) {
      this.throwFlightTimer = Math.max(0.0, this.throwFlightTimer - dt);
      if (this.ballOwner !== null || this.shotInFlight) {
        this.throwFlightTimer = 0.0;
        this.throwTargetAgent = null;
      }
    }

    const cornerActive = this.cornerFlightTimer > 0.0 && this.ballOwner === null;
    const isLoose = this.ballOwner === null;
    const looseTarget = cornerActive
      ? this.cornerDropZone
      : this.clampBall(this.ballX + this.ballVx * 0.16, this.ballY + this.ballVy * 0.16);
    this.assignRolesForTick(isLoose, looseTarget);

    const homeLines = this.computeTeamLines(true, this.homeTactics, this.ballOwner !== null && this.ballOwner.isHome);
    const awayLines = this.computeTeamLines(false, this.awayTactics, this.ballOwner !== null && !this.ballOwner.isHome);

    for (const a of this.agents) {
      if (a.sentOff) continue;
      if (a.actionCooldown > 0.0) a.actionCooldown = Math.max(0.0, a.actionCooldown - dt);
      if (a.kickAnimTimer > 0.0) a.kickAnimTimer = Math.max(0.0, a.kickAnimTimer - dt);

      const tactics = a.isHome ? this.homeTactics : this.awayTactics;
      const oppTactics = a.isHome ? this.awayTactics : this.homeTactics;
      const teamHasBall = this.ballOwner !== null && this.ballOwner.isHome === a.isHome;
      const styleMod = getStyleMatchupModifier(tactics.style, oppTactics.style);

      if (this.ballOwner === a) {
        a.dribbleTime += dt;
        this.handleBallCarrier(a, tactics, styleMod, dt);
        continue;
      }

      a.dribbleTime = 0.0;
      const isPresser = a === this.homePresser || a === this.awayPresser;
      const isCover = a === this.homeCover || a === this.awayCover;
      const lines = a.isHome ? homeLines : awayLines;

      let target: Vec2;
      if (cornerActive) {
        target = this.computeCornerFlightTarget(a);
      } else if (this.throwFlightTimer > 0.0 && a === this.throwTargetAgent) {
        target = this.clampToPitch(lerp(this.throwDropZone.x, this.ballX, 0.30), lerp(this.throwDropZone.y, this.ballY, 0.30));
      } else {
        target = this.computeAgentTarget(a, tactics, lines, teamHasBall, isLoose, isPresser, isCover, looseTarget);
      }

      const dx = target.x - a.x;
      const dy = target.y - a.y;
      const d = Math.hypot(dx, dy);
      let baseSpeed =
        a.slotRole === P.GK
          ? 128.0 + effectiveStat(a, a.player.gkSpeed) * 0.72
          : 162.0 + effectiveStat(a, a.player.pace) * 0.82;
      if (a.roleStyle === RS.TARGET_MAN) baseSpeed *= 0.92;
      else if (a.roleStyle === RS.BALL_PLAYING_DEF && !teamHasBall) baseSpeed *= 0.94;
      else if (a.roleStyle === RS.PRESSING_FORWARD && !teamHasBall) baseSpeed *= 1.14;
      else if (a.roleStyle === RS.BALL_WINNER && !teamHasBall) baseSpeed *= 1.12;

      if (isPresser && (!teamHasBall || isLoose)) {
        baseSpeed *= isLoose ? 1.14 : lerp(0.95, 1.14, tactics.pressing / 100.0);
      }
      const speed = baseSpeed * lerp(0.92, 1.14, tactics.tempo / 100.0);

      if (d > 3.0) {
        const vxTgt = (dx / d) * speed;
        const vyTgt = (dy / d) * speed;
        const f = clamp(dt * 9.0, 0.0, 1.0);
        a.vx = lerp(a.vx, vxTgt, f);
        a.vy = lerp(a.vy, vyTgt, f);
        a.x += a.vx * dt;
        a.y += a.vy * dt;

        const roleMult = a.slotRole === P.GK ? 0.22 : a.slotRole === P.MID ? 1.18 : a.slotRole === P.ATT ? 1.08 : 0.94;
        let sMult = 1.0;
        if (a.roleStyle === RS.BOX_TO_BOX) sMult = 1.16;
        else if (a.roleStyle === RS.PRESSING_FORWARD) sMult = 1.18;
        else if (a.roleStyle === RS.WING_BACK) sMult = 1.14;
        else if (a.roleStyle === RS.BALL_WINNER) sMult = 1.10;
        else if (a.roleStyle === RS.ANCHOR_MID) sMult = 0.84;
        else if (a.roleStyle === RS.POACHER) sMult = 0.86;
        else if (a.roleStyle === RS.COVER_DEFENDER) sMult = 0.88;

        let drain = (0.28 + (tactics.pressing + tactics.tempo) * 0.0022) * roleMult * sMult * dt;
        if (this.isAgentCaptain(a) && this.matchMinute >= 75) drain *= 0.80;
        a.stamina = Math.max(24.0, a.stamina - drain);
      } else {
        a.vx *= 0.80;
        a.vy *= 0.80;
        const recRate = this.isAgentCaptain(a) && this.matchMinute >= 75 ? 0.09 : 0.06;
        a.stamina = Math.min(100.0, a.stamina + recRate * dt);
      }

      const cl = this.clampToPitch(a.x, a.y);
      a.x = cl.x;
      a.y = cl.y;

      if (this.ballOwner !== null && this.ballOwner.isHome !== a.isHome && a.actionCooldown <= 0.0) {
        if (!(this.gkHoldingBall && this.ballOwner.slotRole === P.GK)) {
          const reach = a.slotRole === P.GK ? 32.0 : 27.0;
          if (dist(a.x, a.y, this.ballOwner.x, this.ballOwner.y) < reach) {
            this.tryTackle(a, this.ballOwner, tactics, 1.0);
          }
        }
      } else if (this.ballOwner === null && a.actionCooldown <= 0.0 && !cornerActive) {
        if (a === this.throwInTaker) continue;
        const maxH = a.slotRole === P.GK ? 28.0 : 14.0;
        if (this.ballHeight <= maxH) {
          const pickupR = a.slotRole === P.GK ? (this.shotInFlight ? 42.0 : 32.0) : 22.0;
          if (dist(a.x, a.y, this.ballX, this.ballY) < pickupR) {
            this.tryClaimLooseBall(a, 1.0);
          }
        }
      }
    }

    if (cornerActive && this.ballOwner === null && this.ballHeight <= 26.0 && this.ballVz <= 40.0) {
      this.tryResolveCornerAerialDuel();
    }

    for (let i = 0; i < this.agents.length; i++) {
      const a = this.agents[i];
      if (a.sentOff) continue;
      for (let j = i + 1; j < this.agents.length; j++) {
        const b = this.agents[j];
        if (b.sentOff) continue;
        const sameTeam = a.isHome === b.isHome;
        const carrierDuel = !sameTeam && (this.ballOwner === a || this.ballOwner === b);
        const minSep = sameTeam ? (cornerActive ? 34.0 : 44.0) : carrierDuel || cornerActive ? 22.0 : 27.0;
        const dx = b.x - a.x;
        const dy = b.y - a.y;
        const d = Math.hypot(dx, dy);
        if (d > 0.1 && d < minSep) {
          const push = ((minSep - d) * 0.30) / d;
          const px = dx * push;
          const py = dy * push;
          const ca = this.clampToPitch(a.x - px, a.y - py);
          const cb = this.clampToPitch(b.x + px, b.y + py);
          a.x = ca.x;
          a.y = ca.y;
          b.x = cb.x;
          b.y = cb.y;
        }
      }
    }
  }

  private computeCornerFlightTarget(a: MatchAgent): Vec2 {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;
    const GY = MatchSimulationEngine.GOAL_CENTER_Y;
    const dirS = this.cornerAttackingHome ? 1.0 : -1.0;
    const drop = this.cornerDropZone;

    if (a.isHome === this.cornerAttackingHome) {
      if (a === this.cornerTakerAgent) {
        return this.clampToPitch(
          this.setPieceSpot.x - 46.0 * dirS,
          this.setPieceSpot.y + (this.setPieceSpot.y < H * 0.5 ? 34.0 : -34.0)
        );
      }
      if (a === this.cornerTargetAgent) {
        return this.clampToPitch(lerp(drop.x, this.ballX, 0.25), lerp(drop.y, this.ballY, 0.25));
      }
      const laneIdx = this.cornerBoxAttackers.indexOf(a);
      if (laneIdx >= 0) {
        const yOff = laneIdx % 2 === 0 ? -48.0 : 48.0;
        const xOff = laneIdx >= 2 ? -18.0 * dirS : 8.0 * dirS;
        return this.clampToPitch(drop.x + xOff, drop.y + yOff);
      }
      if (a.slotRole === P.GK) {
        return v2(a.isHome ? 44.0 : W - 44.0, GY);
      }
      return this.setPieceTargets.get(a) ?? v2(a.x, a.y);
    } else {
      if (a.slotRole === P.GK) {
        const distFromGoal = this.cornerAttackingHome ? W - drop.x : drop.x;
        if (distFromGoal < 78.0) return this.clampToPitch(drop.x + 6.0 * dirS, drop.y);
        return v2(this.cornerAttackingHome ? W - 42.0 : 42.0, clamp(drop.y, GY - 38.0, GY + 38.0));
      }
      if (a === this.awayPresser || a === this.homePresser) {
        return this.clampToPitch(drop.x + 12.0 * dirS, drop.y);
      }
      const spT = this.setPieceTargets.get(a);
      if (spT) {
        return this.clampToPitch(lerp(spT.x, drop.x + 14.0 * dirS, 0.35), lerp(spT.y, drop.y, 0.35));
      }
      return this.clampToPitch(drop.x + 22.0 * dirS, drop.y);
    }
  }

  private tryResolveCornerAerialDuel(): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const GY = MatchSimulationEngine.GOAL_CENTER_Y;
    const GW = MatchSimulationEngine.GOAL_HALF_WIDTH;
    const dirS = this.cornerAttackingHome ? 1.0 : -1.0;
    const distFromGoal = this.cornerAttackingHome ? W - this.ballX : this.ballX;

    let bestAgent: MatchAgent | null = null;
    let bestPower = -999.0;
    let nearestDefDist = 999.0;

    for (const a of this.agents) {
      if (a.sentOff || a === this.cornerTakerAgent) continue;
      const d = dist(a.x, a.y, this.ballX, this.ballY);
      const isDefGk = a.isHome !== this.cornerAttackingHome && a.slotRole === P.GK;
      const reach = isDefGk ? 44.0 : 38.0;
      if (isDefGk && distFromGoal > 86.0) continue;
      if (d > reach) continue;
      if (a.isHome !== this.cornerAttackingHome && d < nearestDefDist) nearestDefDist = d;

      let power = 0.0;
      if (isDefGk) {
        const zoneBonus = lerp(16.0, -14.0, clamp((distFromGoal - 42.0) / 44.0, 0.0, 1.0));
        power =
          effectiveStat(a, a.player.gkHandling) * 0.45 +
          effectiveStat(a, a.player.gkPositioning) * 0.35 +
          effectiveStat(a, a.player.physical) * 0.20 +
          zoneBonus +
          this.rng.nextRange(-10.0, 10.0);
      } else {
        power =
          effectiveStat(a, a.player.physical) * 0.50 +
          effectiveStat(a, a.player.overall) * 0.30 +
          (1.0 - d / reach) * 14.0 +
          this.rng.nextRange(-12.0, 12.0);
        if (a.roleStyle === RS.TARGET_MAN) power += 12.0;
        else if (a.roleStyle === RS.STOPPER) power += 10.0;
        else if (a.roleStyle === RS.POACHER || a.roleStyle === RS.COVER_DEFENDER) power += 7.0;
        if (a === this.cornerTargetAgent) power += 5.0;
        if (a.isHome === this.cornerAttackingHome) power += 3.5;
      }

      if (power > bestPower) {
        bestPower = power;
        bestAgent = a;
      }
    }

    if (!bestAgent) return;

    this.cornerFlightTimer = 0.0;
    this.ballCurveX = 0.0;
    this.ballCurveY = 0.0;
    bestAgent.kickAnimTimer = 0.34;

    if (bestAgent.isHome !== this.cornerAttackingHome && bestAgent.slotRole === P.GK) {
      this.lastTouchHome = bestAgent.isHome;
      this.lastTouchAgent = bestAgent;
      this.lastPasser = null;
      this.shotInFlight = false;
      if (distFromGoal < 62.0 && this.rng.chance(0.58)) {
        this.setGkHoldInHands(bestAgent);
        bestAgent.actionCooldown = 0.35;
        this.sink.onCallout?.(bestAgent.x, bestAgent.y - 34, 'CLAIMED!', '#67E8F9');
        this.sink.onCommentary?.(`${this.formattedClock} ${bestAgent.player.displayName} rises highest to claim the corner!`);
        this.sink.onSound?.(MatchSoundKind.SAVE);
      } else {
        this.ballOwner = null;
        this.ballHeight = Math.max(this.ballHeight, 10.0);
        this.ballVz = 72.0;
        const pDir = vNorm(-dirS, this.rng.nextRange(-0.55, 0.55));
        const pSpd = this.rng.nextRange(240.0, 325.0);
        this.ballVx = pDir.x * pSpd;
        this.ballVy = pDir.y * pSpd;
        bestAgent.actionCooldown = 0.45;
        this.sink.onCallout?.(bestAgent.x, bestAgent.y - 34, 'PUNCHED!', '#67E8F9');
        this.sink.onCommentary?.(`${this.formattedClock} ${bestAgent.player.displayName} punches the corner clear!`);
        this.sink.onSound?.(MatchSoundKind.PARRY);
      }
    } else if (bestAgent.isHome === this.cornerAttackingHome) {
      const isHeader = this.ballHeight >= 8.0;
      const goalX = this.cornerAttackingHome ? W - 14.0 : 14.0;
      const aimY = GY + this.rng.nextRange(-GW * 0.88, GW * 0.88);
      const underP = nearestDefDist < 28.0;
      const aerialBonus = bestAgent.roleStyle === RS.TARGET_MAN || bestAgent.roleStyle === RS.POACHER ? 1.04 : 0.98;
      this.lastPasser = this.cornerTakerAgent;
      this.takeShot(bestAgent, v2(goalX, aimY), aerialBonus, underP, isHeader ? ShotType.HEADER : ShotType.VOLLEY);
      this.ballHeight = clamp(this.ballHeight, 4.0, 18.0);
      this.ballVz = isHeader ? 32.0 : 44.0;
    } else {
      this.ballOwner = null;
      this.shotInFlight = false;
      this.lastTouchHome = bestAgent.isHome;
      this.lastTouchAgent = bestAgent;
      this.lastPasser = null;
      if (bestAgent.isHome) this.stats.homeInterceptions++;
      else this.stats.awayInterceptions++;
      bestAgent.matchInterceptions++;
      this.ballHeight = Math.max(this.ballHeight, 10.0);
      this.ballVz = 84.0;
      const cDir = vNorm(-dirS, this.rng.nextRange(-0.62, 0.62));
      const cSpd = this.rng.nextRange(265.0, 365.0);
      this.ballVx = cDir.x * cSpd;
      this.ballVy = cDir.y * cSpd;
      bestAgent.actionCooldown = 0.40;
      this.sink.onCallout?.(bestAgent.x, bestAgent.y - 34, 'CLEARED!', '#CBD5E1');
      this.sink.onCommentary?.(`${this.formattedClock} ${bestAgent.player.displayName} heads the corner clear!`);
      this.sink.onSound?.(MatchSoundKind.PASS);
    }
  }

  private computeAgentTarget(
    a: MatchAgent,
    t: TacticsConfig,
    lines: [number, number, number],
    teamHasBall: boolean,
    isLoose: boolean,
    isPresser: boolean,
    isCover: boolean,
    looseTarget: Vec2
  ): Vec2 {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;
    const GY = MatchSimulationEngine.GOAL_CENTER_Y;
    const GW = MatchSimulationEngine.GOAL_HALF_WIDTH;

    if (a.slotRole === P.GK) {
      const ks = this.getTeamKeeperStyle(a.isHome);
      const sweepX = ks === KS.SHOT_STOPPER ? 92.0 : ks === KS.SWEEPER_KEEPER ? 222.0 : ks === KS.BALL_PLAYING ? 150.0 : 134.0;
      const sweepY = ks === KS.SWEEPER_KEEPER ? 168.0 : 120.0;
      const inBox = (a.isHome ? this.ballX < sweepX : this.ballX > W - sweepX) && Math.abs(this.ballY - GY) < sweepY;
      if (isLoose && inBox && !this.shotInFlight) return this.clampToPitch(this.ballX, this.ballY);

      const ownBallR = clamp((a.isHome ? this.ballX : W - this.ballX) / W, 0.0, 1.0);
      let gkDist = 34.0;
      if (ks === KS.SWEEPER_KEEPER) {
        gkDist = teamHasBall ? lerp(54.0, 122.0, ownBallR) : lerp(42.0, 84.0, ownBallR);
      } else if (ks === KS.BALL_PLAYING) {
        gkDist = teamHasBall ? lerp(48.0, 86.0, ownBallR) : lerp(40.0, 58.0, ownBallR);
      }
      const gkX = a.isHome ? gkDist : W - gkDist;
      const yFac = ks === KS.SHOT_STOPPER ? 0.36 : ks === KS.SWEEPER_KEEPER ? 0.56 : 0.52;
      const maxSy = ks === KS.SWEEPER_KEEPER ? GW + 14.0 : ks === KS.BALL_PLAYING ? GW + 8.0 : GW - 12.0;
      let relY = clamp((this.ballY - GY) * yFac, -maxSy, maxSy);
      if (ks === KS.BALL_PLAYING && teamHasBall && this.ballOwner && this.ballOwner.slotRole === P.DEF) {
        relY = clamp(lerp(relY, (this.ballOwner.y - GY) * 0.55, 0.45), -maxSy, maxSy);
      }
      return v2(gkX, GY + relY);
    }

    if (isLoose && isPresser) return looseTarget;

    if (!teamHasBall && !isLoose && isPresser && this.ballOwner) {
      if (this.gkHoldingBall && this.ballOwner.slotRole === P.GK) {
        const ax = a.x - this.ballOwner.x;
        const ay = a.y - this.ballOwner.y;
        const dir = Math.hypot(ax, ay) < 1.0 ? v2(this.ballOwner.isHome ? -1 : 1, 0) : vNorm(ax, ay);
        return this.clampToPitch(this.ballOwner.x + dir.x * 56.0, this.ballOwner.y + dir.y * 56.0);
      }
      return v2(this.ballOwner.x, this.ballOwner.y);
    }

    if (!teamHasBall && !isLoose && isCover && this.ballOwner) {
      const ownGx = a.isHome ? 40.0 : W - 40.0;
      const dir = vNorm(ownGx - this.ballOwner.x, GY - this.ballOwner.y);
      const cx = this.ballOwner.x + dir.x * 68.0;
      const cy = this.ballOwner.y + dir.y * 68.0;
      const safeX = a.isHome ? Math.max(cx, 118.0) : Math.min(cx, W - 118.0);
      return v2(safeX, clamp(cy, 52.0, H - 52.0));
    }

    const inOppThird = a.isHome ? this.ballX > W - 310.0 : this.ballX < 310.0;
    const crashesBox =
      a.roleStyle === RS.POACHER ||
      a.roleStyle === RS.TARGET_MAN ||
      a.roleStyle === RS.INSIDE_FORWARD ||
      a.roleStyle === RS.PRESSING_FORWARD ||
      a.roleStyle === RS.BOX_TO_BOX ||
      a.roleStyle === RS.ATTACKING_MID;
    if (teamHasBall && inOppThird && this.ballOwner && crashesBox && a.roleStyle !== RS.FALSE_NINE) {
      const boxX = a.isHome ? W - 118.0 : 118.0;
      const offX = this.getOffsideLineX(a.isHome);
      const iq = (effectiveStat(a, a.player.pace) + effectiveStat(a, a.player.shooting)) * 0.5;
      let holdM = lerp(-12.0, 2.0, clamp((iq - 55.0) / 38.0, 0.0, 1.0));
      if (a.roleStyle === RS.POACHER) holdM -= 4.0;
      const safeRunX = a.isHome ? Math.min(boxX, Math.max(this.ballX, offX - holdM)) : Math.max(boxX, Math.min(this.ballX, offX + holdM));
      const bSide = this.ballOwner.y >= GY ? 1.0 : -1.0;
      const aSide = a.anchorYRatio >= 0.5 ? 1.0 : -1.0;
      const crashY =
        a.roleStyle === RS.TARGET_MAN
          ? GY + this.rng.nextRange(-12.0, 12.0)
          : aSide === bSide
            ? GY + bSide * (a.roleStyle === RS.INSIDE_FORWARD ? 42.0 : 28.0)
            : GY - bSide * 44.0;
      return v2(clamp(safeRunX, 118.0, W - 118.0), clamp(crashY, 82.0, H - 82.0));
    }

    const supOff = this.supportOffsets.get(a);
    if (teamHasBall && this.ballOwner && supOff) {
      const sx = this.ballOwner.x + supOff.x;
      const sy = this.ballOwner.y + supOff.y;
      const offX2 = this.getOffsideLineX(a.isHome);
      const maxAx = a.isHome ? Math.max(this.ballX, offX2 - 8.0) : W - 115.0;
      const minAx = a.isHome ? 115.0 : Math.min(this.ballX, offX2 + 8.0);
      return v2(clamp(sx, Math.max(115.0, minAx), Math.min(W - 115.0, maxAx)), clamp(sy, 56.0, H - 56.0));
    }

    const dirS = a.isHome ? 1.0 : -1.0;
    let lineX = a.slotRole === P.DEF ? lines[0] : a.slotRole === P.MID ? lines[1] : lines[2];
    let roleShift = 0.0;
    switch (a.roleStyle) {
      case RS.STOPPER: roleShift = teamHasBall ? 18.0 : 42.0; break;
      case RS.COVER_DEFENDER: roleShift = -34.0; break;
      case RS.BALL_PLAYING_DEF: roleShift = teamHasBall ? -20.0 : -6.0; break;
      case RS.WING_BACK: roleShift = teamHasBall ? 95.0 : 8.0; break;
      case RS.LIBERO: roleShift = teamHasBall ? 68.0 : -8.0; break;
      case RS.ANCHOR_MID: roleShift = -62.0; break;
      case RS.BOX_TO_BOX: roleShift = teamHasBall ? 92.0 : -55.0; break;
      case RS.DEEP_PLAYMAKER: roleShift = teamHasBall ? -30.0 : -18.0; break;
      case RS.BALL_WINNER: roleShift = teamHasBall ? -12.0 : 26.0; break;
      case RS.ATTACKING_MID: roleShift = teamHasBall ? 76.0 : 52.0; break;
      case RS.POACHER: roleShift = 32.0; break;
      case RS.TARGET_MAN: roleShift = teamHasBall ? 12.0 : 18.0; break;
      case RS.FALSE_NINE: roleShift = teamHasBall ? -85.0 : -28.0; break;
      case RS.INSIDE_FORWARD: roleShift = teamHasBall ? 24.0 : 10.0; break;
      case RS.PRESSING_FORWARD: roleShift = teamHasBall ? 8.0 : 46.0; break;
    }
    lineX += roleShift * dirS;

    if (teamHasBall && a.slotRole !== P.DEF) {
      const offX3 = this.getOffsideLineX(a.isHome);
      lineX = a.isHome ? Math.min(lineX, Math.max(this.ballX, offX3 - 10.0)) : Math.max(lineX, Math.min(this.ballX, offX3 + 10.0));
    }

    let wingSpread = t.style === PlayStyle.WING_PLAY && a.slotRole !== P.DEF ? (a.anchorYRatio < 0.5 ? -36.0 : 36.0) : 0.0;
    if (a.roleStyle === RS.WING_BACK && teamHasBall) wingSpread += a.anchorYRatio < 0.5 ? -38.0 : 38.0;
    else if (a.roleStyle === RS.INSIDE_FORWARD && teamHasBall) wingSpread += a.anchorYRatio < 0.5 ? -48.0 : 48.0;

    let baseY = lerp(58.0, H - 58.0, a.anchorYRatio);
    if (a.roleStyle === RS.LIBERO || a.roleStyle === RS.TARGET_MAN) baseY = lerp(baseY, GY, 0.58);
    const targetY = baseY + (this.ballY - GY) * 0.24 + wingSpread;
    return v2(clamp(lineX, 118.0, W - 118.0), clamp(targetY, 48.0, H - 48.0));
  }

  private handleBallCarrier(carrier: MatchAgent, t: TacticsConfig, bonus: number, dt: number): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const GY = MatchSimulationEngine.GOAL_CENTER_Y;
    const targetGoalX = carrier.isHome ? W - 18.0 : 18.0;
    const dirS = carrier.isHome ? 1.0 : -1.0;
    const distToGoal = dist(carrier.x, carrier.y, targetGoalX, GY);

    let driveDir = vNorm(targetGoalX - carrier.x, lerp(GY, carrier.y, 0.25) - carrier.y);
    const nearestOpp = this.findNearestOpponent(carrier);
    const oppDist = nearestOpp ? dist(carrier.x, carrier.y, nearestOpp.x, nearestOpp.y) : 999.0;
    if (nearestOpp && oppDist < 85.0) {
      const away = vNorm(carrier.x - nearestOpp.x, carrier.y - nearestOpp.y);
      driveDir = vNorm(driveDir.x + away.x * 0.45, driveDir.y + away.y * 0.45);
    }

    if (carrier.slotRole === P.GK && this.gkHoldingBall) {
      const boxEdgeX = carrier.isHome ? 108.0 : W - 108.0;
      const boxTgtY = clamp(carrier.y, GY - 78.0, GY + 78.0);
      const ex = boxEdgeX - carrier.x;
      const ey = boxTgtY - carrier.y;
      const ed = Math.hypot(ex, ey);
      if (ed > 6.0) {
        const f = clamp(dt * 7.0, 0.0, 1.0);
        carrier.vx = lerp(carrier.vx, (ex / ed) * 72.0, f);
        carrier.vy = lerp(carrier.vy, (ey / ed) * 72.0, f);
        carrier.x += carrier.vx * dt;
        carrier.y += carrier.vy * dt;
      } else {
        carrier.vx *= 0.80;
        carrier.vy *= 0.80;
      }
      const minBx = carrier.isHome ? 28.0 : W - 128.0;
      const maxBx = carrier.isHome ? 128.0 : W - 28.0;
      carrier.x = clamp(carrier.x, minBx, maxBx);
      carrier.y = clamp(carrier.y, GY - 96.0, GY + 96.0);
      const cb = this.clampBall(carrier.x + dirS * 5.0, carrier.y);
      this.ballX = cb.x;
      this.ballY = cb.y;
      this.ballVx = carrier.vx;
      this.ballVy = carrier.vy;
      this.ballHeight = 10.5;
      this.ballVz = 0.0;
      this.lastTouchHome = carrier.isHome;
      this.lastTouchAgent = carrier;
      this.gkHoldTimer = Math.max(0.0, this.gkHoldTimer - dt);
      if (this.gkHoldTimer <= 0.0 && carrier.actionCooldown <= 0.0) {
        this.distributeFromGkHands(carrier, t, bonus);
      }
      return;
    }

    let dribbleSpeed = (146.0 + effectiveStat(carrier, carrier.player.dribbling) * 0.62) * bonus;
    if (carrier.roleStyle === RS.INSIDE_FORWARD) dribbleSpeed *= 1.10;
    else if (carrier.roleStyle === RS.TARGET_MAN) dribbleSpeed *= 0.90;
    const f = clamp(dt * 8.0, 0.0, 1.0);
    carrier.vx = lerp(carrier.vx, driveDir.x * dribbleSpeed, f);
    carrier.vy = lerp(carrier.vy, driveDir.y * dribbleSpeed, f);
    const cp = this.clampToPitch(carrier.x + carrier.vx * dt, carrier.y + carrier.vy * dt);
    carrier.x = cp.x;
    carrier.y = cp.y;
    if (carrier.slotRole !== P.GK) carrier.stamina = Math.max(24.0, carrier.stamina - 0.38 * dt);

    const bp = this.clampBall(carrier.x + driveDir.x * 14.0, carrier.y + driveDir.y * 14.0);
    this.ballX = bp.x;
    this.ballY = bp.y;
    this.ballVx = carrier.vx;
    this.ballVy = carrier.vy;
    this.lastTouchHome = carrier.isHome;
    this.lastTouchAgent = carrier;

    if (carrier.actionCooldown > 0.0) return;

    if (carrier.slotRole === P.GK) {
      const ks = this.getTeamKeeperStyle(carrier.isHome);
      const holdT = ks === KS.BALL_PLAYING ? 0.26 : ks === KS.SWEEPER_KEEPER ? 0.30 : 0.40;
      if (carrier.dribbleTime > holdT) {
        const isLb = t.style === PlayStyle.LONG_BALL;
        const longC =
          ks === KS.SHOT_STOPPER && isLb
            ? 0.54
            : ks === KS.SHOT_STOPPER
              ? 0.28
              : ks === KS.BALL_PLAYING && isLb
                ? 0.14
                : ks === KS.BALL_PLAYING
                  ? 0.02
                  : isLb
                    ? 0.34
                    : 0.07;
        this.passToBestTeammate(carrier, t, bonus, this.rng.chance(longC));
      }
      return;
    }

    let shootRange = t.style === PlayStyle.SHOOT_ON_SIGHT ? 295.0 : 235.0;
    if (carrier.roleStyle === RS.ATTACKING_MID || carrier.roleStyle === RS.POACHER) shootRange += 24.0;
    const inBox = distToGoal < 148.0;
    const tightByline = (carrier.isHome ? carrier.x > W - 165.0 : carrier.x < 165.0) && Math.abs(carrier.y - GY) > 90.0;

    if (tightByline && carrier.dribbleTime > 0.25 && this.tryPlayCutbackPass(carrier)) return;

    if (distToGoal < shootRange && !tightByline) {
      const close = 1.0 - distToGoal / shootRange;
      let shotRate = inBox ? 1.05 + close * 0.95 : 0.24 + close * 0.56;
      if (t.style === PlayStyle.SHOOT_ON_SIGHT) shotRate *= 1.30;
      if (carrier.roleStyle === RS.POACHER) shotRate *= 1.55;
      else if (carrier.roleStyle === RS.ATTACKING_MID) shotRate *= 1.45;
      else if (carrier.roleStyle === RS.INSIDE_FORWARD) shotRate *= 1.30;
      else if (carrier.roleStyle === RS.FALSE_NINE) shotRate *= 0.72;
      else if (carrier.roleStyle === RS.ANCHOR_MID) shotRate *= 0.55;
      else if (carrier.roleStyle === RS.DEEP_PLAYMAKER) shotRate *= 0.78;
      if (this.chancePerSecond(shotRate, dt)) {
        const stype = this.chooseShotType(carrier, distToGoal, t, oppDist < 44.0);
        const aimPt = this.chooseShotAim(carrier, targetGoalX, stype, oppDist < 44.0);
        this.takeShot(carrier, aimPt, bonus, oppDist < 44.0, stype);
        return;
      }
    }

    if (inBox) {
      const maxHold = carrier.roleStyle === RS.POACHER ? 0.90 : 1.55;
      if (carrier.dribbleTime > maxHold || oppDist < 34.0) {
        const stype2 = this.chooseShotType(carrier, distToGoal, t, oppDist < 44.0);
        const aimPt2 = this.chooseShotAim(carrier, targetGoalX, stype2, oppDist < 44.0);
        this.takeShot(carrier, aimPt2, bonus, oppDist < 44.0, stype2);
      }
      return;
    }

    let nearbyOpps = 0;
    let oppInFront = false;
    for (const o of this.agents) {
      if (!o.sentOff && o.isHome !== carrier.isHome) {
        const od = dist(o.x, o.y, carrier.x, carrier.y);
        if (od < 58.0) nearbyOpps++;
        if (o.slotRole !== P.GK && od < 88.0) {
          const aheadX = (o.x - carrier.x) * dirS;
          if (aheadX > -8.0 && Math.abs(o.y - carrier.y) < 52.0) oppInFront = true;
        }
      }
    }

    const inAttThird = distToGoal < 340.0;
    if (inAttThird && !oppInFront && nearbyOpps === 0 && (carrier.slotRole === P.ATT || carrier.slotRole === P.MID)) {
      return;
    }

    let passRate =
      t.style === PlayStyle.PASSING_GAME
        ? 1.30
        : t.style === PlayStyle.LONG_BALL
          ? 1.12
          : t.style === PlayStyle.COUNTER_ATTACK
            ? 1.16
            : 0.98;
    if (inAttThird && !oppInFront) passRate *= 0.35;
    if (carrier.roleStyle === RS.DEEP_PLAYMAKER) passRate *= 1.65;
    else if (carrier.roleStyle === RS.FALSE_NINE) passRate *= 1.40;
    else if (carrier.roleStyle === RS.BALL_PLAYING_DEF) passRate *= 1.32;
    else if (carrier.roleStyle === RS.TARGET_MAN) passRate *= 1.25;
    else if (carrier.roleStyle === RS.INSIDE_FORWARD) passRate *= 0.78;
    else if (carrier.roleStyle === RS.POACHER) passRate *= 0.65;
    passRate *= lerp(0.80, 1.30, t.tempo / 100.0);
    if (nearbyOpps >= 2) passRate *= 2.80;
    else if (oppDist < 65.0) passRate *= 1.80;

    const maxDrib = carrier.roleStyle === RS.TARGET_MAN ? 3.2 : 2.6;
    const forcedPass = carrier.dribbleTime > maxDrib && (carrier.x - W * 0.5) * dirS < 180.0;
    if (forcedPass || this.chancePerSecond(passRate, dt)) {
      const tryLoft =
        (t.style === PlayStyle.LONG_BALL && this.rng.chance(0.24)) ||
        (carrier.roleStyle === RS.LIBERO && this.rng.chance(0.18)) ||
        (carrier.slotRole === P.DEF && carrier.roleStyle !== RS.BALL_PLAYING_DEF && this.rng.chance(0.05));
      this.passToBestTeammate(carrier, t, bonus, tryLoft);
    }
  }

  private launchLoftedBall(
    passer: MatchAgent,
    aim: Vec2,
    scatter: number,
    apexVz: number,
    callout: string,
    offsideReceiver: MatchAgent | null = null
  ): void {
    const dir = vRot(...(() => { const n = vNorm(aim.x - passer.x, aim.y - passer.y); return [n.x, n.y] as [number, number]; })(), this.rng.nextRange(-scatter, scatter));
    const d = dist(passer.x, passer.y, aim.x, aim.y);
    const flightT = Math.max(0.45, (2.0 * apexVz) / MatchSimulationEngine.BALL_GRAVITY);
    const spd = clamp((d / flightT) * 1.08, 260.0, 560.0);
    this.ballOwner = null;
    this.shotInFlight = false;
    this.ballHeight = 2.0;
    this.ballVz = apexVz;
    this.ballVx = dir.x * spd;
    this.ballVy = dir.y * spd;
    this.lastPasser = passer;
    this.lastTouchAgent = passer;
    this.lastTouchHome = passer.isHome;
    passer.actionCooldown = 0.50;
    passer.kickAnimTimer = 0.28;
    passer.dribbleTime = 0.0;
    if (offsideReceiver) this.evaluateOffsideAtPass(passer, offsideReceiver);
    else {
      this.offsideFlagActive = false;
      this.offsideFlaggedReceiver = null;
    }
    if (passer.isHome) {
      this.stats.homePasses++;
      this.stats.homeLongBalls++;
    } else {
      this.stats.awayPasses++;
      this.stats.awayLongBalls++;
    }
    if (passer.slotRole === P.GK) this.stats.gkLongBalls++;
    passer.matchPasses++;
    if (callout) this.sink.onCallout?.(passer.x, passer.y - 34, callout, '#93C5FD');
    this.sink.onSound?.(MatchSoundKind.LONG_KICK);
  }

  private tryPlayCutbackPass(carrier: MatchAgent): boolean {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const GY = MatchSimulationEngine.GOAL_CENTER_Y;
    const boxX = carrier.isHome ? W - 135.0 : 135.0;
    let receiver: MatchAgent | null = null;
    let bestD = 99999.0;
    for (const a of this.agents) {
      if (a.sentOff || a.isHome !== carrier.isHome || a === carrier || a.slotRole === P.GK) continue;
      if (this.isAgentOffside(carrier.isHome, v2(a.x, a.y), v2(this.ballX, this.ballY))) continue;
      if (Math.abs(a.x - boxX) < 120.0 && Math.abs(a.y - GY) < 92.0) {
        const d = dist(a.x, a.y, boxX, GY);
        if (d < bestD) {
          bestD = d;
          receiver = a;
        }
      }
    }
    if (!receiver || this.computeLaneBlockRisk(carrier, receiver) > 0.72) return false;
    this.playGroundPass(carrier, receiver, 0.045, 'CUTBACK!');
    if (this.rng.chance(0.55)) {
      this.sink.onCommentary?.(`${this.matchMinute}' ${carrier.player.displayName} pulls it back for ${surname(receiver.player.displayName)}!`);
    }
    return true;
  }

  private computeLaneBlockRisk(passer: MatchAgent, receiver: MatchAgent): number {
    const abx = receiver.x - passer.x;
    const aby = receiver.y - passer.y;
    const lenSq = abx * abx + aby * aby;
    if (lenSq < 1.0) return 0.0;
    let worst = 0.0;
    for (const opp of this.agents) {
      if (opp.sentOff || opp.isHome === passer.isHome) continue;
      const proj = clamp(((opp.x - passer.x) * abx + (opp.y - passer.y) * aby) / lenSq, 0.0, 1.0);
      if (proj < 0.08 || proj > 0.92) continue;
      const perpD = dist(opp.x, opp.y, passer.x + abx * proj, passer.y + aby * proj);
      if (perpD < 34.0) worst = Math.max(worst, 1.0 - perpD / 34.0);
    }
    return worst;
  }

  private passToBestTeammate(carrier: MatchAgent, t: TacticsConfig, bonus: number, forceLoft = false): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;
    const GY = MatchSimulationEngine.GOAL_CENTER_Y;
    const dirS = carrier.isHome ? 1.0 : -1.0;
    let passVision =
      carrier.slotRole === P.GK
        ? effectiveStat(carrier, carrier.player.gkKicking)
        : effectiveStat(carrier, carrier.player.passing);
    if (carrier.roleStyle === RS.BALL_PLAYING_DEF || carrier.roleStyle === RS.DEEP_PLAYMAKER || carrier.roleStyle === RS.FALSE_NINE) {
      passVision += 11.0;
    }

    const teamKs = this.getTeamKeeperStyle(carrier.isHome);
    const gkHalf = teamKs === KS.BALL_PLAYING ? 0.62 : teamKs === KS.SWEEPER_KEEPER ? 0.58 : 0.44;
    const allowGkBack =
      !forceLoft &&
      carrier.slotRole === P.DEF &&
      (carrier.isHome ? carrier.x < W * gkHalf : carrier.x > W * (1.0 - gkHalf));
    const gkMaxD = teamKs === KS.BALL_PLAYING ? 420.0 : teamKs === KS.SWEEPER_KEEPER ? 380.0 : 280.0;
    const pressThresh = teamKs === KS.BALL_PLAYING ? 170.0 : teamKs === KS.SWEEPER_KEEPER ? 140.0 : 78.0;
    const cOpp = this.findNearestOpponent(carrier);
    const defPressured = (cOpp ? dist(carrier.x, carrier.y, cOpp.x, cOpp.y) : 999.0) < pressThresh;

    let best: MatchAgent | null = null;
    let bestScore = -99999.0;
    for (const tm of this.agents) {
      if (tm.sentOff || tm.isHome !== carrier.isHome || tm === carrier) continue;
      if (tm.slotRole === P.GK && !(allowGkBack && dist(carrier.x, carrier.y, tm.x, tm.y) < gkMaxD)) continue;
      const d = dist(carrier.x, carrier.y, tm.x, tm.y);
      if (d < 46.0) continue;
      const advance = (tm.x - carrier.x) * dirS;
      const tmMarker = this.findNearestOpponent(tm);
      const spaceBonus = tmMarker ? Math.min(dist(tm.x, tm.y, tmMarker.x, tmMarker.y), 130.0) * 0.60 : 55.0;
      const laneRisk = this.computeLaneBlockRisk(carrier, tm);
      const lanePen = laneRisk * (forceLoft ? 22.0 : lerp(55.0, 145.0, clamp(passVision / 95.0, 0.0, 1.0)));
      let score = 0.0;
      if (tm.slotRole === P.GK) {
        if (laneRisk > 0.45) continue;
        let bgk =
          teamKs === KS.BALL_PLAYING
            ? defPressured
              ? 178.0
              : 118.0
            : teamKs === KS.SWEEPER_KEEPER
              ? defPressured
                ? 148.0
                : 78.0
              : defPressured
                ? 88.0
                : -25.0;
        if (carrier.roleStyle === RS.BALL_PLAYING_DEF) bgk += 48.0;
        score = bgk + spaceBonus * 0.6 - lanePen * 1.3 - d * 0.06;
        if (t.style === PlayStyle.PASSING_GAME) score += 38.0;
        if (t.mentality < 40) score += 24.0;
      } else {
        const offPen = this.isAgentOffside(carrier.isHome, v2(tm.x, tm.y), v2(this.ballX, this.ballY))
          ? lerp(55.0, 135.0, clamp(passVision / 95.0, 0.0, 1.0))
          : 0.0;
        const attZone = carrier.isHome ? carrier.x > W * 0.62 : carrier.x < W * 0.38;
        const backPen = attZone && advance < -30.0 ? -advance * 0.95 : 0.0;
        score = advance * 0.82 + spaceBonus - d * 0.12 - lanePen - offPen - backPen;
        if (carrier.slotRole === P.GK && !forceLoft && tm.slotRole !== P.ATT && d < 380.0) {
          score += teamKs === KS.BALL_PLAYING ? 140.0 : 95.0;
        }
        if (tm.roleStyle === RS.DEEP_PLAYMAKER || tm.roleStyle === RS.FALSE_NINE) score += 48.0;
        if (forceLoft && tm.roleStyle === RS.TARGET_MAN) score += 95.0;
        if (forceLoft && d > 200.0) score += 160.0;
        if (t.style === PlayStyle.LONG_BALL && tm.slotRole === P.ATT) score += 130.0;
        if (t.style === PlayStyle.WING_PLAY && Math.abs(tm.y - GY) > 105.0) score += 75.0;
        if (t.style === PlayStyle.PASSING_GAME && d < 245.0) score += 70.0;
      }
      score += this.rng.nextRange(-28.0, 28.0);
      if (score > bestScore) {
        bestScore = score;
        best = tm;
      }
    }

    if (!best) return;
    const inAttZone = carrier.isHome ? carrier.x > W * 0.62 : carrier.x < W * 0.38;
    const bestAdv = (best.x - carrier.x) * dirS;
    const nearD = cOpp ? dist(carrier.x, carrier.y, cOpp.x, cOpp.y) : 999.0;
    if (inAttZone && best.slotRole !== P.GK && bestAdv < -45.0 && nearD > 54.0 && carrier.slotRole !== P.DEF) {
      return;
    }

    let scatter = lerp(0.16, 0.035, clamp((passVision * bonus) / 100.0, 0.0, 1.0)) * lerp(0.90, 1.32, t.tempo / 100.0);
    if (carrier.slotRole === P.GK) {
      scatter *= teamKs === KS.BALL_PLAYING ? 0.80 : teamKs === KS.SHOT_STOPPER ? 1.15 : 1.0;
    } else if (carrier.roleStyle === RS.DEEP_PLAYMAKER) scatter *= 0.78;
    else if (carrier.roleStyle === RS.BALL_PLAYING_DEF || carrier.roleStyle === RS.FALSE_NINE) scatter *= 0.84;

    if (carrier.slotRole === P.DEF && best.slotRole === P.GK) {
      this.stats.defToGkPasses++;
      this.playGroundPass(carrier, best, Math.min(scatter, 0.04), 'BACK PASS');
      if (this.rng.chance(0.55)) {
        this.sink.onCommentary?.(`${this.formattedClock} ${carrier.player.displayName} plays it safely back to the keeper.`);
      }
      return;
    }

    const bMarker = this.findNearestOpponent(best);
    const bSpace = bMarker ? dist(best.x, best.y, bMarker.x, bMarker.y) : 120.0;
    const bAdv = (best.x - carrier.x) * dirS;
    const thruC =
      carrier.roleStyle === RS.DEEP_PLAYMAKER
        ? 0.62
        : carrier.roleStyle === RS.FALSE_NINE
          ? 0.58
          : carrier.roleStyle === RS.LIBERO
            ? 0.54
            : carrier.roleStyle === RS.ATTACKING_MID
              ? 0.52
              : 0.38;
    const isThrough = !forceLoft && best.slotRole === P.ATT && bAdv > 72.0 && bSpace > 44.0 && this.rng.chance(thruC);
    const aim = v2(
      clamp(best.x + best.vx * (isThrough ? 0.42 : 0.28) + (isThrough ? dirS * 30.0 : 0.0), 36.0, W - 36.0),
      clamp(best.y + best.vy * (isThrough ? 0.35 : 0.28), 24.0, H - 24.0)
    );
    const passDist = dist(carrier.x, carrier.y, aim.x, aim.y);
    const loftThresh = carrier.slotRole === P.GK && t.style !== PlayStyle.LONG_BALL ? 520.0 : 385.0;
    if (forceLoft || passDist > loftThresh) {
      const vz = clamp(110.0 + passDist * 0.14, 118.0, 165.0);
      this.launchLoftedBall(carrier, aim, scatter * 1.15, vz, 'LONG BALL!', best);
      this.sink.onCommentary?.(`${this.formattedClock} ${carrier.player.displayName} launches a lofted ball!`);
      return;
    }

    const nDir = vNorm(aim.x - carrier.x, aim.y - carrier.y);
    const dir = vRot(nDir.x, nDir.y, this.rng.nextRange(-scatter, scatter));
    this.lastPasser = carrier;
    this.lastTouchAgent = carrier;
    this.lastTouchHome = carrier.isHome;
    if (carrier.isHome) this.stats.homePasses++;
    else this.stats.awayPasses++;
    carrier.matchPasses++;
    this.ballOwner = null;
    this.shotInFlight = false;
    this.ballHeight = 0.0;
    this.ballVz = 0.0;
    const pSpd = clamp(360.0 + passDist * 0.72, 390.0, isThrough ? 610.0 : 580.0);
    this.ballVx = dir.x * pSpd;
    this.ballVy = dir.y * pSpd;
    carrier.actionCooldown = 0.48;
    carrier.kickAnimTimer = 0.24;
    carrier.dribbleTime = 0.0;
    this.evaluateOffsideAtPass(carrier, best);
    if (isThrough) {
      this.sink.onCallout?.(carrier.x, carrier.y - 34, 'THROUGH!', '#6EE7B7');
      if (this.rng.chance(0.45)) {
        this.sink.onCommentary?.(`${this.formattedClock} ${carrier.player.displayName} threads a through ball to ${surname(best.player.displayName)}!`);
      }
    }
    this.sink.onSound?.(MatchSoundKind.PASS);
  }

  private isInOwnBox(a: MatchAgent): boolean {
    const ownX = a.isHome ? a.x : MatchSimulationEngine.PITCH_WIDTH - a.x;
    return ownX <= 140.0 && Math.abs(a.y - MatchSimulationEngine.GOAL_CENTER_Y) <= 120.0;
  }

  private setGkHoldInHands(gk: MatchAgent): void {
    const ks = this.getTeamKeeperStyle(gk.isHome);
    const tac = gk.isHome ? this.homeTactics : this.awayTactics;
    const scoreDiff = gk.isHome
      ? this.stats.homeGoals - this.stats.awayGoals
      : this.stats.awayGoals - this.stats.homeGoals;
    let hold = ks === KS.BALL_PLAYING ? 0.80 : ks === KS.SWEEPER_KEEPER ? 0.85 : 1.05;
    if (tac.style === PlayStyle.COUNTER_ATTACK || tac.tempo >= 70 || (scoreDiff < 0 && this.matchMinute >= 70)) {
      hold -= 0.25;
    } else if (scoreDiff > 0 && this.matchMinute >= 75) {
      hold += 0.35;
    }
    this.gkHoldTimer = clamp(hold, 0.55, 1.55);
    this.ballOwner = gk;
    this.gkHoldingBall = true;
    this.shotInFlight = false;
    this.ballHeight = 10.5;
    this.ballVz = 0.0;
    this.ballVx = 0.0;
    this.ballVy = 0.0;
    const dirS = gk.isHome ? 1.0 : -1.0;
    const cb = this.clampBall(gk.x + dirS * 5.0, gk.y);
    this.ballX = cb.x;
    this.ballY = cb.y;
    this.lastTouchHome = gk.isHome;
    this.lastTouchAgent = gk;
    gk.dribbleTime = 0.0;
  }

  private distributeFromGkHands(gk: MatchAgent, t: TacticsConfig, bonus: number): void {
    this.gkHoldingBall = false;
    const ks = this.getTeamKeeperStyle(gk.isHome);
    const isLb = t.style === PlayStyle.LONG_BALL;
    const longC =
      ks === KS.SHOT_STOPPER && isLb
        ? 0.56
        : ks === KS.SHOT_STOPPER
          ? 0.34
          : ks === KS.BALL_PLAYING && isLb
            ? 0.18
            : ks === KS.BALL_PLAYING
              ? 0.04
              : isLb
                ? 0.36
                : 0.14;
    const wantPunt = this.rng.chance(longC);

    let best: MatchAgent | null = null;
    let bestSc = -9999.0;
    const dirS = gk.isHome ? 1.0 : -1.0;
    for (const tm of this.agents) {
      if (tm.sentOff || tm.isHome !== gk.isHome || tm === gk) continue;
      const d = dist(gk.x, gk.y, tm.x, tm.y);
      if (d < 54.0) continue;
      const laneRisk = this.computeLaneBlockRisk(gk, tm);
      let sc = (tm.x - gk.x) * dirS * (wantPunt ? 0.45 : 0.22) - laneRisk * 115.0;
      if (!wantPunt && d < 320.0) sc += 95.0;
      if (wantPunt && d > 260.0) sc += 110.0;
      if (sc > bestSc) {
        bestSc = sc;
        best = tm;
      }
    }

    if (!best) {
      this.passToBestTeammate(gk, t, bonus, wantPunt);
      return;
    }

    const aim = this.clampBall(best.x + best.vx * 0.28, best.y + best.vy * 0.28);
    const d = dist(gk.x, gk.y, aim.x, aim.y);
    const kicQ = clamp(effectiveStat(gk, gk.player.gkKicking) / 100.0, 0.4, 1.0);
    const scatter = lerp(0.11, 0.035, kicQ);

    if (wantPunt || d > 350.0) {
      const vz = clamp(122.0 + d * 0.14, 132.0, 165.0);
      this.launchLoftedBall(gk, aim, scatter * 1.15, vz, 'GK PUNT!', best);
      this.ballHeight = 9.0;
      this.sink.onCommentary?.(`${this.formattedClock} ${gk.player.displayName} launches a booming punt upfield!`);
    } else if (d >= 195.0) {
      this.launchLoftedBall(gk, aim, scatter * 0.75, 68.0, 'GK THROW!', best);
      this.ballHeight = 10.5;
      this.sink.onCommentary?.(`${this.formattedClock} ${gk.player.displayName} throws it out quickly to ${surname(best.player.displayName)}!`);
    } else {
      const nDir = vNorm(aim.x - gk.x, aim.y - gk.y);
      const dir = vRot(nDir.x, nDir.y, this.rng.nextRange(-scatter * 0.65, scatter * 0.65));
      this.ballOwner = null;
      this.shotInFlight = false;
      this.ballHeight = 4.0;
      this.ballVz = 0.0;
      const spd = clamp(330.0 + d * 0.68, 350.0, 500.0);
      this.ballVx = dir.x * spd;
      this.ballVy = dir.y * spd;
      this.lastPasser = gk;
      this.lastTouchAgent = gk;
      this.lastTouchHome = gk.isHome;
      if (gk.isHome) this.stats.homePasses++;
      else this.stats.awayPasses++;
      gk.matchPasses++;
      gk.actionCooldown = 0.45;
      gk.kickAnimTimer = 0.22;
      gk.dribbleTime = 0.0;
      this.offsideFlagActive = false;
      this.offsideFlaggedReceiver = null;
      this.sink.onCallout?.(gk.x, gk.y - 34, 'GK ROLL', '#86EFAC');
      this.sink.onCommentary?.(`${this.formattedClock} ${gk.player.displayName} rolls it out to ${surname(best.player.displayName)}.`);
      this.sink.onSound?.(MatchSoundKind.PASS);
    }
  }

  private findOppGk(isHome: boolean): MatchAgent | null {
    return this.agents.find((a) => !a.sentOff && a.isHome !== isHome && a.slotRole === P.GK) ?? null;
  }

  private chooseShotType(shooter: MatchAgent, d: number, t: TacticsConfig, underPressure: boolean): ShotType {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const GY = MatchSimulationEngine.GOAL_CENTER_Y;
    const oppGk = this.findOppGk(shooter.isHome);
    const gkLineD = oppGk ? (shooter.isHome ? W - oppGk.x : oppGk.x) : 34.0;
    const yOff = Math.abs(shooter.y - GY);
    const sho = effectiveStat(shooter, shooter.player.shooting);
    const pas = effectiveStat(shooter, shooter.player.passing);
    const dri = effectiveStat(shooter, shooter.player.dribbling);
    const phy = effectiveStat(shooter, shooter.player.physical);

    if (d < 205.0 && gkLineD > 52.0 && !underPressure && dri + sho >= 126.0) {
      let chipC = 0.36 + clamp((gkLineD - 52.0) / 80.0, 0.0, 0.32);
      if (shooter.roleStyle === RS.FALSE_NINE || shooter.roleStyle === RS.POACHER || shooter.roleStyle === RS.INSIDE_FORWARD) {
        chipC += 0.14;
      }
      if (this.rng.chance(clamp(chipC, 0.15, 0.72))) return ShotType.CHIP;
    }

    let wDrive = d < 145.0 ? 42.0 : 14.0;
    let wFinesse = d >= 100.0 && d <= 245.0 && yOff >= 26.0 ? 36.0 : 16.0;
    let wPower = d >= 145.0 ? 44.0 : 18.0;
    let wTrivela = d >= 110.0 && d <= 240.0 && yOff >= 38.0 && (sho >= 74.0 || pas >= 74.0) ? 14.0 : 0.0;

    if (t.style === PlayStyle.SHOOT_ON_SIGHT) wPower *= 1.45;
    else if (t.style === PlayStyle.COUNTER_ATTACK) wDrive *= 1.30;
    else if (t.style === PlayStyle.PASSING_GAME) wFinesse *= 1.25;

    if (shooter.roleStyle === RS.POACHER) wDrive *= 1.50;
    else if (shooter.roleStyle === RS.INSIDE_FORWARD) {
      wFinesse *= 1.65;
      wTrivela *= 1.40;
    } else if (shooter.roleStyle === RS.ATTACKING_MID) {
      wFinesse *= 1.40;
      wPower *= 1.25;
      wTrivela *= 1.30;
    } else if (shooter.roleStyle === RS.FALSE_NINE) wFinesse *= 1.45;
    else if (shooter.roleStyle === RS.BOX_TO_BOX || shooter.roleStyle === RS.TARGET_MAN) wPower *= 1.45;

    if (phy >= 76.0) wPower *= 1.25;
    if (pas >= 76.0) wFinesse *= 1.20;
    if (underPressure) {
      wDrive *= 1.35;
      wTrivela *= 0.45;
    }

    const total = wDrive + wFinesse + wPower + wTrivela;
    let r = this.rng.nextRange(0.0, total);
    if (r < wDrive) return ShotType.LOW_DRIVE;
    r -= wDrive;
    if (r < wFinesse) return ShotType.FINESSE;
    r -= wFinesse;
    if (r < wPower) return ShotType.POWER;
    return ShotType.TRIVELA;
  }

  private chooseShotAim(shooter: MatchAgent, targetGoalX: number, stype: ShotType, underPressure: boolean): Vec2 {
    const GY = MatchSimulationEngine.GOAL_CENTER_Y;
    const GW = MatchSimulationEngine.GOAL_HALF_WIDTH;
    const oppGk = this.findOppGk(shooter.isHome);
    const skill = effectiveStat(shooter, shooter.player.shooting);
    const topCorner = GY - GW * 0.80;
    const botCorner = GY + GW * 0.80;
    let chosenY = GY;

    if (stype === ShotType.FINESSE || stype === ShotType.TRIVELA) {
      chosenY = shooter.y < GY ? botCorner : topCorner;
    } else if (oppGk) {
      const openCorner = oppGk.y < GY ? botCorner : topCorner;
      const cornerBias = clamp((skill - 42.0) / 52.0, 0.25, 0.88) - (underPressure ? 0.16 : 0.0);
      if (this.rng.chance(clamp(cornerBias, 0.18, 0.90))) {
        chosenY = openCorner + this.rng.nextRange(-10.0, 10.0);
      } else {
        chosenY = GY + this.rng.nextRange(-GW * 0.85, GW * 0.85);
      }
    } else {
      chosenY = GY + this.rng.nextRange(-GW * 0.85, GW * 0.85);
    }

    return v2(targetGoalX, clamp(chosenY, GY - GW * 0.95, GY + GW * 0.95));
  }

  private takeShot(shooter: MatchAgent, goalPos: Vec2, bonus: number, underPressure: boolean, forcedType = -1): void {
    if (shooter.isHome) this.stats.homeShots++;
    else this.stats.awayShots++;
    shooter.matchShots++;

    const t = shooter.isHome ? this.homeTactics : this.awayTactics;
    const d = dist(shooter.x, shooter.y, goalPos.x, goalPos.y);
    const stype: ShotType = forcedType >= 0 ? (forcedType as ShotType) : this.chooseShotType(shooter, d, t, underPressure);
    this.activeShotType = stype;

    const skill = effectiveStat(shooter, shooter.player.shooting) * bonus;
    let baseSpread =
      lerp(0.36, 0.16, clamp(skill / 100.0, 0.0, 1.0)) +
      lerp(0.12, 0.36, clamp(d / 270.0, 0.0, 1.0)) * 0.80 +
      (underPressure ? 0.13 : 0.0) +
      (shooter.stamina < 55.0 ? 0.07 : 0.0);
    let spdMult = 1.0;
    let vz = 36.0;
    let h0 = 2.0;
    let curveLat = 0.0;
    let calloutTxt = 'SHOT!';
    let calloutCol = '#FDE68A';
    let commLine = `${this.matchMinute}' ${shooter.player.displayName} strikes toward goal!`;

    const toGoal = vNorm(goalPos.x - shooter.x, goalPos.y - shooter.y);
    const perpX = -toGoal.y;
    const perpY = toGoal.x;
    const farSign = goalPos.y > shooter.y ? 1.0 : -1.0;

    switch (stype) {
      case ShotType.LOW_DRIVE:
        spdMult = 1.08;
        baseSpread *= 0.86;
        vz = this.rng.nextRange(8.0, 18.0);
        h0 = 1.2;
        calloutTxt = 'LOW DRIVE';
        calloutCol = '#FEF08A';
        commLine = `${this.matchMinute}' ${shooter.player.displayName} fires a low daisy-cutter toward the corner!`;
        break;
      case ShotType.FINESSE:
        spdMult = 0.93;
        baseSpread *= 0.78;
        vz = this.rng.nextRange(44.0, 62.0);
        h0 = 2.5;
        curveLat = 115.0 * (perpY * farSign > 0.0 ? 1.0 : -1.0);
        calloutTxt = 'FINESSE!';
        calloutCol = '#34D399';
        commLine = `${this.matchMinute}' ${shooter.player.displayName} curls a gorgeous finesse effort toward the far post!`;
        break;
      case ShotType.POWER:
        spdMult = 1.22;
        baseSpread *= 1.12;
        vz = this.rng.nextRange(30.0, 52.0);
        h0 = 2.5;
        calloutTxt = d > 180.0 ? 'THUNDERBOLT!' : 'POWER SHOT!';
        calloutCol = '#FB923C';
        commLine = `${this.matchMinute}' ${shooter.player.displayName} unleashes a blistering ${d > 180.0 ? 'thunderbolt from distance' : 'power strike'}!`;
        break;
      case ShotType.CHIP:
        spdMult = 0.64;
        baseSpread *= 0.88;
        vz = this.rng.nextRange(134.0, 156.0);
        h0 = 3.5;
        calloutTxt = 'CHIP!';
        calloutCol = '#7DD3FC';
        commLine = `${this.matchMinute}' ${shooter.player.displayName} spots the keeper off his line — audacious chip!`;
        break;
      case ShotType.TRIVELA:
        spdMult = 1.04;
        baseSpread *= 0.84;
        vz = this.rng.nextRange(42.0, 58.0);
        h0 = 2.5;
        curveLat = -125.0 * (perpY * farSign > 0.0 ? 1.0 : -1.0);
        calloutTxt = 'TRIVELA!';
        calloutCol = '#C084FC';
        commLine = `${this.matchMinute}' ${shooter.player.displayName} whips an outside-of-the-boot trivela!`;
        break;
      case ShotType.VOLLEY:
        spdMult = 1.12;
        baseSpread *= underPressure ? 1.12 : 0.90;
        vz = this.rng.nextRange(28.0, 50.0);
        h0 = 6.0;
        calloutTxt = 'VOLLEY!';
        calloutCol = '#FDE047';
        commLine = `${this.matchMinute}' ${shooter.player.displayName} catches it sweet on the volley!`;
        break;
      case ShotType.HEADER:
        spdMult = 0.96;
        baseSpread *= 0.94;
        vz = this.rng.nextRange(22.0, 40.0);
        h0 = 10.0;
        calloutTxt = 'HEADER!';
        calloutCol = '#FDE68A';
        commLine = `${this.matchMinute}' ${shooter.player.displayName} meets it with a bullet header!`;
        break;
    }

    const spd = (560.0 + skill * 2.1) * spdMult;
    const estT = clamp(d / Math.max(240.0, spd), 0.16, 0.72);
    const cvX = perpX * curveLat;
    const cvY = perpY * curveLat;
    const comp = 0.5 * estT * estT * 0.72;
    const nDir = vNorm(goalPos.x - cvX * comp - shooter.x, goalPos.y - cvY * comp - shooter.y);
    const dir = vRot(nDir.x, nDir.y, this.rng.nextRange(-baseSpread, baseSpread));

    this.ballOwner = null;
    this.gkHoldingBall = false;
    this.shotInFlight = true;
    this.ballHeight = h0;
    this.ballVz = vz;
    this.ballCurveX = cvX;
    this.ballCurveY = cvY;
    this.lastTouchHome = shooter.isHome;
    this.lastTouchAgent = shooter;
    this.ballVx = dir.x * spd;
    this.ballVy = dir.y * spd;
    shooter.actionCooldown = 0.72;
    shooter.kickAnimTimer = 0.30;
    shooter.dribbleTime = 0.0;
    this.sink.onCallout?.(shooter.x, shooter.y - 34, calloutTxt, calloutCol);
    this.sink.onCommentary?.(commLine);
    this.sink.onSound?.(stype === ShotType.POWER ? MatchSoundKind.LONG_KICK : MatchSoundKind.SHOT);
  }

  private tryTackle(defender: MatchAgent, carrier: MatchAgent, defTactics: TacticsConfig, bonus: number): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;
    const GY = MatchSimulationEngine.GOAL_CENTER_Y;
    const T = TacklingIntensity;

    const intBonus =
      defTactics.tackling === T.CAREFUL
        ? 0.85
        : defTactics.tackling === T.AGGRESSIVE
          ? 1.16
          : defTactics.tackling === T.RECKLESS
            ? 1.30
            : 1.0;
    let defPwr = (effectiveStat(defender, defender.player.defending) * 0.65 + effectiveStat(defender, defender.player.physical) * 0.35) * intBonus * bonus;
    if (defender.roleStyle === RS.BALL_WINNER) defPwr *= 1.12;
    else if (defender.roleStyle === RS.STOPPER || defender.roleStyle === RS.PRESSING_FORWARD) defPwr *= 1.10;
    else if (defender.roleStyle === RS.ANCHOR_MID) defPwr *= 1.08;
    else if (defender.roleStyle === RS.DEEP_PLAYMAKER) defPwr *= 0.92;

    let attPwr = effectiveStat(carrier, carrier.player.dribbling) * 0.65 + effectiveStat(carrier, carrier.player.pace) * 0.35;
    if (carrier.roleStyle === RS.TARGET_MAN) attPwr *= 1.14;
    const winProb = clamp(0.42 + (defPwr - attPwr) * 0.0045, 0.24, 0.68);

    let foulBase =
      defTactics.tackling === T.CAREFUL
        ? 0.018
        : defTactics.tackling === T.AGGRESSIVE
          ? 0.105
          : defTactics.tackling === T.RECKLESS
            ? 0.185
            : 0.048;
    if (defender.roleStyle === RS.STOPPER) foulBase *= 1.25;
    else if (defender.roleStyle === RS.BALL_WINNER) foulBase *= 1.22;
    else if (defender.roleStyle === RS.COVER_DEFENDER) foulBase *= 0.72;

    const inDefBox = (defender.isHome ? carrier.x < 145.0 : carrier.x > W - 145.0) && Math.abs(carrier.y - GY) < 130.0;
    if (this.rng.chance(foulBase * (0.65 + this.refereeStrictness * 0.16) * (inDefBox ? 1.45 : 1.0))) {
      this.onFoulCommitted(defender, carrier);
      return;
    }

    if ((carrier.y < 82.0 || carrier.y > H - 82.0) && this.rng.chance(0.42)) {
      const ty = carrier.y < GY ? MatchSimulationEngine.PLAY_MARGIN_Y + 2.0 : H - MatchSimulationEngine.PLAY_MARGIN_Y - 2.0;
      this.beginSetPiece(SetPieceType.THROW_IN, carrier.isHome, v2(clamp(carrier.x, 60.0, W - 60.0), ty));
      return;
    }
    const nearEnd = defender.isHome ? carrier.x < 74.0 : carrier.x > W - 74.0;
    if (nearEnd && this.rng.chance(0.32)) {
      this.beginSetPiece(SetPieceType.CORNER, carrier.isHome, v2(defender.isHome ? 22.0 : W - 22.0, carrier.y < GY ? 22.0 : H - 22.0));
      return;
    }

    if (this.rng.chance(winProb)) {
      if (defender.isHome) this.stats.homeTackles++;
      else this.stats.awayTackles++;
      defender.matchTackles++;
      this.lastPasser = null;
      this.ballOwner = defender;
      this.shotInFlight = false;
      this.lastTouchHome = defender.isHome;
      this.lastTouchAgent = defender;
      carrier.actionCooldown = 0.88;
      defender.actionCooldown = 0.56;
      defender.dribbleTime = 0.0;
      if (this.rng.chance(0.22)) {
        this.sink.onCommentary?.(`${this.matchMinute}' Clean tackle by ${defender.player.displayName}!`);
      }
      this.sink.onSound?.(MatchSoundKind.TACKLE);
    } else {
      defender.actionCooldown = 1.25;
    }
  }

  private getOffsideLineX(attackingHome: boolean): number {
    let first = attackingHome ? -1e9 : 1e9;
    let second = first;
    let cnt = 0;
    for (const o of this.agents) {
      if (o.sentOff || o.isHome === attackingHome) continue;
      const x = o.x;
      cnt++;
      if (attackingHome) {
        if (x > first) { second = first; first = x; }
        else if (x > second) second = x;
      } else {
        if (x < first) { second = first; first = x; }
        else if (x < second) second = x;
      }
    }
    return cnt < 2 ? MatchSimulationEngine.PITCH_WIDTH * 0.5 : second;
  }

  private isAgentOffside(attackingHome: boolean, receiverPos: Vec2, pBallPos: Vec2): boolean {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const inOppHalf = attackingHome ? receiverPos.x > W * 0.5 + 8.0 : receiverPos.x < W * 0.5 - 8.0;
    if (!inOppHalf) return false;
    const aheadBall = attackingHome ? receiverPos.x > pBallPos.x + 8.0 : receiverPos.x < pBallPos.x - 8.0;
    if (!aheadBall) return false;
    const lineX = this.getOffsideLineX(attackingHome);
    return attackingHome ? receiverPos.x > lineX + 10.0 : receiverPos.x < lineX - 10.0;
  }

  private evaluateOffsideAtPass(passer: MatchAgent, intended: MatchAgent): void {
    this.offsideFlagActive = false;
    this.offsideFlaggedReceiver = null;
    if (intended.slotRole === P.GK) return;
    if (this.isAgentOffside(passer.isHome, v2(intended.x, intended.y), v2(this.ballX, this.ballY))) {
      this.offsideFlaggedReceiver = intended;
      this.offsideFlagActive = true;
    }
  }

  private triggerVarCheck(reason: VarReason, forHome: boolean, subject: MatchAgent, spot: Vec2, confirmed: boolean): void {
    this.stats.varChecks++;
    this.activeVarReason = reason;
    this.activeVarForHome = forHome;
    this.varTimer = MatchSimulationEngine.VAR_DURATION_SECONDS;
    this.varSubjectAgent = subject;
    this.varSpot = spot;
    this.varPendingConfirmed = confirmed;
    this.ballOwner = null;
    this.ballVx = 0.0;
    this.ballVy = 0.0;
    this.shotInFlight = false;
    this.recordStoppage(0.85);
    this.phase = MatchPhase.VAR_CHECK;
    const subjName = subject ? subject.player.displayName : forHome ? this.homeClubName : this.awayClubName;
    const lbl = reason === VarReason.POSSIBLE_PENALTY ? 'possible penalty' : 'possible red card';
    this.sink.onCommentary?.(`${this.matchMinute}' VAR CHECK: Reviewing ${lbl} (${subjName})...`);
    this.sink.onSound?.(MatchSoundKind.WHISTLE);
    this.sink.onVarStart?.(reason, forHome, subjName);
  }

  private resolveVarCheck(): void {
    const overturned = !this.varPendingConfirmed;
    if (overturned) this.stats.varOverturns++;
    if (this.activeVarReason === VarReason.POSSIBLE_PENALTY) {
      if (this.varPendingConfirmed) {
        this.sink.onCommentary?.(`${this.matchMinute}' VAR: PENALTY CONFIRMED!`);
        this.sink.onVarResolved?.(this.activeVarReason, this.activeVarForHome, 'Penalty confirmed', false);
        this.beginPenaltyDuel(this.activeVarForHome, this.varSubjectAgent);
      } else {
        this.sink.onCommentary?.(`${this.matchMinute}' VAR: NO PENALTY — overturned!`);
        this.sink.onVarResolved?.(this.activeVarReason, this.activeVarForHome, 'No penalty — overturned', true);
        this.beginSetPiece(SetPieceType.FREE_KICK, !this.activeVarForHome, this.varSpot);
      }
    } else {
      const defA = this.varSubjectAgent;
      if (this.varPendingConfirmed && defA) {
        defA.yellowCards = 2;
        defA.sentOff = true;
        if (defA.isHome) this.stats.homeRedCards++;
        else this.stats.awayRedCards++;
        this.sink.onCallout?.(defA.x, defA.y - 36, 'RED CARD!', '#EF4444');
        this.sink.onCommentary?.(`${this.matchMinute}' VAR: RED CARD CONFIRMED! ${defA.player.displayName} is sent off!`);
        this.sink.onVarResolved?.(this.activeVarReason, this.activeVarForHome, 'Red card confirmed', false);
      } else {
        this.sink.onCommentary?.(`${this.matchMinute}' VAR: RED CARD OVERTURNED — yellow card only!`);
        this.sink.onVarResolved?.(this.activeVarReason, this.activeVarForHome, 'Yellow only — overturned', true);
      }
      const W = MatchSimulationEngine.PITCH_WIDTH;
      const GY = MatchSimulationEngine.GOAL_CENTER_Y;
      const inBox =
        defA !== null &&
        (defA.isHome ? this.varSpot.x < 140.0 : this.varSpot.x > W - 140.0) &&
        Math.abs(this.varSpot.y - GY) < 130.0;
      if (inBox) this.beginPenaltyDuel(this.activeVarForHome, null);
      else this.beginSetPiece(SetPieceType.FREE_KICK, this.activeVarForHome, this.varSpot);
    }
  }

  private onFoulCommitted(defender: MatchAgent, fouled: MatchAgent): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const GY = MatchSimulationEngine.GOAL_CENTER_Y;
    if (defender.isHome) this.stats.homeFouls++;
    else this.stats.awayFouls++;
    defender.matchFouls++;
    this.recordStoppage(0.45);
    defender.actionCooldown = 1.35;

    const cardProb = 0.12 + this.refereeStrictness * 0.042;
    if (this.rng.chance(cardProb)) {
      if (defender.yellowCards === 0) {
        defender.yellowCards = 1;
        this.recordStoppage(0.35);
        this.sink.onCallout?.(defender.x, defender.y - 34, 'YELLOW!', '#FACC15');
        this.sink.onCommentary?.(`${this.matchMinute}' Yellow card for ${defender.player.displayName}!`);
      } else if (this.rng.chance(0.14)) {
        if (this.rng.chance(0.60)) {
          this.triggerVarCheck(VarReason.POSSIBLE_RED_CARD, fouled.isHome, defender, v2(fouled.x, fouled.y), this.rng.chance(0.55));
          return;
        }
        defender.yellowCards = 2;
        defender.sentOff = true;
        this.recordStoppage(0.75);
        if (defender.isHome) this.stats.homeRedCards++;
        else this.stats.awayRedCards++;
        this.sink.onCallout?.(defender.x, defender.y - 36, 'RED CARD!', '#EF4444');
        this.sink.onCommentary?.(`${this.matchMinute}' RED CARD! ${defender.player.displayName} is sent off!`);
      }
    }

    const inBox = (defender.isHome ? fouled.x < 140.0 : fouled.x > W - 140.0) && Math.abs(fouled.y - GY) < 130.0;
    if (inBox) {
      if (this.rng.chance(0.52)) {
        this.triggerVarCheck(VarReason.POSSIBLE_PENALTY, fouled.isHome, fouled, v2(fouled.x, fouled.y), this.rng.chance(0.65));
      } else {
        this.beginPenaltyDuel(fouled.isHome, fouled);
      }
    } else {
      this.sink.onSound?.(MatchSoundKind.WHISTLE);
      this.beginSetPiece(SetPieceType.FREE_KICK, fouled.isHome, v2(fouled.x, fouled.y));
    }
  }

  private beginSetPiece(spType: SetPieceType, forHome: boolean, spot: Vec2): void {
    this.flushPendingSubs(true);
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;
    const GY = MatchSimulationEngine.GOAL_CENTER_Y;

    this.phase = MatchPhase.SET_PIECE;
    this.currentSetPiece = spType;
    this.setPieceForHome = forHome;
    this.setPieceSpot = spot;
    this.setPieceTimer =
      spType === SetPieceType.CORNER ? 1.45 : spType === SetPieceType.FREE_KICK ? 1.75 : spType === SetPieceType.THROW_IN ? 1.05 : 0.95;
    this.ballOwner = null;
    this.gkHoldingBall = false;
    this.throwInHoldingBall = false;
    this.throwFlightTimer = 0.0;
    this.throwTargetAgent = null;
    this.ballVx = 0.0;
    this.ballVy = 0.0;
    this.ballHeight = 0.0;
    this.ballVz = 0.0;
    this.ballCurveX = 0.0;
    this.ballCurveY = 0.0;
    this.cornerFlightTimer = 0.0;
    this.cornerBoxAttackers = [];
    this.cornerGkPushed = false;
    this.shotInFlight = false;
    this.recordStoppage(spType === SetPieceType.CORNER ? 0.40 : spType === SetPieceType.FREE_KICK ? 0.35 : 0.22);

    this.setPieceTargets.clear();
    const homeLines = this.computeTeamLines(true, this.homeTactics, forHome);
    const awayLines = this.computeTeamLines(false, this.awayTactics, !forHome);
    for (const a of this.agents) {
      if (a.sentOff) continue;
      if (a.slotRole === P.GK) {
        this.setPieceTargets.set(a, v2(a.isHome ? 38.0 : W - 38.0, GY));
        continue;
      }
      const lines = a.isHome ? homeLines : awayLines;
      const lx = a.slotRole === P.DEF ? lines[0] : a.slotRole === P.MID ? lines[1] : lines[2];
      this.setPieceTargets.set(a, v2(clamp(lx, 118.0, W - 118.0), clamp(lerp(58.0, H - 58.0, a.anchorYRatio), 48.0, H - 48.0)));
    }

    if (spType === SetPieceType.THROW_IN) {
      if (forHome) this.stats.homeThrowIns++;
      else this.stats.awayThrowIns++;
      this.sink.onCallout?.(spot.x, spot.y + (spot.y < 80 ? 22 : -30), 'THROW-IN', '#CBD5E1');
    } else if (spType === SetPieceType.CORNER) {
      if (forHome) this.stats.homeCorners++;
      else this.stats.awayCorners++;
      this.sink.onCallout?.(spot.x + (forHome ? -30 : 30), spot.y + (spot.y < 80 ? 24 : -32), 'CORNER!', '#FDE68A');
      this.sink.onCommentary?.(`${this.formattedClock} Corner kick for ${forHome ? this.homeClubName : this.awayClubName}!`);
    } else if (spType === SetPieceType.FREE_KICK) {
      if (forHome) this.stats.homeFreeKicks++;
      else this.stats.awayFreeKicks++;
      this.sink.onCallout?.(spot.x, spot.y - 34, 'FREE KICK', '#FDE68A');
      this.sink.onCommentary?.(`${this.formattedClock} Free kick awarded to ${forHome ? this.homeClubName : this.awayClubName}!`);
    } else {
      this.sink.onCallout?.(spot.x + (forHome ? 28 : -28), spot.y - 32, 'GOAL KICK', '#CBD5E1');
    }

    const spotOwnX = forHome ? spot.x : W - spot.x;
    const deepDefFk = spType === SetPieceType.FREE_KICK && spotOwnX < 280.0;
    const oppGoalPos = v2(forHome ? W - 18.0 : 18.0, GY);
    const distToOppGoal = dist(spot.x, spot.y, oppGoalPos.x, oppGoalPos.y);
    const tac = forHome ? this.homeTactics : this.awayTactics;
    const oppTac = forHome ? this.awayTactics : this.homeTactics;
    const scoreDiff = forHome ? this.stats.homeGoals - this.stats.awayGoals : this.stats.awayGoals - this.stats.homeGoals;
    const gkTakesFk = deepDefFk && this.shouldGkTakeOwnHalfFk(forHome, spotOwnX);

    this.setPieceTaker = null;
    if (spType === SetPieceType.GOAL_KICK || gkTakesFk) {
      this.setPieceTaker = this.agents.find((a) => !a.sentOff && a.isHome === forHome && a.slotRole === P.GK) ?? null;
    } else if (spType === SetPieceType.CORNER) {
      const isLeft = forHome ? spot.y < H * 0.5 : spot.y >= H * 0.5;
      this.setPieceTaker = this.resolveRoleAgent(forHome, isLeft ? 'corner_left' : 'corner_right');
    } else if (spType === SetPieceType.FREE_KICK) {
      if (deepDefFk) {
        const prim = this.resolveRoleAgent(forHome, 'own_fk_primary');
        const sec = this.resolveRoleAgent(forHome, 'own_fk_secondary');
        if (prim && !prim.sentOff && prim.stamina >= 42.0 && dist(prim.x, prim.y, spot.x, spot.y) <= 320.0) {
          this.setPieceTaker = prim;
        } else if (sec && !sec.sentOff) {
          this.setPieceTaker = sec;
        } else {
          this.setPieceTaker = prim;
        }
      } else if (distToOppGoal < 320.0) {
        this.setPieceTaker = this.resolveRoleAgent(forHome, 'fk_short');
      } else {
        this.setPieceTaker = this.resolveRoleAgent(forHome, 'fk_long');
      }
    } else {
      this.setPieceTaker = this.findNearestOutfield(forHome, spot, null);
    }

    if (this.setPieceTaker) {
      if (spType === SetPieceType.THROW_IN) {
        const outY = spot.y < H * 0.5 ? MatchSimulationEngine.PLAY_MARGIN_Y + 3.0 : H - MatchSimulationEngine.PLAY_MARGIN_Y + 2.0;
        this.setPieceTargets.set(this.setPieceTaker, v2(clamp(spot.x, 48.0, W - 48.0), outY));
      } else if (spType === SetPieceType.CORNER) {
        const cNear = spot.y < H * 0.5 ? -1.0 : 1.0;
        this.setPieceTargets.set(this.setPieceTaker, this.clampToPitch(spot.x + (forHome ? 4.0 : -4.0), spot.y + cNear * 6.0));
      } else {
        this.setPieceTargets.set(this.setPieceTaker, this.clampToPitch(spot.x + (forHome ? -10.0 : 10.0), spot.y));
      }
    }

    const dirS = forHome ? 1.0 : -1.0;
    const attTeam = this.agents.filter((a) => !a.sentOff && a.slotRole !== P.GK && a.isHome === forHome && a !== this.setPieceTaker);
    const defTeam = this.agents.filter((a) => !a.sentOff && a.slotRole !== P.GK && a.isHome !== forHome);

    if (spType === SetPieceType.THROW_IN) {
      const inDir = spot.y < H * 0.5 ? 1.0 : -1.0;
      attTeam.sort((x, y) => dist2(x.x, x.y, spot.x, spot.y) - dist2(y.x, y.y, spot.x, spot.y));
      if (attTeam.length >= 1) this.setPieceTargets.set(attTeam[0], this.clampToPitch(spot.x + 54.0 * dirS, spot.y + inDir * 42.0));
      if (attTeam.length >= 2) this.setPieceTargets.set(attTeam[1], this.clampToPitch(spot.x + 148.0 * dirS, spot.y + inDir * 26.0));
      if (attTeam.length >= 3) this.setPieceTargets.set(attTeam[2], this.clampToPitch(spot.x - 42.0 * dirS, spot.y + inDir * 124.0));
      defTeam.sort((x, y) => dist2(x.x, x.y, spot.x, spot.y) - dist2(y.x, y.y, spot.x, spot.y));
      for (let di = 0; di < Math.min(defTeam.length, 3); di++) {
        if (di < attTeam.length) {
          const lanePt = this.setPieceTargets.get(attTeam[di])!;
          this.setPieceTargets.set(defTeam[di], this.clampToPitch(lanePt.x + 22.0 * dirS, lanePt.y + inDir * 12.0));
        }
      }
    } else if (spType === SetPieceType.FREE_KICK) {
      const attPush = tac.attackLine === LineInstruction.PUSH_FORWARD ? 18.0 : tac.attackLine === LineInstruction.DROP_DEEP ? -18.0 : 0.0;
      const midPush = tac.midfieldLine === LineInstruction.PUSH_FORWARD ? 18.0 : tac.midfieldLine === LineInstruction.DROP_DEEP ? -18.0 : 0.0;
      const defPush = tac.defenseLine === LineInstruction.PUSH_FORWARD ? 20.0 : tac.defenseLine === LineInstruction.DROP_DEEP ? -20.0 : 0.0;
      const mentShift = lerp(-26.0, 28.0, tac.mentality / 100.0);

      if (deepDefFk) {
        for (const a of attTeam) {
          const pushUp = a.slotRole === P.DEF ? 70.0 + defPush : a.slotRole === P.MID ? 115.0 + midPush : 150.0 + attPush;
          const tx = forHome
            ? Math.max(a.x + pushUp + mentShift * 0.5, spot.x + (a.slotRole === P.DEF ? 48.0 : 142.0))
            : Math.min(a.x - pushUp - mentShift * 0.5, spot.x - (a.slotRole === P.DEF ? 48.0 : 142.0));
          this.setPieceTargets.set(a, this.clampToPitch(tx, lerp(58.0, H - 58.0, a.anchorYRatio)));
        }
      } else if (spotOwnX <= 620.0) {
        for (const a of attTeam) {
          const baseOff = a.slotRole === P.DEF ? -68.0 + defPush : a.slotRole === P.MID ? 96.0 + midPush : 190.0 + attPush;
          this.setPieceTargets.set(a, this.clampToPitch(spot.x + (baseOff + mentShift * 0.6) * dirS, lerp(62.0, H - 62.0, a.anchorYRatio)));
        }
        for (const a of defTeam) {
          const defOff = a.slotRole === P.DEF ? 195.0 : a.slotRole === P.MID ? 112.0 : 72.0;
          this.setPieceTargets.set(a, this.clampToPitch(spot.x + defOff * dirS, lerp(68.0, H - 68.0, a.anchorYRatio)));
        }
      } else {
        const boxSlots: Vec2[] = [
          v2(forHome ? W - 66.0 : 66.0, GY - 58.0),
          v2(forHome ? W - 84.0 : 84.0, GY - 4.0),
          v2(forHome ? W - 64.0 : 64.0, GY + 56.0),
          v2(forHome ? W - 148.0 : 148.0, GY + (spot.y < GY ? 22.0 : -22.0)),
        ];
        const boxCount = tac.mentality < 38 || scoreDiff > 0 ? 2 : tac.mentality > 70 || scoreDiff < 0 ? 4 : 3;
        attTeam.sort((x, y) => (x.slotRole !== y.slotRole ? y.slotRole - x.slotRole : y.player.physical - x.player.physical));
        for (let i = 0; i < attTeam.length; i++) {
          const a = attTeam[i];
          if (i < Math.min(boxCount, 3)) this.setPieceTargets.set(a, this.clampToPitch(boxSlots[i].x, boxSlots[i].y));
          else if (i === Math.min(boxCount, 3)) this.setPieceTargets.set(a, this.clampToPitch(boxSlots[3].x, boxSlots[3].y));
          else {
            this.setPieceTargets.set(
              a,
              this.clampToPitch(W * 0.5 + (tac.mentality > 65 ? 40.0 : -50.0) * dirS, lerp(145.0, H - 145.0, a.anchorYRatio))
            );
          }
        }
        for (const a of defTeam) {
          const tx = a.slotRole === P.DEF ? (forHome ? W - 86.0 : 86.0) : a.slotRole === P.MID ? (forHome ? W - 160.0 : 160.0) : W * 0.5 + 32.0 * dirS;
          this.setPieceTargets.set(a, this.clampToPitch(tx, lerp(78.0, H - 78.0, a.anchorYRatio)));
        }
      }

      const wallSet = new Set<MatchAgent>();
      if (distToOppGoal < 340.0) {
        const toGoal = vNorm(oppGoalPos.x - spot.x, oppGoalPos.y - spot.y);
        const perpX = -toGoal.y;
        const perpY = toGoal.x;
        defTeam.sort((x, y) => dist2(x.x, x.y, spot.x, spot.y) - dist2(y.x, y.y, spot.x, spot.y));
        for (let i = 0; i < Math.min(2, defTeam.length); i++) {
          wallSet.add(defTeam[i]);
          const off = i === 0 ? -12.0 : 12.0;
          this.setPieceTargets.set(defTeam[i], this.clampToPitch(spot.x + toGoal.x * 64.0 + perpX * off, spot.y + toGoal.y * 64.0 + perpY * off));
        }
      }
      for (const d of defTeam) {
        if (wallSet.has(d)) continue;
        const tgt = this.setPieceTargets.get(d)!;
        const awX = tgt.x - spot.x;
        const awY = tgt.y - spot.y;
        const awL = Math.hypot(awX, awY);
        if (awL < 74.0) {
          const dir = awL > 1.0 ? vNorm(awX, awY) : v2(dirS, 0.0);
          this.setPieceTargets.set(d, this.clampToPitch(spot.x + dir.x * 78.0, spot.y + dir.y * 78.0));
        }
      }
    } else if (spType === SetPieceType.CORNER) {
      const nearSign = spot.y < H * 0.5 ? -1.0 : 1.0;
      const boxNear = v2(forHome ? W - 66.0 : 66.0, GY + nearSign * 56.0);
      const boxSpot = v2(forHome ? W - 102.0 : 102.0, GY - nearSign * 4.0);
      const boxFar = v2(forHome ? W - 70.0 : 70.0, GY - nearSign * 60.0);
      const boxBack = v2(forHome ? W - 118.0 : 118.0, GY + nearSign * 28.0);
      const boxEdge = v2(forHome ? W - 158.0 : 158.0, GY + nearSign * 18.0);
      const restDefX = W * 0.5 - 38.0 * dirS;

      let boxCount = 3;
      if (tac.mentality < 38 || (scoreDiff > 0 && this.matchMinute >= 70)) boxCount = 2;
      else if (tac.mentality > 70 || (scoreDiff < 0 && this.matchMinute >= 65)) boxCount = 4;
      if (tac.attackLine === LineInstruction.PUSH_FORWARD && boxCount < 4) boxCount++;
      boxCount = clamp(boxCount, 2, Math.min(4, attTeam.length));

      attTeam.sort((x, y) => (x.slotRole !== y.slotRole ? y.slotRole - x.slotRole : y.player.physical - x.player.physical));
      const attackZones = [boxNear, boxSpot, boxFar, boxBack];
      const boxAttackers: MatchAgent[] = [];
      for (let i = 0; i < attTeam.length; i++) {
        const a = attTeam[i];
        if (i < boxCount) {
          this.setPieceTargets.set(a, this.clampToPitch(attackZones[i].x, attackZones[i].y));
          boxAttackers.push(a);
        } else if (i === boxCount) {
          this.setPieceTargets.set(a, this.clampToPitch(boxEdge.x, boxEdge.y));
        } else {
          this.setPieceTargets.set(
            a,
            this.clampToPitch(restDefX, lerp(165.0, H - 165.0, (i - boxCount) / Math.max(1.0, attTeam.length - boxCount)))
          );
        }
      }
      this.cornerBoxAttackers = [...boxAttackers];

      for (const a of this.agents) {
        if (!a.sentOff && a.isHome !== forHome && a.slotRole === P.GK) {
          this.setPieceTargets.set(a, v2(forHome ? W - 42.0 : 42.0, GY + nearSign * 10.0));
          break;
        }
      }

      if (this.matchMinute >= 85 && scoreDiff < 0) {
        for (const a of this.agents) {
          if (!a.sentOff && a.isHome === forHome && a.slotRole === P.GK) {
            this.setPieceTargets.set(a, this.clampToPitch(boxSpot.x + 12.0 * dirS, boxSpot.y - nearSign * 16.0));
            this.cornerGkPushed = true;
            this.cornerBoxAttackers.push(a);
            this.sink.onCommentary?.(`${this.formattedClock} Keeper ${surname(a.player.displayName)} comes up into the box!`);
            break;
          }
        }
      }

      if (oppTac.marking === MarkingStyle.MAN_MARKING && boxAttackers.length > 0) {
        const prioAtt = [...boxAttackers].sort((x, y) => y.player.overall + y.player.physical - (x.player.overall + x.player.physical));
        for (let di = 0; di < defTeam.length; di++) {
          const d = defTeam[di];
          if (di < prioAtt.length) {
            const atPos = this.setPieceTargets.get(prioAtt[di])!;
            this.setPieceTargets.set(d, this.clampToPitch(atPos.x + 15.0 * dirS, atPos.y + nearSign * 4.0));
          } else if (di === prioAtt.length) {
            this.setPieceTargets.set(d, this.clampToPitch(forHome ? W - 52.0 : 52.0, GY + nearSign * 44.0));
          } else {
            this.setPieceTargets.set(d, this.clampToPitch(forHome ? W - 148.0 : 148.0, GY + (di % 2 === 0 ? -42.0 : 42.0)));
          }
        }
      } else {
        const zonalPts: Vec2[] = [
          v2(forHome ? W - 52.0 : 52.0, GY + nearSign * 48.0),
          v2(forHome ? W - 64.0 : 64.0, GY),
          v2(forHome ? W - 54.0 : 54.0, GY - nearSign * 50.0),
          v2(forHome ? W - 106.0 : 106.0, GY + nearSign * 22.0),
          v2(forHome ? W - 122.0 : 122.0, GY - nearSign * 34.0),
        ];
        for (let di = 0; di < defTeam.length; di++) {
          const pt = zonalPts[di % zonalPts.length];
          this.setPieceTargets.set(defTeam[di], this.clampToPitch(pt.x, pt.y));
        }
      }
    }
  }

  private executeSetPiece(): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;
    const GY = MatchSimulationEngine.GOAL_CENTER_Y;
    const GW = MatchSimulationEngine.GOAL_HALF_WIDTH;

    let taker = this.setPieceTaker;
    if (!taker) taker = this.agents.find((a) => !a.sentOff && a.isHome === this.setPieceForHome) ?? null;
    if (!taker) {
      this.phase = this.halfTimeTriggered ? MatchPhase.SECOND_HALF : MatchPhase.FIRST_HALF;
      this.currentSetPiece = SetPieceType.NONE;
      return;
    }

    const forHome = this.setPieceForHome;
    const tactics = forHome ? this.homeTactics : this.awayTactics;
    this.phase = this.halfTimeTriggered ? MatchPhase.SECOND_HALF : MatchPhase.FIRST_HALF;
    const spType = this.currentSetPiece;
    this.currentSetPiece = SetPieceType.NONE;

    if (spType === SetPieceType.THROW_IN) {
      this.throwInHoldingBall = false;
      this.throwInTaker = taker;
      this.throwInImmuneTimer = 0.65;
      const dirS = forHome ? 1.0 : -1.0;
      const inDir = this.setPieceSpot.y < H * 0.5 ? 1.0 : -1.0;
      const spotOwnX = forHome ? this.setPieceSpot.x : W - this.setPieceSpot.x;
      const laneShort = this.clampBall(this.setPieceSpot.x + 54.0 * dirS, this.setPieceSpot.y + inDir * 46.0);
      const laneLine = this.clampBall(this.setPieceSpot.x + 148.0 * dirS, this.setPieceSpot.y + inDir * 28.0);
      const laneRecycle = this.clampBall(this.setPieceSpot.x - 46.0 * dirS, this.setPieceSpot.y + inDir * 116.0);
      const throwMates = this.agents.filter((a) => !a.sentOff && a.isHome === forHome && a !== taker && a.slotRole !== P.GK);

      let targetPt = laneShort;
      let chosenMate: MatchAgent | null = null;
      let isLongThrow = false;
      const rollTh = this.rng.nextRange(0.0, 1.0);

      if (spotOwnX > 710.0 && (taker.player.physical >= 70 || tactics.style === PlayStyle.LONG_BALL || tactics.mentality >= 72) && rollTh < 0.45) {
        isLongThrow = true;
        targetPt = v2(forHome ? W - 92.0 : 92.0, GY + inDir * 24.0);
        if (throwMates.length > 0) {
          throwMates.sort((x, y) => y.player.physical - x.player.physical);
          chosenMate = throwMates[0];
          targetPt = this.clampBall(lerp(chosenMate.x, targetPt.x, 0.55), lerp(chosenMate.y, targetPt.y, 0.55));
        }
      } else {
        if (tactics.style === PlayStyle.PASSING_GAME || tactics.tempo < 45) {
          targetPt = rollTh < 0.65 ? laneShort : laneRecycle;
        } else if (tactics.style === PlayStyle.LONG_BALL || tactics.style === PlayStyle.WING_PLAY || tactics.mentality >= 70) {
          targetPt = rollTh < 0.68 ? laneLine : laneShort;
        } else {
          targetPt = rollTh < 0.48 ? laneShort : rollTh < 0.80 ? laneLine : laneRecycle;
        }
        if (throwMates.length > 0) {
          throwMates.sort((x, y) => dist2(x.x, x.y, targetPt.x, targetPt.y) - dist2(y.x, y.y, targetPt.x, targetPt.y));
          chosenMate = throwMates[0];
          targetPt = this.clampBall(lerp(chosenMate.x, targetPt.x, 0.25), lerp(chosenMate.y, targetPt.y, 0.25));
        }
      }

      const releaseY =
        this.setPieceSpot.y < H * 0.5 ? MatchSimulationEngine.PLAY_MARGIN_Y + 4.0 : H - MatchSimulationEngine.PLAY_MARGIN_Y - 4.0;
      this.ballX = clamp(taker.x, 48.0, W - 48.0);
      this.ballY = releaseY;
      const throwDist = Math.max(24.0, dist(this.ballX, this.ballY, targetPt.x, targetPt.y));
      const vzTh = isLongThrow ? 112.0 : clamp(48.0 + throwDist * 0.24, 54.0, 98.0);
      const flightT = Math.max(0.32, (2.0 * vzTh) / MatchSimulationEngine.BALL_GRAVITY);
      const spdTh = clamp((throwDist / flightT) * 1.12, 130.0, 345.0);
      const nDir = vNorm(targetPt.x - this.ballX, targetPt.y - this.ballY);
      const dirTh = vRot(nDir.x, nDir.y, this.rng.nextRange(-0.04, 0.04));

      this.ballOwner = null;
      this.shotInFlight = false;
      this.ballHeight = 16.0;
      this.ballVz = vzTh;
      this.ballVx = dirTh.x * spdTh;
      this.ballVy = dirTh.y * spdTh;
      this.ballCurveX = 0.0;
      this.ballCurveY = 0.0;
      this.lastPasser = taker;
      this.lastTouchAgent = taker;
      this.lastTouchHome = forHome;
      this.offsideFlagActive = false;
      this.offsideFlaggedReceiver = null;
      if (forHome) this.stats.homePasses++;
      else this.stats.awayPasses++;
      taker.matchPasses++;
      taker.actionCooldown = 0.85;
      taker.kickAnimTimer = 0.24;
      taker.dribbleTime = 0.0;
      this.throwTargetAgent = chosenMate;
      this.throwDropZone = targetPt;
      this.throwFlightTimer = flightT + 0.30;
      if (isLongThrow) {
        this.sink.onCallout?.(taker.x, taker.y + inDir * 26.0, 'LONG THROW!', '#93C5FD');
        this.sink.onCommentary?.(`${this.formattedClock} ${taker.player.displayName} hurls a long throw into the box!`);
      }
      this.sink.onSound?.(MatchSoundKind.PASS);
    } else if (spType === SetPieceType.CORNER) {
      const pasQ = clamp(effectiveStat(taker, taker.player.passing) / 100.0, 0.4, 1.0);
      const scatterC = lerp(0.09, 0.03, pasQ);
      const nearS = this.setPieceSpot.y < H * 0.5 ? -1.0 : 1.0;
      const dirS = forHome ? 1.0 : -1.0;
      const cRoll = this.rng.nextRange(0.0, 1.0);
      if ((tactics.style === PlayStyle.PASSING_GAME && cRoll < 0.28) || (tactics.tempo <= 38 && cRoll < 0.24)) {
        const edgeTm = this.findNearestOutfield(forHome, v2(forHome ? W - 156.0 : 156.0, GY), taker);
        if (edgeTm) {
          this.cornerFlightTimer = 0.0;
          this.ballCurveX = 0.0;
          this.ballCurveY = 0.0;
          this.playGroundPass(taker, edgeTm, scatterC * 0.6, 'SHORT CK');
          this.sink.onCommentary?.(`${this.formattedClock} ${taker.player.displayName} plays the corner short to ${surname(edgeTm.player.displayName)}.`);
          return;
        }
      }

      let chosenTarget: MatchAgent | null = null;
      let bestScore = -999.0;
      for (const ba of this.cornerBoxAttackers) {
        if (ba.sentOff) continue;
        let sc = effectiveStat(ba, ba.player.physical) * 0.55 + effectiveStat(ba, ba.player.shooting) * 0.35 + this.rng.nextRange(-10.0, 14.0);
        if (ba.roleStyle === RS.TARGET_MAN) sc += 14.0;
        else if (ba.roleStyle === RS.POACHER || ba.roleStyle === RS.STOPPER) sc += 8.0;
        if (ba.slotRole === P.GK) sc += 10.0;
        if (sc > bestScore) {
          bestScore = sc;
          chosenTarget = ba;
        }
      }

      let aim: Vec2;
      if (chosenTarget) {
        aim = v2(chosenTarget.x + 14.0 * dirS, chosenTarget.y + this.rng.nextRange(-12.0, 12.0));
      } else {
        const aimY = cRoll < 0.35 ? GY + nearS * 44.0 : cRoll < 0.72 ? GY : GY - nearS * 46.0;
        aim = v2(forHome ? W - 82.0 : 82.0, aimY);
      }
      const minAx = forHome ? W - 122.0 : 54.0;
      const maxAx = forHome ? W - 54.0 : 122.0;
      aim = v2(clamp(aim.x, minAx, maxAx), clamp(aim.y, GY - 66.0, GY + 66.0));

      let kindLbl: string;
      let apex: number;
      let curveX: number;
      if (tactics.tempo >= 68 || (tactics.style === PlayStyle.WING_PLAY && cRoll < 0.50)) {
        kindLbl = 'DRIVEN CK';
        apex = 96.0;
        curveX = dirS * 32.0;
      } else if (cRoll < 0.52) {
        kindLbl = 'INSWINGER';
        apex = 122.0;
        curveX = dirS * 54.0;
      } else {
        kindLbl = 'OUTSWINGER';
        apex = 126.0;
        curveX = -dirS * 44.0;
      }

      const flightT = Math.max(0.48, (2.0 * apex) / MatchSimulationEngine.BALL_GRAVITY);
      const launchAimX = aim.x - 0.5 * curveX * flightT * flightT * 0.65;
      this.ballX = this.setPieceSpot.x;
      this.ballY = this.setPieceSpot.y;
      const nDir = vNorm(launchAimX - this.ballX, aim.y - this.ballY);
      const dirC = vRot(nDir.x, nDir.y, this.rng.nextRange(-scatterC, scatterC));
      const distC = dist(this.ballX, this.ballY, launchAimX, aim.y);
      const spdC = clamp((distC / flightT) * 1.18, 220.0, 520.0);

      this.ballOwner = null;
      this.shotInFlight = false;
      this.ballHeight = 2.0;
      this.ballVz = apex;
      this.ballVx = dirC.x * spdC;
      this.ballVy = dirC.y * spdC;
      this.ballCurveX = curveX;
      this.ballCurveY = 0.0;
      this.lastPasser = taker;
      this.lastTouchAgent = taker;
      this.lastTouchHome = forHome;
      this.offsideFlagActive = false;
      this.offsideFlaggedReceiver = null;
      taker.actionCooldown = 1.05;
      taker.kickAnimTimer = 0.30;
      taker.dribbleTime = 0.0;
      if (forHome) { this.stats.homePasses++; this.stats.homeLongBalls++; }
      else { this.stats.awayPasses++; this.stats.awayLongBalls++; }
      taker.matchPasses++;

      this.cornerFlightTimer = flightT + 0.55;
      this.cornerDropZone = aim;
      this.cornerAttackingHome = forHome;
      this.cornerTakerAgent = taker;
      this.cornerTargetAgent = chosenTarget;
      this.sink.onCallout?.(this.setPieceSpot.x - 28.0 * dirS, this.setPieceSpot.y - nearS * 24.0, kindLbl, '#93C5FD');
      this.sink.onSound?.(MatchSoundKind.LONG_KICK);
      this.sink.onCommentary?.(`${this.formattedClock} ${taker.player.displayName} whips in the corner (${kindLbl.toLowerCase()})!`);
    } else if (spType === SetPieceType.FREE_KICK) {
      const oppGoal = v2(forHome ? W - 18.0 : 18.0, GY);
      const d = dist(this.setPieceSpot.x, this.setPieceSpot.y, oppGoal.x, oppGoal.y);
      const dirS = forHome ? 1.0 : -1.0;
      const mates = this.agents.filter((a) => !a.sentOff && a.isHome === forHome && a !== taker);

      if (d < 320.0) {
        let shoPref = taker.player.shooting >= taker.player.passing ? 0.78 : 0.56;
        if (tactics.style === PlayStyle.SHOOT_ON_SIGHT) shoPref += 0.14;
        else if (tactics.style === PlayStyle.PASSING_GAME) shoPref -= 0.16;
        if (this.rng.chance(clamp(shoPref, 0.30, 0.90))) {
          this.takeShot(taker, v2(oppGoal.x, GY + this.rng.nextRange(-GW * 0.92, GW * 0.92)), 1.08, false);
          this.ballVz = 98.0;
          this.sink.onCommentary?.(`${this.formattedClock} ${taker.player.displayName} strikes directly from the free kick!`);
        } else if (this.rng.chance(0.55)) {
          const boxAim = v2(forHome ? W - 78.0 : 78.0, GY + this.rng.nextRange(-46.0, 46.0));
          this.launchLoftedBall(taker, boxAim, 0.07, 128.0, 'CLIPPED FK');
          this.sink.onCommentary?.(`${this.formattedClock} ${taker.player.displayName} clips the free kick into the box!`);
        } else {
          const lay = this.findNearestOutfield(forHome, this.setPieceSpot, taker);
          if (lay) this.playGroundPass(taker, lay, 0.04, 'SHORT FK');
          else this.takeShot(taker, v2(oppGoal.x, GY + this.rng.nextRange(-GW * 0.9, GW * 0.9)), 1.08, false);
        }
      } else {
        let roll = this.rng.nextRange(0.0, 1.0);
        if (tactics.style === PlayStyle.PASSING_GAME) roll -= 0.14;
        else if (tactics.style === PlayStyle.LONG_BALL) roll += 0.25;

        let gkM: MatchAgent | null = null;
        let nearM: MatchAgent | null = null;
        let wideM: MatchAgent | null = null;
        let fwdM: MatchAgent | null = null;
        let nearD = 99999.0;
        let wideD = 99999.0;
        let fwdX = -99999.0;
        for (const m of mates) {
          if (m.slotRole === P.GK) { gkM = m; continue; }
          const md = dist(m.x, m.y, this.setPieceSpot.x, this.setPieceSpot.y);
          if (md < nearD) { nearD = md; nearM = m; }
          if (Math.abs(m.y - this.setPieceSpot.y) > 95.0 && md < wideD) { wideD = md; wideM = m; }
          const fx = (m.x - this.setPieceSpot.x) * dirS;
          if ((m.slotRole === P.ATT || fx > 120.0) && fx > fwdX) { fwdX = fx; fwdM = m; }
        }
        if (roll < 0.42 && nearM) {
          this.playGroundPass(taker, nearM, 0.04, 'SHORT FK');
          this.sink.onCommentary?.(`${this.formattedClock} ${taker.player.displayName} takes it short to ${surname(nearM.player.displayName)}.`);
        } else if (roll < 0.62 && gkM && taker !== gkM && dist(taker.x, taker.y, gkM.x, gkM.y) < 340.0) {
          this.stats.defToGkPasses++;
          this.playGroundPass(taker, gkM, 0.03, 'BACK PASS');
          this.sink.onCommentary?.(`${this.formattedClock} ${taker.player.displayName} resets back to the keeper.`);
        } else if (roll < 0.80 && wideM) {
          this.playGroundPass(taker, wideM, 0.05, 'WIDE FK');
          this.sink.onCommentary?.(`${this.formattedClock} ${taker.player.displayName} spreads the free kick wide!`);
        } else if (fwdM) {
          const cb = this.clampBall(fwdM.x + 45.0 * dirS, fwdM.y);
          this.launchLoftedBall(taker, cb, 0.08, 132.0, 'LONG FK');
          this.sink.onCommentary?.(`${this.formattedClock} ${taker.player.displayName} picks out ${surname(fwdM.player.displayName)} long!`);
        } else if (nearM) {
          this.playGroundPass(taker, nearM, 0.04, 'SHORT FK');
        }
      }
    } else if (spType === SetPieceType.GOAL_KICK) {
      const ks = this.getTeamKeeperStyle(forHome);
      const isLb = tactics.style === PlayStyle.LONG_BALL;
      const lc =
        ks === KS.SHOT_STOPPER
          ? isLb ? 0.62 : 0.34
          : ks === KS.BALL_PLAYING
            ? isLb ? 0.18 : 0.04
            : isLb ? 0.38 : 0.10;
      this.passToBestTeammate(taker, tactics, 1.0, this.rng.chance(lc));
    }
  }

  private playGroundPass(passer: MatchAgent, receiver: MatchAgent, scatter: number, callout: string): void {
    const aim = this.clampBall(receiver.x + receiver.vx * 0.22, receiver.y + receiver.vy * 0.22);
    const nDir = vNorm(aim.x - passer.x, aim.y - passer.y);
    const dir = vRot(nDir.x, nDir.y, this.rng.nextRange(-scatter, scatter));
    const d = dist(passer.x, passer.y, aim.x, aim.y);
    this.ballOwner = null;
    this.shotInFlight = false;
    this.ballHeight = 0.0;
    this.ballVz = 0.0;
    const spd = clamp(330.0 + d * 0.72, 340.0, 560.0);
    this.ballVx = dir.x * spd;
    this.ballVy = dir.y * spd;
    this.lastPasser = passer;
    this.lastTouchAgent = passer;
    this.lastTouchHome = passer.isHome;
    passer.actionCooldown = 0.45;
    passer.kickAnimTimer = 0.22;
    passer.dribbleTime = 0.0;
    if (passer.isHome) this.stats.homePasses++;
    else this.stats.awayPasses++;
    passer.matchPasses++;
    if (callout) this.sink.onCallout?.(passer.x, passer.y - 34, callout, '#A7F3D0');
    this.sink.onSound?.(MatchSoundKind.PASS);
  }

  private beginPenaltyDuel(attHome: boolean, shooterHint: MatchAgent | null): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const GY = MatchSimulationEngine.GOAL_CENTER_Y;
    if (attHome) this.stats.homePenalties++;
    else this.stats.awayPenalties++;
    this.penaltyAttHome = attHome;
    this.penaltyTimer = MatchSimulationEngine.PENALTY_DECISION_SECONDS;
    this.penaltyAimChoice = -1;
    this.penaltyStyleChoice = PenaltyStyle.PLACED;
    this.penaltyDiveChoice = -1;

    let shooter = this.resolveRoleAgent(attHome, 'penalty');
    if (!shooter || shooter.slotRole === P.GK) {
      shooter = shooterHint && !shooterHint.sentOff && shooterHint.slotRole !== P.GK ? shooterHint : null;
    }
    this.penaltyShooter = shooter;
    this.penaltyGk =
      this.agents.find((a) => !a.sentOff && a.isHome !== attHome && a.slotRole === P.GK) ??
      this.agents.find((a) => !a.sentOff && a.isHome !== attHome) ??
      null;

    const spotX = attHome ? W - 102.0 : 102.0;
    this.ballOwner = null;
    this.gkHoldingBall = false;
    this.ballVx = 0.0;
    this.ballVy = 0.0;
    this.ballHeight = 0.0;
    this.ballVz = 0.0;
    this.ballX = spotX;
    this.ballY = GY;
    if (this.penaltyShooter) {
      this.penaltyShooter.x = spotX + (attHome ? -18.0 : 18.0);
      this.penaltyShooter.y = GY;
    }
    if (this.penaltyGk) {
      this.penaltyGk.x = attHome ? W - 28.0 : 28.0;
      this.penaltyGk.y = GY;
    }
    for (const a of this.agents) {
      if (a.sentOff || a === this.penaltyShooter || a === this.penaltyGk) continue;
      a.x = attHome ? Math.min(a.x, W - 175.0) : Math.max(a.x, 175.0);
    }

    this.phase = MatchPhase.PENALTY_DUEL;
    this.recordStoppage(0.85);
    this.sink.onCallout?.(spotX, GY - 38, 'PENALTY!', '#FACC15');
    this.sink.onCommentary?.(`${this.matchMinute}' PENALTY awarded to ${attHome ? this.homeClubName : this.awayClubName}!`);
    this.sink.onPenaltyStart?.(
      attHome,
      this.penaltyShooter ? this.agents.indexOf(this.penaltyShooter) : -1,
      this.penaltyGk ? this.agents.indexOf(this.penaltyGk) : -1
    );
  }

  private resolvePenaltyDuel(): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const GY = MatchSimulationEngine.GOAL_CENTER_Y;
    const GW = MatchSimulationEngine.GOAL_HALF_WIDTH;

    let aim = this.penaltyAimChoice >= 0 ? this.penaltyAimChoice : this.rng.nextInt(0, 6);
    const style = this.penaltyAimChoice >= 0 ? this.penaltyStyleChoice : PenaltyStyle.PLACED;
    if (style === PenaltyStyle.PANENKA) aim = PenaltyZone.TOP_CENTER;
    const dive = this.penaltyDiveChoice >= 0 ? this.penaltyDiveChoice : this.rng.nextInt(0, 6);

    const aimCol = aim % 3;
    const aimTop = aim < 3;
    const diveCol = dive % 3;

    const goalX = this.penaltyAttHome ? W - 8.0 : 8.0;
    const targetY = aimCol === 0 ? GY - GW * 0.72 : aimCol === 2 ? GY + GW * 0.72 : GY;
    const diveY = diveCol === 0 ? GY - GW * 0.70 : diveCol === 2 ? GY + GW * 0.70 : GY;
    if (this.penaltyGk) {
      this.penaltyGk.x = this.penaltyAttHome ? W - 28.0 : 28.0;
      this.penaltyGk.y = diveY;
    }

    let sho = this.penaltyShooter ? effectiveStat(this.penaltyShooter, this.penaltyShooter.player.shooting) : 70.0;
    if (this.isAgentCaptain(this.penaltyShooter)) sho += 3.5;
    const gkRef = this.penaltyGk ? effectiveStat(this.penaltyGk, this.penaltyGk.player.gkReflexes) : 68.0;
    const gkDiv = this.penaltyGk ? effectiveStat(this.penaltyGk, this.penaltyGk.player.gkDiving) : 68.0;
    const gkHan = this.penaltyGk ? effectiveStat(this.penaltyGk, this.penaltyGk.player.gkHandling) : 68.0;
    const gkScore = gkRef * 0.45 + gkDiv * 0.35 + gkHan * 0.20;

    if (this.penaltyAttHome) this.stats.homeShots++;
    else this.stats.awayShots++;
    if (this.penaltyShooter) this.penaltyShooter.matchShots++;

    let missProb = lerp(0.09, 0.03, clamp(sho / 100.0, 0.0, 1.0));
    if (style === PenaltyStyle.POWER) missProb += 0.075 + (aimTop ? 0.03 : 0.0);
    else if (style === PenaltyStyle.PANENKA) missProb = 0.05;
    else if (aimTop) missProb += 0.02;

    if (this.rng.chance(missProb)) {
      const isBar = aimTop && this.rng.chance(0.55);
      const outTag = isBar ? 'CROSSBAR' : 'WIDE';
      this.sink.onPenaltyResolved?.(aim, style, dive, outTag);
      this.sink.onCallout?.(goalX + (this.penaltyAttHome ? -48.0 : 48.0), targetY, isBar ? 'CROSSBAR!' : 'WIDE!', isBar ? '#FBBF24' : '#E2E8F0');
      this.sink.onCommentary?.(`${this.matchMinute}' ${isBar ? 'Penalty rattles the crossbar!' : 'Penalty blasted wide!'}`);
      this.sink.onSound?.(isBar ? MatchSoundKind.POST_CLANG : MatchSoundKind.WIDE_MISS);
      this.phase = this.halfTimeTriggered ? MatchPhase.SECOND_HALF : MatchPhase.FIRST_HALF;
      if (this.penaltyGk) {
        this.setGkHoldInHands(this.penaltyGk);
        this.penaltyGk.actionCooldown = 0.25;
      }
      return;
    }

    let saveProb = 0.0;
    if (style === PenaltyStyle.PANENKA) {
      saveProb = diveCol === 1 ? 0.92 : 0.0;
    } else if (aim === dive) {
      const baseSv = style === PenaltyStyle.POWER ? 0.48 : 0.78;
      saveProb = clamp(baseSv + (gkScore - sho) * 0.007, 0.30, 0.92);
    } else if (aimCol === diveCol) {
      const baseSide = style === PenaltyStyle.POWER ? 0.20 : !aimTop ? 0.36 : 0.26;
      saveProb = clamp(baseSide + (gkDiv - sho) * 0.006, 0.12, 0.56);
    }

    if (saveProb > 0.0 && this.rng.chance(saveProb)) {
      if (this.penaltyShooter) this.penaltyShooter.matchShotsOnTarget++;
      const isParry = style === PenaltyStyle.POWER && this.rng.chance(0.50);
      const svTag = isParry ? 'PARRIED' : 'SAVED';
      if (this.penaltyGk) {
        this.penaltyGk.matchSaves++;
        if (this.penaltyGk.isHome) this.stats.homeSaves++;
        else this.stats.awaySaves++;
        if (isParry) {
          this.ballOwner = null;
          this.gkHoldingBall = false;
          this.ballVx = (this.penaltyAttHome ? -1.0 : 1.0) * 240.0;
          this.ballVy = this.rng.nextRange(-140.0, 140.0);
          this.ballHeight = 6.0;
          this.ballVz = 60.0;
        } else {
          this.setGkHoldInHands(this.penaltyGk);
        }
        this.penaltyGk.actionCooldown = 0.30;
      }
      this.sink.onPenaltyResolved?.(aim, style, dive, svTag);
      this.sink.onCallout?.(goalX + (this.penaltyAttHome ? -48.0 : 48.0), diveY, isParry ? 'PARRIED!' : 'SAVED!', '#67E8F9');
      const svDesc =
        style === PenaltyStyle.PANENKA
          ? 'reads the Panenka and catches it calmly!'
          : isParry
            ? 'parries the power penalty away!'
            : 'makes a brilliant penalty save!';
      this.sink.onCommentary?.(`${this.matchMinute}' ${this.penaltyGk?.player.displayName ?? 'The keeper'} ${svDesc}`);
      this.sink.onSound?.(isParry ? MatchSoundKind.PARRY : MatchSoundKind.SAVE);
      this.phase = this.halfTimeTriggered ? MatchPhase.SECOND_HALF : MatchPhase.FIRST_HALF;
    } else {
      if (this.penaltyShooter) this.penaltyShooter.matchShotsOnTarget++;
      const goalTag = style === PenaltyStyle.PANENKA ? 'PANENKA' : 'GOAL';
      this.sink.onPenaltyResolved?.(aim, style, dive, goalTag);
      this.lastTouchAgent = this.penaltyShooter;
      this.lastTouchHome = this.penaltyAttHome;
      this.lastPasser = null;
      this.ballX = goalX;
      this.ballY = targetY;
      if (style === PenaltyStyle.PANENKA) {
        this.sink.onCommentary?.(`${this.matchMinute}' AUDACIOUS PANENKA! ${this.penaltyShooter?.player.displayName ?? 'Shooter'} chips it right down the middle!`);
      }
      this.onGoal(this.penaltyAttHome);
    }
  }

  private tryClaimLooseBall(a: MatchAgent, bonus: number): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;
    const GY = MatchSimulationEngine.GOAL_CENTER_Y;

    if (this.shotInFlight && a.slotRole === P.GK && a.isHome !== this.lastTouchHome) {
      const lineD = a.isHome ? a.x : W - a.x;
      if (this.activeShotType === ShotType.CHIP && this.ballHeight > 22.0 && lineD > 50.0) {
        a.actionCooldown = 0.45;
        return;
      }
      let gkR: number;
      let typeMod = 0.0;
      let parryRate = 0.30;
      switch (this.activeShotType) {
        case ShotType.LOW_DRIVE:
          gkR = (effectiveStat(a, a.player.gkReflexes) * 0.45 + effectiveStat(a, a.player.gkDiving) * 0.30 + effectiveStat(a, a.player.gkPositioning) * 0.15 + effectiveStat(a, a.player.gkHandling) * 0.10) * bonus;
          parryRate = 0.36;
          break;
        case ShotType.FINESSE:
          gkR = (effectiveStat(a, a.player.gkDiving) * 0.45 + effectiveStat(a, a.player.gkPositioning) * 0.30 + effectiveStat(a, a.player.gkReflexes) * 0.15 + effectiveStat(a, a.player.gkHandling) * 0.10) * bonus;
          typeMod = -0.02;
          parryRate = 0.28;
          break;
        case ShotType.TRIVELA:
          gkR = (effectiveStat(a, a.player.gkDiving) * 0.45 + effectiveStat(a, a.player.gkPositioning) * 0.25 + effectiveStat(a, a.player.gkReflexes) * 0.20 + effectiveStat(a, a.player.gkHandling) * 0.10) * bonus;
          typeMod = -0.04;
          parryRate = 0.32;
          break;
        case ShotType.POWER:
          gkR = (effectiveStat(a, a.player.gkReflexes) * 0.35 + effectiveStat(a, a.player.gkHandling) * 0.30 + effectiveStat(a, a.player.gkDiving) * 0.25 + effectiveStat(a, a.player.gkPositioning) * 0.10) * bonus;
          typeMod = -0.02;
          parryRate = 0.48;
          break;
        case ShotType.CHIP:
          gkR = (effectiveStat(a, a.player.gkPositioning) * 0.45 + effectiveStat(a, a.player.gkHandling) * 0.30 + effectiveStat(a, a.player.gkDiving) * 0.15 + effectiveStat(a, a.player.gkReflexes) * 0.10) * bonus;
          typeMod = lineD <= 48.0 ? 0.04 : -0.08;
          parryRate = 0.08;
          break;
        default:
          gkR = (effectiveStat(a, a.player.gkReflexes) * 0.50 + effectiveStat(a, a.player.gkPositioning) * 0.25 + effectiveStat(a, a.player.gkDiving) * 0.15 + effectiveStat(a, a.player.gkHandling) * 0.10) * bonus;
          parryRate = 0.32;
          break;
      }

      const shoS = this.lastTouchAgent ? effectiveStat(this.lastTouchAgent, this.lastTouchAgent.player.shooting) : 68.0;
      const ks = this.getTeamKeeperStyle(a.isHome);
      const sMod = ks === KS.SHOT_STOPPER ? 0.05 : ks === KS.SWEEPER_KEEPER && lineD > 56.0 ? -0.04 : 0.0;

      if (this.rng.chance(clamp(0.82 + (gkR - shoS) * 0.0055 + sMod + typeMod, 0.54, 0.95))) {
        if (a.isHome) this.stats.homeSaves++;
        else this.stats.awaySaves++;
        a.matchSaves++;
        if (this.lastTouchAgent) this.lastTouchAgent.matchShotsOnTarget++;
        if (this.lastTouchHome) this.stats.homeShotsOnTarget++;
        else this.stats.awayShotsOnTarget++;

        this.shotInFlight = false;
        this.ballCurveX = 0.0;
        this.ballCurveY = 0.0;
        this.lastPasser = null;
        this.lastTouchHome = a.isHome;
        this.lastTouchAgent = a;
        a.actionCooldown = 0.45;
        a.dribbleTime = 0.0;

        if (Math.hypot(this.ballVx, this.ballVy) > 460.0 && this.rng.chance(parryRate)) {
          const pushY = this.ballY >= GY ? 1.0 : -1.0;
          if (this.rng.chance(0.46)) {
            this.sink.onCallout?.(a.x, a.y - 36, 'TIPPED WIDE!', '#67E8F9');
            this.sink.onCommentary?.(`${this.formattedClock} ${a.player.displayName} tips it round the post — corner!`);
            this.sink.onSound?.(MatchSoundKind.PARRY);
            this.beginSetPiece(SetPieceType.CORNER, !a.isHome, v2(a.isHome ? 22.0 : W - 22.0, pushY > 0 ? H - 22.0 : 22.0));
            return;
          }
          this.ballOwner = null;
          this.ballVx = (a.isHome ? 1.0 : -1.0) * this.rng.nextRange(180.0, 290.0);
          this.ballVy = pushY * this.rng.nextRange(110.0, 210.0);
          this.ballHeight = 3.0;
          this.ballVz = 62.0;
          this.sink.onCallout?.(a.x, a.y - 36, 'PARRIED!', '#67E8F9');
          this.sink.onCommentary?.(`${this.formattedClock} Parried by ${a.player.displayName} — loose in the box!`);
          this.sink.onSound?.(MatchSoundKind.PARRY);
          return;
        }

        this.setGkHoldInHands(a);
        a.actionCooldown = 0.35;
        this.sink.onCallout?.(a.x, a.y - 36, 'SAVED!', '#67E8F9');
        this.sink.onCommentary?.(`${this.matchMinute}' Great save by ${a.player.displayName}!`);
        this.sink.onSound?.(MatchSoundKind.SAVE);
      } else {
        a.actionCooldown = 0.55;
      }
      return;
    }

    if (this.lastTouchHome !== a.isHome) {
      if (this.shotInFlight && this.rng.chance(0.58)) {
        this.shotInFlight = false;
        if (a.isHome) this.stats.homeInterceptions++;
        else this.stats.awayInterceptions++;
        a.matchInterceptions++;
        const nearOwn = a.isHome ? a.x < 160.0 : a.x > W - 160.0;
        if (nearOwn && this.rng.chance(0.45)) {
          this.sink.onCallout?.(a.x, a.y - 32, 'BLOCKED!', '#CBD5E1');
          this.sink.onCommentary?.(`${this.formattedClock} Shot deflected behind by ${a.player.displayName} — corner!`);
          this.beginSetPiece(SetPieceType.CORNER, !a.isHome, v2(a.isHome ? 22.0 : W - 22.0, a.y < GY ? 22.0 : H - 22.0));
          return;
        }
        this.ballVx = -this.ballVx * 0.45;
        this.ballVy = this.ballVy * 0.5 + this.rng.nextRange(-90.0, 90.0);
        this.ballVz = 55.0;
        a.actionCooldown = 0.35;
        this.sink.onCallout?.(a.x, a.y - 32, 'BLOCKED!', '#CBD5E1');
        this.sink.onCommentary?.(`${this.formattedClock} Shot blocked by ${a.player.displayName}!`);
        return;
      } else if (!this.shotInFlight) {
        if (a.isHome) this.stats.homeInterceptions++;
        else this.stats.awayInterceptions++;
        a.matchInterceptions++;
        if (this.rng.chance(0.16)) {
          this.sink.onCommentary?.(`${this.formattedClock} Intercepted by ${a.player.displayName}!`);
        }
      }
      this.lastPasser = null;
    }

    if (this.offsideFlagActive && !this.shotInFlight && this.lastTouchHome === a.isHome && a === this.offsideFlaggedReceiver) {
      this.offsideFlagActive = false;
      this.offsideFlaggedReceiver = null;
      if (a.isHome) this.stats.homeOffsides++;
      else this.stats.awayOffsides++;
      this.sink.onSound?.(MatchSoundKind.WHISTLE);
      this.sink.onCallout?.(a.x, a.y - 34, 'OFFSIDE!', '#FBBF24');
      this.sink.onCommentary?.(`${this.matchMinute}' OFFSIDE! Flag raised against ${a.player.displayName} — free kick.`);
      this.beginSetPiece(SetPieceType.FREE_KICK, !a.isHome, this.clampToPitch(a.x, a.y));
      return;
    }
    if (this.lastTouchHome !== a.isHome || a !== this.offsideFlaggedReceiver) {
      this.offsideFlagActive = false;
      this.offsideFlaggedReceiver = null;
    }

    if (this.throwInTaker) {
      if (a === this.throwInTaker) {
        this.lastThrowSelfPasses++;
        return;
      }
      this.throwInTaker = null;
      this.throwInImmuneTimer = 0.0;
    }

    const oppTouch = this.lastTouchHome !== a.isHome;
    if (a.slotRole === P.GK && oppTouch && this.isInOwnBox(a)) {
      this.setGkHoldInHands(a);
      return;
    }

    const oppGoalX = a.isHome ? W - 16.0 : 16.0;
    const distOppGoal = dist(a.x, a.y, oppGoalX, GY);
    if (a.slotRole !== P.GK && !this.shotInFlight && this.ballHeight >= 3.5 && this.ballHeight <= 15.0 && distOppGoal < 152.0) {
      const vChance =
        a.roleStyle === RS.POACHER || a.roleStyle === RS.TARGET_MAN || a.roleStyle === RS.INSIDE_FORWARD ? 0.62 : 0.44;
      if (this.rng.chance(vChance)) {
        const nearestD = this.findNearestOpponent(a);
        const underP = nearestD !== null && dist(a.x, a.y, nearestD.x, nearestD.y) < 34.0;
        const vAim = this.chooseShotAim(a, oppGoalX, ShotType.VOLLEY, underP);
        this.takeShot(a, vAim, 1.02, underP, ShotType.VOLLEY);
        return;
      }
    }

    this.ballOwner = a;
    this.gkHoldingBall = false;
    this.shotInFlight = false;
    this.ballCurveX = 0.0;
    this.ballCurveY = 0.0;
    this.ballHeight = 0.0;
    this.ballVz = 0.0;
    this.lastTouchHome = a.isHome;
    this.lastTouchAgent = a;
    a.actionCooldown = 0.20;
    a.dribbleTime = 0.0;
  }

  private updateBall(dt: number): void {
    if (this.ballOwner !== null) return;
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;
    const GY = MatchSimulationEngine.GOAL_CENTER_Y;
    const GW = MatchSimulationEngine.GOAL_HALF_WIDTH;

    if (this.ballHeight > 0.0 || this.ballVz !== 0.0) {
      this.ballVz -= MatchSimulationEngine.BALL_GRAVITY * dt;
      this.ballHeight += this.ballVz * dt;
      if (this.ballHeight > 2.0 && (this.ballCurveX * this.ballCurveX + this.ballCurveY * this.ballCurveY) > 0.01) {
        this.ballVx += this.ballCurveX * dt;
        this.ballVy += this.ballCurveY * dt;
        const cd = Math.pow(0.35, dt);
        this.ballCurveX *= cd;
        this.ballCurveY *= cd;
      }
      if (this.ballHeight <= 0.0) {
        this.ballHeight = 0.0;
        this.ballCurveX = 0.0;
        this.ballCurveY = 0.0;
        this.ballVz = Math.abs(this.ballVz) > 45.0 ? -this.ballVz * 0.40 : 0.0;
      }
    }

    this.ballX += this.ballVx * dt;
    this.ballY += this.ballVy * dt;
    const bDamp = Math.pow(this.ballHeight > 4.0 ? 0.72 : 0.48, dt);
    this.ballVx *= bDamp;
    this.ballVy *= bDamp;

    const inGoalY = Math.abs(this.ballY - GY) <= GW;
    const hitPost = Math.abs(Math.abs(this.ballY - GY) - GW) <= 9.0;
    if (this.ballX >= W - MatchSimulationEngine.PLAY_MARGIN_X && inGoalY) {
      this.onGoal(true);
      return;
    }
    if (this.ballX <= MatchSimulationEngine.PLAY_MARGIN_X && inGoalY) {
      this.onGoal(false);
      return;
    }

    if (this.ballX < MatchSimulationEngine.PLAY_MARGIN_X) {
      if (this.shotInFlight && hitPost) {
        this.sink.onCallout?.(40, this.ballY, 'POST!', '#FBBF24');
        this.sink.onCommentary?.(`${this.matchMinute}' Off the post!`);
        this.sink.onSound?.(MatchSoundKind.POST_CLANG);
        this.ballX = MatchSimulationEngine.PLAY_MARGIN_X + 3.0;
        this.ballVx = Math.max(220.0, Math.abs(this.ballVx) * 0.72);
        this.ballVy += this.rng.nextRange(-80.0, 80.0);
        this.shotInFlight = false;
      } else if (!this.lastTouchHome) {
        if (this.shotInFlight) {
          this.sink.onCommentary?.(`${this.matchMinute}' Shot goes wide`);
          this.sink.onSound?.(MatchSoundKind.WIDE_MISS);
        }
        this.beginSetPiece(SetPieceType.GOAL_KICK, true, v2(54.0, GY + this.rng.nextRange(-30.0, 30.0)));
      } else {
        this.beginSetPiece(SetPieceType.CORNER, false, v2(22.0, this.ballY < GY ? 22.0 : H - 22.0));
      }
      return;
    }

    if (this.ballX > W - MatchSimulationEngine.PLAY_MARGIN_X) {
      if (this.shotInFlight && hitPost) {
        this.sink.onCallout?.(W - 56, this.ballY, 'POST!', '#FBBF24');
        this.sink.onCommentary?.(`${this.matchMinute}' Off the post!`);
        this.sink.onSound?.(MatchSoundKind.POST_CLANG);
        this.ballX = W - MatchSimulationEngine.PLAY_MARGIN_X - 3.0;
        this.ballVx = -Math.max(220.0, Math.abs(this.ballVx) * 0.72);
        this.ballVy += this.rng.nextRange(-80.0, 80.0);
        this.shotInFlight = false;
      } else if (this.lastTouchHome) {
        if (this.shotInFlight) {
          this.sink.onCommentary?.(`${this.matchMinute}' Shot goes wide`);
          this.sink.onSound?.(MatchSoundKind.WIDE_MISS);
        }
        this.beginSetPiece(SetPieceType.GOAL_KICK, false, v2(W - 54.0, GY + this.rng.nextRange(-30.0, 30.0)));
      } else {
        this.beginSetPiece(SetPieceType.CORNER, true, v2(W - 22.0, this.ballY < GY ? 22.0 : H - 22.0));
      }
      return;
    }

    if (this.ballY < MatchSimulationEngine.PLAY_MARGIN_Y || this.ballY > H - MatchSimulationEngine.PLAY_MARGIN_Y) {
      const ty = this.ballY < MatchSimulationEngine.PLAY_MARGIN_Y ? MatchSimulationEngine.PLAY_MARGIN_Y + 2.0 : H - MatchSimulationEngine.PLAY_MARGIN_Y - 2.0;
      this.beginSetPiece(SetPieceType.THROW_IN, !this.lastTouchHome, v2(clamp(this.ballX, 60.0, W - 60.0), ty));
    }
  }

  private onGoal(homeScored: boolean): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const GY = MatchSimulationEngine.GOAL_CENTER_Y;
    const GW = MatchSimulationEngine.GOAL_HALF_WIDTH;

    if (homeScored) {
      this.stats.homeGoals++;
      this.stats.homeShotsOnTarget++;
    } else {
      this.stats.awayGoals++;
      this.stats.awayShotsOnTarget++;
    }

    let scorer =
      this.lastTouchAgent && !this.lastTouchAgent.sentOff && this.lastTouchAgent.isHome === homeScored
        ? this.lastTouchAgent
        : null;
    if (!scorer) scorer = this.findNearestOutfield(homeScored, v2(this.ballX, this.ballY), null);
    if (!scorer && this.agents.length > 0) scorer = this.agents[0];
    const assister =
      this.lastPasser && this.lastPasser.isHome === homeScored && this.lastPasser !== scorer ? this.lastPasser : null;

    if (scorer) {
      scorer.matchGoals++;
      scorer.matchShotsOnTarget++;
    }
    if (assister) assister.matchAssists++;
    this.recordStoppage(0.85);
    for (const a of this.agents) {
      if (!a.sentOff && a.isHome !== homeScored && (a.slotRole === P.GK || a.slotRole === P.DEF)) {
        a.matchGoalsConceded++;
      }
    }

    const club = homeScored ? this.homeClubName : this.awayClubName;
    const assistTxt = assister ? ` (ast. ${surname(assister.player.displayName)})` : '';
    const prefix = this.phase === MatchPhase.PENALTY_DUEL ? `${this.matchMinute}'` : this.formattedClock;
    this.sink.onCommentary?.(
      `${prefix} GOAL! ${scorer?.player.displayName ?? 'Player'}${assistTxt} scores for ${club} (${this.stats.homeGoals}–${this.stats.awayGoals})`
    );

    this.lastGoalHome = homeScored;
    this.ballOwner = null;
    this.shotInFlight = false;
    this.ballHeight = 0.0;
    this.ballVz = 0.0;
    this.ballX = homeScored ? W - 8.0 : 8.0;
    this.ballY = clamp(this.ballY, GY - GW + 8.0, GY + GW - 8.0);
    this.goalCelebrationTimer = MatchSimulationEngine.GOAL_CELEBRATION_SECONDS;
    this.phase = MatchPhase.GOAL_CELEBRATION;
    this.flushPendingSubs(false);
    this.sink.onGoal?.(
      homeScored,
      scorer ? this.agents.indexOf(scorer) : -1,
      assister ? this.agents.indexOf(assister) : -1
    );
  }

  private resetKickoff(homeStarts: boolean, freezeDuration = 0.65): void {
    const W = MatchSimulationEngine.PITCH_WIDTH;
    const H = MatchSimulationEngine.PITCH_HEIGHT;
    this.ballX = W * 0.5;
    this.ballY = H * 0.5;
    this.ballVx = 0.0;
    this.ballVy = 0.0;
    this.ballHeight = 0.0;
    this.ballVz = 0.0;
    this.shotInFlight = false;
    this.lastPasser = null;
    this.currentSetPiece = SetPieceType.NONE;
    this.offsideFlagActive = false;
    this.offsideFlaggedReceiver = null;
    this.throwInTaker = null;
    this.throwInImmuneTimer = 0.0;
    this.kickoffFreezeTimer = freezeDuration;

    for (const a of this.agents) {
      if (a.sentOff) continue;
      const safeX = a.isHome
        ? Math.min(MatchSimulationEngine.getBaseLineX(a.slotRole, true), W * 0.44)
        : Math.max(MatchSimulationEngine.getBaseLineX(a.slotRole, false), W * 0.56);
      a.x = safeX;
      a.y = lerp(64.0, H - 64.0, a.anchorYRatio);
      a.vx = 0.0;
      a.vy = 0.0;
      a.actionCooldown = 0.25;
      a.dribbleTime = 0.0;
    }

    this.ballOwner = this.findNearestOutfield(homeStarts, v2(this.ballX, this.ballY), null);
    if (this.ballOwner) {
      this.ballOwner.x = this.ballX + (homeStarts ? -14.0 : 14.0);
      this.ballOwner.y = this.ballY;
      this.lastTouchHome = homeStarts;
      this.lastTouchAgent = this.ballOwner;
    }
  }

  private findNearestOutfield(isHome: boolean, point: Vec2, exclude: MatchAgent | null): MatchAgent | null {
    let best: MatchAgent | null = null;
    let bestD = 1e18;
    for (const a of this.agents) {
      if (a.sentOff || a.isHome !== isHome || a.slotRole === P.GK || a === exclude) continue;
      const d = dist2(a.x, a.y, point.x, point.y);
      if (d < bestD) {
        bestD = d;
        best = a;
      }
    }
    return best;
  }

  private findNearestOpponent(agent: MatchAgent): MatchAgent | null {
    let best: MatchAgent | null = null;
    let bestD = 1e18;
    for (const a of this.agents) {
      if (a.sentOff || a.isHome === agent.isHome) continue;
      const d = dist2(a.x, a.y, agent.x, agent.y);
      if (d < bestD) {
        bestD = d;
        best = a;
      }
    }
    return best;
  }

  private clampToPitch(x: number, y: number): Vec2 {
    return v2(
      clamp(x, MatchSimulationEngine.PLAY_MARGIN_X, MatchSimulationEngine.PITCH_WIDTH - MatchSimulationEngine.PLAY_MARGIN_X),
      clamp(y, MatchSimulationEngine.PLAY_MARGIN_Y, MatchSimulationEngine.PITCH_HEIGHT - MatchSimulationEngine.PLAY_MARGIN_Y)
    );
  }

  private clampBall(x: number, y: number): Vec2 {
    return v2(
      clamp(x, MatchSimulationEngine.PLAY_MARGIN_X + 2.0, MatchSimulationEngine.PITCH_WIDTH - MatchSimulationEngine.PLAY_MARGIN_X - 2.0),
      clamp(y, MatchSimulationEngine.PLAY_MARGIN_Y + 2.0, MatchSimulationEngine.PITCH_HEIGHT - MatchSimulationEngine.PLAY_MARGIN_Y - 2.0)
    );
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
