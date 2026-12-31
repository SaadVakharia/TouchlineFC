![Touchline FC](TouchlineFC/docs/media/logo_banner.png)

<p align="center">
  <a href="https://saadnotsad.itch.io/touchline-fc"><img src="https://img.shields.io/badge/Play%20in%20Browser-itch.io-34B36E?style=for-the-badge&logo=itch.io&logoColor=white" alt="Play on itch.io" /></a>
  <a href="https://github.com/SaadVakharia/TouchlineFC/releases/tag/v0.5.0-prototype"><img src="https://img.shields.io/badge/Download%20APK-v0.5.0%20Prototype-3B82F6?style=for-the-badge&logo=android&logoColor=white" alt="Download Android APK" /></a>
  <a href="https://github.com/SaadVakharia/TouchlineFC/releases"><img src="https://img.shields.io/badge/Godot-4.8%20%7C%20GDScript%202.0-161A18?style=for-the-badge&logo=godotengine&logoColor=478CBF" alt="Godot 4.8" /></a>
</p>

A **7v7 football card-collection and tactical matchday manager** built with **Godot 4.8 (GDScript 2.0)** and dual-scale 16-bit pixel art (`48×48` card portraits + `24×24` live pitch sprites), targeting **Android (Sensor Landscape)** and **Browser (HTML5 / WebGL 2 on [itch.io](https://saadnotsad.itch.io/touchline-fc))**.

> **Play now:** Browser & Android builds (`v0.5.0-prototype`) are live on **[itch.io](https://saadnotsad.itch.io/touchline-fc)** and **[GitHub Releases](https://github.com/SaadVakharia/TouchlineFC/releases/tag/v0.5.0-prototype)**.  
> **Branch note:** `main` is the **GDScript 2.0** version for native WebGL 2 + Android exports. The complete **C# / .NET 10** backup is preserved under tag **`csharp-backup`** (`a47ce8c`). See [`TouchlineFC/docs/SCENE_ARCHITECTURE.md`](TouchlineFC/docs/SCENE_ARCHITECTURE.md), [`TouchlineFC/docs/DESIGN.md`](TouchlineFC/docs/DESIGN.md), and [`TouchlineFC/docs/SET_PIECES_AND_BROADCAST_PLAN.md`](TouchlineFC/docs/SET_PIECES_AND_BROADCAST_PLAN.md).

![Touchline FC Home Hub](TouchlineFC/docs/media/home_hub.png)

## Screenshots

| Squad & tactics (docked 3-column) | Club album (virtualized strip) |
| --- | --- |
| ![Touchline FC Squad and Tactics](TouchlineFC/docs/media/squad_tactics.png) | ![Club album](TouchlineFC/docs/media/my_collection.png) |

| Matchday · TV Broadcast | Matchday · Ratings drawer |
| --- | --- |
| ![Matchday TV Broadcast](TouchlineFC/docs/media/matchday_broadcast.png) | ![Matchday ratings](TouchlineFC/docs/media/matchday_ratings.png) |

| Matchday · Lineups & D-arc pitch | Scout packs |
| --- | --- |
| ![Matchday lineups](TouchlineFC/docs/media/matchday_lineups.png) | ![Open packs](TouchlineFC/docs/media/open_packs.png) |

| 8-Club League · Table & form | 8-Club League · Players & Golden Boot |
| --- | --- |
| ![League Table](TouchlineFC/docs/media/league_table.png) | ![League Players](TouchlineFC/docs/media/league_players.png) |

| 8-Club League · Fixtures | 8-Club League · Club stats |
| --- | --- |
| ![League Fixtures](TouchlineFC/docs/media/league_fixtures.png) | ![League Club stats](TouchlineFC/docs/media/league_clubs.png) |

| Settings & GUI Scale (`Auto · 1×–2×`) |
| --- |
| ![Settings and GUI Scale](TouchlineFC/docs/media/settings.png) |

## What's Implemented

- **Procedural 16-bit footballers (M1):** Deterministic FNV-1a + SplitMix64 generator with `116` reusable pixel PNG layers (`48×48` cards, `24×24` pitch), `40` real nations (`36,000` fictional culturally matched names), rarity-weighted nation tiers, FIFA-style GK stats (`DIV / HAN / KIC / REF / SPD / POS`), and dual-scale rendering.
- **Packs, Virtualized Club Album & Training (M2):** Bronze, Silver, and Gold packs with foil shader sheen, trauma screen shake, pixel burst particles, reduce-motion toggle, duplicate-to-token conversion, age-scaled Lv.1–10 training, and a **full-width virtualized horizontal Club Album** (auto `2 rows` at `1×` / `1 row` at `1.25×–2×`, loading only visible columns + buffer). Tapping any card opens the scrollable `PlayerDetailModal` with role, stats, jersey `#`, and train action.
- **Docked 3-Column Squad Builder & Club Identity (M3A):** Slim 1-column `Subs` rail (all 5 subs visible), expanded drag-and-drop 7v7 pixel pitch, and right-hand `Tactical clipboard` (collapsing cleanly into slide-over drawers on narrow screens). Includes `Reserves` pagination, `#1–#99` jersey number editor with conflict swap, custom Club Badge & Uniform Kit Designer (7 jersey patterns + away clash protection), and anti-meta tactics (`Play style`, `Attack / Midfield / Defense` lines, `Marking`, `Tackling`, `Pressing`, `Mentality`, `Tempo`).
- **18 Permanent Per-Player Play Styles:** Fixed at generation (`3 GK · 5 DEF · 5 MID · 5 ATT`) with real match-engine positioning, stamina, passing, shooting, tackle, foul, and save trade-offs.
- **TV-1 Pure Broadcast Matchday & 7v7 Engine (M4):**
  - Deterministic simulation with `MatchCommand` queue, `45s` halves + `15s` halftime break, added time, zone-aware free kicks, `DEF → GK` back-passes, throw-ins, corners, offsides, VAR checks, `0.60×` slow-mo goal replays, 5s blind Penalty Duels, live fatigue & away AI subs, tunnel walk-outs, procedural stadium crowd & pitch foley audio, dynamic `4.0–10.0` ratings, and clickable scouting.
  - **TV Broadcast HUD:** Minimal top-left Score Bug + top-right Utility bar (`1x`, `Kick off/Pause`, `Stats`), edge-docked lower-left **`TAC >` drawer** (`Def/Bal/Atk`, `Low/Med/High` press, `Lines: On/Off`, `Restart`), color-coded **lower-third commentary ticker** (tap to open the **`Feed`** tab), crisp **`Subs (5)`** pill, and flush-right **`Feed | Stats | Rate | XI`** drawer.
  - **Smart Ball-Proximity Fade:** During active play, corner HUD elements, ticker, subs pill, and closed `TAC` tab smoothly fade to `26%` opacity when the ball approaches them (open drawers remain solid).
  - **Upgraded Pitch & GK Box Markings:** Left/right penalty-area **"D" arcs**, **6-yard GK boxes** with subtle worn keeper crease scuffs & ticks, **crosshatch goal netting** with depth shadow & round goalposts, outer turf apron, and corner arcs + flags (mirrored on the `Lineups` mini-pitch).
- **Dynamic Set Pieces & 8 Specialist Roles:** Hard anti-self-pass throw-ins with 3 dynamic lanes, dynamic corner box counts (`2 / 3 / 4` + `85'+` trailing GK push-up) with separate **Left & Right corner takers**, attacking free kicks attacking **inside** the box, **Captain** (`C` armband + `75'+` rally + penalty composure), **Penalty**, **FK Short / Long**, and **Own-Half FK #1 / #2** with **smart GK override** (`Tactics | Roles & SP` tab inside Squad & Tactics + live TV dead-ball spotlight ticker).
- **Full-Screen 8-Club 7v7 League (`LeagueView.tscn`, `LeagueManager`):** Persistent double round-robin **14-matchday season** (`user://fiveaside_league.json`) with 5 tabs: **Table** (zone rails, club crests, `Pts` pill, `W/D/L` form pills), **Fixtures** (all 14 rounds + `My club only` filter, crests & color-coded score pills), **Players** (`Top scorers`, `Assists`, `GK saves`, `Discipline` with `#1` spotlight hero card & live **16-bit pixel face portraits**), **Club stats** (4 KPI cards + ranked `GF`/`GA`/`CS`/`GD` bars with crests), and **History** (latest results + past season rollover & trophies).
- **Mobile-First UX & Dedicated Settings:**
  - **Home Hub** with Next Match hero card and quick navigation tiles.
  - **Settings page** with Minecraft-style global **GUI Scale** (`Auto · 1× · 1.25× · 1.5× · 1.75× · 2×`), `Reduce motion`, `Show tactical lines by default`, master/SFX/crowd audio controls, and Club Designer shortcut.
  - **Mobile touch ergonomics:** Android safe-area cutout padding, `MOUSE_FILTER_PASS` touch scrolling (`scroll_deadzone = 12`), **hold-to-drag (`180 ms`)** everywhere inside scroll lists (`BenchPlayerCard` & `LiveSubCard`), unified mouse-button tap handling in `CardView`, and **tap-to-open `InfoBadge` modals** replacing hover-only tooltips.
- **UI & Visual System:** Dugout Graphite design system (`ui_theme.gd`), Jersey 15 font globally, `35` crisp `48×48` line icons, and ASCII `<` / `>` / `X` navigation glyphs.

## Tech Stack & Project Structure

- **Engine:** Godot `4.8.stable` (`GL Compatibility` renderer)
- **Language:** GDScript 2.0 *(C# / .NET 10 backup under tag `csharp-backup`)*
- **Target Platforms:** **Android** (APK, Sensor Landscape) & **Browser** (HTML5 / WebGL 2 via itch.io, single-threaded)
- **Project folder:** [`TouchlineFC/`](TouchlineFC/)
  - `scripts/characters/` — Deterministic generator, data records, dual-scale `CharacterRenderer`
  - `scripts/cards/` — Packs, foil `CardView`, `CollectionManager`, virtualized `CollectionView`
  - `scripts/squad/` — 7v7 formations, `PlayerRoleStyle`, tactics, club kit/badge designer, `PlayerDetailModal`
  - `scripts/match/` — Deterministic `MatchSimulationEngine`, `MatchCommand`, overlays, TV-1 broadcast `MatchView`
  - `scripts/main/` — `MainShellController`, `HomeHubView`, `SettingsView`
  - `scripts/systems/` — Procedural `AudioManager`, persistent `GameSettings`
  - `scripts/ui/` — `UiTheme` design tokens, touch-scroll helper, tap-to-open `InfoBadge`, `ClubBadgeControl`
  - `docs/` — [`DESIGN.md`](TouchlineFC/docs/DESIGN.md), [`SCENE_ARCHITECTURE.md`](TouchlineFC/docs/SCENE_ARCHITECTURE.md), [`SET_PIECES_AND_BROADCAST_PLAN.md`](TouchlineFC/docs/SET_PIECES_AND_BROADCAST_PLAN.md), [`DEVLOG.md`](TouchlineFC/docs/DEVLOG.md), [`MILESTONES.md`](TouchlineFC/docs/MILESTONES.md), [`GAME_LOOP.md`](TouchlineFC/docs/GAME_LOOP.md)

## Running Locally

1. Install **Godot 4.8** (standard GDScript build; Mono also runs GDScript).
2. Open [`TouchlineFC/project.godot`](TouchlineFC/project.godot) in Godot and press **Run**, or run from the CLI:

```powershell
# Import assets & class_name cache (first run)
godot --headless --path TouchlineFC --import

# 40-match deterministic soak test
godot --headless --path TouchlineFC -- --test-match-sim

# Zone-aware free kick movement verification
godot --headless --path TouchlineFC -- --test-freekicks

# Dynamic set pieces, 8 specialist roles, GK override & league check
godot --headless --path TouchlineFC -- --test-setpieces

# UI layout & offscreen audit
godot --headless --path TouchlineFC -s res://tests/test_ui_layout.gd

# Capture desktop screenshots of all screens
godot --path TouchlineFC --resolution 1559x720 -- --capture-screens=out_dir

# Audit all 6 views across GUI Scales 1.00x – 2.00x
godot --path TouchlineFC --resolution 1559x720 -- --audit-scales=out_dir

# Touch swipe vs tap & pack flip regression check
godot --path TouchlineFC --resolution 1559x720 -- --test-touch

# Measure frame & action timings (backs up & restores save files)
godot --headless --path TouchlineFC -- --profile-perf
```

## Roadmap

- **Completed — Dynamic Set Pieces, Specialist Roles & 8-Club League:** Shipped in `v0.5.0-prototype` (see [`SET_PIECES_AND_BROADCAST_PLAN.md`](TouchlineFC/docs/SET_PIECES_AND_BROADCAST_PLAN.md))
- **Next — Milestone 3B:** Transfer Market (`10 min / 20 max` squad rules, rotating League Transfer List, bot/player deals) + 2 OSM Timed Training Slots + Persistent Stamina
- **Milestone 5:** Open & Private Leagues (`4–16` teams, daily kick-off + Weekend Cup, bot backfill, trophies & Manager XP)
- **Milestone 6:** Cloud Async Multiplayer sync, cosmetic-only shop & live leagues
