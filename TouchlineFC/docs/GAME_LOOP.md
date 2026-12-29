![Touchline FC](media/logo_banner.png)

# Touchline FC — Core Game Loop & Anti-Meta Tactics Spec

> **One-line pitch:** An OSM-inspired **7v7** football manager & 16-bit pixel card-collection game (built in **Godot 4.8 GDScript 2.0** for **Android & Browser HTML5 / itch.io**) where managers build clubs inside daily leagues, trade on a live transfer market, out-think opponents with deep counter-tactics + fixed player roles, and watch matches play out on a 2D pixel pitch.

---

## 1. End-to-End Game Loop

1. **Create or Join a League**
   - Browse **Public Open Leagues** or create/join a **Private Friend League** (`4–16` teams, default `8`, adjustable during prep cooldown).
   - Format is **7v7 only** (`10` min / `20` max squad size).
   - Creator configures **Daily League Match Time** (e.g. `20:00`) and optional **Weekend Cup** knockout time (Sat/Sun).
   - Each league generates its own unique deterministic **400-player roster** salted by `LeagueId`, across **40 real nations** with 4 dynamic talent tiers (Tier 4 nations like India produce ~1-in-1,000 Legendary wonderkids).
2. **Create Club & Prep Cooldown**
   - Manager names their club, designs a `6×6` custom badge, and picks uniform Home/GK jersey patterns & colors (with automatic Away clash protection).
   - Auto-granted a **12-player starter squad** (`1–2 GK` max 2 + randomized `3–4` per outfield line) — immediately giving **2 tradable slots** above the **10-player minimum** (max **20 players**).
   - During the prep cooldown, managers open **Scout Packs**, trade on the **Transfer Market**, set their **Starting 7 + 5 Subs + Reserves**, configure **OSM Tactics**, edit `#1–#99` jersey numbers, and start **Timed Training**.
   - At kick-off, any unfilled league slots are automatically filled by **AI Bot Clubs**.
3. **Daily Matchday & Weekend Cup Loop**
   - **Online at kick-off:** Watch the **7v7 broadcast match** live (`45s` halves + `15s` halftime break + added time, `1x / 2x / 4x` speed) and make **pure tactical switches, team talks, substitutions, and blind 5s penalty duel picks** (zero arcade buffs / no Surge).
   - **Offline at kick-off:** Match auto-simulates deterministically via the `MatchCommand` engine with your saved lineup & tactics; full 2D replay & match summary available anytime.
   - **Between matchdays:** Rotate fatigued players (`Stamina 0–100%`), run **2 OSM Timed Training Slots** (4–6h cooldown; Prospects `17–21y` grow fastest), scout tomorrow's opponent, and trade on the Transfer Market.
4. **Economy & Season Completion**
   - **Single Club Budget (`Coins`)** drives both **Scout Packs** and the **Transfer Market** (real risk/reward decision: gamble on a pack vs. buy a specific player).
   - **Transfer Market:** Unique per-league ownership, dynamic Market Value (`OVR × Age × Rarity`), rotating free-agent list, club listings bought by human managers or periodically by AI bots if fairly priced.
   - **Season End:** League Champion & Weekend Cup winners earn **Trophies, Manager XP, and Cosmetics**. Each new league starts fresh for fairness; your best players are immortalized in your **Career Hall of Fame** (playable in **Instant Async PvP**).
   - **Monetization:** 100% Free-to-Play (zero pay-to-win) — optional **cosmetics** and **ad removal** only.

---

## 2. Deep Anti-Meta 7v7 Tactics System (Zero Loopholes)

Every tactical lever carries both a **counter** and a **physical/positional trade-off** so no single "meta" can dominate:

| Lever | Options | Trade-Off & Counter |
| --- | --- | --- |
| **Formation** | `2-3-1 Control`, `3-2-1 Christmas Tree`, `2-2-2 Twin Strikers`, `3-1-2 Counter`, `1-3-2 All-Out Blitz` (+ custom drag-and-drop) | Wide formations stretch narrow blocks but lose central duels; out-of-position players take a real role-fit penalty |
| **Play Style** | `Passing Game`, `Counter Attack`, `Wing Play`, `Long Ball`, `Shoot on Sight` | Rock-paper-scissors matrix: Passing > Deep Block/Long Ball; Counter > High-Line/Wing; Wing > Narrow; Long Ball > High Press |
| **Line Instructions** | Attack (`Attack Only / Support Mid / Drop Deep`), Mid (`Hold / Push Forward / Protect Def`), Defense (`Defend Deep / Support Mid / Attacking`) | Pushing lines forward boosts attack presence at the direct cost of counter-attack vulnerability and stamina |
| **Marking** | `Zonal Marking` vs `Man Marking` | Man Marking neutralizes a single Legendary star but gets dragged out of shape by Passing teams |
| **Pressing (`0–100`)** | Continuous slider | Higher ball recovery vs. steep stamina drain + space in behind |
| **Mentality (`0–100`)** | Continuous slider | Higher shot volume & overload vs. exposed defense |
| **Tempo (`0–100`)** | Continuous slider | Faster transitions vs. lower pass accuracy + higher fatigue |
| **Tackling** | `Careful`, `Normal`, `Aggressive`, `Reckless` | Higher tackle win rate vs. foul/free-kick & card risk, scaled by **Match Referee Strictness (`1–5`)** |
| **Stamina (`0–100%`)** | Persists across daily matchdays | Prevents permanent 100% Pressing/Tempo; forces genuine 10–20 player squad rotation |

---

## 3. Permanent Per-Player Play Styles (18 Roles)

Every generated card rolls a **fixed, non-changeable play style** replacing legacy Special Abilities (`3 GK · 5 DEF · 5 MID · 5 ATT`). Each role has a real match-engine strength **and** trade-off — to change a role on the pitch, substitute or sign a different player:

- **GK (3):** `Shot-stopper (STK)`, `Sweeper keeper (SWK)`, `Ball-playing GK (BPG)`
- **DEF (5):** `Stopper (STP)`, `Cover defender (CVD)`, `Wing-back (WBK)`, `Ball-playing DEF (BPD)`, `Libero (LIB)`
- **MID (5):** `Anchor (ANC)`, `Box-to-box (B2B)`, `Deep playmaker (DLP)`, `Ball-winner (BWM)`, `Attacking mid (AMF)`
- **ATT (5):** `Poacher (PCH)`, `Target man (TGT)`, `False 9 (F9)`, `Inside forward (IFW)`, `Pressing forward (PFW)`
