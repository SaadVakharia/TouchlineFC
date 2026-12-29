# Touchline FC — Core Game Loop & Anti-Meta Tactics Spec

> **One-line pitch:** An OSM-inspired 5-a-side football manager & 16-bit pixel card-collection game where managers build clubs inside daily leagues, trade on a live transfer market, out-think opponents with deep counter-tactics, and watch matches play out on a 2D pixel pitch.

---

## 1. End-to-End Game Loop

1. **Create or Join a League**
   - Browse **Public Open Leagues** or create/join a **Private Friend League** (`4–16` teams, default `8`, adjustable during prep cooldown).
   - Creator picks the **Match Format**: **5v5** (`8–16` squad), **7v7** (`10–20` squad), or **11v11** (`15–26` squad).
   - Creator configures **Daily League Match Time** (e.g. `20:00`) and optional **Weekend Cup** knockout time (Sat/Sun).
   - Each league generates its own unique deterministic **400-player roster** salted by `LeagueId`, across **40 real nations** with 4 dynamic talent tiers (Tier 4 nations like India produce ~1-in-1,000 Legendary wonderkids).
2. **Create Club & Prep Cooldown**
   - Manager names their club and picks kit colors.
   - Auto-granted a **10-player Common starter squad** (`1–2 GK` max 2 + randomized `2–3` in `DEF/MID/ATT`) — immediately giving **2 tradable slots** above the **8-player minimum** (max **16 players**).
   - During the prep cooldown, managers open **Scout Packs**, trade on the **Transfer Market**, set their **Starting 5 + Bench**, configure **OSM Tactics**, and start **Timed Training**.
   - At kick-off, any unfilled league slots are automatically filled by **AI Bot Clubs**.
3. **Daily Matchday & Weekend Cup Loop**
   - **Online at kick-off:** Watch the full 2–3 min **2D 16-bit pixel 5v5 match** live and make live tactical switches + Special Ability calls.
   - **Offline at kick-off:** Match auto-simulates deterministically with your saved lineup & tactics; full 2D replay & match stats available anytime.
   - **Between matchdays:** Rotate fatigued players (`Stamina 0–100%`), run **2 OSM Timed Training Slots** (4–6h cooldown; Prospects `17–21y` grow fastest), scout tomorrow's opponent, and trade on the Transfer Market.
4. **Economy & Season Completion**
   - **Single Club Budget (`Coins`)** drives both **Scout Packs** and the **Transfer Market** (real risk/reward decision: gamble on a pack vs. buy a specific player).
   - **Transfer Market:** Unique per-league ownership, dynamic Market Value (`OVR × Age × Rarity`), rotating free-agent list, club listings bought by human managers or periodically by AI bots if fairly priced.
   - **Season End:** League Champion & Weekend Cup winners earn **Trophies, Manager XP, and Cosmetics**. Each new league starts fresh for fairness; your best players are immortalized in your **Career Hall of Fame** (playable in **Instant Async PvP**).
   - **Monetization:** 100% Free-to-Play (zero pay-to-win) — optional **cosmetics** and **ad removal** only.

---

## 2. Deep Anti-Meta 5v5 Tactics System (Zero Loopholes)

Every tactical lever carries both a **counter** and a **physical/positional trade-off** so no single "meta" can dominate:

| Lever | Options | Trade-Off & Counter |
| --- | --- | --- |
| **Formation** | `1-2-1 Diamond`, `1-1-2 Strike`, `1-2-1 Wide`, `1-3-0 Fortress`, `1-1-1-1 Spine` | Wide formations stretch narrow blocks but lose central duels; out-of-position players take a real role-fit penalty |
| **Play Style** | `Passing Game`, `Counter Attack`, `Wing Play`, `Long Ball`, `Shoot on Sight` | Rock-paper-scissors matrix: Passing > Deep Block/Long Ball; Counter > High-Line/Wing; Wing > Narrow; Long Ball > High Press |
| **Line Instructions** | Attack (`Attack Only / Support Mid / Drop Deep`), Mid (`Hold / Push Forward / Protect Def`), Defense (`Defend Deep / Support Mid / Attacking`) | Pushing lines forward boosts attack presence at the direct cost of counter-attack vulnerability and stamina |
| **Marking** | `Zonal Marking` vs `Man Marking` | Man Marking neutralizes a single Legendary star but gets dragged out of shape by Passing teams |
| **Pressing (`0–100`)** | Continuous slider | Higher ball recovery vs. steep stamina drain + space in behind |
| **Mentality (`0–100`)** | Continuous slider | Higher shot volume & overload vs. exposed defense |
| **Tempo (`0–100`)** | Continuous slider | Faster transitions vs. lower pass accuracy + higher fatigue |
| **Tackling** | `Careful`, `Normal`, `Aggressive`, `Reckless` | Higher tackle win rate vs. foul/free-kick & card risk, scaled by **Match Referee Strictness (`1–5`)** |
| **Stamina (`0–100%`)** | Persists across daily matchdays | Prevents permanent 100% Pressing/Tempo; forces genuine 8–16 player squad rotation |
