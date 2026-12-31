![Touchline FC](docs/media/logo_banner.png)

A **7v7 football card-collection and tactical matchday manager** built with **Godot 4.8 (GDScript 2.0)** and dual-scale 16-bit pixel art (`48×48` card portraits + `24×24` live pitch sprites), targeting **Android (Sensor Landscape)** and **Browser (HTML5 / WebGL 2 on itch.io)**.

![Touchline FC Home Hub](docs/media/home_hub.png)

## Screenshots

| Squad & tactics (docked 3-column) | Club album (virtualized strip) |
| --- | --- |
| ![Touchline FC Squad and Tactics](docs/media/squad_tactics.png) | ![Club album](docs/media/my_collection.png) |

| Matchday · TV Broadcast | Matchday · Ratings drawer |
| --- | --- |
| ![Matchday TV Broadcast](docs/media/matchday_broadcast.png) | ![Matchday ratings](docs/media/matchday_ratings.png) |

| Matchday · Lineups & D-arc pitch | Scout packs |
| --- | --- |
| ![Matchday lineups](docs/media/matchday_lineups.png) | ![Open packs](docs/media/open_packs.png) |

| 8-Club League · Table & form | 8-Club League · Players & Golden Boot |
| --- | --- |
| ![League Table](docs/media/league_table.png) | ![League Players](docs/media/league_players.png) |

| Settings & GUI Scale (`Auto · 1×–2×`) |
| --- |
| ![Settings and GUI Scale](docs/media/settings.png) |

## Docs

- [Design System & Visual Spec (`docs/DESIGN.md`)](docs/DESIGN.md)
- [Scene Architecture & Editor Guide (`docs/SCENE_ARCHITECTURE.md`)](docs/SCENE_ARCHITECTURE.md)
- [Set Pieces, Roles & Broadcast Plan (`docs/SET_PIECES_AND_BROADCAST_PLAN.md`)](docs/SET_PIECES_AND_BROADCAST_PLAN.md)
- [Development Log (`docs/DEVLOG.md`)](docs/DEVLOG.md)
- [Milestones (`docs/MILESTONES.md`)](docs/MILESTONES.md)
- [Core Game Loop (`docs/GAME_LOOP.md`)](docs/GAME_LOOP.md)

## Quick Start

Open `project.godot` in **Godot 4.8** (`main` is GDScript 2.0; the verified C# / .NET 10 backup is tagged **`csharp-backup`**) and press **Run**. See the repository root `README.md` for full feature overview (TV-1 Broadcast Matchday, ball-proximity fade, D-arc & 6-yard GK box details, virtualized horizontal Club Album, docked Squad & Tactics, `Auto · 1×–2×` GUI Scale, hold-to-drag, tap-to-open `InfoBadge`) and CLI verification flags (`--test-match-sim`, `--test-freekicks`, `--capture-screens`, `--audit-scales`, `--test-touch`, `--profile-perf`).
