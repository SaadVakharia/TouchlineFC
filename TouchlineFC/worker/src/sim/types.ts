export enum PlayerPosition {
  GK = 0,
  DEF = 1,
  MID = 2,
  ATT = 3,
}

export enum PlayerRarity {
  COMMON = 0,
  RARE = 1,
  EPIC = 2,
  LEGENDARY = 3,
}

/** Exact enum values matching PlayerRoleCatalog.Style in player_role_style.gd */
export enum RoleStyle {
  SHOT_STOPPER = 0,
  SWEEPER_KEEPER = 1,
  BALL_PLAYING_GK = 2,

  STOPPER = 10,
  COVER_DEFENDER = 11,
  BALL_PLAYING_DEF = 12,
  WING_BACK = 13,
  LIBERO = 14,

  ANCHOR_MID = 20,
  BOX_TO_BOX = 21,
  DEEP_PLAYMAKER = 22,
  BALL_WINNER = 23,
  ATTACKING_MID = 24,

  POACHER = 30,
  TARGET_MAN = 31,
  FALSE_NINE = 32,
  INSIDE_FORWARD = 33,
  PRESSING_FORWARD = 34,
}

export enum PlayStyle {
  PASSING_GAME = 0,
  COUNTER_ATTACK = 1,
  WING_PLAY = 2,
  LONG_BALL = 3,
  SHOOT_ON_SIGHT = 4,
}

export enum LineInstruction {
  HOLD_POSITION = 0,
  PUSH_FORWARD = 1,
  DROP_DEEP = 2,
}

export enum MarkingStyle {
  ZONAL = 0,
  MAN_MARKING = 1,
}

export enum TacklingIntensity {
  CAREFUL = 0,
  NORMAL = 1,
  AGGRESSIVE = 2,
  RECKLESS = 3,
}

export enum KeeperStyle {
  BALANCED = 0,
  SHOT_STOPPER = 1,
  SWEEPER_KEEPER = 2,
  BALL_PLAYING = 3,
}

export enum MatchPhase {
  FIRST_HALF = 0,
  GOAL_CELEBRATION = 1,
  SET_PIECE = 2,
  VAR_CHECK = 3,
  PENALTY_DUEL = 4,
  HALF_TIME = 5,
  SECOND_HALF = 6,
  FULL_TIME = 7,
}

export enum SetPieceType {
  NONE = 0,
  THROW_IN = 1,
  CORNER = 2,
  FREE_KICK = 3,
  GOAL_KICK = 4,
}

export enum VarReason {
  POSSIBLE_PENALTY = 0,
  POSSIBLE_RED_CARD = 1,
}

export enum MatchSoundKind {
  PASS = 0,
  LONG_KICK = 1,
  SHOT = 2,
  TACKLE = 3,
  SAVE = 4,
  PARRY = 5,
  POST_CLANG = 6,
  WIDE_MISS = 7,
  WHISTLE = 8,
}

export enum ShotType {
  LOW_DRIVE = 0,
  FINESSE = 1,
  POWER = 2,
  CHIP = 3,
  TRIVELA = 4,
  VOLLEY = 5,
  HEADER = 6,
}

export enum PenaltyZone {
  TOP_LEFT = 0,
  TOP_CENTER = 1,
  TOP_RIGHT = 2,
  LOW_LEFT = 3,
  LOW_CENTER = 4,
  LOW_RIGHT = 5,
}

export enum PenaltyStyle {
  PLACED = 0,
  POWER = 1,
  PANENKA = 2,
}

export enum CommandType {
  SET_MENTALITY = 0,
  SET_PRESSING = 1,
  TEAM_TALK = 2,
  READY_SECOND_HALF = 3,
  SUBSTITUTE = 4,
  PENALTY_AIM = 5,
  GK_DIVE = 6,
}

export interface Vec2 {
  x: number;
  y: number;
}

export interface PlayerSpec {
  playerId: string;
  displayName: string;
  position: PlayerPosition;
  rarity: PlayerRarity;
  roleStyle: RoleStyle;
  level: number;
  shirtNum: number;
  overall: number;
  pace: number;
  shooting: number;
  passing: number;
  dribbling: number;
  defending: number;
  physical: number;
  gkDiving: number;
  gkHandling: number;
  gkKicking: number;
  gkReflexes: number;
  gkSpeed: number;
  gkPositioning: number;
}

export interface TacticsConfig {
  formationId: string;
  style: PlayStyle;
  attackLine: LineInstruction;
  midfieldLine: LineInstruction;
  defenseLine: LineInstruction;
  marking: MarkingStyle;
  tackling: TacklingIntensity;
  keeperStyle: KeeperStyle;
  pressing: number;
  mentality: number;
  tempo: number;
}

export interface FormationSlot {
  label: string;
  position: PlayerPosition;
  normX: number;
  normY: number;
}

export interface FormationDef {
  id: string;
  name: string;
  slots: FormationSlot[];
}

export interface MatchCommand {
  type: CommandType;
  isHome: boolean;
  intValue: number;
  outPlayerId?: string;
  inPlayerId?: string;
}

export interface MatchAgent {
  index: number;
  isHome: boolean;
  player: PlayerSpec;
  slotLabel: string;
  slotRole: PlayerPosition;
  roleStyle: RoleStyle;
  roleFit: number;
  baseAnchor: Vec2;
  anchorYRatio: number;
  x: number;
  y: number;
  vx: number;
  vy: number;
  stamina: number;
  actionCooldown: number;
  dribbleTime: number;
  kickAnimTimer: number;
  yellowCards: number;
  sentOff: boolean;
  matchGoals: number;
  matchAssists: number;
  matchSaves: number;
  matchPasses: number;
  matchTackles: number;
  matchInterceptions: number;
  matchShots: number;
  matchShotsOnTarget: number;
  matchFouls: number;
  matchGoalsConceded: number;
}

export interface MatchStatsSnapshot {
  homeGoals: number;
  awayGoals: number;
  homePasses: number;
  awayPasses: number;
  homeLongBalls: number;
  awayLongBalls: number;
  defToGkPasses: number;
  gkLongBalls: number;
  homeInterceptions: number;
  awayInterceptions: number;
  homeShots: number;
  awayShots: number;
  homeShotsOnTarget: number;
  awayShotsOnTarget: number;
  homeSaves: number;
  awaySaves: number;
  homeTackles: number;
  awayTackles: number;
  homeFouls: number;
  awayFouls: number;
  homeCorners: number;
  awayCorners: number;
  homeThrowIns: number;
  awayThrowIns: number;
  homeFreeKicks: number;
  awayFreeKicks: number;
  homePenalties: number;
  awayPenalties: number;
  homeRedCards: number;
  awayRedCards: number;
  homeOffsides: number;
  awayOffsides: number;
  varChecks: number;
  varOverturns: number;
  homePossessionTime: number;
  awayPossessionTime: number;
}

export interface ClubPayload {
  club?: Record<string, unknown>;
  formation_id?: string;
  formation_name?: string;
  team_ovr?: number;
  starters?: Array<Record<string, unknown>>;
  subs?: Array<Record<string, unknown>>;
  tactics?: Record<string, unknown>;
  specialist_roles?: Record<string, string>;
}

export function clamp(v: number, lo: number, hi: number): number {
  return v < lo ? lo : v > hi ? hi : v;
}

export function lerp(a: number, b: number, t: number): number {
  return a + (b - a) * t;
}

export function dist2(ax: number, ay: number, bx: number, by: number): number {
  const dx = ax - bx;
  const dy = ay - by;
  return dx * dx + dy * dy;
}

export function dist(ax: number, ay: number, bx: number, by: number): number {
  return Math.hypot(ax - bx, ay - by);
}

export function getStyleMatchupModifier(mine: PlayStyle, theirs: PlayStyle): number {
  if (mine === PlayStyle.PASSING_GAME && theirs === PlayStyle.LONG_BALL) return 1.08;
  if (mine === PlayStyle.COUNTER_ATTACK && theirs === PlayStyle.WING_PLAY) return 1.08;
  if (mine === PlayStyle.WING_PLAY && theirs === PlayStyle.SHOOT_ON_SIGHT) return 1.06;
  if (mine === PlayStyle.LONG_BALL && theirs === PlayStyle.PASSING_GAME) return 0.94;
  if (mine === PlayStyle.PASSING_GAME && theirs === PlayStyle.COUNTER_ATTACK) return 0.95;
  if (mine === PlayStyle.COUNTER_ATTACK && theirs === PlayStyle.PASSING_GAME) return 1.05;
  return 1.0;
}

export function getRoleFitMultiplier(naturalPos: PlayerPosition, slotRole: PlayerPosition): number {
  if (naturalPos === slotRole) return 1.0;
  if (naturalPos === PlayerPosition.GK || slotRole === PlayerPosition.GK) return 0.55;
  if (Math.abs(naturalPos - slotRole) === 1) return 0.88;
  return 0.72;
}

export function defaultTactics(formationId = '7_231'): TacticsConfig {
  return {
    formationId,
    style: PlayStyle.PASSING_GAME,
    attackLine: LineInstruction.HOLD_POSITION,
    midfieldLine: LineInstruction.HOLD_POSITION,
    defenseLine: LineInstruction.HOLD_POSITION,
    marking: MarkingStyle.ZONAL,
    tackling: TacklingIntensity.NORMAL,
    keeperStyle: KeeperStyle.BALANCED,
    pressing: 55,
    mentality: 55,
    tempo: 55,
  };
}
