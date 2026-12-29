![Touchline FC](TouchlineFC/docs/media/logo_banner.png)

A **7v7 football card-collection and tactical matchday manager** built with **Godot 4.8 (GDScript 2.0)** and dual-scale 16-bit pixel art (`48×48` card portraits + `24×24` live pitch sprites), targeting **Android (Sensor Landscape)** and **Browser (HTML5 / WebGL 2 on itch.io)**.

> **Branch note:** `main` is now the **GDScript 2.0** version for native WebGL 2 + Android exports. The complete, verified **C# / .NET 10** backup is preserved under tag **`csharp-backup`** (`a47ce8c`). See [`TouchlineFC/docs/SCENE_ARCHITECTURE.md`](TouchlineFC/docs/SCENE_ARCHITECTURE.md) and [`TouchlineFC/docs/DESIGN.md`](TouchlineFC/docs/DESIGN.md).

![Touchline FC Squad and Tactics](TouchlineFC/docs/media/squad_tactics.png)

## Screenshots

| Open packs | My collection (paginated) |
| --- | --- |
| ![Open packs](TouchlineFC/docs/media/open_packs.png) | ![My collection](TouchlineFC/docs/media/my_collection.png) |

| Matchday · Stats | Matchday · Ratings |
| --- | --- |
| ![Matchday stats](TouchlineFC/docs/media/matchday_stats.png) | ![Matchday ratings](TouchlineFC/docs/media/matchday_ratings.png) |

| Matchday · Lineups & tactics |
| --- |
| ![Matchday lineups](TouchlineFC/docs/media/matchday_lineups.png) |

## What's Implemented

- **Procedural 16-bit footballers (M1):** Deterministic FNV-1a + SplitMix64 generator with `116` reusable pixel PNG layers (`48×48` cards, `24×24` pitch), `40` real nations (`16,000` culturally matched names), rarity-weighted nation tiers, FIFA-style GK stats (`DIV / HAN / KIC / REF / SPD / POS`), and dual-scale rendering.
- **Packs, Collection & Training (M2):** Bronze, Silver, and Gold packs with foil shader sheen, trauma screen shake, pixel burst particles, reduce-motion toggle, duplicate-to-token conversion, age-scaled Lv.1–10 training, and paginated `My collection` (`6` cards/page).
- **7v7 Squad Builder & Club Identity (M3A):** Drag-and-drop custom formations on a mowed pixel pitch, `5` matchday subs + paginated `Reserves` (`8` cards/page), `#1–#99` jersey number editor with conflict swap, custom Club Badge & Uniform Kit Designer (7 jersey patterns + away clash protection), and anti-meta Tactical Clipboard (`Play style`, `Attack / Midfield / Defense` lines, `Marking`, `Tackling`, `Pressing`, `Mentality`, `Tempo`).
- **18 Permanent Per-Player Play Styles:** Fixed at generation (`3 GK · 5 DEF · 5 MID · 5 ATT`) with real match-engine positioning, stamina, passing, shooting, tackle, foul, and save trade-offs.
- **Deterministic 7v7 Match Engine & Broadcast Viewer (M4):** Pure deterministic simulation with `MatchCommand` queue (multiplayer-ready), `45s` halves + `15s` halftime break, added time, zone-aware free kicks, `DEF → GK` back-passes, throw-ins, corners, offsides, broadcast VAR checks, `0.60×` slow-mo goal replays, 5s blind Penalty Duels, live fatigue & away AI substitutions, tunnel walk-outs/walk-offs, procedural stadium crowd & pitch foley audio, dynamic `4.0–10.0` player ratings, and clickable scouting.
- **UI & Visual System:** Dugout Graphite design system (`ui_theme.gd`), Jersey 15 font globally, `34` crisp `48×48` vector-grade line icons, and `Full /unslop` craft polish.

## Tech Stack & Project Structure

- **Engine:** Godot `4.8.stable` (`GL Compatibility` renderer)
- **Language:** GDScript 2.0 *(C# / .NET 10 backup on `main`)*
- **Target Platforms:** **Android** (APK, Sensor Landscape) & **Browser** (HTML5 / WebGL 2 via itch.io)
- **Project folder:** [`TouchlineFC/`](TouchlineFC/)
  - `scripts/characters/` — Deterministic generator, data records, dual-scale `CharacterRenderer`
  - `scripts/cards/` — Packs, foil `CardView`, `CollectionManager`, paginated `CollectionView`
  - `scripts/squad/` — 7v7 formations, `PlayerRoleStyle`, tactics, club kit/badge designer, `PlayerDetailModal`
  - `scripts/match/` — Deterministic `MatchSimulationEngine`, `MatchCommand`, overlays, broadcast `MatchView`
  - `scripts/systems/` — Procedural `AudioManager` (crowd bed + pitch foley)
  - `scripts/ui/` — `UiTheme` design tokens & `ClubBadgeControl`
  - `docs/` — [`DESIGN.md`](TouchlineFC/docs/DESIGN.md), [`SCENE_ARCHITECTURE.md`](TouchlineFC/docs/SCENE_ARCHITECTURE.md), [`DEVLOG.md`](TouchlineFC/docs/DEVLOG.md), [`MILESTONES.md`](TouchlineFC/docs/MILESTONES.md), [`GAME_LOOP.md`](TouchlineFC/docs/GAME_LOOP.md)

## Running Locally

1. Install **Godot 4.8** (standard GDScript build; Mono also runs GDScript).
2. Open [`TouchlineFC/project.godot`](TouchlineFC/project.godot) in Godot and press **Run**, or run from the CLI:

```powershell
# Import assets & class_name cache (first run)
godot --headless --path TouchlineFC --import

# 40-match deterministic soak test (includes GK & all 15 outfield role benchmarks + tier balance)
godot --headless --path TouchlineFC -- --test-match-sim

# Zone-aware free kick movement verification
godot --headless --path TouchlineFC -- --test-freekicks

# Capture desktop screenshots of all screens
godot --path TouchlineFC -- --capture-screens=out_dir

# Measure frame & action timings (backs up & restores save files)
godot --headless --path TouchlineFC -- --profile-perf
```

## Roadmap

- **Current — GDScript 2.0 Port & Mobile/Web Export:** Finish `gdscript-web` port, export Android APK + itch.io HTML5 WebGL 2 build
- **Next — Milestone 3B:** Transfer Market (`10 min / 20 max` squad rules, rotating League Transfer List, bot/player deals) + 2 OSM Timed Training Slots
- **Milestone 5:** Open & Private Leagues (`4–16` teams, daily kick-off + Weekend Cup, bot backfill, trophies & Manager XP)
- **Milestone 6:** Cloud Async Multiplayer sync, cosmetic-only shop & live leagues
