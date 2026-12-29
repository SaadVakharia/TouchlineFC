# Touchline FC — Milestone & Feature Tracker

> **Core Concept:** OSM (Online Soccer Manager)-inspired **7v7** Football Manager + Card Pack Collection  
> **Multiplayer Lifecycle:** Create/Join League → Create Team & Custom Kit/Badge → Prep Cooldown (Open Packs & Manage Squad) → Bot Backfill for Open Slots → OSM Matchdays → League Completion Rewards (Trophies & Manager XP)  
> **Player Generation:** Every league generates its own unique deterministic player pool (`LeagueId`-salted) across **40 real nations** with 4 dynamic talent tiers (e.g., Tier 4 nations like India produce ~1-in-1,000 Legendary wonderkids)  
> **Monetization:** 100% Free-to-Play (zero pay-to-win) — optional **cosmetic purchases** and **ad removal** only  
> **Match Viewer:** Full 2D 16-bit Pixel Pitch (`24×24`) + Pure Tactics & Substitutions (no arcade buffs)  
> **Statuses:** `idea` → `designed` → `in progress` → `implemented`

## Milestone 1: Procedural Character Generator — `implemented`
- [x] Deterministic ID-to-seed PRNG (`scripts/characters/DeterministicRandom.cs`)
- [x] League-scoped player ID salting (`CharacterGenerator.GenerateForLeague`)
- [x] Serializable appearance & player data (`scripts/characters/AppearanceConfig.cs`, `scripts/characters/CharacterData.cs`)
- [x] Data-driven component catalog, **40 real nations** (16,000 realistic names) & 4-tier dynamic nation rarity weighting (`data/character_components/component_library.json`, `names.json`)
- [x] Compatibility rules & rarity/position gating (`scripts/characters/CharacterGenerator.cs`)
- [x] Dual-scale 16-bit pixel art library (`assets/characters/pixel48/`, `assets/characters/pixel24/`, `assets/shaders/pixel_palette.gdshader`)
- [x] Reusable 12-layer renderer (`scenes/character_preview/CharacterRenderer.tscn`, `scripts/characters/CharacterRenderer.cs`)
- [x] 24-player centered preview grid, dual-scale inspector & ID reproduction (`scenes/character_preview/CharacterPreview.tscn`)

## Milestone 2: Card Collection, Packs & Player Training — `implemented`
- [x] Special abilities per position/rarity (`scripts/characters/CharacterData.cs`, `CharacterGenerator.cs`)
- [x] Reusable collectible 16-bit `CardView` (`scripts/cards/CardView.cs`) with rarity-tiered foil shine shader
- [x] League-scoped pack definitions, odds & deterministic 400-player roster pool (`scripts/cards/PackManager.cs`)
- [x] Skippable card-flip pack opening UI (`scripts/cards/PackOpeningView.cs`) with trauma shake, pixel particles & reduce-motion toggle
- [x] Collection manager, duplicate-to-token conversion, age-scaled Lv.1–10 player training & local save (`scripts/cards/CollectionManager.cs`)
- [x] Collection browser with filters, sorting, chunked loading & upgrade inspector (`scripts/cards/CollectionView.cs`)
- [x] Main navigation shell, Jersey 15 typography & Unslop Dugout Graphite design system (`scenes/main/MainShell.tscn`, `scripts/ui/UiTheme.cs`)

## Milestone 3A: 7v7 Squad Builder, Deep OSM Tactics & Club Customization — `implemented`
- [x] **7v7 Squad Builder (10–20 Players):** Starting 7 + 5 matchday subs + Reserves (`12-player` starter squad: `1–2 GK` max + randomized `3–4` per outfield line)
- [x] **eFootball-Style Drag-and-Drop & Custom Formations:** 5 preset 7v7 formations (`2-3-1 Control`, `3-2-1 Christmas Tree`, `2-2-2 Twin Strikers`, `3-1-2 Counter`, `1-3-2 All-Out Blitz`), free pitch positioning, slot swaps, role-fit penalties & persistent `user://fiveaside_squad.json`
- [x] **Deep Anti-Meta OSM Tactics (`docs/GAME_LOOP.md`):** 5 rock-paper-scissors Play Styles, ATT/MID/DEF Line Instructions, Zonal vs Man Marking, continuous `Pressing / Mentality / Tempo` sliders (`0–100`), `Tackling` vs Referee Strictness (`1–5`), and live trade-off analyzer
- [x] **Persistent Jersey Numbers (`#1–#99`) & Shirt Editor:** Starter-priority `#1–#11` default assignment, clean swap on conflict, editable from `PlayerDetailModal`
- [x] **Club Identity, Uniform Team Kits & Custom Badge Designer (`ClubIdentity.cs`, `ClubBadgeControl.cs`, `ClubDesignerModal.cs`):** Club name, `6 × 6` custom crest shapes/emblems, uniform Home/GK jersey patterns & colors, automatic Away color-clash protection

## Milestone 3B: League Lobby, Transfer Market & Timed Training — `idea`
- [ ] **Open & Private Leagues:** Browse/join public Open Leagues or create a Private League (`4–16` teams, default `8`, adjustable during prep cooldown, unique `LeagueId` seed, **daily league match time** + optional **Weekend Cup** time)
- [ ] **Prep Cooldown & Bot Backfill:** Open packs, trade, train, & set tactics during cooldown; automatic bot club backfill for unfilled slots at kick-off
- [ ] **OSM-Style Transfer Market (`10 min / 20 max`):** Single Club Budget (`Coins`), dynamic Market Value (`OVR × Age × Rarity`), rotating League Transfer List, list/sell surplus players (enforcing `>= 1 GK` & min `10` players; bought by humans or AI bots)
- [ ] **2 OSM Timed Training Slots:** 4–6h cooldown + dev instant-complete button
- [ ] Multiplayer-ready JSON squad + tactics + transfer payload

## Milestone 4: Deterministic 7v7 Match Engine & 16-Bit Broadcast Viewer — `implemented`
- [x] Top-down 16-bit mowed pixel pitch with uniform team kits, custom badges, dugouts & center tunnel (`scripts/match/MatchView.cs`)
- [x] **Option B Multiplayer Command Queue (`MatchCommand.cs`):** Deterministic tick-stamped queue for Mentality, Pressing, Team Talks, Subs, Penalty Aim & GK Dive
- [x] **45s Halves + 15s Halftime + Added Time:** Real stoppage tracking (`45+N'`, `90+N'`), 3 Team Talks, `+8%` HT stamina recovery, `1x / 2x / 4x` speed, Pause/Resume
- [x] **Smart Tactical Football AI (`MatchSimulationEngine.cs`):** Offside-aware runs, `ComputeLaneBlockRisk` passing-lane occlusion, byline `CUTBACK!` passes, double-team recycling, compact block lines, zone-aware free kicks with 10-yard rule, 2.5D lofted long balls/throw-ins/corners, GK parried rebounds, Away AI style shifts & fatigue substitutions
- [x] **Offside Law, Broadcast VAR Checks & 0.6× Goal Replays:** Live offside enforcement, `2.15s` scanning `VAR CHECK` overlay for borderline penalties/red cards, and `30 Hz` ring-buffer slow-mo goal replays
- [x] **Pure Tactics & Subs (Surge Removed):** Live 5-man bench subs (`LiveSubsOverlay` matching 3-section `Squad & tactics` layout), clickable `Ratings` (portraits + stamina bars + icon badges) & `Lineups` (mowed mini-pitch + tactics chips) sidebar tabs, `Lines` offside/block overlay, FIFA corner HUD chips, `GoalBroadcastOverlay`, `PenaltyGoalOverlay`, and `FullTimeSummaryOverlay` with Home/Away ratings toggle
- [x] **Procedural Stadium Audio (`AudioManager.cs`):** Seamless adaptive crowd ambience loop, 5-player pooled pitch foley (pass, long kick, shot, tackle, save/parry, post clang, trilled whistle), goal roar & near-miss gasp
- [x] **Procedural `Pitch24` Match Animations & Tunnel/Dugout Walks:** Stride hop/lean, kick lunge, GK dive stretch, celebration jumps, kickoff/HT/FT tunnel jogs & dugout sub swaps
- [x] **Performance Profiling (`--profile-perf`):** Shared `ShaderMaterial` pool, batched saves, `CollectionChangeKind`, `WhenParentVisible` Viewports, chunk-loaded Collection (`OpenGoldPack: 1,903ms → 20ms`, `AddCoins: 438ms → 5.6ms`)

## Milestone 5: Daily League Schedule, Weekend Cup, Bot AI & Trophy/XP Progression — `idea`
- [ ] **Daily League Matchdays** (scheduled at creator's daily time + dev fast-forward button for testing): round-robin fixtures, league table, form, goal difference & top scorers
- [ ] **Weekend Cup Competition** (knockout bracket on Saturday/Sunday at creator's weekend cup time, extra time / penalties on draw)
- [ ] **Open League Elements:** Public league directory, division tiers / promotion, manager leaderboard
- [ ] Persistent player stamina recovery/rotation across daily league matchdays
- [ ] Automated bot club squad building & tactical AI for backfilled slots
- [ ] Matchday coin/pack rewards & **Season/Cup Completion Rewards** (League Trophy, Cup Trophy, Manager XP, career stats)
- [ ] Full cross-platform save/load (`scripts/systems/SaveManager.cs`)

## Milestone 6: Online Multiplayer, Fair Cosmetics & Cross-Platform Export — `idea`
- [ ] Cloud backend (e.g. Supabase): accounts, friend leagues, live cooldown lobbies, bot backfill trigger, async PvP challenges
- [ ] Cosmetic-only shop (club crests, stadium turf themes, card borders) + optional Ad Removal (strictly zero pay-to-win)
- [ ] Web (HTML5) & Android `4.8.stable.mono` export templates, builds & cross-platform testing
