# Touchline FC

A **7v7 football card-collection and tactical matchday manager** built with **Godot 4.8 (.NET 10 / C#)** and dual-scale 16-bit pixel art (`48×48` card portraits + `24×24` live pitch sprites), targeting **WebGL 2** and **Android (Sensor Landscape)**.

![Touchline FC Squad and Tactics](docs/media/squad_tactics.png)

## Screenshots

| Open packs | My collection (paginated) |
| --- | --- |
| ![Open packs](docs/media/open_packs.png) | ![My collection](docs/media/my_collection.png) |

| Matchday · Stats | Matchday · Ratings |
| --- | --- |
| ![Matchday stats](docs/media/matchday_stats.png) | ![Matchday ratings](docs/media/matchday_ratings.png) |

| Matchday · Lineups & tactics |
| --- |
| ![Matchday lineups](docs/media/matchday_lineups.png) |

## Docs

- [Development Log (`docs/DEVLOG.md`)](docs/DEVLOG.md)
- [Milestones (`docs/MILESTONES.md`)](docs/MILESTONES.md)
- [Core Game Loop (`docs/GAME_LOOP.md`)](docs/GAME_LOOP.md)

## Quick Start

```powershell
dotnet build
```

Open `project.godot` in **Godot 4.8 (.NET / Mono)** and run. See the repository root `README.md` for full feature overview and CLI verification flags (`--test-match-sim`, `--test-freekicks`, `--capture-screens`, `--profile-perf`).
