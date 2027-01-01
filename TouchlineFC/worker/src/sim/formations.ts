import {
  ClubPayload,
  FormationDef,
  PlayerPosition,
  PlayerRarity,
  PlayerSpec,
  RoleStyle,
  TacticsConfig,
  clamp,
  defaultTactics,
} from './types.js';
import { DeterministicRandom } from './rng.js';

const P = PlayerPosition;

export const FORMATIONS: FormationDef[] = [
  {
    id: '7_231',
    name: '2-3-1 Control',
    slots: [
      { label: 'GK', position: P.GK, normX: 0.50, normY: 0.90 },
      { label: 'LD', position: P.DEF, normX: 0.28, normY: 0.65 },
      { label: 'RD', position: P.DEF, normX: 0.72, normY: 0.65 },
      { label: 'LM', position: P.MID, normX: 0.17, normY: 0.40 },
      { label: 'CM', position: P.MID, normX: 0.50, normY: 0.43 },
      { label: 'RM', position: P.MID, normX: 0.83, normY: 0.40 },
      { label: 'ST', position: P.ATT, normX: 0.50, normY: 0.16 },
    ],
  },
  {
    id: '7_321',
    name: '3-2-1 Christmas Tree',
    slots: [
      { label: 'GK', position: P.GK, normX: 0.50, normY: 0.90 },
      { label: 'LD', position: P.DEF, normX: 0.18, normY: 0.65 },
      { label: 'CD', position: P.DEF, normX: 0.50, normY: 0.67 },
      { label: 'RD', position: P.DEF, normX: 0.82, normY: 0.65 },
      { label: 'LCM', position: P.MID, normX: 0.30, normY: 0.41 },
      { label: 'RCM', position: P.MID, normX: 0.70, normY: 0.41 },
      { label: 'ST', position: P.ATT, normX: 0.50, normY: 0.16 },
    ],
  },
  {
    id: '7_222',
    name: '2-2-2 Twin Strikers',
    slots: [
      { label: 'GK', position: P.GK, normX: 0.50, normY: 0.90 },
      { label: 'LD', position: P.DEF, normX: 0.28, normY: 0.65 },
      { label: 'RD', position: P.DEF, normX: 0.72, normY: 0.65 },
      { label: 'LCM', position: P.MID, normX: 0.28, normY: 0.42 },
      { label: 'RCM', position: P.MID, normX: 0.72, normY: 0.42 },
      { label: 'LS', position: P.ATT, normX: 0.30, normY: 0.17 },
      { label: 'RS', position: P.ATT, normX: 0.70, normY: 0.17 },
    ],
  },
  {
    id: '7_312',
    name: '3-1-2 Counter',
    slots: [
      { label: 'GK', position: P.GK, normX: 0.50, normY: 0.90 },
      { label: 'LD', position: P.DEF, normX: 0.18, normY: 0.65 },
      { label: 'CD', position: P.DEF, normX: 0.50, normY: 0.67 },
      { label: 'RD', position: P.DEF, normX: 0.82, normY: 0.65 },
      { label: 'CM', position: P.MID, normX: 0.50, normY: 0.42 },
      { label: 'LS', position: P.ATT, normX: 0.30, normY: 0.17 },
      { label: 'RS', position: P.ATT, normX: 0.70, normY: 0.17 },
    ],
  },
  {
    id: '7_132',
    name: '1-3-2 All-Out Blitz',
    slots: [
      { label: 'GK', position: P.GK, normX: 0.50, normY: 0.90 },
      { label: 'CB', position: P.DEF, normX: 0.50, normY: 0.66 },
      { label: 'LM', position: P.MID, normX: 0.17, normY: 0.42 },
      { label: 'CM', position: P.MID, normX: 0.50, normY: 0.45 },
      { label: 'RM', position: P.MID, normX: 0.83, normY: 0.42 },
      { label: 'LS', position: P.ATT, normX: 0.31, normY: 0.17 },
      { label: 'RS', position: P.ATT, normX: 0.69, normY: 0.17 },
    ],
  },
];

export function getFormationOrDefault(id?: string): FormationDef {
  if (id) {
    const found = FORMATIONS.find((f) => f.id === id);
    if (found) return found;
  }
  return FORMATIONS[0];
}

export function buildPlayerFromPayloadItem(
  item: Record<string, unknown> | undefined,
  fallbackId: string,
  fallbackPos: PlayerPosition,
  fallbackNum: number
): PlayerSpec {
  const pid = typeof item?.id === 'string' && item.id.length > 0 ? item.id : fallbackId;
  const rng = DeterministicRandom.fromId(pid);
  const pos = typeof item?.pos === 'number' ? (item.pos as PlayerPosition) : fallbackPos;
  const rarity = typeof item?.rar === 'number' ? (item.rar as PlayerRarity) : PlayerRarity.RARE;
  const lvl = clamp(Number(item?.lvl ?? 1) || 1, 1, 10);
  const boost = lvl - 1;
  const baseOvr =
    typeof item?.ovr === 'number'
      ? item.ovr
      : rarity === PlayerRarity.LEGENDARY
        ? 89
        : rarity === PlayerRarity.EPIC
          ? 81
          : rarity === PlayerRarity.RARE
            ? 73
            : 65;

  const st = (k: string, defOffset = 0): number => {
    const raw = item?.[k];
    if (typeof raw === 'number' && Number.isFinite(raw)) return clamp(Math.round(raw), 35, 99);
    return clamp(baseOvr + defOffset + rng.nextInt(-5, 6) + boost, 35, 99);
  };

  const defaultRole: RoleStyle =
    pos === P.GK
      ? RoleStyle.SHOT_STOPPER
      : pos === P.DEF
        ? RoleStyle.STOPPER
        : pos === P.MID
          ? RoleStyle.BOX_TO_BOX
          : RoleStyle.POACHER;

  return {
    playerId: pid,
    displayName: typeof item?.name === 'string' && item.name.length > 0 ? item.name : pid,
    position: pos,
    rarity,
    roleStyle: typeof item?.role === 'number' ? (item.role as RoleStyle) : defaultRole,
    level: lvl,
    shirtNum: typeof item?.num === 'number' && Number.isFinite(item.num) ? item.num : fallbackNum,
    overall: clamp(Math.round(baseOvr), 45, 99),
    pace: st('pac', pos === P.ATT ? 4 : 0),
    shooting: st('sho', pos === P.ATT ? 6 : pos === P.DEF ? -12 : 0),
    passing: st('pas', pos === P.MID ? 5 : 0),
    dribbling: st('dri', pos === P.ATT || pos === P.MID ? 3 : -6),
    defending: st('def', pos === P.DEF ? 7 : pos === P.ATT ? -18 : 0),
    physical: st('phy', pos === P.DEF ? 4 : 0),
    gkDiving: st('gkd', pos === P.GK ? 4 : -25),
    gkHandling: st('gkh', pos === P.GK ? 3 : -25),
    gkKicking: st('gkk', pos === P.GK ? 2 : -25),
    gkReflexes: st('gkr', pos === P.GK ? 5 : -25),
    gkSpeed: st('gks', pos === P.GK ? 0 : -25),
    gkPositioning: st('gkp', pos === P.GK ? 4 : -25),
  };
}

export function parseTacticsFromPayload(payload: ClubPayload): TacticsConfig {
  const formId = payload.formation_id || '7_231';
  const base = defaultTactics(formId);
  const td = payload.tactics;
  if (!td || typeof td !== 'object') return base;
  return {
    formationId: typeof td.formation_id === 'string' ? td.formation_id : formId,
    style: Number(td.style ?? base.style),
    attackLine: Number(td.attack_line ?? base.attackLine),
    midfieldLine: Number(td.midfield_line ?? base.midfieldLine),
    defenseLine: Number(td.defense_line ?? base.defenseLine),
    marking: Number(td.marking ?? base.marking),
    tackling: Number(td.tackling ?? base.tackling),
    keeperStyle: Number(td.keeper_style ?? base.keeperStyle),
    pressing: clamp(Number(td.pressing ?? base.pressing), 0, 100),
    mentality: clamp(Number(td.mentality ?? base.mentality), 0, 100),
    tempo: clamp(Number(td.tempo ?? base.tempo), 0, 100),
  };
}
