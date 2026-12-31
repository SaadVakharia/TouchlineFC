![Touchline FC](media/logo_banner.png)

# Touchline FC — Milestone & Feature Tracker

> **Core Concept:** OSM (Online Soccer Manager)-inspired **7v7** Football Manager + Card Pack Collection  
> **Engine & Language:** Godot `4.8` (**GDScript 2.0** on `main`; verified **C# / .NET 10** backup tagged **`csharp-backup`** at `a47ce8c`)  
> **Target Platforms:** **Android** (APK / Sensor Landscape) & **Browser (HTML5 / WebGL 2 on itch.io)**  
> **Multiplayer Lifecycle:** Create/Join League → Create Team & Custom Kit/Badge → Prep Cooldown (Open Packs & Manage Squad) → Bot Backfill for Open Slots → OSM Matchdays → League Completion Rewards (Trophies & Manager XP)  
> **Player Generation:** Every league generates its own unique deterministic player pool (`LeagueId`-salted) across **40 real nations** with 4 dynamic talent tiers (e.g., Tier 4 nations like India produce ~1-in-1,000 Legendary wonderkids)  
> **Monetization:** 100% Free-to-Play (zero pay-to-win) — optional **cosmetic purchases** and **ad removal** only  
> **Match Viewer:** Full 2D 16-bit Pixel Pitch (`24×24`) + Pure Tactics & Substitutions (no arcade buffs)  
> **Scene Guide:** See [`docs/SCENE_ARCHITECTURE.md`](SCENE_ARCHITECTURE.md) and [`docs/DESIGN.md`](DESIGN.md)  
> **Statuses:** `idea` → `designed` → `in progress` → `implemented`

## Milestone 1: Procedural Character Generator — `implemented`
- [x] Deterministic ID-to-seed PRNG (`scripts/characters/deterministic_random.gd`)
- [x] League-scoped player ID salting (`CharacterGenerator.generate_for_league`)
- [x] Serializable appearance & player data (`scripts/characters/appearance_config.gd`, `scripts/characters/character_data.gd`)
- [x] Data-driven component catalog, **40 real nations** (16,000 realistic names) & 4-tier dynamic nation rarity weighting (`data/character_components/component_library.json`, `names.json`)
- [x] Compatibility rules & rarity/position gating (`scripts/characters/character_generator.gd`)
- [x] Dual-scale 16-bit pixel art library (`assets/characters/pixel48/`, `assets/characters/pixel24/`, `assets/shaders/pixel_palette.gdshader`)
- [x] Reusable 12-layer renderer (`scenes/character_preview/CharacterRenderer.tscn`, `scripts/characters/character_renderer.gd`)
- [x] 24-player centered preview grid, dual-scale inspector & ID reproduction (`scenes/character_preview/CharacterPreview.tscn`)

## Milestone 2: Card Collection, Packs & Player Training — `implemented`
- [x] 18 permanent per-player play styles (`3 GK · 5 DEF · 5 MID · 5 ATT`) replacing legacy special abilities (`scripts/squad/player_role_style.gd`, `scripts/characters/character_generator.gd`)
- [x] Reusable collectible 16-bit `CardView` (`scripts/cards/card_view.gd`) with rarity-tiered foil shine shader
- [x] League-scoped pack definitions, odds & deterministic 400-player roster pool (`scripts/cards/pack_manager.gd`)
- [x] Skippable card-flip pack opening UI (`scripts/cards/pack_opening_view.gd`) with trauma shake, pixel particles & reduce-motion toggle
- [x] Collection manager, duplicate-to-token conversion, age-scaled Lv.1–10 player training & local save (`scripts/cards/collection_manager.gd`)
- [x] **Virtualized horizontal Club Album** (auto `2 rows` at `1×` / `1 row` at `1.25×–2×`) with filters, sorting & tap-to-open `PlayerDetailModal` (`scripts/cards/collection_view.gd`)
- [x] Main navigation shell, **Home Hub**, **Settings page (`Auto · 1×–2×` GUI Scale)**, Jersey 15 typography, `35` crisp `48×48` line icons, tap-to-open `InfoBadge` modals & Dugout Graphite design system (`scenes/main/MainShell.tscn`, `scripts/ui/ui_theme.gd`, `scripts/systems/game_settings.gd`)

## Milestone 3A: 7v7 Squad Builder, Deep OSM Tactics & Club Customization — `implemented`
- [x] **7v7 Squad Builder (10–20 Players):** Starting 7 + 5 matchday subs + paginated Reserves (`12-player` starter squad: `1–2 GK` max + randomized `3–4` per outfield line)
- [x] **Docked 3-Column Layout & Hold-to-Drag (`180 ms`):** Slim 1-column `Subs` strip (all 5 subs visible), expanded pitch, right `Tactical clipboard`, auto-collapsing drawers below `1120 px`, touch-scroll safe dragging (`BenchPlayerCard` & `LiveSubCard`)
- [x] **eFootball-Style Drag-and-Drop & Custom Formations:** 5 preset 7v7 formations (`2-3-1 Control`, `3-2-1 Christmas Tree`, `2-2-2 Twin Strikers`, `3-1-2 Counter`, `1-3-2 All-Out Blitz`), free pitch positioning, slot swaps, role-fit penalties & persistent `user://fiveaside_squad.json`
- [x] **Deep Anti-Meta OSM Tactics (`docs/GAME_LOOP.md`):** 5 rock-paper-scissors Play Styles, ATT/MID/DEF Line Instructions, Zonal vs Man Marking, continuous `Pressing / Mentality / Tempo` sliders (`0–100`), `Tackling` vs Referee Strictness (`1–5`), and live trade-off analyzer
- [x] **Persistent Jersey Numbers (`#1–#99`) & Shirt Editor:** Starter-priority `#1–#11` default assignment, clean swap on conflict, editable from `PlayerDetailModal`
- [x] **Club Identity, Uniform Team Kits & Custom Badge Designer (`club_identity.gd`, `club_badge_control.gd`, `club_designer_modal.gd`):** Club name, `6 × 6` custom crest shapes/emblems, uniform Home/GK jersey patterns & colors, automatic Away color-clash protection

## Milestone 3B: League Lobby, Transfer Market & Timed Training — `idea`
- [ ] **Open & Private Leagues:** Browse/join public Open Leagues or create a Private League (`4–16` teams, default `8`, adjustable during prep cooldown, unique `LeagueId` seed, **daily league match time** + optional **Weekend Cup** time)
- [ ] **Prep Cooldown & Bot Backfill:** Open packs, trade, train, & set tactics during cooldown; automatic bot club backfill for unfilled slots at kick-off
- [ ] **OSM-Style Transfer Market (`10 min / 20 max`):** Single Club Budget (`Coins`), dynamic Market Value (`OVR × Age × Rarity`), rotating League Transfer List, list/sell surplus players (enforcing `>= 1 GK` & min `10` players; bought by humans or AI bots)
- [ ] **2 OSM Timed Training Slots:** 4–6h cooldown + dev instant-complete button
- [ ] Multiplayer-ready JSON squad + tactics + transfer payload

## Milestone 4: Deterministic 7v7 Match Engine & 16-Bit Broadcast Viewer — `implemented`
- [x] **TV-1 Pure Broadcast Matchday Viewer:** Top-down 16-bit mowed pixel pitch with **penalty-area "D" arcs, 6-yard GK boxes, worn keeper crease scuffs, crosshatch netting, round goalposts, corner arcs & flags**, edge-docked lower-left `TAC >` drawer, color-coded lower-third commentary ticker, crisp `Subs (5)` pill, flush-right `Feed | Stats | Rate | XI` drawer & **smart ball-proximity HUD fade** (`scripts/match/match_view.gd`)
- [x] **Option B Multiplayer Command Queue (`match_command.gd`):** Deterministic tick-stamped queue for Mentality, Pressing, Team Talks, Subs, Penalty Aim & GK Dive
- [x] **45s Halves + 15s Halftime + Added Time:** Real stoppage tracking (`45+N'`, `90+N'`), 3 Team Talks, `+8%` HT stamina recovery, `1x / 2x / 4x` speed, Pause/Resume
- [x] **Smart Tactical Football AI (`match_simulation_engine.gd`):** Offside-aware runs, `compute_lane_block_risk` passing-lane occlusion, byline cutbacks, double-team recycling, compact block lines, zone-aware free kicks with 10-yard rule, `DEF → GK` back-passes, 2.5D lofted long balls/throw-ins/corners, GK parried rebounds, Away AI style shifts & fatigue substitutions
- [x] **Offside Law, Broadcast VAR Checks & 0.6× Goal Replays:** Live offside enforcement, `2.15s` scanning `VAR` overlay for borderline penalties/red cards, and `30 Hz` ring-buffer slow-mo goal replays
- [x] **Pure Tactics & Subs (Surge Removed):** Live 5-man bench subs (`LiveSubsOverlay` matching 3-section `Squad & tactics` layout), clickable `Ratings` (portraits + stamina bars + icon badges) & `Lineups` (anti-overlap band mini-pitch + tactics meters + bench) sidebar tabs, `Lines` offside/block overlay, FIFA corner HUD chips, `GoalBroadcastOverlay`, `PenaltyGoalOverlay`, and `FullTimeSummaryOverlay` with Home/Away ratings toggle
- [x] **Procedural Stadium Audio (`audio_manager.gd`):** Seamless adaptive crowd ambience loop, 5-player pooled pitch foley (pass, long kick, shot, tackle, save/parry, post clang, trilled whistle), goal roar & near-miss gasp
- [x] **Procedural `Pitch24` Match Animations & Tunnel/Dugout Walks:** Stride hop/lean, kick lunge, GK dive stretch, celebration jumps, kickoff/HT/FT tunnel jogs & dugout sub swaps
- [x] **Performance Profiling (`--profile-perf`):** Shared `ShaderMaterial` pool, batched saves, `CollectionChangeKind`, `WhenParentVisible` Viewports, paginated Collection (`OpenGoldPack: 1,903ms → 20ms`, `AddCoins: 438ms → 5.6ms`)

## Milestone 5: Daily League Schedule, Weekend Cup, Bot AI & Trophy/XP Progression — `in progress`
- [x] **Local 8-Club 7v7 League & 14-Matchday Season (`LeagueManager`, `LeagueView.tscn`):** Double round-robin schedule, background bot sims, standings (`P/W/D/L/GF/GA/GD/Pts/Form`), 5-tab full-screen Hub (`Table`, `Fixtures`, `Players` with pixel portraits & Golden Boot spotlight, `Club stats`, `History`), crests everywhere, trophies & season rollover bonuses
- [x] **Dynamic Set Pieces & 8 Specialist Roles (`SET_PIECES_AND_BROADCAST_PLAN.md`):** Anti-self-pass throw-ins, dynamic corners (`2/3/4` + `85'+` trailing GK push-up, L/R takers), attacking FKs inside box, Captain (`C`), Pen, FK Short/Long, Own-Half FK #1/#2 + smart GK override
- [ ] **Weekend Cup Competition** (knockout bracket on Saturday/Sunday at creator's weekend cup time, extra time / penalties on draw)
- [ ] **Open League Elements:** Public league directory, division tiers / promotion, manager leaderboard
- [ ] Persistent player stamina recovery/rotation across daily league matchdays
- [ ] Automated bot club squad building & tactical AI for backfilled slots
- [ ] Matchday coin/pack rewards & **Season/Cup Completion Rewards** (League Trophy, Cup Trophy, Manager XP, career stats)
- [ ] Full cross-platform save/load (`scripts/systems/save_manager.gd`)

## Milestone 6: GDScript Web/Android Export, itch.io Launch & Online Multiplayer — `in progress`
- [x] Complete C# → GDScript 2.0 port (`main`, C# backup tagged `csharp-backup`) & full native `.tscn` visual-editor migration (`tscn-migration`, `docs/SCENE_ARCHITECTURE.md`)
- [x] Expand `names.json` to **`36,000` fictional everyday names** (40 nations × 30 × 30, scrubbed real footballer names)
- [x] Brand crest, app icon (`config/icon`), adaptive foreground, header banner, `docs/DESIGN.md` & Godot boot splash disabled (`boot_splash/show_image=false`)
- [x] Android APK debug export & wireless device testing (Sensor Landscape, safe-area cutouts, `AudioStreamWAV` crash fix)
- [x] Single-threaded HTML5 / WebGL 2 export verified locally (`build/web/`, `build/TouchlineFC-web.zip`)
- [ ] Release keystore signing & itch.io publish (`butler push`) — covers desktop, Android Chrome & iPhone Safari
- [ ] Cloud backend (e.g. Supabase): accounts, friend leagues, live cooldown lobbies, bot backfill trigger, async PvP challenges
- [ ] Cosmetic-only shop (club crests, stadium turf themes, card borders) + optional Ad Removal (strictly zero pay-to-win)
