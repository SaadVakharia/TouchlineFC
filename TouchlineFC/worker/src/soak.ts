import { MatchSimulationEngine } from './sim/matchEngine.js';
import { ClubPayload } from './sim/types.js';

const MATCHES = 100;
const t0 = performance.now();

let totalGoals = 0;
let totalShots = 0;
let totalSaves = 0;
let totalPasses = 0;
let totalCorners = 0;
let totalThrowIns = 0;
let totalPenalties = 0;
let calloutCount = 0;

function makeClub(name: string, formId: string, ovr: number): ClubPayload {
  const mk = (off: number, n: number) =>
    Array.from({ length: n }, (_, i) => ({
      id: `FC-${String(off + i).padStart(4, '0')}`,
      name: `Player ${off + i}`,
      ovr,
      pac: ovr,
      sho: ovr,
      pas: ovr,
      dri: ovr,
      def: ovr,
      phy: ovr,
      gkd: ovr,
      gkh: ovr,
      gkk: ovr,
      gkr: ovr,
      gks: ovr,
      gkp: ovr,
      lvl: 2,
      num: i + 1,
    }));
  return {
    club: { ClubName: name },
    formation_id: formId,
    starters: mk(1, 7),
    subs: mk(20, 5),
    tactics: { style: 0, mentality: 55, pressing: 55, tempo: 55 },
  };
}

const forms = ['7_231', '7_321', '7_222', '7_312', '7_132'];

for (let m = 0; m < MATCHES; m++) {
  const eng = new MatchSimulationEngine({
    onCallout: () => {
      calloutCount++;
    },
  });
  eng.startMatchFromPayloads(
    10000 + m,
    makeClub('Home FC', forms[m % forms.length], 76),
    makeClub('Away FC', forms[(m + 2) % forms.length], 76)
  );
  let ticks = 0;
  while (eng.isRunning && ticks < 12000) {
    eng.step(1.0 / 60.0);
    ticks++;
  }
  if (eng.isRunning) {
    throw new Error(`Match ${m} failed to reach FULL_TIME!`);
  }
  totalGoals += eng.stats.homeGoals + eng.stats.awayGoals;
  totalShots += eng.stats.homeShots + eng.stats.awayShots;
  totalSaves += eng.stats.homeSaves + eng.stats.awaySaves;
  totalPasses += eng.stats.homePasses + eng.stats.awayPasses;
  totalCorners += eng.stats.homeCorners + eng.stats.awayCorners;
  totalThrowIns += eng.stats.homeThrowIns + eng.stats.awayThrowIns;
  totalPenalties += eng.stats.homePenalties + eng.stats.awayPenalties;
}

const elapsedMs = (performance.now() - t0).toFixed(1);
console.log(
  `=== TS SOAK PASS (${MATCHES} matches in ${elapsedMs}ms) ===\n` +
    `AvgGoals=${(totalGoals / MATCHES).toFixed(2)}  AvgShots=${(totalShots / MATCHES).toFixed(1)}  ` +
    `AvgSaves=${(totalSaves / MATCHES).toFixed(1)}  AvgPasses=${(totalPasses / MATCHES).toFixed(1)}\n` +
    `AvgCorners=${(totalCorners / MATCHES).toFixed(1)}  AvgThrows=${(totalThrowIns / MATCHES).toFixed(1)}  ` +
    `Penalties=${totalPenalties}  Callouts/m=${(calloutCount / MATCHES).toFixed(1)}`
);
