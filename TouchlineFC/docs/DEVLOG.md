![Touchline FC](media/logo_banner.png)

# Touchline FC — Development Log

> **Engine:** Godot `4.8` (**GDScript 2.0** on `main`; C# / .NET 10 backup tagged **`csharp-backup`** at `a47ce8c`)  
> **Art Direction:** Dual-Scale 16-Bit Arcade Football Pixel Art (`48×48` Card/Portrait + `24×24` Pitch)  
> **Target Platforms:** Browser (HTML5 / WebGL 2 on itch.io) & Android (APK, Sensor Landscape)

---

## Snapshot: What's Built vs. What's Pending

| Area | Status | Notes |
| --- | --- | --- |
| Project setup & Godot 4.8 | **Implemented** | `GL Compatibility` + `Nearest` pixel filtering, GDScript 2.0 (`30/30` scripts, `0` broken) on `main`, custom crest app icon & banner |
| M1: Procedural Character Generator | **Implemented** | 116 reusable pixel PNG layers, FNV-1a + SplitMix64 deterministic seeds, compatibility rules, dual-scale `CharacterRenderer`, centered 24-player preview + inspector |
| M2: Card Collection, Packs & Training | **Implemented** | Bronze/Silver/Gold packs, skippable flip reveals, 400-card deterministic album, duplicate-to-token conversion, **virtualized horizontal Club Album** (auto `2 rows`/`1 row`), OSM-style Lv.1–10 training modal, `HomeHubView`, local save (`user://fiveaside_save.json`), `MainShell.tscn` |
| M3: 7v7 Squad & OSM Tactics Manager | **Implemented** | 7v7 only (`10 min / 20 max`), docked 3-column layout (slim 1-col `Subs` rail, big pitch, `Tactical clipboard`), drag-and-drop custom formations + hold-to-drag (`180 ms`), `Reserves` pagination, 18 permanent per-player roles, kit & badge customizer, jersey `#1–#99` |
| M4: Deterministic 7v7 Match & 2D Viewer | **Implemented** | **TV-1 Pure Broadcast HUD** (edge-docked `TAC >` drawer, lower-third ticker, `Subs (5)` pill, `Feed/Stats/Rate/XI` drawer, ball-proximity fade), **D-arcs + 6-yard GK box + worn crease + crosshatch netting**, 45s halves + 15s HT, offside + VAR, `DEF→GK` back-passes, zone-aware FKs, 2.5D balls, 5s penalties, replays, procedural audio |
| M5: OSM League & Season Mode | **Implemented (v1)** | Persistent 8-club double round-robin **14-matchday season** (`LeagueManager`), full-screen **`LeagueView`** (`Table`, `Fixtures`, `Players` w/ pixel portraits & Golden Boot spotlight, `Club stats`, `History`), club crests everywhere, FT rank delta & trophies |
| M6: Online Multiplayer & Export | **In Progress** | GDScript 2.0 + Web/Android exports verified on device, `GameSettings` (`Auto · 1×–2×` GUI Scale), Godot boot splash disabled, safe-area padding & touch-scroll fixes; next: itch.io HTML5 publish & release keystore |

---

## Devlog Entries

### DL-076 — Dynamic Set Pieces, 8 Specialist Roles, Smart GK Override & Full-Screen 8-Club League (`v0.5.0-prototype`)
- **Date:** 2026-12-31
- **Milestone:** Set Pieces & Broadcast Stats Plan (`SET_PIECES_AND_BROADCAST_PLAN.md`)
- **What changed:**
  - **Dynamic Set Pieces (`match_simulation_engine.gd`):** Hard throw-in anti-self-pass rule + 3 tactic-driven lanes, dynamic corner box counts (`2/3/4` + `85'+` trailing GK push-up), attacking FK runners **inside** the box (`PITCH_WIDTH - 98` to `-60`), `MAN_MARKING` vs `ZONAL` defenders, delivery variety, and `set_piece_spotlight` ticker signal.
  - **8 Specialist Roles (`squad_manager.gd`, `squad_tactics_view.gd`, `match_view.gd`):** Added `Captain`, `Penalty`, `Corner (Left)`, `Corner (Right)`, `FK Short / Direct`, `FK Long / Cross`, `Own-half FK #1`, `Own-half FK #2` + smart GK override + **`Tactics | Roles & SP`** tab + gold **`C`** armband pill on pitch chips & Matchday `Ratings`.
  - **Full-Screen 8-Club League (`league_manager.gd`, `league_view.gd`, `LeagueView.tscn`):** Persistent 14-matchday double round-robin season (`user://fiveaside_league.json`) mounted as tab `7` in `MainShell.tscn`. 5 polished tabs (`Table`, `Fixtures`, `Players`, `Club stats`, `History`) with `ClubBadgeControl` crests everywhere, styled score/pts pills, `#1` Leader Spotlight hero card, live `16-bit` pixel player portraits, KPI icon cards, and ranked bar cards (`GF/GA/CS/GD`). Fixed JSON float `0.0` formatting and Matchday 1 score fallback.
- **Verification:** `check_godot_project.py` (`0` errors, `0` warnings in 338 files), `test_ui_layout.gd` (`0` issues), `--test-setpieces` (**PASS**), `--test-match-sim` (**PASS**), visual inspection of all 5 LeagueView tabs + Home Hub + Squad & Tactics + Matchday.

---

### DL-075 — Mobile UX Redesign, TV-1 Pure Broadcast Matchday, D-Arcs & Boot Splash Removal
- **Date:** 2026-12-29
- **Milestone:** Mobile UX Polish, Broadcast Redesign & Export Readiness (`mobile-ux-redesign` → `main`)
- **What changed:**
  - **TV-1 Pure Broadcast Matchday (`MatchdayView.tscn`, `match_view.gd`):** Replaced floating bottom controls with edge-to-edge pitch, slim top-left Score Bug, minimal top-right Utility bar (`1x`, `Kick off/Pause`, `Stats`), lower-left edge-docked **`TAC >` drawer** (`Def/Bal/Atk`, `Low/Med/High`, `Lines: On/Off`, `Restart`), color-coded **lower-third commentary ticker** (leading minute deduplicated, tap opens `Feed`), crisp **`Subs (5)`** pill, and flush-right **`Feed | Stats | Rate | XI`** drawer (`StatsPane` wrapped in `ScrollContainer`). Added **smart ball-proximity HUD fade** (`26%` alpha during active play; open drawers remain solid).
  - **Pitch & GK Box Markings:** Added left/right penalty-area **"D" arcs** (matched cleanly to the 18-yard edge), **6-yard GK boxes** with worn keeper crease scuffs & goal-mouth ticks, **crosshatch netting** with depth shadow & round goalposts, outer turf apron, and corner arcs + flags (mirrored on `MiniFormationPitch`).
  - **Global Mobile UI/UX & Settings (`GameSettings`, `SettingsView.tscn`, `HomeHubView.tscn`):** Added Home Hub, Minecraft-style global **GUI Scale** (`Auto · 1× · 1.25× · 1.5× · 1.75× · 2×`), `Reduce motion`, `Show tactical lines by default`, audio sliders, safe-area cutout clearance, responsive nav compaction, and scrollable `PlayerDetailModal` & `ClubDesignerModal`.
  - **Virtualized Horizontal Club Album (`CollectionView.tscn`, `collection_view.gd`):** Full-width continuous strip (auto `2 rows` at `1×`, `1 row` at `1.25×–2×`) that instantiates/frees only visible columns + buffer; card taps open `PlayerDetailModal`.
  - **Docked 3-Column Squad & Tactics (`SquadTacticsView.tscn`, `squad_tactics_view.gd`):** Slim 1-column `Subs` strip (all 5 subs visible), larger centered pitch with re-spaced formations, and right-hand `Tactical clipboard` (collapsing to drawers below `1120 px`).
  - **Touch Ergonomics & Hover Audit:** Added `UiTheme.enable_touch_scroll()` (`MOUSE_FILTER_PASS` + `scroll_deadzone = 12`), **hold-to-drag (`180 ms`)** inside scroll lists (`BenchPlayerCard` & `LiveSubCard`), fixed `CardView` tap vs swipe detection (`InputEventMouseButton` only), and upgraded `InfoBadge` to tap-to-open modals.
  - **Glyphs & Boot Splash:** Replaced missing `✕`/`←`/`→` glyphs with ASCII `X`/`<`/`>`. Disabled Godot boot splash (`boot_splash/show_image=false`, `boot_splash/bg_color=#0E100F`) across Desktop, Android, and Web HTML5 (`show-image--false`).
- **Verification:** `check_godot_project.py` (`0` errors, `0` warnings in 328 files), `test_ui_layout.gd` (`0` issues), `--audit-scales` (`30/30 offscreen=0` across `1×–2×`), `--test-touch` (`album_swipe_ignored=true`, `album_tap_opens_modal=true`, `pack_cards_flipped=3/3`), Web & Android exports built and deployed to wireless Android phone (`10.24.118.121:40535`).

---

### DL-074 — Native Godot `.tscn` Migration (Phases 0–6), `DESIGN.md`, `SCENE_ARCHITECTURE.md` & 36,000 Safe Names
- **Date:** 2026-12-29
- **Milestone:** Architecture & Visual Editor Workflow (`tscn-migration`)
- **What changed:**
  - **Phase 0 (`dd48444`):** Added [`docs/DESIGN.md`](DESIGN.md), global [`assets/theme/dugout_theme.tres`](../assets/theme/dugout_theme.tres) (with Theme Type Variations), `20` reusable `StyleBoxFlat` `.tres` presets, `4` `ShaderMaterial` `.tres` presets (`foil_rare/epic/legendary`, `pixel_palette_base`), and multi-resolution headless layout test [`tests/test_ui_layout.gd`](../tests/test_ui_layout.gd).
  - **Phase 1 (`a38ccb4` + `df27a45`):** Converted `CharacterRenderer.tscn` (all **4 pivots + 20 named `Sprite2D`s**, `@tool`), `ClubBadge.tscn` (`@tool`), `InfoBadge.tscn`, and `CardView.tscn` (with `AnimationPlayer` `flip_reveal` / `flip_reveal_big` + crest back + `.tres` foil). Unified Generator Lab cards with `CardView.tscn` and fixed `ecu.png` → `ECU.png` case sensitivity.
  - **Safe fictional name bank (`a40c433`):** Scrubbed all real pro footballer names from `data/character_components/names.json` and expanded every nation from `20×20` to `30×30` (`36,000` ASCII-safe everyday regional combinations, `0` duplicates).
  - **Phase 2 (`8de090d`):** Converted `MainShell.tscn` to a full editable node tree and raised compact mobile bottom-nav breakpoint from `920px` → `1180px`, fixing `1024×600` top-bar overflow.
  - **Phase 3 (`1c3f046`):** Converted `PackBurstParticles.tscn` (`CPUParticles2D`), `PackShopCard.tscn` (`AnimationPlayer` `open_pop`), `PackOpeningView.tscn`, and `CollectionView.tscn`; mounted both inside `MainShell.tscn`. Hit **`0` layout issues across `1280×720`, `1600×720`, and `1024×600`**.
  - **Phase 4 (`0898be4`):** Converted `SquadTacticsView.tscn` (with `@tool` `TacticalPitchBackdrop` + `BenchTabButton`), `PlayerDetailModal.tscn`, and `ClubDesignerModal.tscn`; mounted inside `MainShell.tscn` and wired `PlayerDetailModal.tscn` in `match_view.gd`.
  - **Phase 5 (`6d74abe`):** Converted `MatchdayView.tscn` (scoreboard, pitch stage, editable `HalfTimeOverlay`, `ReplayBanner`, bottom controls, `Stats`/`Ratings`/`Lineups` tabs + all 8 comparison bar rows) and mounted inside `MainShell.tscn`.
  - **Phase 6:** Converted `CharacterPreview.tscn` (mounted inside `MainShell.tscn` — **all 5 views now live in `MainShell.tscn`**!), removed dead `character_card_tile.gd`, and added [`docs/SCENE_ARCHITECTURE.md`](SCENE_ARCHITECTURE.md).
- **Verification:** `check_godot_project.py` (`0` errors, `0` warnings), `check_scripts_compile.gd` (`0` broken), `test_ui_layout.gd` (`0` issues at `1280×720`, `1600×720`, `1024×600`), `--capture-screens` pixel-matched baseline across all screens, plus `--test-match-sim`, `--test-freekicks`, and `--profile-perf`.

---

### DL-073 — New Touchline FC Crest Logo, App Icons, Banner & Docs Branding
- **Date:** 2026-12-29
- **Milestone:** Branding & Export Readiness
- **What changed:**
  - **Generated & deterministically normalized brand suite (`assets/branding/`, `docs/media/logo_banner.png`):**
    - `assets/branding/touchline_crest.png` (`512×512` RGBA, transparent cutout — Dugout Graphite `#0E100F`, Pitch Emerald `#34B36E`, Chalk `#EEF2EF`, diagonal touchline + classic ball, zero AI text, zero edge halos).
    - `assets/branding/app_icon.png` (`512×512` RGBA rounded Dugout Graphite tile with mowed stripes) wired to `project.godot` → `config/icon="res://assets/branding/app_icon.png"` (desktop window, Android launcher, HTML5 favicon).
    - `assets/branding/app_icon_foreground.png` (`432×432` RGBA inside Android's adaptive-icon safe zone).
    - `docs/media/logo_banner.png` (`1280×360` PNG, 2× supersampled) combining the cutout crest with the game's actual **`Jersey15-Regular.ttf`** font, subtle pitch center-circle watermark, and platform chips (`GODOT 4.8`, `GDSCRIPT 2.0`, `ANDROID`, `HTML5 / WEBGL 2`).
    - Added provenance manifest [`assets/branding/asset_manifest.json`](../assets/branding/asset_manifest.json).
  - **Project & Docs:** Removed obsolete `[dotnet]` section from `project.godot`; added the banner header and updated branch notes (`main` = GDScript 2.0, `csharp-backup` tag = C# backup) across `README.md`, `TouchlineFC/README.md`, `docs/MILESTONES.md`, `docs/GAME_LOOP.md`, `docs/MIGRATION_GDSCRIPT.md`, and `docs/DEVLOG.md`.
- **Verification:** `asset_report.py` passed (`ok: true`, `problems: []`) on all 3 RGBA icon PNGs; visually inspected `logo_banner.png` and alpha/scale QA sheet (`32px`–`192px`, checkerboard, and white background).

---

### DL-072 — Complete C# → GDScript 2.0 Port for HTML5 / WebGL 2 & Android (`gdscript-web`)
- **Date:** 2026-12-29
- **Milestone:** Milestone 6 (Platform Port & Export Readiness)
- **Branch Strategy:** Ported strictly on **`gdscript-web`**, keeping **`main` (`a47ce8c`)** untouched as the complete verified C# / .NET 10 backup.
- **What changed:**
  - **All 30 scripts ported to typed GDScript 2.0** (`0` `.cs` files, no `.csproj`/`.sln`, `[dotnet]` removed from `project.godot`):
    - **5 Autoloads:** `AudioManager`, `CharacterComponentLibrary`, `CollectionManager`, `ClubIdentity`, `SquadManager`.
    - **Exact bit-for-bit PRNG parity (`deterministic_random.gd`):** Signed 64-bit two's-complement FNV-1a + SplitMix64 constants verified against C# `ulong`, so existing `user://fiveaside_*.json` saves load identically with zero migration.
    - **Full feature parity:** 12-layer pixel rig + shader material cache, packs/foil/shake/particles, paginated collection (`6/page`) & reserves (`8/page`), eFootball drag-and-drop custom formations, `#1–#99` jersey editor, kit/badge designer, 18 permanent roles, 7v7 match engine (45s halves + 15s HT, offside, VAR, goal replays, 5s penalties, adaptive crowd/foley audio), `Stats`/`Ratings`/`Lineups` tabs, and all 5 CLI flags (`--test-match-sim`, `--test-freekicks`, `--capture-screens`, `--capture-match-frames`, `--profile-perf`).
  - **Docs updated:** Added `docs/MIGRATION_GDSCRIPT.md`; updated `docs/MILESTONES.md`, `docs/GAME_LOOP.md`, `README.md`, and `TouchlineFC/README.md` for **7v7 only**, **18 permanent roles**, and **Android + Browser (HTML5 / WebGL 2 on itch.io)**.
  - **3 minor post-capture fixes verified visually:**
    - `match_view.gd`: Updated `_away_name_label.text = bot_name` in `start_new_live_match()` (now matches commentary: `Harbor Athletic`).
    - `match_view.gd`: Guarded bottom corner HUD updates with `if not _waiting_for_kickoff:` so chips stay hidden on the empty pre-kickoff pitch.
    - `character_preview_controller.gd`: Added unsigned 64-bit hex formatter `_hex_u64(v)` (`Seed 0xEF77366FFBB2D6B6`, no minus sign).
- **Verification:**
  - `check_scripts_compile.gd`: **`scripts checked: 30, broken: 0`** (`CHECK_EXIT=0`).
  - `--test-match-sim` (`SIM_EXIT=0`): `10m` soak `AvgGoals=2.6`, `AvgPasses=90.6`, `AvgShots=16.7 (OnTgt=60%)`, `AvgSaves=7.5`, `DefToGk=15`, `GkLong=27`, `VAR=3 (Ov=3)`, `WorstStall=0.02s`. Tier checks: `BALANCED 8-1-1 (2.2-0.7)`, `MISMATCH 6-3-1 (2.2-1.0)`, `GULF 10-0-0 (3.9-0.5)`. All 18 roles show clear positional/stat separation (`STK 36.7px / DefToGk=2` vs `SWK 68.9px / DefToGk=13` vs `BPG 55.2px / DefToGk=35`).
  - `--test-freekicks` (`FK_EXIT=0`): DEF-FK `+81..+103px`, MID-FK `+115..+122px`, ATT-FK `+267..+275px` with short, wide, long & shot variations.
  - `--profile-perf` (`PERF_EXIT=0`): `AddCoins=2.42ms`, `AddTokens=0.99ms`, `RecordGoal=1.48ms`, `TabCold` (`Col=53.15ms`, `Squad=30.06ms`, `Match=3.48ms`, `Packs=2.88ms`), `OpenGoldPack=29.13ms`, `MatchFrames(90): p50=2.77ms, p95=4.41ms, max=5.46ms`.
  - Visual check (`gdscript_verify/` & `gdscript_verify2/`): All 7 screenshots match C# pixel-for-pixel; confirmed `Harbor Athletic` scoreboard, hidden pre-kickoff corner HUD, and unsigned hex seed.

---

### DL-071 — Upgraded `Matchday → Lineups` Tab (Anti-Overlap Band Pitch, Full Tactics & Bench)
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Broadcast UI Polish)
- **What changed (`MatchView.cs`):**
  - **Club Header Card:** Added live Home vs Away OVR comparison bar and 3-metric summary strip (`Rating`, `Stamina`, `Subs left`).
  - **Anti-Overlap Formation Pitch (`296×248`):** Replaced raw normalized Y mapping (which overlapped `#3 Brouwer` onto `#1 Benali`) with clean **role-based horizontal line bands** (`GK 87.5%`, `DEF 63.5%`, `MID 39.5%`, `ATT 15.5%`) sorted left-to-right per slot so players never collide. Added top-right **live rating badges**, top-left **goal / card badges**, **stamina micro-bars**, and crisp `#num Surname` nameplates.
  - **Complete Tactical Setup:** Expanded from 4 chips to `Style`, `Tackling`, `Marking`, **`Mentality` / `Pressing` / `Tempo` progress meters**, and **`ATT` / `MID` / `DEF` line instruction pills**.
  - **Bench Section:** Added clickable unused **Bench** scout cards (`POS · #num Surname · OVR`) for both Home and Away teams.
- **Verification:** `dotnet build` (`0` warnings / `0` errors), visually inspected `lineups_verify2/04_matchday_lineups.png`.
- **Relaunched live in Godot 4.8.**

---

### DL-070 — Pagination on `My collection` (6/page) & `Squad & tactics → Reserves` (8/page)
- **Date:** 2026-12-29
- **Milestone:** Performance & UX Polish
- **What changed:**
  - **`CollectionView.cs`:** Replaced unbounded scroll grid (71+ simultaneous `SubViewport`s) with instant **6 cards/page (`3×2`)** pagination and a pinned bottom bar (`Prev · Page X / Y · A–B of N · Next`). Automatically resets to page 1 on Position / Rarity / Sort filter changes, removes the obsolete `_pendingCardQueue` frame-streamer, and keeps GPU `SubViewport` usage capped at `6` cards on WebGL 2 & Android.
  - **`SquadTacticsView.cs`:** Added **8 cards/page (`2×4`)** pagination on the `Reserves` tab with a compact pinned pager (`< · Page X / Y · A–B · >`), automatically hidden on `Subs` (`<= 5` players). Full drag-and-drop onto pitch slots and the `Subs` / `Reserves` tabs remains intact.
- **Verification:** `dotnet build` (`0` warnings / `0` errors), inspected live screenshot `pager_verify/02_my_collection.png`.
- **Relaunched live in Godot 4.8.**

---

### DL-069 — Replaced All 34 UI Icons With Crisp `48×48` Vector-Grade Line Icons
- **Date:** 2026-12-29
- **Milestone:** UI Craft & Visual Consistency
- **Audit:** Existing `assets/icons/icon_*.png` were crude `16×16` pixel blobs (`100–185B`) with several confusing/duplicate metaphors (`foul` solid white block, `save` looked like a tooth, `midfield` looked like a dumbbell, `reserves` looked like owl eyes, `surge` & `tackling` were identical lightning bolts, `speed` & `tempo` duplicated double arrows, `intercept` looked like a close `×`).
- **What changed:**
  - Regenerated **all 34 icons** at `384×384` supersampled → `48×48` Lanczos PNG on a unified `24×24` grid (`2.0px` stroke, rounded caps & joins) using authentic football metaphors:
    - Classic soccer ball (`matchday`), tilted referee card (`foul`), goalkeeper glove (`save`), goal frame + rising ball (`shot`), curved pass arrow (`pass`), blocked pass line (`intercept`), `X → O` play diagram (`style`), opposing press arrows (`pressing`), gauge dial (`mentality`), stopwatch (`tempo`), pitch center circle (`midfield`), tactical pitch board (`squad`), crossed duel clash (`tackling`), open-jaw spanner (`dev`), 3-person bench (`reserves`), open match binder (`album`), stacked cards (`collection`), foil booster pack (`packs`), faceted gem (`tokens`), `$` coin (`coins`), fast-forward (`speed`), refresh arrow (`restart`), two-way swap arrows (`subs`), battery (`stamina`), crisp media/audio controls.
  - **`UiTheme.cs` & views (`MainShellController.cs`, `SquadTacticsView.cs`, `MatchView.cs`, `MatchOverlays.cs`):** Set `icon_max_width = 16` and `TextureFilter = Linear` on icon buttons and UI `TextureRect`s (keeping all pixel-art sprites, flags, and pack art strictly on `Nearest`). Fixed `StyleNeutralActiveTab` / `StyleEmeraldPill` so active `Stats` tab icon stays locked at `16px`.
- **Verification:** Reimported all 34 PNGs in Godot 4.8, `dotnet build` (`0` warnings / `0` errors), visually verified contact sheet (`icons_before.png` → `icons_after.png`) and live captures (`icons_verify2/04_matchday.png`).
- **Relaunched live in Godot 4.8.**

---

### DL-068 — Full `/unslop` Craft Polish Pass Across All Screens
- **Date:** 2026-12-29
- **Milestone:** UI Craft & Visual Consistency
- **Direction (Dugout Graphite — Light/Medium Polish):** Tactical, restrained, crisp, tactile. Neutral stadium-slate graphite ramp (`#0E100F`–`#2B312E`), single pitch-emerald accent (`#34B36E`), Jersey 15 font, mowed pixel pitch & `Card48` portraits as the visual moments.
- **Changes applied across all 5 views + overlays:**
  - **Open packs ([`PackManager.cs`](file:///c:/Users/saadv/OneDrive/Desktop/Game-Dev/TouchlineFC/scripts/cards/PackManager.cs), [`PackOpeningView.cs`](file:///c:/Users/saadv/OneDrive/Desktop/Game-Dev/TouchlineFC/scripts/cards/PackOpeningView.cs)):** Tightened pack names/copy (`Bronze pack`, `Silver pack`, `Gold pack`, removed hype subtitles `"Great for building squad depth"`, `"High Legend Odds"`), balanced `Open` button spacing, and replaced the empty stage prompt with **3 quiet numbered card-slot silhouettes (`1`, `2`, `3`)**.
  - **My collection ([`CollectionView.cs`](file:///c:/Users/saadv/OneDrive/Desktop/Game-Dev/TouchlineFC/scripts/cards/CollectionView.cs)):** Eliminated the right-inspector scrollbar on `1280×720` (`separation 12→8`, preview `184→164`, `ScrollActive = false`), removed redundant `· Fixed play style` and double-plus `+ +10`, and formatted internal IDs (`JerseyPatternId`, `Build`) in sentence case.
  - **Squad & tactics ([`SquadTacticsView.cs`](file:///c:/Users/saadv/OneDrive/Desktop/Game-Dev/TouchlineFC/scripts/squad/SquadTacticsView.cs), [`TacticsConfig.cs`](file:///c:/Users/saadv/OneDrive/Desktop/Game-Dev/TouchlineFC/scripts/squad/TacticsConfig.cs)):** Renamed heading to `Squad & tactics`, replaced debug `(!)` with `*`, sentence-cased trade-off copy, and compacted the Tactical clipboard (`separation 10→6`, dropdown `38→32`, steppers `34→28`) so **all 9 levers + full Trade-off analyzer fit above the fold with zero clipping**.
  - **Matchday & overlays ([`MatchView.cs`](file:///c:/Users/saadv/OneDrive/Desktop/Game-Dev/TouchlineFC/scripts/match/MatchView.cs), [`MatchOverlays.cs`](file:///c:/Users/saadv/OneDrive/Desktop/Game-Dev/TouchlineFC/scripts/match/MatchOverlays.cs)):** De-shouted competing bright greens (`StyleNeutralActiveTab` matching the top bar underline, off-white primary `Kick off` CTA with quiet secondary `Subs & tactics`), toned stat comparison bars to `#34B36E` vs `#C4555A` with neutral labels, aligned `Ratings` rows (`22px` position column + hairline `11px` role pills), bumped `Lineups` tactics chips to `11px/14px` floor, converted set-piece strip to en-dash prose (`Corners 0–0 · FK 0–0 · Throws 0–0 · Off 0–0 · VAR 0`), and removed screaming uppercase/exclamation marks from Goal, Penalty, and VAR overlays.
- **Verification:** `dotnet build` (`0` warnings / `0` errors). Visually inspected all 7 before/after screenshots (`unslop_before/` → `unslop_after/`).
- **Relaunched live in Godot 4.8.**

---

### DL-067 — Permanent Per-Player Play Styles Replace Special Abilities Completely
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Card Identity & Tactical Integrity)
- **What changed:**
  - **`CharacterData.cs` & `CharacterGenerator.cs`:** Removed `SpecialAbilityName` / `SpecialAbilityDesc` and `AssignSpecialAbility(...)`. Every generated player now receives a **permanent, non-changeable `RoleStyle`** (`3 GK · 5 DEF · 5 MID · 5 ATT`) deterministically seeded from their `PlayerId` (`38%` weighted toward their stat-matched `PickSmartDefault`, `62%` across all roles for their position so pack pulls and the transfer market stay diverse).
  - **`CardView.cs`:** Replaced the special ability subtitle on card fronts with `{roleInfo.Name} · {roleInfo.ShortCode}` in the role's accent color, and fixed nameplate vertical clipping (`padV: 6`, `separation: 3`, `font_size: 20`, `TrimEllipsis`).
  - **`CollectionView.cs`:** Replaced Special Ability block in the inspector with `{Name} ({ShortCode}) · Fixed play style` plus green `+ Strength` and red `− Trade-off` lines.
  - **`SquadManager.cs` & `TacticsConfig.cs`:** Removed mutable `PlayerRoleStyles` dictionary, `SetRoleStyle(...)`, and `KeeperStyle` trade-off branches; `GetRoleStyle(player)` now simply returns `player.RoleStyle`.
  - **`MatchCommand.cs` & `MatchSimulationEngine.cs`:** Removed `SetKeeperStyle` and `SetPlayerRole` commands (play styles are locked to the card; substitutions swap in a player with a different role). Match engine initializes `agent.RoleStyle = player.RoleStyle` directly (and updates on substitution). Kept `DebugSetAgentRole` for headless `--test-match-sim` verification only.
  - **`PlayerDetailModal.cs`, `SquadTacticsView.cs`, `MatchOverlays.cs`, `MatchView.cs`:** Removed all editable role / keeper-style dropdowns. Player modals now display the fixed role badge + `+ Strength` / `− Trade-off` read-only. Added colored role badge pills (`SWK`, `STP`, `WBK`, `B2B`, `DLP`, `PCH`, `F9`, etc.) on Subs/Reserves cards as well as Starting 7 pitch cards, and removed the redundant `Keeper style` chip from `Lineups`.
  - **`MainShellController.cs`:** Updated `--test-match-sim` `[KEEPER]` loop to test the 3 permanent GK roles (`ShotStopper`, `SweeperKeeper`, `BallPlayingGk`).
- **Verification:** Zero leftover references to `SpecialAbility`, `SetPlayerRole`, `PlayerRoleStyles`, or `SetRoleStyle`. `dotnet build` (`0` warnings / `0` errors). `--test-match-sim` (0 leaks, `WorstBallStall = 0.02s`, `AvgFT Stamina = 66.6%`):
  - **Core 10m:** `AvgGoals=3.3`, `AvgPasses=91.3`, `AvgShots=18.3 (OnTgt=62%)`, `AvgSaves=8.1`, `DefToGk=14`, `VAR=4 (Overturned=2)`.
  - **GK (3):** `ShotStopper` `35.4px / DefToGk=0 / GkLong=15 / Goals=2.2` · `SweeperKeeper` `69.6px / DefToGk=20 / GkLong=8` · `BallPlayingGk` `55.2px / DefToGk=26 / GkLong=2`.
  - **DEF (5):** `Stopper X=342` · `Cover X=284 Stam=73.4%` · `WingBack X=322 Stam=60.1%` · `BallPlay X=296` · `Libero X=321`.
  - **MID (5):** `Anchor X=414 Stam=64.7%` · `BoxToBox Stam=44.7%` · `Playmaker Pas=9.0` · `Destroyer Tkl=4.9` · `AttMid X=503 Sho=1.7`.
  - **ATT (5):** `Poacher Sho=7.4` · `TargetMan X=595` · `FalseNine X=562 Pas=14.2` · `InsideFwd Sho=6.0` · `PressFwd Stam=53.1% Tkl=6.2`.
- **Relaunched live in Godot 4.8.**

---

### DL-066 — 18 Per-Player Play Styles (3 GK · 5 DEF · 5 MID · 5 ATT) With Real Simulation Impact
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Deep Per-Player Tactics)
- **What changed:**
  - **Added [`scripts/squad/PlayerRoleStyle.cs`](file:///c:/Users/saadv/OneDrive/Desktop/Game-Dev/TouchlineFC/scripts/squad/PlayerRoleStyle.cs):** 18 individual roles (`3 GK`, `5 DEF`, `5 MID`, `5 ATT`) with short codes, accent colors, strength/trade-off copy, and `PickSmartDefault(player, slotRole)` stat-matched assignment:
    - **GK (3):** `ShotStopper` (`STK`), `SweeperKeeper` (`SWK`), `BallPlayingGk` (`BPG`).
    - **DEF (5):** `Stopper` (`STP`), `CoverDefender` (`COV`), `BallPlayingDef` (`BPD`), `WingBack` (`WBK`), `Libero` (`LIB`).
    - **MID (5):** `AnchorMid` (`ANC`), `BoxToBox` (`B2B`), `DeepPlaymaker` (`DLP`), `BallWinner` (`BWM`), `AttackingMid` (`AM`).
    - **ATT (5):** `Poacher` (`PCH`), `TargetMan` (`TGT`), `FalseNine` (`F9`), `InsideForward` (`INF`), `PressingForward` (`PFW`).
  - **`SquadManager.cs`:** Added persistent `PlayerRoleStyles` dictionary (`user://fiveaside_squad.json`), `GetRoleStyle(...)`, and `SetRoleStyle(...)` (syncing GK role with `Tactics.KeeperStyle`).
  - **`MatchCommand.cs` & `MatchSimulationEngine.cs`:** Added `MatchCommandType.SetPlayerRole` (Option B multiplayer-ready) and wired every role's real `AvgX` positioning, wing/center Y shape, box-crash runs, offside shoulder margin, `DEF → GK` back-pass demand, long/through-ball weights, pass scatter, dribble speed, tackle power, foul rate, save chance, and stamina drain.
  - **`PlayerDetailModal.cs`:** Added `Play style` dropdown (with short badge + green Strength / red Trade-off lines) working **pre-match AND live mid-match**, plus read-only scouting on Away opponents.
  - **`SquadTacticsView.cs`:** Added colored role badge pills (`SWK`, `STP`, `WBK`, `B2B`, `DLP`, `PCH`, `F9`, etc.) on every Starting 7 pitch card and synced the `Keeper style` dropdown to the starting GK's 3 roles.
  - **`MatchOverlays.cs` (`LiveSubsOverlay`):** Added live `Player role` dropdown for the selected starter inside `Subs & tactics` (plus 3-option `Keeper style`).
  - **`MatchView.cs`:** Applies every Home starter's saved `PlayerRoleStyle` at kick-off, shows `POS·CODE` pills in `Ratings`, and lets clicking any player in `Ratings`/`Lineups` edit Home roles live or scout Away roles.
  - **`MainShellController.cs`:** Added full `[ROLE]` benchmark for all 15 outfield roles alongside the 3 GK roles inside `--test-match-sim`.
- **Verification:** `dotnet build` (`0` warnings / `0` errors), `--test-match-sim` (0 leaks, `WorstBallStall = 0.02s`, `AvgFT Stamina = 68.1%`):
  - **GK:** `ShotStopper` `36.0px` / `DefToGk=5` / `GkLong=23` / `Goals=2.5` · `SweeperKeeper` `68.7px` / `DefToGk=20` / `GkLong=6` · `BallPlaying` `55.9px` / `DefToGk=34` / `GkLong=3`.
  - **DEF:** `Stopper` `X=321 F=1.00` · `Cover` `X=267 Stam=72.7%` · `WingBack` `X=317 Stam=59.7%` · `Libero` `X=315 Pas=5.6`.
  - **MID:** `Anchor` `X=422 Stam=63.3%` · `BoxToBox` `X=441 Stam=44.9%` · `DeepPlaymaker` `X=454 Pas=9.5` · `BallWinner` `X=461 F=0.80` · `AttackingMid` `X=501 Sho=1.1`.
  - **ATT:** `Poacher` `X=606 Sho=6.0` · `TargetMan` `X=588 Pas=12.8` · `FalseNine` `X=551 Pas=16.4` · `InsideForward` `X=581 Sho=6.2` · `PressingForward` `X=600 Stam=53.1%`.
- **Relaunched live in Godot 4.8.**

---

### DL-065 — Empty Pitch Before Kick-Off (Players Wait in Tunnel Until `Kick off` Is Clicked)
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Polish)
- **What changed (`MatchView.cs`):**
  - Added `_waitingForKickoff` state in `PreparePreviewMatch()`.
  - Before the user clicks `Kick off`, all 14 players stay hidden in the center tunnel (`Visible = false`, `Modulate.A = 0`) with no team rings, nameplates, carrier tag, or FIFA corner HUD chips — leaving a clean empty pitch with the ball on the center spot.
  - Clicking `Kick off` (or `Restart` / `Play next match`) smoothly jogs both teams out from the tunnel onto their kickoff positions over `1.15–1.25s`, then blows the whistle to start play.
- **Verification:** `dotnet build` (`0` warnings / `0` errors), relaunched live in Godot 4.8.

---

### DL-064 — Keeper Play Style (`Balanced / Shot-Stopper / Sweeper Keeper / Ball-Playing`)
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Tactical Depth)
- **What changed:**
  - **`TacticsConfig.cs`:** Added `KeeperStyle` enum (`Balanced`, `ShotStopper`, `SweeperKeeper`, `BallPlaying`) with automatic JSON save persistence and live trade-off analyzer notes.
  - **`MatchCommand.cs`:** Added `MatchCommandType.SetKeeperStyle` so live mid-match GK role changes sync deterministically (Option B multiplayer-ready).
  - **`MatchSimulationEngine.cs`:**
    - **`ShotStopper`:** Hugs goal line (`34px`), sweeps deep box (`< 92px`), safer long clearances (`28%` open / `34%` goal kick), fewer back-passes, **`+5%` shot-stopping bonus**.
    - **`Balanced`:** Standard `38–52px` positioning, `< 134px` box sweep, balanced buildup & back-passes.
    - **`SweeperKeeper`:** Steps **way ahead** (`54–122px` in possession, sweeps loose through-balls up to `222px`), acts as a high outlet, slight `-4%` save penalty when caught far off line (`> 56px`).
    - **`BallPlaying`:** Opens passing angles (`48–86px`, shifts laterally toward ball-side `DEF`), strongly requests `DEF → GK` back-passes (`+118..+178`), rapid short ground buildup (`2%` open / `4%` goal kick long balls, `0.80×` scatter).
  - **`SquadTacticsView.cs`:** Added `Keeper style` dropdown (with `save` icon + hover `InfoPopoverBadge`) in the Tactical Clipboard.
  - **`MatchOverlays.cs` (`LiveSubsOverlay`):** Added live `Keeper style` dropdown in `Subs & tactics` (dispatched via `MatchCommandType.SetKeeperStyle`).
  - **`MatchView.cs`:** Varied rival Away bots' `KeeperStyle` deterministically (`botSeed % 4`) and added a `Keeper style` chip in the `Lineups` sidebar tab.
  - **`MainShellController.cs`:** Added 4-style `[KEEPER]` benchmark to `--test-match-sim`.
- **Verification:** `dotnet build` (`0` warnings / `0` errors), `--test-match-sim` (6 matches per style, 0 leaks):
  - `ShotStopper`: `AvgGkLineDist = 37.4px`, `DefToGk = 2`, `GkLong = 20`, `AvgGoals = 1.3`.
  - `Balanced`: `AvgGkLineDist = 41.7px`, `DefToGk = 6`, `GkLong = 13`, `AvgGoals = 3.3`.
  - `SweeperKeeper`: `AvgGkLineDist = 70.9px`, `DefToGk = 8`, `GkLong = 8`, `AvgGoals = 2.5`.
  - `BallPlaying`: `AvgGkLineDist = 55.6px`, `DefToGk = 22`, `GkLong = 4`, `AvgGoals = 3.0`.
- **Relaunched live in Godot 4.8.**

---

### DL-063 — Matchday Realism Overhaul (Video Critique Fixes), `DEF → GK` Back-Passes, 2nd-Half Tunnel Re-Entry Sync & Warm Crowd Audio
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Realism & Polish)
- **Root causes identified from `Recording 2026-12-29 123947.mp4` (`3m 12s`) & user testing:**
  1. `DEF → GK` back-passes were impossible (`PassToBestTeammate` excluded `GK` from candidate teammates).
  2. 2nd-half play started while players were still jogging out from the tunnel (`_tunnelWalkProgress` faded over `~1.8s` while `_engine._kickoffFreezeTimer` was only `0.65s`, and `ElapsedPlaySeconds` ticked during kickoff freeze).
  3. GK spammed lofted `LONG BALL!` punts (hard `passDist > 385f` threshold forced lofts from `x = 38`).
  4. Defenders stayed too deep during attacks (`DropDeep` left a ~300px gap behind final-third possession).
  5. Stamina barely drained (`88%` avg at FT), reducing substitution relevance.
  6. Midfield clustering (`minSep = 22px` for opponents) caused 3–5 player pile-ups.
  7. Minor UI/overlay bugs: `Pause` button stayed enabled at FT; `GOAL`/`CONCEDED` banner lingered over kickoff; `VAR CHECK` pitch callout overlapped the VAR broadcast overlay; callout nudge spacing was slightly tight (`24px`).
  8. Procedural crowd bed sounded slightly airy/hissy; whistle ran slightly sharp.
- **Fixes applied:**
  - **`MatchSimulationEngine.cs`:**
    - Enabled safe **`DEF → GK` back-passes** when in own half (strong preference under pressure `< 120px`, requires clear lane `ComputeLaneBlockRisk <= 0.45f`, tracked in `Stats.DefToGkPasses`).
    - Raised GK ground-pass threshold (`385f → 520f` unless `PlayStyle.LongBall`) + bonus for open `DEF`/`MID` ground buildup; lowered Goal Kick loft rate (`0.55/0.22 → 0.48/0.14`).
    - Added dynamic **attacking `DEF` squeeze-up** (`+88px` lerp when owning ball past halfway) while preserving tactical `DropDeep < HoldPosition < PushForward` spread.
    - Tuned **role-weighted stamina drain** (~2.2× movement + `0.38/s` carrier dribble drain, reduced idle regen `0.12 → 0.06/s`), landing FT average right in the `62–72%` window.
    - **Anti-cluster spacing:** teammate `minSep = 44px`, off-ball opponent `minSep = 27px`, active ball-carrier duel `minSep = 20px` with `27px` tackle reach (`32px` GK).
    - Moved `_kickoffFreezeTimer` check **before** `ElapsedPlaySeconds += dt;` so the clock stays frozen until players settle; set 2nd-half kickoff freeze to `1.45s` and `GoalCelebrationSeconds = 1.45f`.
    - Removed duplicate `VAR CHECK` floating pitch callout (VAR broadcast card displays it cleanly).
  - **`MatchView.cs`:**
    - Synced **1st-half & 2nd-half tunnel walk-outs** (`_kickoffWalkTimer = 1.25s`, `_tunnelWalkProgress = 0f`) and **gated `_engine.Step(...)` while `_kickoffWalkTimer > 0f`** so play NEVER starts before every player reaches their kickoff position (even at `2x` / `4x` speed!).
    - Disabled `_pauseBtn` at Full Time (`FT`) and re-enabled on restart.
    - Dismissed `_goalOverlay` cleanly the moment `GoalCelebration` transitions back to kickoff.
    - Cleared active floating callouts when `VarCheck` starts; bumped callout overlap nudge spacing `24px → 28px`.
  - **`AudioManager.cs`:**
    - Replaced raw white-noise component in `BuildStadiumCrowdLoop` with a **warm `~260–900 Hz` bandpass murmur** (less wind/ocean hiss).
    - Lowered idle crowd bed **`-4 dB`** (`-28..-17.5 dB`), softened referee whistle **`-2 dB`** (`-11.5 dB`), slowed FT crowd loop fade-out (`6.0 → 1.8`), and added `FadeOutCrowdSwell(...)`.
  - **`MainShellController.cs`:** Excluded `MatchPhase.VarCheck` from the headless ball-stall detector (previously mistook `2.15s` VAR reviews for stalls) and added `GKLong`, `DefToGk`, and `[STAMINA] AvgFT / AvgMID@70'` metrics to `--test-match-sim`.
- **Verification:** `dotnet build` (`0` warnings / `0` errors), 40-match `--test-match-sim` soak test (0 leaks):
  - `AvgGoals = 3.0`, `AvgPasses = 81.9`, `AvgShots = 16.0 (OnTgt 67%)`, `AvgSaves = 7.8`, `AvgTackles = 48.4`, `AvgFouls = 5.8`, `WorstBallStall = 0.02s`, `MaxSetPieceStep = 4.37px`.
  - `LongBalls = 122 (GKLong = 22)`, `DefToGk = 10` (~1/match), `ThrowIns = 13`, `Corners = 15`, `FreeKicks = 56`, `Penalties = 2`, `VAR = 2`, `ReplayBuf = 96f`.
  - **`STAMINA`:** `AvgFT = 67.9%`, `AvgMID@70' = 69.7%`.
  - **`DEFLINE`:** `DropDeep = 289 (Atk 300)` → `HoldPosition = 334 (Atk 329)` → `PushForward = 335 (Atk 361)`.
  - **`TIER`:** `Rare vs Rare = 4-3-3 (1.7-1.5)` · `Epic vs Rare = 6-3-1 (2.2-0.9)` · `Legendary vs Common = 9-1-0 (3.0-0.6)`.
- **Relaunched live in Godot 4.8.**

---

### DL-062 — Fixed Player Rings, Labels & Trails During Kickoff, Halftime, Dugout Subs & Replay
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Bug Fix)
- **Root cause:** `PixelPitchDrawer._Draw()` previously drew player circles, stamina bars, yellow cards, and live ball trails at `agent.Position` instead of each sprite's animated `node.Position` / `node.Modulate.A`, causing rings and nameplates to stay frozen on the pitch during kickoff tunnel walk-out, halftime/full-time tunnel walk-off, dugout substitutions, and slow-mo goal replays.
- **Fix (`MatchView.cs`):**
  - Linked `PixelPitchDrawer.AgentVisuals` directly to the live `(MatchAgent, CharacterRenderer)` list so every team ring, stamina bar, and yellow card tracks the sprite's **exact rendered position and fade alpha**.
  - During **Halftime / Full Time / Goal Replay**, hid thick highlight rings, live ball trail, and stale carrier pills; synced nameplates to replay frame positions in `0.60×` slow motion.
  - Hidden carrier pill during kickoff tunnel walk-out and anchored it to `ownerNode.Position`.
- **Verification:** `dotnet build` (`0` warnings / `0` errors), relaunched live in Godot 4.8.

---

### DL-061 — Housekeeping: Fixed Exit Leak, Starter `#1–#11` Priority, Mobile Audit & Synced Milestones
- **Date:** 2026-12-29
- **Milestone:** Pre-Milestone 3B Cleanup
- **What changed (`MainShellController.cs`, `SquadManager.cs`, `docs/MILESTONES.md`):**
  - **Fixed exit leak warning (`1 RID CanvasItem / 2 ObjectDB instances leaked`):** Removed accidental duplicate `_squadView = new SquadTacticsView` instantiation in `MainShellController.cs` (caught immediately via `Node.PrintOrphanNodes()`). Verified **zero** leak warnings on exit!
  - **Starter-priority `#1–#11` jersey numbers:** Added `SquadManager.PrioritizeStarterJerseyNumbers(bool forceReset = false)` called on first-time assignment inside `EnsureValidLineup()` so the Starting 7 gets first pick of classic `#1–#11` shirts (`GK → #1`, `DEF → #2–#5`, `MID → #6/#8/#10`, `ATT → #7/#9/#11`) before bench/reserves.
  - **Mobile locked to Sensor Landscape (`project.godot`):** Set `window/handheld/orientation=4` (`sensor_landscape`) so Android and Web always stay in landscape orientation for the 7v7 pitch, keeping `aspect="expand"` for wide phones.
  - **Synced `docs/MILESTONES.md`:** Replaced stale `5v5` / `8–16` / `Touchline Surge` entries with current locked **`7v7` only**, **`10–20` squad (`12` starter)**, pure tactics & subs, Offside/VAR/Replay, Club Kits & Badges, procedural Audio, Smart Tactical AI, and Performance wins.
- **Verification:** `dotnet build` (`0` warnings / `0` errors), headless exit clean with **0 leak warnings**, relaunched live in Godot 4.8.

---

### DL-061 — Housekeeping: Fixed Exit Leak, Starter `#1–#11` Priority, Mobile Audit & Synced Milestones
- **Date:** 2026-12-29
- **Milestone:** Pre-Milestone 3B Cleanup
- **What changed (`MainShellController.cs`, `SquadManager.cs`, `docs/MILESTONES.md`):**
  - **Fixed exit leak warning (`1 RID CanvasItem / 2 ObjectDB instances leaked`):** Removed accidental duplicate `_squadView = new SquadTacticsView` instantiation in `MainShellController.cs` (caught immediately via `Node.PrintOrphanNodes()`). Verified **zero** leak warnings on exit!
  - **Starter-priority `#1–#11` jersey numbers:** Added `SquadManager.PrioritizeStarterJerseyNumbers(bool forceReset = false)` called on first-time assignment inside `EnsureValidLineup()` so the Starting 7 gets first pick of classic `#1–#11` shirts (`GK → #1`, `DEF → #2–#5`, `MID → #6/#8/#10`, `ATT → #7/#9/#11`) before bench/reserves.
  - **Mobile locked to Sensor Landscape (`project.godot`):** Set `window/handheld/orientation=4` (`sensor_landscape`) so Android and Web always stay in landscape orientation for the 7v7 pitch, keeping `aspect="expand"` for wide phones.
  - **Synced `docs/MILESTONES.md`:** Replaced stale `5v5` / `8–16` / `Touchline Surge` entries with current locked **`7v7` only**, **`10–20` squad (`12` starter)**, pure tactics & subs, Offside/VAR/Replay, Club Kits & Badges, procedural Audio, Smart Tactical AI, and Performance wins.
- **Verification:** `dotnet build` (`0` warnings / `0` errors), headless exit clean with **0 leak warnings**, relaunched live in Godot 4.8.

---

### DL-060 — Pitch Animations, Tunnel/Dugout Walk-On/Off, Away AI Subs, Clickable Scouting & Tactical Lines
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday Polish & Core Selling Point Complete)
- **What changed (`CharacterRenderer.cs`, `PlayerDetailModal.cs`, `MatchSimulationEngine.cs`, `MatchView.cs`):**
  - **Procedural `Pitch24` Match Animations (`SetMatchMotion`):** Running stride hop & forward lean scaled by velocity, punchy kick lunge on `KickAnimTimer`, lateral GK dive stretch on nearby shots, and rhythmic jump bounces on goal celebrations.
  - **Tunnel & Dugout Walk-On / Walk-Off Visuals:**
    - Subtle **Home & Away dugout boxes** + **center tunnel entrance** drawn on the bottom touchline.
    - **Kickoff (`00'`):** Players smoothly jog out from the tunnel onto their kickoff spots (`1.15s`) when hitting **`Kick off`**.
    - **Halftime & Full Time:** Players jog down toward the tunnel entrance and softly fade out.
    - **Substitutions (both Home & Away!):** Outgoing player jogs off to their dugout and fades out while the fresh incoming player sprints in from the dugout onto their live pitch slot.
  - **Away AI Fatigue Substitutions:** Added `AwayBench` (`5` rival bench players), `AwaySubsUsed`, and deterministic `60'/70'/78'` fatigue substitutions routed through `MatchCommandType.Substitute` with commentary & timeline markers.
  - **Clickable Players in Matchday `Ratings` & `Lineups`:** Added `PlayerDetailModal.OpenForMatchScout(...)` so clicking any **Home** player opens their full editable profile (stats, season record, shirt `#`, Train) and clicking any **Away** player opens a read-only scouting report.
  - **`Lines` Tactical Overlay Toggle:** Button in the scoreboard toggles dashed **Home & Away offside lines**, **DEF compact block chains**, and a faint **ball-carrier direction arrow**.
- **Verification:** `dotnet build` (`0` warnings / `0` errors), inspected `dl060_verify/04_matchday.png`, 40-match soak clean (`AvgGoals=1.8`, `AvgPasses=82.2`, `MaxSetPieceStep=4.22px`), launched live in Godot 4.8.

---

### DL-059 — Visual Matchday Sidebar (`Ratings` Portraits & `Lineups` Mini-Pitch Formation)
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (UI/UX Visual Cohesion)
- **What changed (`MatchView.cs`):**
  - **Visual `Ratings` Tab:** Replaced plain text rows with framed **`Card48` pixel bust portraits** (wearing exact matching matchday team kits!), **country flags**, **`POS #NUM Surname`**, real **color-coded stamina bars**, **pixel icon pills** (`goal`, `assist`, `save`, `tackle`, yellow/red card rectangle), and **framed color-coded rating pills** — updated smoothly **in-place** every `0.35s` with zero flicker.
  - **Visual `Lineups` Tab:** Added **`Home | Away` toggle**, club header card with **real team crest badge** (`_awayBadgeShape`/`_awayBadgeEmblem` matching the scoreboard!), formation label & `OVR` pill, a **mowed vertical mini-pitch (`280×290`)** showing all 7 starters in their exact formation coordinates with **pixel sprites & `#NUM Surname` tags**, plus a 2×2 **icon-backed tactics grid** (`Style`, `Tackling`, `Mentality`, `Pressing`).
  - Matched both tabs' accents dynamically to each team's actual kit primary color (e.g., Royal Blue for Harbor Athletic).
- **Verification:** `dotnet build` (0 warnings, 0 errors), visually inspected `04_matchday_ratings.png` and `04_matchday_lineups.png`, relaunched live in Godot 4.8.

---

### DL-058 — Smart Tactical Football AI (Offside-Aware Runs, Lane Vision, Cutbacks & Adaptive Opponents)
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Core Selling Point — Tactical AI Overhaul)
- **What changed (`MatchSimulationEngine.cs`, `MatchOverlays.cs`, `MatchView.cs`):**
  - **Shared Offside Line (`GetOffsideLineX` / `IsAgentOffside`):** Single source of truth shared by the **referee**, **off-ball attackers**, and **passer vision** (now enforced on **both** ground passes and open-play lofted long balls; immune on Throw-Ins, Corners, and Goal Kicks).
  - **Offside-Aware Attacking Runs (`ComputeAgentTarget`):** Strikers and supporting runners now read the shoulder of the second-to-last defender (`holdMargin` scaled by `PAC`/`SHO`/stamina so elite forwards time runs razor-tight while raw/tired players gamble closer to the line).
  - **Passing-Lane Occlusion (`ComputeLaneBlockRisk`):** Real segment-distance check against every opponent standing between passer and receiver; smart high-`PAS` playmakers thread passes around pressing blocks or switch wide instead of kicking straight into defenders.
  - **Offside-Aware Passer Vision (`PassToBestTeammate`):** Penalizes offside receivers scaled by `PAS` so smart playmakers recycle or pick onside runners.
  - **Byline Cutbacks & Double-Team Recycling (`HandleBallCarrier`):** Wide attackers near the byline look for pull-back **`CUTBACK!`** passes to onside teammates arriving at the penalty spot; double-teamed carriers (`2+` opponents within `58px`) trigger faster recycling passes.
  - **Smart Away AI Style Adaptation:** Trailing Away bots outshot after `56'` automatically switch play style (`CounterAttack` / `WingPlay`).
  - **Matching Rival FIFA Corner HUD Color:** Added `FifaCornerPlayerHud.SetTeamAccent(...)` so both bottom corner chips match their team's actual kit color (`Home` custom primary, `Away` rival primary).
- **Verification (40-match soak):** `AvgPasses: 73.1 → 82.2` (+12%), `LongBalls: 176 → 163`, `Fouls: 5.7 → 4.8/m`, `AvgGoals=1.8`, `OnTgt=64%`, `Rare vs Rare = 3-3-4`, `Epic vs Rare = 6-3-1`, `Legendary vs Common = 10-0-0`, `MaxSetPieceStep=4.22px`, `MOTM=8.6`. `dotnet build` (`0` warnings / `0` errors), launched live in Godot 4.8.

---

### DL-057 — Uniform Matchday Team Kits, Club Identity & Custom Badge Designer
- **Date:** 2026-12-29
- **Milestone:** Milestone 3A / 4 (Club Customization & Visual Cohesion)
- **Root cause:** `BuildTeamKitAppearance` previously overrode jersey colors only — leaving every player with their individual card's `JerseyPatternId` (`stripes`, `hoops`, `sash`, `chevron`, `halves`), so teammates looked mismatched on Matchday.
- **What changed (`ClubIdentity.cs`, `ClubBadgeControl.cs`, `ClubDesignerModal.cs`, `MainShellController.cs`, `SquadTacticsView.cs`, `MatchView.cs`):**
  - Added persistent `ClubIdentity` (`user://fiveaside_club.json`) storing **Club Name**, **Badge** (`6` shapes × `6` emblems × primary/secondary colors), **uniform Home Outfield Kit** (`Solid / Stripes / Hoops / Band / Halves / Sash / Chevron` + jersey/trim/shorts/socks colors), and **GK Kit**.
  - Added `ApplyHomeKit` / `ApplyAwayKit` (with automatic **color-clash guard** for away bots) so **every single player** on the pitch wears the exact same matching kit colors **and** pattern across Matchday, Subs modal, FIFA Corner HUD, Goal cards, and Penalty Goal GK.
  - Added crisp procedural vector `ClubBadgeControl` displayed in the **top-left header** (clickable to open the designer!), **Matchday scoreboard** (both Home & unique Away rival badges), and the **`ClubDesignerModal`** (`Kit & badge` button in **Squad & tactics**).
- **Verification:** `dotnet build` (0 warnings, 0 errors), visually inspected `03_squad_tactics.png` & `04_matchday.png`, relaunched live in Godot 4.8.

---

### DL-056 — Right Sidebar Tab Switcher (`Stats | Ratings | Lineups`) & Away Summary Ratings
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday Broadcast Telemetry)
- **What changed (`MatchView.cs`, `MatchOverlays.cs`):**
  - Added a sleek 3-tab switcher at the top of the Matchday right sidebar:
    - **`Stats`:** Live comparison bars, `CRN / FK / THR / OFF / VAR` strip, and commentary ticker.
    - **`Ratings`:** Live **`Home | Away`** player ratings (`4.0–10.0`) sorted descending, with `#`, slot, surname, stamina `%`, goals/assists/saves/tackles/cards, refreshing every `0.35s` (only when visible!).
    - **`Lineups`:** Both teams' **formations** (with `(Custom)` badge), **team OVR**, **tactics** (`Style`, `Ment`, `Press`, `Tackling`), and full 7-player starting rosters with `#` and OVR.
  - Added a **`Home | Away` toggle** directly inside **`FullTimeSummaryOverlay`** so managers can inspect **both** teams' final match ratings (e.g., an opposing MOTM) right after full time.
- **Verification:** `dotnet build` (0 warnings, 0 errors), visually inspected `04_matchday.png`, relaunched live in Godot 4.8.

---

### DL-056 — Right Sidebar Tab Switcher (`Stats | Ratings | Lineups`) & Away Summary Ratings
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday Broadcast Telemetry)
- **What changed (`MatchView.cs`, `MatchOverlays.cs`):**
  - Added a sleek 3-tab switcher at the top of the Matchday right sidebar:
    - **`Stats`:** Live comparison bars, `CRN / FK / THR / OFF / VAR` strip, and commentary ticker.
    - **`Ratings`:** Live **`Home | Away`** player ratings (`4.0–10.0`) sorted descending, with `#`, slot, surname, stamina `%`, goals/assists/saves/tackles/cards, refreshing every `0.35s` (only when visible!).
    - **`Lineups`:** Both teams' **formations** (with `(Custom)` badge), **team OVR**, **tactics** (`Style`, `Ment`, `Press`, `Tackling`), and full 7-player starting rosters with `#` and OVR.
  - Added a **`Home | Away` toggle** directly inside **`FullTimeSummaryOverlay`** so managers can inspect **both** teams' final match ratings (e.g., an opposing MOTM) right after full time.
- **Verification:** `dotnet build` (0 warnings, 0 errors), visually inspected `04_matchday.png`, relaunched live in Godot 4.8.

---

### DL-055 — Offside Law, Broadcast VAR Checks & 0.6× Slow-Motion Goal Replays
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Real-Football Matchday Realism)
- **What changed (`MatchCommand.cs`, `MatchSimulationEngine.cs`, `MatchOverlays.cs`, `MatchView.cs`, `MainShellController.cs`):**
  - **Real-Life Offside Law:** Evaluated at the exact moment a pass is struck (`EvaluateOffsideAtPass`) — flags receivers who are in the opponent's half, ahead of the ball, and beyond the second-to-last defender (immune on Throw-Ins, Corners, and Goal Kicks; cleared on opponent touch). Blows the whistle (`OFFSIDE!`) when the flagged attacker touches the ball, awarding an indirect Free Kick.
  - **Broadcast `VAR CHECK` (`MatchPhase.VarCheck`, `VarCheckOverlay`):** Deterministic `2.15s` review triggered on borderline penalties (`52%`, `35%` overturn rate) and borderline 2nd-yellow red cards (`60%`, `45%` overturn rate). Displays a cyan scanning bar + dramatic emerald **`CONFIRMED`** / coral **`OVERTURNED`** stamp, whistle, and crowd swell.
  - **Instant Slow-Motion Goal Replay (`0.60×`):** Lightweight `30 Hz` ring buffer (`96` snapshots = last `3.2s`, `~18 KB` RAM, zero GC pressure). After any goal, a **`Replay`** button appears in the scoreboard to watch the buildup → strike → goal in `0.60×` slow motion right on the live pixel pitch with a **`● REPLAY 0.6x` / `Skip`** badge.
  - **HUD Counters:** Added `OFF` and `VAR` counts to the Match Stats strip (`CRN · FK · THR · OFF · VAR`).
- **Verification (40-match soak):** `Offsides=8/10m`, `VAR=1/10m` (`VarDurationSeconds=2.15s`), `ReplayBuf=96f`, `AvgGoals=2.3`, `OnTgt=58%`, `Corners=14/10m`, `ThrowIns=16/10m`, `FreeKicks=62/10m`, `Fouls=5.7/m`, `Rare vs Rare = 3-3-4`, `Epic vs Rare = 6-3-1`, `Legendary vs Common = 10-0-0`. `dotnet build` (`0` warnings / `0` errors), launched live in Godot 4.8.

---

### DL-054 — Zone-Aware Free Kick Positioning & 10-Yard Respect Rule
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Set-Piece Realism)
- **Bug confirmed via `--test-freekicks` simulation:**
  - Previously `deepDefFk` only pushed players forward when `spotOwnX < 280f`. On midfield FKs, `Home=DropDeep` actually retreated **`-8.0 px`** while `Away=HoldPosition` stepped **`+16.4 px`** forward! On attacking-third FKs, `Home` trailed `Away` by `~35 px` with zero box-loading runs.
- **Fix (`MatchSimulationEngine.cs`):**
  - Replaced flat line fallback with **3 symmetric zone-aware free-kick routines**:
    - **Deep defensive FK (`< 280px`):** Whole attacking team stretches forward (`DEF +70`, `MID +115`, `ATT +145`).
    - **Midfield FK (`280–620px`):** Attacking team pushes forward together regardless of `DropDeep` (`MID +95`, `ATT +185` ahead of spot, `DEF -75` rest defense); defending team holds compact block ahead of their box.
    - **Attacking-third FK (`> 620px`):** **3–4 runners load the penalty box edge & far post**, `1–2` defenders stay near halfway for counter protection, defenders hold the box line.
  - Added **10-yard respect rule**: defending players outside the 2-man wall stay `>= 74px` from the ball. Slightly extended `FreeKick` timer (`1.45s → 1.75s`) so runners reach their spots smoothly.
- **Before → After (`--test-freekicks`):**
  - `MID-FK Home (DropDeep)`: **`-8.0 px → +115.5 px`** (`Away`: `+23.2 → +122.5 px`)
  - `ATT-FK Home (DropDeep)`: **`+76.4 px → +267.5 px`** (`Away`: `+111.2 → +275.1 px`)
  - Full 40-match soak: `AvgGoals=2.2`, `Corners=19/10m`, `ThrowIns=13/10m`, `FreeKicks=47/10m`, `Fouls=5.0/m`, `MaxSetPieceStep=4.41px`, `MOTM=9.2`.

---

### DL-053 — Adaptive Stadium Crowd Ambience & Procedural Pitch Foley Audio
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday Audio & Immersion)
- **What changed (`AudioManager.cs`, `MatchSimulationEngine.cs`, `MatchView.cs`, `MainShellController.cs`):**
  - Upgraded `AudioManager` to a **5-player pooled SFX system** with randomized pitch/volume variation (no machine-gun repetition) plus dedicated looping crowd bed & swell players — 100% procedural `AudioStreamWav`, zero external audio bloat, WebGL 2 & Android safe.
  - Added **seamless 4.0s pink-filtered stadium crowd loop** with smooth fade & adaptive intensity (quiet murmur at halftime, normal hum in midfield, rising tension in either final third & penalty duels, auto-silenced on pause/full-time/other tabs).
  - Synthesized matchday pitch foley & broadcast cues: ground **pass thump**, booming **long kick**, sharp **shot strike**, grass **tackle scuff**, padded **GK save/parry**, metallic **goalpost clang**, trilled **pea-whistle**, **goal roar**, and **near-miss gasp (`ooh`)**.
  - Added `MatchSoundKind` + `SoundTriggered` event to `MatchSimulationEngine`, gated strictly by `IsVisibleInTree() && !_paused`.
- **Verification:** `dotnet build` (0 warnings, 0 errors), `--profile-perf` clean, launched live in Godot 4.8.

---

### DL-052 — 10-Iteration Matchday Realism Overhaul & Live Visual Bug Fixes
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday Realism & Broadcast Polish)
- **What changed (`MatchSimulationEngine.cs`, `MatchView.cs`, `MainShellController.cs`):**
  1. **Tackle Cooldowns & Foul/Red-Card Calibration:** Realistic tackle reach (`24px`) & miss/win cooldowns (`1.25s`/`0.56s`), realistic yellow rate (`12% + strict*4.2%`), and rare second-yellow send-offs (`14%` on borderline 2nd offense). `Fouls: 10.0 → 6.1/m`, `RedCards: 5 → 0/10m`.
  2. **Shot Accuracy Calibration:** Wider long-shot/pressure/fatigue spread & realistic GK dive radius (`52px → 42px`). `OnTgt: 80% → 65%`.
  3. **Real Corners & Throw-Ins:** Sideline duels (`42%`) knock out for throw-ins; endline duels (`32%`) deflect out for corners. `Corners: 2 → 14/10m`, `ThrowIns: 4 → 11/10m`.
  4. **Smart Away AI Manager:** Late-game tactical shifts routed through `MatchCommand` (`68'+` pushes Attack when trailing, `78'+` High press, `80'+` defends 1-goal lead).
  5. **Through-Ball Runs & Less Loft Spam:** Weighted through-balls into stride (`THROUGH!`) when attackers break into space; reduced GK/DEF loft rates (`LongBalls: 192 → 170/10m`).
  6. **Box-Crash & Far-Post Runs:** Attackers crash near-post/cutback and back-post when possession enters the final third (`Ball3rds: 15/65/18% → 23/54/23%`).
  7. **GK Parried Rebounds:** Hard saves parry laterally (`32%`) for either a corner kick (`TIPPED WIDE!`) or live box rebound (`PARRIED!`).
  8. **Calibrated Dynamic Player Ratings:** Tightened stat caps so quiet games land `6.2–6.8`, strong `7.2–8.2`, elite `8.5–9.4` (no routine `10.0` inflation).
  9. **Broadcast Callout Polish:** Clamped callouts safely above the bottom FIFA corner HUD chips, added overlap nudging (`24px`), and elevated Goal/HT/Penalty overlays (`ZIndex = 60`) while hiding carrier tags during `GoalCelebration`.
  10. **Live Capture Fix & Verification:** Fixed `ToggleKickoffForCapture()` updating `_pauseBtn` instead of `_kickoffBtn` (`Restart`). Verified across 16 live frames + 40-match soak test (`AvgGoals=2.9`, `MaxSetPieceStep=4.60px`, `WorstBallStall=0.02s`).

---

### DL-051 — Eliminated Major UI, Pack & Matchday Lag Spikes (Up to 360× Faster)
- **Date:** 2026-12-29
- **Milestone:** Performance Optimization
- **Root causes found via `--profile-perf` (`Stopwatch` real timings):**
  - `CollectionManager.Changed` triggered synchronous full rebuilds of **66+ hidden cards** (66 `SubViewport`s + ~1,000 `Sprite2D`s + ~1,000 unique `ShaderMaterial`s) and indented JSON disk writes on every `AddCoins`, `AddTokens`, `RecordGoal`, `RecordSave`, and `3×` per pack open!
  - All `SubViewport`s used `UpdateMode.Always` even when hidden; `CharacterRenderer` allocated a new `ShaderMaterial` per sprite layer; `MatchView` allocated a new `StyleBoxFlat` & cloned `AppearanceConfig` every frame.
- **Fixes (`CollectionManager.cs`, `PackManager.cs`, `CharacterRenderer.cs`, `CardView.cs`, `CollectionView.cs`, `SquadTacticsView.cs`, `MainShellController.cs`, `MatchView.cs`, `MatchOverlays.cs`, `SquadManager.cs`, `PlayerDetailModal.cs`, `CharacterCardTile.cs`, `CharacterPreviewController.cs`):**
  - Split `CollectionChangeKind` (`Currency`, `Stats`, `Roster`), added `BeginBatch()`/`EndBatch()`, cached `GetOwnedCharacters()`, compact JSON serialization.
  - Dirty-gated hidden tabs (`EnsureFresh()`), chunk-streamed `CollectionView` (`12` immediate + `8`/frame), cached `PackManager` roster index by `LeagueId`.
  - Shared static `ShaderMaterial` pool by color RGBA32 + static shader references; switched all `SubViewport`s to `WhenParentVisible`.
  - Pre-allocated `_carrierStyleHome`/`_carrierStyleAway` and cached `FifaCornerPlayerHud` kits & strings.
- **Before → After (`--disable-vsync --max-fps 0`):**
  - `AddCoins`: `437.92 ms → 5.57 ms` (**78.6×**)
  - `AddTokens`: `381.29 ms → 7.23 ms` (**52.7×**)
  - `RecordGoal`: `411.46 ms → 7.91 ms` (**52.0×**)
  - `RecordSave`: `363.26 ms → 6.72 ms` (**54.1×**)
  - `OpenGoldPack (+coins+3pulls)`: `1,903.70 ms → 20.58 ms` (**92.5×**)
  - `TabCold Col`: `404.26 ms → 103.28 ms` (**3.9×**)
  - `TabWarm Col`: `352.95 ms → 6.43 ms` (**54.9×**)
  - `TabWarm Squad`: `77.36 ms → 3.92 ms` (**19.7×**)
  - `MatchFrames(90) p50 / p95 / max`: `4.41 / 5.22 / 6.22 ms → 3.61 / 4.78 / 5.03 ms`.

---

### DL-050 — Removed Arcadey Touchline Surge (Pure Tactics & Subs Gameplay)
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (OSM Design Alignment)
- **What changed (`MatchCommand.cs`, `MatchSimulationEngine.cs`, `MatchView.cs`):**
  - Removed `TriggerSurge`, `HomeSurgeRemaining` / `HomeSurgeCooldown`, the `1.14×` stat/speed buff, gold surge ring, and the **`Surge`** button completely so matches are decided purely by **squad, formations, tactics, halftime team talks, and substitutions**.
  - Promoted **`Subs & tactics (5)`** to the primary touchline action button (stays enabled even after using all 5 subs so live tactics remain editable until Full Time).
- **Verification:** `dotnet build` (0 warnings, 0 errors), inspected `04_matchday.png`, relaunched live in Godot 4.8.

---

### DL-049 — Subtle On-Pitch Ball-Carrier Name Tag
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday HUD Balance)
- **What changed (`scripts/match/MatchView.cs`):**
  - Replaced the heavy opaque bordered `16px` ball-carrier pill with a compact, subtle `13px` translucent tag (`54%` dark backing, `1px` team-colored bottom accent line, soft dark text outline, tight `5px/1px` padding) since the bottom-left and bottom-right FIFA corner HUD chips already display the full player portrait, position, number, stamina, and live rating.
- **Verification:** `dotnet build` (0 warnings, 0 errors), visually inspected `04_matchday.png`, relaunched live in Godot 4.8.

---

### DL-048 — Persistent Player Jersey Numbers (`#1–#99`) & Shirt Number Editor
- **Date:** 2026-12-29
- **Milestone:** Milestone 3A / 4 (Player Identity & Squad Customization)
- **What changed (`SquadManager.cs`, `PlayerDetailModal.cs`, `SquadTacticsView.cs`, `MatchOverlays.cs`, `MatchView.cs`):**
  - Added persistent `JerseyNumbers` dictionary (`user://fiveaside_squad.json`) with realistic position-based auto-assignment (`GK: 1, 13, 23, 30...`, `DEF: 4, 5, 2, 3, 6...`, `MID: 8, 10, 6, 14...`, `ATT: 9, 7, 11, 10...`).
  - Added `SetJerseyNumber(playerId, newNumber, out note)` (`1–99`), which cleanly **swaps** numbers if another squad member already wears it so duplicates never occur, then saves and refreshes views live.
  - Added **`Shirt #` SpinBox (`1–99`) + `Save #`** editor directly inside `PlayerDetailModal`.
  - Displayed `#` across `PlayerDetailModal` header, `SquadTacticsView` card rail (`ST #9`), `LiveSubsOverlay` cards, `FullTimeSummaryOverlay` rating rows, `FifaCornerPlayerHud` chips, and the live pitch ball-carrier pill (`#9 Surname`).
- **Verification:** `dotnet build` (0 warnings, 0 errors), launched live in Godot 4.8.

---

### DL-048 — Persistent Player Jersey Numbers (`#1–#99`) & Shirt Number Editor
- **Date:** 2026-12-29
- **Milestone:** Milestone 3A / 4 (Player Identity & Squad Customization)
- **What changed (`SquadManager.cs`, `PlayerDetailModal.cs`, `SquadTacticsView.cs`, `MatchOverlays.cs`, `MatchView.cs`):**
  - Added persistent `JerseyNumbers` dictionary (`user://fiveaside_squad.json`) with realistic position-based auto-assignment (`GK: 1, 13, 23, 30...`, `DEF: 4, 5, 2, 3, 6...`, `MID: 8, 10, 6, 14...`, `ATT: 9, 7, 11, 10...`).
  - Added `SetJerseyNumber(playerId, newNumber, out note)` (`1–99`), which cleanly **swaps** numbers if another squad member already wears it so duplicates never occur, then saves and refreshes views live.
  - Added **`Shirt #` SpinBox (`1–99`) + `Save #`** editor directly inside `PlayerDetailModal`.
  - Displayed `#` across `PlayerDetailModal` header, `SquadTacticsView` card rail (`ST #9`), `LiveSubsOverlay` cards, `FullTimeSummaryOverlay` rating rows, `FifaCornerPlayerHud` chips, and the live pitch ball-carrier pill (`#9 Surname`).
- **Verification:** `dotnet build` (0 warnings, 0 errors), launched live in Godot 4.8.

---

### DL-047 — FIFA / EA FC-Style Bottom-Left & Bottom-Right Live Player HUD Chips
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday Broadcast Polish)
- **What changed (`scripts/match/MatchOverlays.cs`, `scripts/match/MatchView.cs`):**
  - Added reusable `FifaCornerPlayerHud` mounted in the bottom-left (**Home**, emerald accent) and bottom-right (**Away**, crimson accent, mirrored) corners of `_pitchOverlayLayer`.
  - Each chip displays the player's miniature **`Card48` bust portrait**, **position**, **surname**, **live stamina bar**, and **color-coded live match rating (`4.0–10.0`)**.
  - Highlights the team **in possession** at full brightness and subtly dims (`0.62`) the defending side's closest presser, mirroring EA FC / FIFA broadcasts.
- **Verification:** `dotnet build` (0 warnings, 0 errors), visually inspected in `fifa_hud_verify/04_matchday.png`, relaunched live in Godot 4.8.

---

### DL-046 — Bigger FotMob-Style Pixel Icon Badges (Goals, Assists, Saves, Cards)
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday Card Icon Polish)
- **What changed (`scripts/match/MatchOverlays.cs`):**
  - Replaced tiny `11px` text-only corner tags inside `LiveSubsOverlay` with **bigger, overhanging FotMob/Sofascore-style rounded pills** mounted right above each starter card (`14×14` pixel icon + crisp `14px` white count):
    - **Goal:** Emerald pill + football icon (`icon_matchday.png`).
    - **Assist:** Cyan pill + arrow icon (`icon_pass.png`).
    - **GK Saves:** Gold pill + gloves/shield icon (`icon_save.png`).
    - **Yellow Card:** Framed `10×14` bright yellow card rectangle.
  - Upgraded `FullTimeSummaryOverlay` rating row pills (`G / A / SV / Tkl / YC / RC`) to matching icon + count pills.
- **Verification:** `dotnet build` (0 warnings, 0 errors), relaunched live in Godot 4.8.

---

### DL-045 — Live-Updating Subs Ratings, Goal/Assist Badges & Full-Screen Summary Screen
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday Live Telemetry & Summary Polish)
- **What changed (`scripts/match/MatchOverlays.cs`, `scripts/match/MatchView.cs`):**
  - **Live in-place updates inside `LiveSubsOverlay`:** Added `UpdateLiveStats()` (polled every `0.25s` while open) so player ratings, stamina bars, yellow cards, and **`G / A / S` badges** update live behind the scenes with zero flicker or interrupted drag-and-drop.
  - **Top-right card badges (`1G`, `1A`, `3S`, yellow card):** Color-coded mini pills right on every starter card inside the mini-pitch.
  - **Full-screen `FullTimeSummaryOverlay`:** Mounted on root `MatchView` with click-outside dimmer, top-right **`X`** button, and **`Esc`** support. Added a **goal scorers & assists summary line** beneath the final score, plus color-coded **`G` / `A` / `SV` / `Tkl` / `YC` / `RC`** pills on every player rating row.
- **Verification:** `dotnet build` (0 warnings, 0 errors), relaunched live in Godot 4.8.

---

### DL-044 — Matchday Substitutions Modal Matched to 3-Section Squad & Tactics Layout
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday Subs Polish)
- **What changed (`scripts/match/MatchOverlays.cs`):**
  - Reorganized `LiveSubsOverlay` to match **Squad & tactics** identically (`1020px` wide, fits comfortably in `1280×720`):
    - **Left:** **Matchday subs** (2-column grid of eFootball bust portrait cards).
    - **Middle:** **Mowed vertical mini-pitch (`468×434`)** with all 7 starters in their exact formation positions.
    - **Right:** **Live tactics** panel (`Play style`, `Tackling`, `Mentality`, `Pressing` routed through `MatchCommand`, plus primary **`Done`** button).
- **Verification:** `dotnet build` (0 warnings, 0 errors), relaunched live in Godot 4.8.

---

### DL-043 — Mini-Pitch Formation View Inside Live Substitutions Modal
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday Subs Polish)
- **What changed (`scripts/match/MatchOverlays.cs`):**
  - Replaced the flat 3-column starter grid inside `LiveSubsOverlay` with a **mowed vertical mini-pitch (`468×428`)** displaying all 7 active starters in their **exact `SquadManager.GetActiveSlots()` formation positions** (including custom dragged formations).
  - Compacted card dimensions to `106×86` (`Card48` `1.8×` bust portrait) so 3-across midfield/defense lines never overlap and the entire modal fits comfortably inside `1280×720`.
- **Verification:** `dotnet build` (0 warnings, 0 errors), relaunched live in Godot 4.8.

---

### DL-042 — Redesigned Live Subs Modal (Squad & Tactics eFootball Card Grid + Close Controls)
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday Subs UX Fix)
- **What changed (`scripts/match/MatchOverlays.cs`, `scripts/match/MatchView.cs`):**
  - Mounted `LiveSubsOverlay` on root `MatchView` (instead of clipping inside `pitchHost`) with a click-outside dimmed backdrop, top-right **`X Close`** button, bottom **`Done`** button, and **`Esc`** key support.
  - Redesigned the layout to match **Squad & tactics**: **Starting 7** in a compact **3-column grid** (left) + **Matchday subs** in a **2-column grid** (right) using our **eFootball 2-column `Card48` bust portrait cards** with rounded inset nameplates, thin stamina bars, yellow-card badges, live ratings (starters) / OVR (subs), and both **click-to-sub** and **drag-and-drop** support.
- **Verification:** `dotnet build` (0 warnings, 0 errors), relaunched live in Godot 4.8.

---

### DL-041 — Razor-Sharp Native-Resolution Player Nameplates & Callouts
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday Readability)
- **What changed (`scripts/match/MatchView.cs`):**
  - Added `_pitchOverlayLayer` directly inside `pitchHost` (native 1:1 screen pixels above the `SubViewport`), eliminating non-integer scaling blur on player names and callouts.
  - Added crisp `13px` dark-outlined surname tags under all active off-ball players, and a bold `16px` framed emerald/crimson pill under the active ball carrier (aligned cleanly beneath feet so it never clips players above).
  - Moved `PitchCallout` popups (`SHOT!`, `SAVED!`, `BLOCKED!`, `POST!`, `WIDE!`, `SHORT FK`, `LONG BALL!`, `PENALTY!`) to `_pitchOverlayLayer` at sharp `21px` native resolution.
  - Updated `OnPlayerSubstituted` to swap the player's surname label live on substitution.
- **Verification:** `dotnet build` (0 warnings, 0 errors), visually verified in `names_verify/04_matchday.png`, relaunched live in Godot 4.8.

---

### DL-040 — 22 New Pixel Icons Across Top Nav, Currency Pills, Matchday & Portrait Subs Overlay
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (UI/UX Iconography & Matchday Polish)
- **What changed:**
  - **22 crisp `16×16` monochrome pixel icons** generated under `assets/icons/` (`packs`, `collection`, `squad`, `matchday`, `album`, `tokens`, `coins`, `sound_on`, `sound_off`, `dev`, `play`, `pause`, `speed`, `restart`, `surge`, `shot`, `pass`, `save`, `foul`, `commentary`, `intercept`, `stamina`).
  - **Top Navigation Bar (`scripts/main/MainShellController.cs`):** Added pixel icons on all 4 nav tabs (`Open packs`, `My collection`, `Squad & tactics`, `Matchday`), replaced plain right-edge text with framed **currency pills** (`[book] 41/400`, `[gem] 145`, `[coin] 2,420`), and added icons to **SFX** (`sound_on`/`sound_off`) & **Dev**.
  - **Matchday Screen (`scripts/match/MatchView.cs`):** Added icons to every scoreboard control (`1x`, `Kick off/Pause/Resume`, `Summary`, `Restart`), `Ref X/5` badge, touchline controls (`Mentality`, `Press`, `Subs`, dark-icon `Surge`), **every Match Stat row**, **set-piece counters strip** (`CRN / FK / THR / LNG`), and **Live commentary** header. Fixed `1280px` horizontal overflow so every edge sits cleanly inside the frame.
  - **Upgraded `LiveSubsOverlay` (`scripts/match/MatchOverlays.cs`):** Replaced text buttons with **`Card48` miniature bust portrait cards**, color-coded stamina progress bars, yellow-card badges, live rating pills, and rarity-colored sub highlights.
- **Verification:** Godot `--import`, `dotnet build` (0 warnings, 0 errors), visually inspected `icons_verify/01_open_packs.png` & `icons_verify2/04_matchday.png`, relaunched live in Godot 4.8.

---

### DL-039 — Prevent Background Matchday Execution & Wait for Kick Off at 00'
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday UX Fix)
- **What changed (`scripts/match/MatchView.cs`):**
  - Guarded `MatchView._Process` with `if (!IsVisibleInTree()) return;` so matches never simulate, play SFX, or award coins/stats in the background while browsing **Open packs**, **My collection**, or **Squad & tactics**.
  - Updated `PreparePreviewMatch()` so the match starts staged & **paused at `00'`** with an emerald **`Kick off`** button (toggling cleanly to `Pause` / `Resume` once underway).
- **Verification:** `dotnet build` (0 warnings, 0 errors), relaunched live in Godot 4.8.

---

### DL-038 — Realistic Defensive Free Kick Variations & Ground Buildup Tuning
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday Tactical Realism)
- **What changed (`MatchSimulationEngine.cs`):**
  - **Defensive & midfield free kick variations:**
    - When a free kick is in the defending third (`spotOwnX < 280px`), the **GK steps up (`45%`)** to take it while the **team pushes forward smoothly**.
    - Added 4 realistic routines (influenced by `PlayStyle`): **`SHORT FK` (~42%)**, **`BACK PASS` (~20% to GK/CB)**, **`WIDE FK` (~18% switch)**, and targeted **`LONG FK` (~20% to an attacking runner)** instead of blindly lofting every kick into the opponent's box.
    - 2-man walls now only form when within shooting range (`< 340px`).
  - **Attacking-third free kick variety:** `75%` direct curling strike, `25%` clever short lay-off pass.
  - **Reduced open-play loft spam:** Ground passing now dominates (~77% short passes; `LongBalls` dropped from `302` → `192`, `AvgPasses` rose from `76.8` → `84.3`), and GK goal kicks prefer short buildup except under `LongBall` tactics.
- **Verification (40-match multi-tier soak test):**
  - `Mixed (10)`: **`AvgGoals=2.4`**, **`AvgPasses=84.3`**, `LongBalls=192`, `FreeKicks=99`, `Corners=2`, `ThrowIns=4`, `Penalties=1`, `RedCards=5`, `WorstBallStall=0.02s`.
  - `BALANCED Rare vs Rare`: **`5-3-2`** (`1.2-0.8`, **`30%` draws**) · `Epic vs Rare`: **`8-1-1`** (`1.3-0.4`) · `Legendary vs Common`: **`8-2-0`** (`3.2-0.2`).
  - `dotnet build` (0 warnings, 0 errors), relaunched live in Godot 4.8.

---

### DL-037 — Phase 3 Complete: Live 5-Man Bench Subs, 90' Timeline Bar & Pause Control
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday Overhaul — Phase 3 Complete)
- **What changed (`MatchSimulationEngine.cs`, `MatchOverlays.cs`, `MatchView.cs`):**
  - **Live 5-Man Bench Substitutions (`MatchCommandType.Substitute`):** Added `HomeBench`, `HomeSubsUsed`, `MaxSubsPerMatch = 5`, and `Substituted` event. Subbing swaps the sprite cleanly on pitch, refreshes stamina to `100%`, clears yellow cards for the fresh player, recalculates slot `RoleFit`, and logs a timeline marker + commentary.
  - **`LiveSubsOverlay`:** Accessible from both the live touchline bar (**`Subs (5)`**) and the **`15s` Halftime card (`Make sub`)**. Pick a starter (shows slot, stamina %, live rating, `[YC]`) → pick a fresh Sub from `SquadManager.SubPlayerIds`.
  - **90' `MatchTimelineBar`:** Pinned directly below the scoreboard with live emerald progress fill, `45'` HT notch, and color-coded markers for **Goals** (emerald/coral dots), **Yellow/Red Cards** (yellow/red ticks), and **Subs** (cyan dots).
  - **Pause / Resume & Re-openable Summary:** Added **`Pause`** / **`Resume`** button in the scoreboard and **`Summary`** button after Full Time so managers can reopen the MOTM Ratings report anytime.
- **Verification (40-match soak test + live sub command test):**
  - `SubsUsed=1`, `TimelineEvents=8`, `AddedTime=+4'/+4'`, `MaxSetPieceStep=4.35px`, `WorstBallStall=0.02s`.
  - `dotnet build` (0 warnings, 0 errors), relaunched live in Godot 4.8.

---

### DL-036 — Broadcast Overlays: Penalty Goal View, Goal Card, HT/FT Summary, Dynamic Ratings, Added Time & Smooth Set Pieces
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday Overhaul — Phase 3 Polish)
- **What changed (`MatchSimulationEngine.cs`, `MatchOverlays.cs`, `MatchView.cs`):**
  - **Smooth Set-Piece Walking (zero instant teleporting):** Added `_setPieceTargets` so every player physically jogs/sprints to their taker spot, 2-man free kick wall, corner box runs, and defensive block before the set piece executes (`MaxSetPieceStep = 4.35px`!).
  - **Real Stoppage / Added Time (`+1'`–`+6'`):** Tracked actual stoppages from fouls, cards, goals, corners, free kicks, and penalties; clock displays live **`45+1'`**, **`90+3'`** with an amber **`+N'`** badge and whistle announcement.
  - **Dynamic Player Ratings (`4.0–10.0`) & MOTM:** Per-agent match stats (`MatchGoals`, `MatchAssists`, `MatchShotsOnTarget`, `MatchPasses`, `MatchTackles`, `MatchInterceptions`, `MatchSaves`, `MatchFouls`, `MatchGoalsConceded`) drive `ComputeRating(...)` and `GetManOfTheMatch()`.
  - **4 Bespoke Broadcast Overlays (`scripts/match/MatchOverlays.cs`):**
    1. **`PenaltyGoalOverlay`:** Drawn pixel stadium goal frame + net grid + `Card48` Keeper sprite + 3 glowing clickable target zones (`LEFT / CENTER / RIGHT`) + `5s` shrinking countdown bar + animated diving GK & flying ball reveal.
    2. **`GoalBroadcastOverlay`:** Scorer `Card48` portrait, `GOAL! / CONCEDED` badge, clock, assister, live rating, scoreline pill, and `CpuParticles2D` pixel confetti burst.
    3. **Upgraded Halftime Card:** Score, compact stats bar line, shrinking `15s` countdown bar, 3 emerald-highlighted Team Talk pills, and early skip button.
    4. **`FullTimeSummaryOverlay`:** `VICTORY / DRAW / DEFEAT` banner, coin reward pill, gold **Man of the Match** spotlight (`Card48` portrait + rating), match stats summary, and color-coded Starting 7 player ratings list.
- **Verification (40-match multi-tier soak test):**
  - **`MaxSetPieceStep = 4.35px`** (smooth movement, zero teleporting!).
  - **`AddedTime = +4' / +6'`** · **`MOTM = Seung-Ho Song (10.0)`**.
  - `Mixed (10)`: **`AvgGoals=2.9`**, `LongBalls=302`, `FreeKicks=96`, `ThrowIns=4`, `Corners=1`, `Penalties=3`, `RedCards=2`, `WorstBallStall=0.02s`.
  - `BALANCED Rare vs Rare`: `2-3-5` (`0.7-1.1`, **`30%` draws**!) · `Epic vs Rare`: `8-0-2` (`1.5-0.5`) · `Legendary vs Common`: `9-1-0` (`3.1-0.2`).
  - `dotnet build` (0 warnings, 0 errors), relaunched live in Godot 4.8.

---

### DL-035 — Phase 2: 2.5D Lofted Long Balls, Set Pieces, Blind Penalties & Red Cards
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday Overhaul — Phase 2)
- **What changed (`MatchCommand.cs`, `MatchSimulationEngine.cs`, `MatchView.cs`):**
  - **2.5D Ball Physics (`BallHeight`, `BallVz`, `BallGravity`):** Added true airborne arcs for **Long Balls**, **Goal Kicks**, **Throw-Ins**, **Corners**, and **Lofted Free Kicks**. Defenders cannot intercept balls above `14px` (`28px` for GK). Rendered rising ball + shrinking turf shadow + blue loft trail in `PixelPitchDrawer`.
  - **Full Set-Piece State Machine (`MatchPhase.SetPiece`):**
    - **Throw-Ins** on touchlines/sideline duels.
    - **Corners** on endline clearances & blocked shots deflected behind (`CROSS!` into packed box).
    - **Free Kicks** with a real **2-man wall** (direct curl shots `< 320px`, lofted delivery beyond).
    - **Goal Kicks** after **`WIDE!`** misses.
  - **Interactive `5s` Blind Penalty Duel (`MatchPhase.PenaltyDuel`):** Box fouls trigger a `5s` **`Left / Center / Right`** overlay wired through `MatchCommandType.PenaltyAim` / `GkDive` with automatic deterministic AI fallback (100% Option B multiplayer ready).
  - **Red Cards (`2nd Yellow` = `SentOff`):** Sends players off (`6v7`), hiding their sprite and adjusting match tactics dynamically.
  - **Realistic Off-Target Shots & Final Balance:** Wider shot spread scaled by distance, defender pressure, and low stamina.
- **Verification (40-match multi-tier soak test):**
  - `Mixed Tactics SOAK (10)`: **`AvgGoals=2.6`**, `AvgPasses=69.7`, `AvgShots=12.6` (`OnTgt=72%`), `AvgSaves=6.7`, `WorstBallStall=0.02s`.
  - `Set pieces (10m total)`: **`LongBalls=264`**, **`FreeKicks=73`**, **`Penalties=3`**, **`ThrowIns=3`**, **`Corners=1`**, **`RedCards=2`**.
  - `BALANCED Rare vs Rare`: **`1.1-1.6`** (`1-4-5`) · `Epic vs Rare`: **`1.9-0.4`** (`7-3-0`) · `Legendary vs Common`: **`2.4-0.2`** (`9-1-0`).
  - `dotnet build` (0 warnings, 0 errors), relaunched live in Godot 4.8.

---

### DL-034 — Multi-Tier Rating Balance, Lower-Score Tuning & Scaled Live Bots
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday Balance & Shot Clarity)
- **What changed:**
  - **Shot clarity (`MatchSimulationEngine.cs`, `MatchView.cs`):** Clinical box finishing instinct, floating `PitchCallout` popups (`SHOT!`, `SAVED!`, `BLOCKED!`, `POST!`, `WIDE!`), post ricochets, clean wide goal kicks, and `52px` GK shot-stopping dive reach.
  - **Compressed multiplicative stat dominance:** Tuned Pace/Dribbling speed curves, narrowed tackle stat slope (`0.0045f`, `0.28..0.72`), tightened goal mouth (`GoalHalfWidth = 56f`), widened long-shot spread, raised outfield block chance (`0.60f`), and tuned GK save curve (`0.84 + diff * 0.0055f`, `0.58..0.94`).
  - **Scaled live exhibition bot rarity (`MatchView.cs`):** Bots now scale to the player's starting squad (`>= 86` Epic, `>= 76` Rare, else Common).
- **Verification (40-match multi-tier soak test):**
  - `Mixed Tactics SOAK (10)`: **`AvgGoals=3.9`**, `AvgPasses=82.1`, `AvgShots=16.5`, `AvgSaves=10.6`, `WorstBallStall=0.02s`.
  - `BALANCED Rare vs Rare (10)`: **`5-1-4`**, `AvgScore=2.2-2.1` (`4.3` total).
  - `MISMATCH Epic vs Rare (10)`: **`8-0-2`**, `AvgScore=3.0-0.9` *(was `10-0-0`, `7.0-0.6`!)*.
  - `GULF Legendary vs Common (10)`: **`10-0-0`**, `AvgScore=5.9-0.4` *(was `11.0-0.2`!)*.
  - `dotnet build` (0 warnings, 0 errors), relaunched live in Godot 4.8.

---

### DL-033 — Matchday Phase 1: Compact Block AI, MatchCommand Queue, 15s Halftime & Broadcast UI
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday Overhaul — Phase 1 + UI Quick Wins)
- **What changed:**
  - **Option B Multiplayer Foundation (`scripts/match/MatchCommand.cs`, `MatchSimulationEngine.cs`):** All live calls (`SetMentality`, `SetPressing`, `TriggerSurge`, `TeamTalk`, `ReadySecondHalf`, `Substitute`, `PenaltyAim`, `GkDive`) now route through a deterministic tick-stamped `MatchCommand` queue.
  - **15s Real-Time Halftime (`MatchPhase.HalfTime`):** Matches now run `45s` 1st half + **`15s` Halftime tactical break** (with `+8%` stamina recovery, 3 Team Talk options, and early skip button) + `45s` 2nd half.
  - **Compact Block AI & Defense Line Fix:**
    - Changed default `TacticsConfig.DefenseLine` from `DropDeep` to `HoldPosition`.
    - Added `ComputeTeamLines(...)` with a hard off-the-box floor (`>= 158px` in midfield/attack, `>= 118px` under siege) and tight `~145px` DEF→MID→ATT spacing.
    - Added **attacking support triangles** (2 nearest teammates open angled lanes), **presser + cover defender** (stops 2v2 clumps), **pass interceptions**, and **shot blocks**.
  - **Broadcast UI & Feel (`scripts/match/MatchView.cs`):**
    - `1.0s` goal celebration beat in-place with dark-backed emerald/crimson **GOAL!** card + goal net flash before resetting.
    - Replaced loud white toggle blocks with refined **emerald active pills** for Mentality & Press.
    - Moved carrier surname into a **dark pill above the head**, added **yellow card icons** & **stamina mini-bars (`< 75%`)**, and upgraded **Match Stats** to Home vs. Away comparison bars.
- **Verification (10-match telemetry soak test + 16 live screenshots):**
  - Box congestion (`7_222` / `7_312`): **`38%–39%` → `1%–2%`**.
  - Defenders inside `120px` (`HoldPosition`): **`3%` → `0%–1%`**.
  - `AvgGoals=4.3`, `AvgPasses=86.4`, `AvgShots=11.7`, `AvgSaves=4.6`, `WorstBallStall=0.02s`.
  - `dotnet build` (0 warnings, 0 errors), verified visually across `match_after_p1` frames, relaunched live in Godot 4.8.

---

### DL-032 — Match Duration Set to 90 Seconds (1 Match Minute = 1 Real Second)
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday Tuning)
- **What changed:**
  - Updated `MatchSimulationEngine.TotalRealSecondsAt1x` from `120f` to `90f` so each match runs at **1 match minute per real second** (**45s per half**, `90s` total at `1x`, `45s` at `2x`, `22.5s` at `4x`).
- **Verification (10-match headless soak test):**
  - `AvgGoals=2.1`, `AvgPasses=89.8`, `AvgShots=10.7`, `AvgSaves=2.7`, `AvgTackles=27.2`, `AvgFouls=6.5`, `WorstBallStall=0.02s`.
  - `dotnet build` (0 warnings, 0 errors), relaunched live in Godot 4.8.

---

### DL-031 — Fixed Matchday Deadlocks, Goal Detection & Added Cohesive Team Kits
- **Date:** 2026-12-29
- **Milestone:** Milestone 4 (Matchday 7v7 Bugfixes & Polish)
- **Root causes caught from `matchday-recording.mp4` & headless soak test:**
  1. **Loose-ball freeze deadlock:** `ComputeAgentTarget` previously multiplied the nearest presser's target by `pressRatio = Lerp(0.45, 1.0, Pressing/100)` even when the ball was loose (`BallOwner == null`), stopping players short of the ball so both teams stood frozen staring at the touchline. Fixed so the nearest outfielder on *each* team always sprints directly to the predicted loose-ball position (plus GK box sweeping and a `1.6s` stuck-ball safeguard).
  2. **Impossible goal line:** `UpdateBall` bounced shots off `PlayMarginX = 18px` before checking the goal line at `6px`, causing `AvgGoals = 0.0` across 10 matches. Fixed goal detection to fire right on the actual goal line (`PlayMarginX` / `PitchWidth - PlayMarginX`).
  3. **60Hz frame-rate decision spam:** Replaced per-frame random pass/shot rolls with `dt`-scaled `ChancePerSecond(...)` so ball carriers dribble, evade defenders, pass to open teammates, and pick shots naturally at `1x / 2x / 4x`.
  4. **Assists & halftime:** Tracked actual `LastPasser` and `LastTouchAgent` for real goal/assist credit; added `45'` halftime whistle + kick-off swap.
- **Visual & UX polish (`scripts/match/MatchView.cs`):**
  - Unified matchday kits via cloned `AppearanceConfig` (**Home:** Emerald/White + Amber GK, **Away:** Crimson/White + Cyan GK) while preserving every player's unique skin tone, face, hairstyle, facial hair, and accessories.
  - Added pass/shot ball motion trail, floating surname label under the ball carrier, active button highlights on **Mentality** and **Press**, and a **Passes** stat row.
  - Added `--test-match-sim` headless 10-match soak runner in `MainShellController.cs`.
- **Verification (10-match headless soak test):**
  - `AvgGoals=2.8`, `AvgPasses=120.8`, `AvgShots=14.1`, `AvgSaves=4.0`, `AvgTackles=34.4`, `AvgFouls=9.4`, **`WorstBallStall=0.00s`**.
  - `dotnet build` (0 warnings, 0 errors), relaunched live in Godot 4.8.

---

### DL-030 — Opaque Structured Info Popovers & Global Tooltip Styling
- **Date:** 2026-12-29
- **Milestone:** Milestone 3A (Squad Polish)
- **What changed:**
  - Added a global `TooltipPanel` / `TooltipLabel` theme in `scripts/main/MainShellController.cs` (98% opaque dugout slate `#131715`, `10px` radius, hairline border, `2px` top bar, soft drop shadow, `12px/9px` padding) so tooltips across the entire app never bleed into underlying UI.
  - Added `InfoPopoverBadge._MakeCustomTooltip` in `scripts/squad/SquadTacticsView.cs` so every `(i)` info icon displays a fixed-width (`272px`) word-wrapped card with an emerald title, chalk rule divider, and color-coded BBCode highlights.
- **Verification:** `dotnet build` (0 warnings, 0 errors), relaunched live in Godot 4.8.

---

### DL-029 — Rounded Card Nameplate Fix & Click-to-Inspect Squad Cards
- **Date:** 2026-12-29
- **Milestone:** Milestone 3A (Squad Polish)
- **What changed:**
  - Replaced the sharp bottom `ColorRect` nameplate on eFootball squad cards with a `2px`-inset `Panel` (`CornerRadiusBottomLeft/Right = 10`) in `scripts/squad/SquadTacticsView.cs` so the bottom bar sits cleanly inside the `12px` rounded rarity border with zero corner bleed.
  - Removed the floating `(i)` icon from player cards; clicking any Starting 7, Sub, or Reserve card without dragging now opens `PlayerDetailModal` cleanly on mouse release while preserving unobstructed drag-and-drop.
- **Verification:** `dotnet build` (0 warnings, 0 errors), relaunched live in Godot 4.8.

---

### DL-028 — eFootball-Style 2-Column Bust Portrait Squad Cards
- **Date:** 2026-12-29
- **Milestone:** Milestone 3A (Squad Polish)
- **What changed:**
  - Redesigned the unified squad card (`PopulateEfootballCard` in `scripts/squad/SquadTacticsView.cs`) to match the compact eFootball/PES game-plan card layout across **Starting 7 pitch slots**, **Subs/Reserves bench cards**, and **centered drag previews**:
    - **Left rail:** Position (`ST`/`LM`/`CB`/`GK`), bold `27px` OVR, and crisp pixel national flag.
    - **Right portrait:** `2×` integer-scaled `Card48` pixel bust portrait (head, hair, face, and upper kit) instead of tiny `24×24` sprites.
    - **Frame & footer:** Rarity-tinted card surface (`GetRarityCardSurface`) with `2px` rounded `12px` rarity border, sleek translucent bottom surname bar, and floating top-right `(i)` info button.
- **What did not change:**
  - Drag-and-drop swap logic, custom eFootball pitch positioning, and tactical clipboard.
- **Verification:** `dotnet build` (0 warnings, 0 errors), relaunched live in Godot 4.8.

---

### DL-027 — Fixed Bench Drag-and-Drop & Unified Squad Mini-Cards
- **Date:** 2026-12-29
- **Milestone:** Milestone 3A (Squad Polish)
- **What changed:**
  - Fixed bench drag-and-drop in `scripts/squad/SquadTacticsView.cs`: removed `mb.Pressed` modal-opening + `AcceptEvent()` from `BenchPlayerCard.GuiInput` so Godot's native `_GetDragData` triggers smoothly when dragging any Sub or Reserve onto a pitch slot.
  - Added drop-target visual highlight on `PitchSlotChip` when dragging a player over a slot, plus `BenchTabButton` drop targets so players can be dragged directly onto the **Subs** or **Reserves** tab to promote/demote them.
  - Unified the mini-card layout across **Starting 7 pitch chips** and **Subs / Reserves bench cards** via shared `PopulateMiniPlayerCard(...)`: consistent `10px` card frame with `3px` rarity top strip, symmetric `POS · OVR` centered header + dedicated `(i)` info button in the top-right corner, centered `40×40` `Pitch24` sprite, ellipsis-trimmed surname, and consistent stat / role-fit sub-line.
- **What did not change:**
  - `SquadManager.cs` persistence, formation rules, and Matchday simulation engine.
- **Verification:** `dotnet build` (0 warnings, 0 errors), relaunched live in Godot 4.8.

---

### DL-026 — Bench-to-Pitch Drag-and-Drop & Subs / Reserves Icon Tabs
- **Date:** 2026-12-29
- **Milestone:** Milestone 3A (Squad Polish)
- **What changed:**
  - Generated 2 new `16×16` pixel icons (`assets/icons/icon_subs.png`, `icon_reserves.png`).
  - Added persistent `SubPlayerIds` (5 active matchday subs) to `SquadManager.cs`, separating matchday **Subs (`5` max)** from **Reserves**.
  - Added icon tab buttons (`Subs (5/5)` | `Reserves (N)`) at the top of the left panel in `SquadTacticsView.cs`.
  - Implemented native Godot drag-and-drop (`BenchPlayerCard._GetDragData` → `PitchSlotChip._CanDropData/_DropData`) so you can drag any Sub or Reserve directly onto any Starting 7 pitch slot with a live floating preview.
- **Verification:** `dotnet build` (0 warnings, 0 errors), Godot 4.8 headless icon import.

---

### DL-025 — 3-Section Squad Layout (Subs | Pitch | Tactics) & Player Profile Modal with Live League Stats
- **Date:** 2026-12-29
- **Milestone:** Milestone 3A (Squad & Stats Polish)
- **What changed:**
  - Restructured `SquadTacticsView.cs` into a balanced **3-section layout**: **Left** scrollable Subs list (each sub shown with live `Pitch24` pixel icon, OVR/Pos, top-2 stats, age/level, and rarity edge), **Middle** full-height mowed 7v7 tactical pitch, **Right** OSM Tactical Clipboard.
  - Built `scripts/squad/PlayerDetailModal.cs`: clicking any sub (when no pitch slot is selected) or any pitch chip's `i` button opens a full player profile with a large 4× `48×48` pixel portrait, 6-stat grid, Special Ability, live league stats (`Matches`, `Goals`, `Assists`, `Saves`, `Cards`), and a quick `Train` button.
  - Added persistent season stats (`MatchesPlayed`, `Goals`, `Assists`, `Saves`, `YellowCards`) to `OwnedPlayerRecord` in `CollectionManager.cs` and wired `MatchView.cs` to record them live during 7v7 matches.
- **Verification:** `dotnet build` (0 warnings, 0 errors).

---

### DL-024 — eFootball / PES-Style Drag-and-Drop Custom Formations & Slot Swapping
- **Date:** 2026-12-29
- **Milestone:** Milestone 3A (Tactics Polish)
- **What changed:**
  - Added persistent `CustomSlotPositions`, `MoveSlotPosition(...)`, `SwapSlots(...)`, `ResetCustomFormation()`, and dynamic pitch-zone role inference (`DEF / MID / ATT`, labels `LB/CB/RB/LM/CM/RM/LW/ST/RW`) in `SquadManager.cs`.
  - Upgraded `SquadTacticsView.cs`: drag any outfield player chip freely on the turf to build a custom eFootball/PES formation (live role-fit & OVR updates), drop onto another chip to swap players, or click `Reset shape` to snap back to the preset.
  - Wired `SquadManager.GetActiveSlots()` directly into `MatchView.cs` so your custom dragged formation plays live on the 7v7 pitch.
- **Verification:** `dotnet build` (0 warnings, 0 errors).

---

### DL-023 — Tactical Clipboard Icons, Hover Info Tooltips & Mowed Pitch Backdrop
- **Date:** 2026-12-29
- **Milestone:** Milestone 3A (UI Polish)
- **What changed:**
  - Generated 10 crisp `16×16` monochrome pixel icons (`assets/icons/icon_*.png`: `info`, `style`, `attack`, `midfield`, `defense`, `marking`, `tackling`, `pressing`, `mentality`, `tempo`).
  - Added aligned icons + interactive hover `i` info tooltips (`TooltipText`) to every tactical setting, Trade-off analyzer, pitch slot, and bench player in `SquadTacticsView.cs`.
  - Added custom-drawn mowed 16-bit turf stripes, center circle, and penalty boxes (`TacticalPitchBackdrop`), left rarity indicator bars on bench players, and a `12px` right margin inside the clipboard scroll area so the scrollbar never crowds slider values.
- **Verification:** `dotnet build` (0 warnings, 0 errors), Godot 4.8 headless import (10 icons).

---

### DL-022 — Web & Mobile Critique Fixes (Foil Pack Sprites, Retro SFX, Responsive Layout, Touch Steppers & Clean Nav)
- **Date:** 2026-12-29
- **Milestone:** Web & Mobile Polish
- **What changed:**
  - Generated 3 crisp `32×44` 16-bit pixel foil pack sprites (`assets/packs/pack_bronze.png`, `pack_silver.png`, `pack_gold.png`) with wobble/pop open animation in `PackOpeningView.cs`.
  - Built lightweight procedural 16-bit `scripts/systems/AudioManager.cs` (zero external audio asset bloat; click, foil pack rip, rarity-tiered card flip chimes, arcade goal fanfare, referee whistle) + `SFX: On/Off` toggle in `MainShellController.cs`.
  - Moved `Generator lab`, `+500 coins`, and `+100 tokens` into a collapsible `Dev` drawer so the main navigation bar stays focused on player tabs (`Open packs · My collection · Squad & tactics · Matchday`).
  - Added responsive mobile breakpoint (`< 920px`): automatically switches top nav to a thumb-friendly bottom tab bar and stacks split panes vertically in `CollectionView.cs`, `SquadTacticsView.cs`, and `MatchView.cs`.
  - Added `-` / `+` (`±10`) touch stepper buttons around `Pressing / Mentality / Tempo` sliders in `SquadTacticsView.cs`.
  - Audited installed Godot export templates: `4.6.3.stable` found; `4.8.stable.mono` templates will be installed via Godot's Export Template Manager in Milestone 6.
- **Verification:** `dotnet build` (0 warnings, 0 errors), Godot 4.8 headless import & live screenshot verification.

---

### DL-021 — Locked to 7v7 Only & Milestone 4 Implemented (Live 2D 16-Bit Pixel Match Engine)
- **Date:** 2026-12-29
- **Milestone:** Milestone 4
- **Design Decision Locked:** Touchline FC is locked to **7v7 only** (5 formations: `2-3-1 Control`, `3-2-1 Christmas Tree`, `2-2-2 Twin Strikers`, `3-1-2 Counter`, `1-3-2 All-Out Blitz`; squad limits `10 min / 20 max`, `12-player` starter squad).
- **What changed:**
  - Simplified `MatchFormatConfig.cs`, `SquadManager.cs`, `SquadTacticsView.cs`, and `CollectionManager.cs` to pure 7v7.
  - Built deterministic 7v7 match engine `scripts/match/MatchSimulationEngine.cs` driven by player stats, FIFA-style GK attributes, role-fit penalties, PlayStyle rock-paper-scissors matchups, line instructions, pressing/mentality/tempo, stamina drain, and Referee Strictness (`1–5`) fouls/yellow cards.
  - Built live 2D 16-bit pixel pitch viewer `scripts/match/MatchView.cs` with 14 live `Pitch24` sprites, mowed turf stripes, trauma goal shake, live Mentality/Pressing switches, Touchline Surge, `1x/2x/4x` speed, stats, commentary, and automatic match coin rewards.
  - Wired **`Matchday`** tab into `MainShellController.cs`.
- **Verification:** `dotnet build` (0 warnings, 0 errors), live Godot 4.8 match screenshot captured & visually verified.

---

### DL-020 — Automated Screenshot Pass, Jersey 15 Typography & Spacing Tuning, and Web/Mobile Audit
- **Date:** 2026-12-29
- **Milestone:** UI & UX Polish
- **What changed:**
  - Added `--capture-screens=<dir>` CLI support in `MainShellController.cs` to capture all 4 live Godot 4.8 screens automatically.
  - Tuned **Jersey 15** type scale & spacing across all UI files (`UiTheme.cs`, `MainShellController.cs`, `PackOpeningView.cs`, `CardView.cs`, `CollectionView.cs`, `SquadTacticsView.cs`, `CharacterCardTile.cs`, `CharacterPreviewController.cs`): raised minimum meta/caption size from `11–12px` to `14–16px`, buttons/dropdowns to `16–18px` (`40–44px` height), section titles to `32px`, and card OVR to `40px`.
  - Added an empty-stage prompt on `Open packs`, enlarged `Squad & tactics` pitch chips (`114×86`) and bench buttons (`212×44`) to eliminate text clipping, and matched `card_shine.gdshader` to `236×324`.
- **Verification:** `dotnet build` (0 warnings, 0 errors), live Godot 4.8 screenshot capture & visual verification of all 4 screens.

---

### DL-019 — Rebranded to Touchline FC
- **Date:** 2026-12-28
- **Milestone:** Branding
- **What changed:** Updated game display name and docs to **Touchline FC** (`project.godot`, `MainShellController.cs`, `docs/GAME_LOOP.md`, `docs/MILESTONES.md`, `docs/DEVLOG.md`) to reflect multi-format (`5v5 / 7v7 / 11v11`) OSM-style management.
- **Verification:** `dotnet build` (0 warnings, 0 errors).

---

### DL-018 — Modern Pixel Typography (`Jersey 15` + `Pixelify Sans`)
- **Date:** 2026-12-28
- **Milestone:** UI Polish
- **What changed:**
  - Downloaded official SIL OFL fonts into `assets/fonts/Jersey15-Regular.ttf` and `assets/fonts/PixelifySans.ttf`.
  - Configured `gui/theme/custom_font="res://assets/fonts/PixelifySans.ttf"` in `project.godot` for crisp readable pixel UI across all menus, stats, dropdowns, and buttons.
  - Added `UiTheme.ApplyDisplayFont(...)` using `Jersey 15` for the brand wordmark, section headers, big card OVR figures (`36px`), card player names (`20px`), and inspector headings.
- **Verification:** `dotnet build` (0 warnings, 0 errors), Godot 4.8 headless import & smoke test (exit 0).

---

### DL-017 — Particle Center Fix & Rarity Foil Card Shine Shader
- **Date:** 2026-12-28
- **Milestone:** Milestone 2 (Polish)
- **What changed:**
  - Fixed `PackOpeningView.cs` particle burst origin using `card.GetGlobalTransformWithCanvas() * (card.Size * 0.5f)` so sparks burst from the exact visual center of the card even mid-flip (when `Scale.X == 0.02`).
  - Added `assets/shaders/card_shine.gdshader` and wired rarity-tiered diagonal foil sheen overlays into `CardView.cs`:
    - **Common:** Matte (no shine)
    - **Rare:** Subtle cobalt-blue single-band sheen (`0.14` intensity)
    - **Epic:** Vibrant violet double-band foil sweep (`0.24` intensity)
    - **Legendary:** Rich gold metallic double-band foil sweep with warm white specular core (`0.36` intensity)
  - Per-card seed phase offset prevents synchronized robotic flashing, and `ReduceMotion` cleanly disables the shine.
- **Verification:** `dotnet build` (0 warnings, 0 errors), Godot 4.8 headless smoke test (exit 0).

---

### DL-016 — Milestone 3A: Configurable 5v5 / 7v7 / 11v11 Squad Builder & Deep Anti-Meta OSM Tactics
- **Date:** 2026-12-28
- **Milestone:** Milestone 3A
- **Design Decision Locked:** Match format (`5v5`, `7v7`, `11v11`) is selectable at League Creation via a single data-driven `MatchFormatConfig` (`5v5`: 8–16 squad, `7v7`: 10–20 squad, `11v11`: 15–26 squad).
- **What changed:**
  - Added `scripts/squad/MatchFormatConfig.cs` with 12 data-driven formations across `5v5` (4), `7v7` (4), and `11v11` (4).
  - Added `scripts/squad/TacticsConfig.cs` implementing deep anti-meta OSM tactics (5 rock-paper-scissors Play Styles, ATT/MID/DEF Line Instructions, Zonal vs Man Marking, Tackling Intensity, Pressing/Mentality/Tempo `0–100` sliders, and live `EvaluateTradeOffs()` analyzer).
  - Added `scripts/squad/SquadManager.cs` with out-of-position role-fit OVR penalties (`100% / 88% / 74% / 48%`), auto-pick best lineup, slot swapping, and persistence (`user://fiveaside_squad.json`).
  - Added `scripts/squad/SquadTacticsView.cs` (interactive 16-bit turf pitch with live `Pitch24` player sprites, bench swap strip, and OSM Tactical Clipboard) and wired the **`Squad & tactics`** tab into `MainShellController.cs`.
- **What did NOT change:** Pack opening, collection album, pixel-art layers, and Generator Lab.
- **Verification:** `dotnet build` (0 warnings, 0 errors), Godot 4.8 headless smoke test (exit 0).

---

### DL-015 — Complete OSM Game Loop & Anti-Meta Tactics Specification (`docs/GAME_LOOP.md`)
- **Date:** 2026-12-28
- **Milestone:** Architecture / Design Lock
- **Design Decisions Locked:**
  - **Economy:** Single Club Budget (`Coins`) for both Scout Packs and Transfer Market.
  - **Persistence:** Hybrid — fresh league-scoped squad per season for fairness, plus Career Hall of Fame (usable in Instant Async PvP), Trophies, Manager XP & Cosmetics.
  - **Training & Rotation:** 2 OSM timed training slots (4–6h cooldown) + persistent player Stamina (`0–100%`) across daily matchdays.
  - **Leagues:** `4–16` teams (default `8`, adjustable during prep cooldown), daily match time + Weekend Cup, online live 2D match / offline auto-sim + full 2D replay, human + AI bot Transfer Market buying.
  - **Deep Anti-Meta Tactics:** 5 formations with role-fit penalties, 5 rock-paper-scissors Play Styles, ATT/MID/DEF Line Instructions, Zonal vs Man Marking, continuous `Pressing / Mentality / Tempo` sliders (`0–100`) with stamina/accuracy trade-offs, and `Tackling` interacting with Match Referee Strictness (`1–5`).
- **What changed:** Created `docs/GAME_LOOP.md` and updated `docs/MILESTONES.md` (Milestone 3).

---

### DL-014 — Transfer Market & 8–16 Player Squad Limit Spec Added
- **Date:** 2026-12-28
- **Milestone:** Roadmap Update
- **Design Decisions Locked:**
  - **Squad Size Limits:** Minimum **8 players** (Starting 5 + 3 subs, must keep ≥1 GK), maximum **16 players** (keeps players circulating on the Transfer Market and gives space for bench prospects).
  - **Starter Squad:** New clubs in a league start with **8 balanced players** (`2 GK, 2 DEF, 2 MID, 2 ATT`).
  - **OSM-Style Transfer Market:** Per-league unique player ownership, dynamic Market Value (`OVR × Age × Rarity`), rotating League Transfer List, list & sell surplus players (bots + human managers can buy), and direct club-to-club offers in multiplayer.
- **What changed:** Updated `docs/MILESTONES.md` (Milestone 3) with Transfer Market & 8–16 squad rules.
- **What did NOT change:** Codebase unchanged in this doc-sync step.

---

### DL-013 — Pack Opening Game Feel (Trauma Shake, Pixel Particles, Anticipation & Reduce Motion)
- **Date:** 2026-12-28
- **Milestone:** Milestone 2 (Game Feel)
- **What changed:**
  - Added real-time **trauma-based stage shake** (`trauma * trauma` summed sines on visual-only `_stageShakePivot`) proportional to card rarity (`Common: 0.14`, `Rare: 0.34`, `Epic: 0.58`, `Legendary: 0.88`, plus `0.20` pack-drop thump) in `PackOpeningView.cs`.
  - Added WebGL 2 / Android-friendly **`CpuParticles2D` 16-bit pixel spark bursts** (`8 / 16 / 26 / 36+16` crisp 6×6 pixel squares colored by rarity) with automatic one-shot cleanup.
  - Added restrained WCAG-safe **stage impact flash** on Epic (`0.14` alpha) and Legendary (`0.22` alpha) reveals, plus a **`Reduce motion`** accessibility toggle.
  - Upgraded `CardView.cs` flip with Epic/Legendary **anticipation squeeze**, squash-and-stretch settle (`Tween.TransitionType.Back`), and clean rest-state snap on exit/skip.
- **What did NOT change:** Card layout, pack odds, collection persistence, and GK stats.
- **Verification:** `dotnet build` (0 warnings, 0 errors), Godot 4.8 headless smoke test (exit 0).

---

### DL-012 — Iconic 2-Zone Football Card Layout & Natural Facial Hair Fix
- **Date:** 2026-12-28
- **Milestone:** Milestone 2 (UI Polish)
- **What changed:**
  - Redesigned `CardView.cs` into an iconic football trading card layout:
    - **Top Hero Zone:** Left rating rail (`28px` bold OVR, Position, chalk divider, `24×16` pixel flag, 3-letter nation code, `Lv.X`) paired alongside the centered `48×48` pixel footballer.
    - **Middle Nameplate:** Tonal recessed nameplate band holding Player Name + `Rarity · Age · Special Ability`.
    - **Bottom Stat Sheet:** Classic 2-column FIFA-style split (`3 stats left | 1px vertical chalk rule | 3 stats right`) with right-aligned figures and muted labels.
  - Fixed `CharacterRenderer.cs` so eyebrows and facial hair stay natural dark/brown (`#3A2B22`) even when Epic/Legendary players roll dyed pink/blue/green hairstyles.
- **What did NOT change:** Pack odds, collection persistence, GK stats, and 40-nation rarity math.
- **Verification:** `dotnet build` (0 warnings, 0 errors), Godot 4.8 headless smoke test (exit 0).

---

### DL-011 — OSM Player Age & Growth Curve, 40 Pixel Flags, 5-Player Starter Squad & Pack Reveal Polish
- **Date:** 2026-12-28
- **Milestone:** Milestone 2 (Polish)
- **What changed:**
  - **OSM Age & Growth Curve (`CharacterData.cs`, `CharacterGenerator.cs`, `CollectionManager.cs`):** Added deterministic `Age` (17–34). Prospects (17–21) start slightly rawer (`-2`) but train **30% cheaper**; Prime (22–28) are balanced; Veterans (29–34) start sharper (`+2`) but train **25% more expensively**.
  - **5-Player Starter Squad (`CollectionManager.cs`):** Brand-new clubs automatically receive a balanced 5-player Common starter squad (`1 GK`, `1 DEF`, `2 MID`, `1 ATT`) on first launch.
  - **40 Crisp `12×8` Pixel Country Flags (`assets/flags/*.png`, `UiTheme.MakeFlagIcon`):** Rendered at 2× integer scale (`24×16`, `Nearest` filter) beside nation codes on `CardView` and `CharacterCardTile`.
  - **Pack Reveal Polish (`PackOpeningView.cs`, `CardView.cs`):** Added staggered `45ms` card entrance fade and a restrained one-shot tonal border gleam on Epic/Legendary flips.
- **What did NOT change:** Unslop Dugout Graphite palette, FIFA-style GK stats, and deterministic 40-nation rarity math.
- **Verification:** `dotnet build` (0 warnings, 0 errors), Godot 4.8 headless import (40 flags) + headless smoke test (exit 0).

---

### DL-010 — Daily Match Schedule, Weekend Cup & Open League Spec Added
- **Date:** 2026-12-28
- **Milestone:** Roadmap Update
- **Design Decisions Locked:**
  - **Daily League Matchdays:** League creator picks the daily match kick-off time (e.g., `20:00`).
  - **Weekend Cup Competition:** Separate knockout cup (Quarter-Final / Semi-Final / Final) running on weekends at its own creator-configured kick-off time, with its own Cup Trophy & bonus XP.
  - **Open League Elements:** Support both **Public Open Leagues** (browse & join, divisions/leaderboards) and **Private Friend Leagues** (invite code), with prep cooldown + automatic bot backfill for unfilled slots.
- **What changed:** Updated `docs/MILESTONES.md` (Milestones 3, 4, and 5) to include daily matchday scheduling, Weekend Cup knockout brackets, and Open League features.
- **What did NOT change:** Codebase unchanged in this doc-sync step.

---

### DL-009 — FIFA-Style GK Stats (`DIV / HAN / KIC / REF / SPD / POS`) & Position-Weighted OVR
- **Date:** 2026-12-28
- **Milestone:** Milestone 2 (Polish)
- **What changed:**
  - Updated `CharacterData.cs` & `CharacterGenerator.cs` so Goalkeepers generate and display FIFA-style GK stats (`DIV`, `HAN`, `KIC`, `REF`, `SPD`, `POS`) instead of outfield `PAC/SHO/PAS/DRI/DEF/PHY`.
  - Replaced flat 6-stat average OVR with **position-weighted OVR** (`GK` weights REF/DIV/HAN/POS, `DEF` weights DEF/PHY, `MID` weights PAS/DRI, `ATT` weights SHO/DRI/PAC).
  - Updated `CardView.cs`, `CollectionView.cs`, and `CharacterPreviewController.cs` to render position-appropriate stat labels via `GetDisplayStats()`.
- **What did NOT change:** Character visuals, pixel-art layers, pack odds, and save format.
- **Verification:** `dotnet build` (0 warnings, 0 errors), Godot 4.8 headless smoke test (exit 0).

---

### DL-009 — FIFA-Style GK Stats (`DIV / HAN / KIC / REF / SPD / POS`) & Position-Weighted OVR
- **Date:** 2026-12-28
- **Milestone:** Milestone 2 (Polish)
- **What changed:**
  - Updated `CharacterData.cs` & `CharacterGenerator.cs` so Goalkeepers generate and display FIFA-style GK stats (`DIV`, `HAN`, `KIC`, `REF`, `SPD`, `POS`) instead of outfield `PAC/SHO/PAS/DRI/DEF/PHY`.
  - Replaced flat 6-stat average OVR with **position-weighted OVR** (`GK` weights REF/DIV/HAN/POS, `DEF` weights DEF/PHY, `MID` weights PAS/DRI, `ATT` weights SHO/DRI/PAC).
  - Updated `CardView.cs`, `CollectionView.cs`, and `CharacterPreviewController.cs` to render position-appropriate stat labels via `GetDisplayStats()`.
- **What did NOT change:** Character visuals, pixel-art layers, pack odds, and save format.
- **Verification:** `dotnet build` (0 warnings, 0 errors), Godot 4.8 headless smoke test (exit 0).

---

### DL-008 — 40 Real Nations, Dynamic Country Rarity Tiers & OSM League Lifecycle Spec
- **Date:** 2026-12-28
- **Milestone:** Milestone 2 / Roadmap Update
- **Design Decisions Locked:**
  - Full OSM-style League Lifecycle: Create League → Join League → Create Team → Prep Cooldown (open packs & manage squad while others join) → automatic Bot Backfill for unfilled slots → OSM Matchdays → League Completion Rewards (Trophies & Manager XP).
  - League-scoped unique players: each league salts its player IDs with `LeagueId`, so every league generates a fresh deterministic player pool.
  - Strictly fair Free-to-Play monetization: optional cosmetic purchases + ad removal only (zero pay-to-win).
- **What changed:**
  - Expanded `data/character_components/names.json` from 24 to **40 real footballing nations** (16,000 realistic regional names), adding India, Australia, Canada, Saudi Arabia, Scotland, Wales, Austria, Czechia, Norway, Denmark, Switzerland, Chile, Ecuador, Ghana, Ivory Coast, and Cameroon.
  - Added 4 data-driven `talentTier` rarity multipliers in `names.json` and `CharacterComponentLibrary.PickWeightedNation(...)`: Tier 1 powerhouses dominate Epic/Legendary odds, while Tier 4 emerging nations (e.g., India) produce rare **~1-in-1,000 Legendary** wonderkids.
  - Added league-scoped generation (`CharacterGenerator.GenerateForLeague` and `PackManager(leagueId)`).
  - Updated `docs/MILESTONES.md` with the complete League Lifecycle, Bot Backfill, Trophy/XP rewards, and Cosmetics-only monetization model.
- **What did NOT change:** Unslop Dugout Graphite UI (`UiTheme.cs`), pixel-art sprites, and local collection save format.
- **Verification:** `dotnet build` (0 warnings, 0 errors), Godot 4.8 headless smoke test (exit 0).

---

### DL-007 — Unslop UI Redesign Pass (Dugout Graphite Design System)
- **Date:** 2026-12-28
- **Milestone:** Milestone 2 (UI Polish)
- **Direction:** Tactical, tactile, sharp-edged — floodlit night-match dugout & touchline clipboard (`#0E100F` / `#141716` / `#1A1E1C` / `#232825` stadium-slate graphite ramp, 8% hairlines, `#34B36E` pitch-emerald accent).
- **What changed:**
  - Created centralized design system `scripts/ui/UiTheme.cs` with custom `StyleBoxFlat` builders for primary buttons (off-white fill + dark ink), secondary hairline buttons, nav tabs with 2px pitch-emerald active underline, inputs, dropdowns, and chalk hairline rules.
  - Applied all 9 Unslop passes across `MainShellController.cs`, `PackOpeningView.cs`, `CardView.cs`, `CollectionView.cs`, `CharacterCardTile.cs`, and `CharacterPreviewController.cs`:
    - Strict 4px/8px spacing grid & nested corner radii (`16px` panels → `8px` inner preview frames, `12px` cards, `8px` controls).
    - Replaced thick 3–4px neon borders with 1px hairlines and crisp 2–3px top rarity strips inside cards.
    - Cleaned all copy: sentence case everywhere, zero exclamation marks, zero trailing periods on short labels, removed decorative `★` glyphs, quiet tabular club ledger in the top bar.
    - Replaced bouncy `Back` overshoot on card flip with a single crisp `Cubic` ease-out curve.
- **What did NOT change:** Character generation, pixel-art layers, pack odds, collection persistence, and training math.
- **Verification:** `dotnet build` (0 warnings, 0 errors), Godot 4.8 headless smoke test (exit 0).

---

### DL-006 — OSM 5v5 Multiplayer Direction & Milestone 2 (Packs, Collection & Training)
- **Date:** 2026-12-28
- **Milestone:** Milestone 2
- **Design Decisions Locked:**
  - Core loop: OSM-inspired 5-a-side Football Manager + Card Pack Opening.
  - Multiplayer: Async OSM Leagues (with friends/managers) + Instant Async PvP.
  - Match experience: Full 2D 16-bit Pixel Pitch simulation (`24×24`) with live tactical switches.
- **What changed:**
  - Extended `CharacterData.cs` & `CharacterGenerator.cs` with deterministic position-based Special Abilities and `Level` (Lv.1–Lv.10) stat boosts.
  - Added `scripts/cards/CollectionManager.cs`: coin & token wallet, duplicate detection → rarity-scaled Collection Tokens, OSM-style player training/upgrades, and cross-platform persistence (`user://fiveaside_save.json`).
  - Added `scripts/cards/PackManager.cs`: 3 pack tiers (Bronze 100 / Silver 250 / Gold 500) drawing from a deterministic 400-player album (`FC-0001..FC-0400`) with guaranteed rarity slots.
  - Built reusable 16-bit `CardView.cs` (front + rarity back + smooth flip tween + instant skip), `PackOpeningView.cs`, `CollectionView.cs` (filters, sorting, dual-scale inspector, training button), and `scenes/main/MainShell.tscn` (now the main scene).
- **What did NOT change:** Milestone 1 pixel-art library, `CharacterRenderer.cs`, `pixel_palette.gdshader`, `names.json`, and `CharacterPreview.tscn` (still accessible via the `Generator Lab (M1)` tab).
- **Verification:** `dotnet build` (0 warnings, 0 errors), Godot 4.8 headless smoke test of `MainShell.tscn` (exit 0).

---

### DL-005 — Real Nations & Culturally-Matched Name Bank (`names.json`)
- **Date:** 2026-12-28
- **Milestone:** Milestone 1 (Polish)
- **What changed:**
  - Added lightweight `data/character_components/names.json` (~11 KB, zero NuGet bloat for Web/Android) covering **24 real footballing nations** (BRA, ARG, ESP, FRA, ENG, GER, ITA, POR, NED, JPN, KOR, NGA, MAR, SEN, EGY, COL, URU, CRO, BEL, SWE, MEX, USA, POL, TUR) with `20 first × 20 last` authentic regional names per nation (**9,600** culturally-matched combinations).
  - Added `NationalityCode` to `CharacterData.cs` and wired `names.json` into `CharacterComponentLibrary.cs` and `CharacterGenerator.cs`.
  - Updated `CharacterCardTile.cs` (`POS • CODE • OVR`) and `CharacterPreviewController.cs` (`Nation (CODE)`) to display nation codes.
- **What did NOT change:** Visual appearance generation, compatibility rules, pixel-art layers, and deterministic FNV-1a/SplitMix64 PRNG.
- **Verification:** `dotnet build` (0 warnings, 0 errors), Godot 4.8 headless smoke test (exit 0).

---

### DL-004 — UI Centering Fix & Devlog System
- **Date:** 2026-12-28
- **Milestone:** Milestone 1 (Polish)
- **What changed:**
  - Fixed horizontal left-offset of footballers in `CharacterCardTile.cs` and `CharacterPreviewController.cs` by wrapping fixed-size `SubViewportContainer`s (`Stretch = false`) inside `CenterContainer`s. Both grid tiles (`144×144` at 3×) and inspector previews (`192×192` Card48 at 4×, `112×192` Pitch24 at 4×) are now dead-center at exact integer pixel scale.
  - Added `docs/DEVLOG.md` and `docs/MILESTONES.md` to track all changes, decisions, and pending work.
- **What did NOT change:** Character generation math, deterministic seeds, pixel-art PNG library, and `pixel_palette.gdshader`.
- **Verification:** `dotnet build` (0 warnings, 0 errors), Godot 4.8 headless smoke test (exit 0).

---

### DL-003 — Art Direction Pivot: Dual-Scale 16-Bit Arcade Football Pixel Art
- **Date:** 2026-12-28
- **Milestone:** Milestone 1
- **Decision:** Replaced initial geometric SVG vector art with **Dual-Scale 16-Bit Arcade Football Pixel Art** (inspired by *Kairosoft Pocket League Story*, *Retro Bowl*, *Stardew Valley*, *Sensible Soccer*) for stronger visual personality and phone/Web readability.
- **What changed:**
  - Updated `project.godot`: `default_texture_filter=0` (`Nearest`) + 2D pixel snapping for transforms and vertices.
  - Added `assets/shaders/pixel_palette.gdshader`: hue-shifted 3-tone 16-bit shading (dark-indigo outline, cool shadow, base midtone, warm highlight) with zero anti-aliasing fringing.
  - Generated **116 reusable PNG layers** (`78` `48×48` layers in `assets/characters/pixel48/` + `38` `24×24` layers in `assets/characters/pixel24/`) and removed old SVGs.
  - Updated `CharacterEnums.cs`, `CharacterComponentLibrary.cs`, and `CharacterRenderer.cs` to support `CharacterScaleMode.Card48` and `CharacterScaleMode.Pitch24` from the same `AppearanceConfig`.
  - Updated `CharacterPreviewController.cs` to render both Card (`48×48`) and Pitch (`24×24` on turf) sprites side-by-side in the inspector.
- **What did NOT change:** `DeterministicRandom.cs`, `AppearanceConfig.cs`, `CharacterData.cs`, `CharacterGenerator.cs` (all existing player IDs remain deterministic).
- **Verification:** `dotnet build` (0 warnings, 0 errors), Godot 4.8 headless import (116 PNGs), headless smoke test (exit 0).

---

### DL-002 — Milestone 1 Initial Implementation (Procedural Character Generator)
- **Date:** 2026-12-28
- **Milestone:** Milestone 1
- **What changed:**
  - Renamed project to `FiveASideFC` (`project.godot`, `FiveASideFC.csproj`, `FiveASideFC.sln`), configured `GL Compatibility` for Web & Android.
  - Implemented deterministic FNV-1a 64-bit + SplitMix64 PRNG (`DeterministicRandom.cs`), serializable `AppearanceConfig.cs`, `CharacterData.cs`, JSON-driven `CharacterComponentLibrary.cs`, and compatibility-rule `CharacterGenerator.cs`.
  - Built 12-layer animation-ready `CharacterRenderer.tscn` / `CharacterRenderer.cs` and interactive 24-player `CharacterPreview.tscn` with Player ID reproduction.
- **Verification:** `dotnet build` (0 warnings, 0 errors), Godot 4.8 headless import & smoke test (exit 0).

---

### DL-001 — Environment & Godot 4.8 MCP Setup
- **Date:** 2026-12-28
- **Milestone:** Setup
- **What changed:**
  - Connected Antigravity `godot` MCP server to `C:\Godot\Godot_v4.8-stable_mono_win64\Godot_v4.8-stable_mono_win64.exe` (`4.8.stable.mono.official.6b1d9928d`).
  - Installed `.NET SDK 10.0.405` via `winget` to match Godot 4.8 Mono's `net10.0` target.
  - Installed `gamedev-skills/awesome-gamedev-agent-skills` (83 skills) globally for Antigravity.
