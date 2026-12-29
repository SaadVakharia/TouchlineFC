![Touchline FC](media/logo_banner.png)

# Touchline FC — Scene Architecture & Editor Guide

Every screen, modal, card, and character rig in **Touchline FC** is now a **real, visually editable Godot 4.8 `.tscn` scene** styled by a single shared **`Theme`** ([`dugout_theme.tres`](../assets/theme/dugout_theme.tres)).

> Open **`res://scenes/main/MainShell.tscn`** to inspect the entire app hierarchy at once, or open any individual scene below directly in the Godot Editor.

---

## Main Screens (`scenes/views/` & `scenes/main/`)

| Scene | Purpose | Key Visual Features |
| --- | --- | --- |
| `scenes/main/MainShell.tscn` | App shell, top/bottom nav, HUD pills, Dev bar | All 5 views + `ClubDesignerModal` mounted directly inside |
| `scenes/views/PackOpeningView.tscn` | Scout pack shop & reveal stage | 3 `PackShopCard`s, numbered silhouettes, `ParticleLayer`, `StageFlash` |
| `scenes/views/CollectionView.tscn` | Paginated `3×2` album & inspector | Filters, pager, live `@tool` `Card48` + `Pitch24` viewports, `TrainButton` |
| `scenes/views/SquadTacticsView.tscn` | 3-column 7v7 squad builder & tactics | `Subs`/`Reserves` tabs, live **`@tool` mowed turf pitch**, all 9 tactical levers + `InfoBadge`s |
| `scenes/views/MatchdayView.tscn` | Broadcast match viewer | Scoreboard, pitch stage, editable `HalfTimeOverlay`, `ReplayBanner`, `Stats`/`Ratings`/`Lineups` tabs |
| `scenes/character_preview/CharacterPreview.tscn` | Developer Generator Lab | Toolbar, ID reproducer, 3-col `CardView` grid, dual-scale inspector |

## Modals & Reusable Prefabs (`scenes/modals/`, `scenes/components/`, `scenes/character_preview/`)

| Scene | Purpose |
| --- | --- |
| `scenes/character_preview/CharacterRenderer.tscn` (`@tool`) | Full **4-pivot, 20-`Sprite2D`** pixel rig (`Card48` / `Pitch24` Inspector toggle) |
| `scenes/components/CardView.tscn` | Unified `236×324` trading card (used across **Open packs**, **My collection**, and **Generator Lab**) + `AnimationPlayer` (`flip_reveal` / `flip_reveal_big`) + foil `.tres` |
| `scenes/components/ClubBadge.tscn` (`@tool`) | Live editable 6-shape × 6-emblem club crest |
| `scenes/components/InfoBadge.tscn` (`@tool`) | Reusable `(i)` hover tooltip badge |
| `scenes/components/PackShopCard.tscn` | Editable pack shop card + `AnimationPlayer` `open_pop` wobble |
| `scenes/components/PackBurstParticles.tscn` | Reusable `CPUParticles2D` pixel spark burst preset |
| `scenes/modals/PlayerDetailModal.tscn` | Player profile, `#1–#99` jersey editor, attributes, role, live league stats |
| `scenes/modals/ClubDesignerModal.tscn` | Club name, live `@tool` badge & Outfield/Keeper kit customizer |

## Shared Theme & Materials (`assets/`)

- **`assets/theme/dugout_theme.tres`** — Global theme wired in `project.godot` (`gui/theme/custom`). Edit fonts, colors, radii, or Theme Type Variations (`PrimaryButton`, `SecondaryButton`, `NavTabButton`, `NavTabActiveButton`, `CardPanel`, `DeepPanel`, `ModalPanel`, `HudPill`, `SectionTitle`, `OvrLabel`, etc.) in Godot's **Theme Editor**.
- **`assets/theme/styles/*.tres`** — 20 reusable `StyleBoxFlat` presets referenced by `dugout_theme.tres`.
- **`assets/materials/*.tres`** — `foil_rare.tres`, `foil_epic.tres`, `foil_legendary.tres`, and `pixel_palette_base.tres`.

## Rules for Future Edits

- **Use `%UniqueNames`** (`unique_name_in_owner = true`) so scripts survive dragging/reparenting nodes.
- **Only keep truly dynamic work in GDScript:** spawning N cards/rows from prefabs, simulation AI (`match_simulation_engine.gd`), deterministic generation (`character_generator.gd`), JSON saves, and procedural audio (`audio_manager.gd`).
- **Verify after editing scenes:**
  ```powershell
  python path/to/check_godot_project.py TouchlineFC
  godot --headless --path TouchlineFC --script res://tests/test_ui_layout.gd
  ```
