# Set Pieces, Specialist Roles & Broadcast Stats Plan

Status: **Implemented & Verified (`--test-setpieces` PASS, `--test-match-sim` PASS, `0` layout issues)**  
Target: Touchline FC (`7v7`, Godot 4.8 GDScript 2.0, Android + Web HTML5)

---

## 1. Current Bugs Confirmed in `MatchSimulationEngine`

Source: `TouchlineFC/scripts/match/match_simulation_engine.gd` (lines 1552–1760)

1. **Throw-in self-pass bug:** `_execute_set_piece()` throws toward `_find_nearest_outfield()` without preventing the taker from re-collecting their own throw, and teammates have no throw-in movement targets (no short check-in, no down-the-line run, no recycle option).
2. **Corners (`0–1` attackers in the box):** Line 1676 filters `a.slot_role == P.ATT or a.is_home != for_home`. In single-striker shapes (`3-2-1`), only 1 attacker (or 0 if the striker takes the corner) enters the box against 5 defenders.
3. **Attacking free kicks stacked behind the box:** `box_line_x` is hardcoded to `PITCH_WIDTH - 142` (outside the `126 px` penalty box), so runners wait on the edge instead of attacking near post, penalty spot, and far post.
4. **Own-half free kick taker:** Uses a blind `45%` coin flip for the GK instead of honoring designated takers, tactics, clock, and scoreline.

---

## 2. Dynamic, Tactics-Driven Set Pieces

All dead balls will dynamically react to:
- **Playstyle** (`PASSING_GAME`, `COUNTER_ATTACK`, `WING_PLAY`, `LONG_BALL`, `SHOOT_ON_SIGHT`)
- **Mentality** (`0–100`) & **Pressing** / **Tempo**
- **Line instructions** (`attack_line`, `midfield_line`, `defense_line`)
- **Marking** (`ZONAL` vs `MAN_MARKING`)
- **Game state** (scoreline, match minute, added time)

### A. Throw-ins
- **Hard anti-self-pass rule:** Taker cannot become `ball_owner` or intercept their own throw until another player touches the ball (plus a `0.55s` receive immunity window).
- **Dynamic options:** Engine spawns 3 distinct receiving lanes:
  1. **Short option** checking to feet along the touchline
  2. **Down-the-line run** ahead of the thrower
  3. **Recycle / switch option** inside or slightly behind
- `PASSING_GAME` / low tempo prefers short/recycle; `LONG_BALL` / `WING_PLAY` / high mentality prefers down-the-line.

### B. Corners (Left & Right)
- Replace the broken `P.ATT` filter with a dynamic **box count** + distinct zones:
  - **Low mentality / protecting lead:** `2` in box, `1` edge of box, `2` rest defense
  - **Balanced:** `3` in box (near post, penalty spot, far post), `1` edge, `1` rest defense
  - **Attack / chasing goal:** `4` in box, `1` edge
  - **Late trailing (`85'+`):** Option to send the **GK** into the box as an extra attacker
- **Defending team** mixes zonal box coverage with man-marking on the opponent's highest-rated / tallest attackers when `marking == MAN_MARKING`.
- **Corner delivery type** (inswinger / outswinger / short corner / driven near post) influenced by `style`, `tempo`, and taker's `PAS` rating.

### C. Free Kicks
- **Attacking third (`spot_own_x > 620`):**
  - Runners attack **inside** the penalty box (`PITCH_WIDTH - 98` to `-60`), split across near post, central spot, far post, and edge rebound lane.
  - Direct shot vs. clipped cross vs. short routine based on distance, angle, `style`, and taker's `SHO` vs `PAS`.
- **Middle third (`280..620`):**
  - Team line heights shift dynamically with `attack_line`, `midfield_line`, `defense_line`, and `mentality`.
  - Mix of forward lofted delivery, quick wide pass, and short combination.
- **Own half (`spot_own_x < 280`):**
  - Driven by assigned **Own-Half FK Primary / Secondary** + smart **GK Override** (Section 3).

---

## 3. Specialist Player Roles & Set-Piece Assignments

Persist in `SquadManager` (`user://fiveaside_squad.json`) and pass into `MatchSimulationEngine` via match setup. Every role has an **automatic smart fallback** if the assigned player is not on the pitch (subbed off, sent off, or benched).

| Role | Default Fallback (if unset/off pitch) | Gameplay Effect |
|---|---|---|
| **Captain** | Highest `OVR` starter | Armband visual on pitch/cards; slight composure & late-game stamina rally (`75'+`), slight penalty composure bonus |
| **Penalty Taker** | Highest `SHO` outfielder | Takes all penalties |
| **Corner Taker — Left** | Highest `PAS` outfielder (prefer left-side) | Takes corners from the left side (`spot.y < PITCH_HEIGHT * 0.5`) |
| **Corner Taker — Right** | Highest `PAS` outfielder (prefer right-side) | Takes corners from the right side (`spot.y >= PITCH_HEIGHT * 0.5`) |
| **Free Kick — Short / Direct** | Best `SHO * 0.65 + PAS * 0.35` outfielder | Takes attacking/shootable free kicks (`dist < 320 px`) |
| **Free Kick — Long / Delivery** | Highest `PAS` outfielder | Takes wide/mid-range attacking & midfield delivery free kicks |
| **Own-Half FK — Primary** | Best `PAS` DEF/MID | First choice for own-half free kicks (unless GK override triggers) |
| **Own-Half FK — Secondary** | Second-best `PAS` DEF/MID | Takes own-half FK if Primary is off pitch, low stamina, or positioned awkwardly far away |

### Smart Own-Half Free Kick GK Override Rule
The **GK** automatically takes an own-half free kick when **any** of the following applies:
1. **Too close to own goal** (`spot_own_x < 190 px`), OR
2. **Low time + trailing** (`match_minute >= 75` and behind on score) to launch fast upfield, OR
3. **High mentality** (`mentality >= 75`) pushing outfielders high so GK steps onto the ball, OR
4. **Low tempo + `PASSING_GAME`** calm reset near the back line.

Otherwise, **Own-Half FK Primary** (or **Secondary**) takes it — playing short, recycling to GK, switching wide, or hitting long based on tactics.

### UI Placement (`Squad & tactics`)
- Add a clean **Set Pieces & Roles** sub-panel / modal tab inside `SquadTacticsView.tscn` listing all **8 slots** (Captain, Pen, Corner L, Corner R, FK Short, FK Long, Own-Half FK #1, Own-Half FK #2) with dropdown selectors restricted to active starters (plus an **Auto-assign best** button).
- Show a small Captain `C` badge and live dead-ball taker badge on Matchday (e.g., `CK-L · #10 Silva`).

---

## 4. Broadcast Match Stats & Compact 8-Team League

Currently `CollectionManager` only tracks per-player career stats (`matches`, `goals`, `assists`, `saves`, `cards`). No league table or fixture schedule exists yet.

### A. 8-Club 7v7 League (Persistent Save)
Reuse the existing `BOT_CLUB_NAMES` (`Metro Rovers`, `Harbor Athletic`, `Ironworks FC`, `Solstice United`, `Northgate City`, `Redbrick Sporting`, `Cedar Park FC`, `Crown Wanderers` — or player club + 7 bots = 8 clubs total):
- Double round-robin **14-match season** (simulated background fixtures for the other 3 pairings each matchday!)
- Tracks **Position, Club, P, W, D, L, GF, GA, GD, Pts, Last-5 Form**
- Surfaces **Next Match** card (opponent badge, kit, formation, league rank, form)
- Auto-rolls season trophies / coin bonus on finish and starts next season.

### B. Broadcast Presentation on Matchday
- **Pre-match card:** League positions, form pills (`W W D L W`), key player matchup, referee strictness.
- **Dead-ball lower-third spotlight:** When a player stands over a Corner / FK / Penalty, briefly show a subtle TV ticker (`#10 Silva · 4G 3A · 88 PAS · FK Short`).
- **Live & Full-Time context:** Updated table rank delta (`▲ 2nd → 1st`), season G/A tally alongside match stats, and **Next Match** preview button on the Full-Time summary overlay.

---

## 5. Implementation Order (After Mobile UI/UX Pass)

1. **Part 1:** Fix throw-in self-pass, corner box crowding, and FK box positioning with dynamic tactics/mentality/clock logic + add unit/sim tests (`--test-setpieces`).
2. **Part 2:** Add the 8 specialist roles (`Captain`, `Pen`, `Corner L`, `Corner R`, `FK Short`, `FK Long`, `Own-Half FK 1 & 2` + smart GK override) to `SquadManager`, `MatchSimulationEngine`, and `Squad & tactics` UI.
3. **Part 3:** Build the 8-team league table + background matchday sim + broadcast pre-match / dead-ball lower-third / FT next-match UI.
