![Touchline FC](media/logo_banner.png)

# Touchline FC — C# to GDScript 2.0 Migration Plan

> **Branch strategy:** Port completed on `gdscript-web` and merged cleanly into **`main`** (`b8879df`). The complete, verified **C# / .NET 10** codebase is permanently preserved under tag **`csharp-backup`** (`a47ce8c`).  
> **Target platforms:** **Android** (APK / Sensor Landscape) and **Browser (HTML5 / WebGL 2 on itch.io)** — covering desktop, Android Chrome, and iPhone Safari. Native iOS `.ipa` builds are out of scope for now.

---

## Why Migrate to GDScript 2.0?

- Official **Godot 4.8 C# (.NET 10)** does **not** ship Web (HTML5 / WASM) export support out of the box.
- Official **Godot 4.8 GDScript** exports natively in one click to **both Android (smaller APK, no Mono runtime overhead) and WebGL 2 / HTML5** for itch.io.
- All pixel art (`assets/`), shaders (`assets/shaders/`), JSON data (`data/`), fonts (`Jersey 15`), and all 34 crisp `48×48` UI icons stay **100% unchanged**.

---

## Architecture & Autoloads

Core singletons become Godot Autoloads registered in `project.godot`:

| Autoload Name | Script Path | Responsibility |
| --- | --- | --- |
| `AudioManager` | `res://scripts/systems/audio_manager.gd` | Procedural crowd loop, pooled pitch foley, SFX mute |
| `CharacterComponentLibrary` | `res://scripts/characters/character_component_library.gd` | Loads `component_library.json` & `names.json` (`40` nations) |
| `CollectionManager` | `res://scripts/cards/collection_manager.gd` | Owned cards, tokens, coins, training, `user://fiveaside_save.json` |
| `ClubIdentity` | `res://scripts/squad/club_identity.gd` | Club name, `6×6` badge, home/GK kit colors & patterns, away clash guard |
| `SquadManager` | `res://scripts/squad/squad_manager.gd` | 7v7 starting lineup, 5 subs, reserves, jersey numbers, tactics, `user://fiveaside_squad.json` |

All saves continue using `user://` JSON files so they persist identically on Desktop, Android, and WebGL 2 IndexedDB.

---

## Layer-by-Layer Porting Map (30 Scripts)

### Layer 1 — Core Data, PRNG, Roles, Theme, Badge & Audio
- `DeterministicRandom.cs` → `scripts/characters/deterministic_random.gd` (64-bit FNV-1a + SplitMix64 masked to `0xFFFFFFFFFFFFFFFF` with logical right-shift helper)
- `CharacterEnums.cs` → `scripts/characters/character_enums.gd`
- `AppearanceConfig.cs` → `scripts/characters/appearance_config.gd`
- `CharacterData.cs` → `scripts/characters/character_data.gd`
- `CharacterComponentLibrary.cs` → `scripts/characters/character_component_library.gd` *(Autoload)*
- `PlayerRoleStyle.cs` → `scripts/squad/player_role_style.gd` (18 permanent roles: 3 GK · 5 DEF · 5 MID · 5 ATT)
- `CharacterGenerator.cs` → `scripts/characters/character_generator.gd`
- `UiTheme.cs` → `scripts/ui/ui_theme.gd` (Dugout Graphite tokens, `icon_max_width = 16`, linear UI icons)
- `ClubBadgeControl.cs` → `scripts/ui/club_badge_control.gd`
- `AudioManager.cs` → `scripts/systems/audio_manager.gd` *(Autoload)*

### Layer 2 — Dual-Scale Renderer, Packs, Foil Cards & Collection
- `CharacterRenderer.cs` → `scripts/characters/character_renderer.gd`
- `CharacterCardTile.cs` → `scripts/characters/character_card_tile.gd`
- `CharacterPreviewController.cs` → `scripts/characters/character_preview_controller.gd`
- `CollectionManager.cs` → `scripts/cards/collection_manager.gd` *(Autoload)*
- `PackManager.cs` → `scripts/cards/pack_manager.gd`
- `CardView.cs` → `scripts/cards/card_view.gd`
- `PackOpeningView.cs` → `scripts/cards/pack_opening_view.gd`
- `CollectionView.cs` → `scripts/cards/collection_view.gd` (paginated `6` cards/page)

### Layer 3 — 7v7 Squad Builder, Tactics, Club Identity & Modals
- `TacticsConfig.cs` → `scripts/squad/tactics_config.gd`
- `MatchFormatConfig.cs` → `scripts/squad/match_format_config.gd`
- `ClubIdentity.cs` → `scripts/squad/club_identity.gd` *(Autoload)*
- `SquadManager.cs` → `scripts/squad/squad_manager.gd` *(Autoload)*
- `PlayerDetailModal.cs` → `scripts/squad/player_detail_modal.gd`
- `ClubDesignerModal.cs` → `scripts/squad/club_designer_modal.gd`
- `SquadTacticsView.cs` → `scripts/squad/squad_tactics_view.gd` (drag-and-drop, `5` subs + paginated `8`/page reserves)

### Layer 4 — Deterministic Match Engine, Overlays & Broadcast Viewer
- `MatchCommand.cs` → `scripts/match/match_command.gd`
- `MatchSimulationEngine.cs` → `scripts/match/match_simulation_engine.gd` (Option B queue, 45s halves, 15s HT, offside, VAR, free kicks, back-passes, all 18 roles)
- `MatchOverlays.cs` → `scripts/match/match_overlays.gd`
- `MatchView.cs` → `scripts/match/match_view.gd` (live broadcast, tunnel/dugout walks, replays, anti-overlap Lineups band pitch)

### Layer 5 — Main Shell, Scenes & Project Config
- `MainShellController.cs` → `scripts/main/main_shell_controller.gd`
- Update `MainShell.tscn`, `CharacterRenderer.tscn`, `CharacterPreview.tscn`
- Update `project.godot`: remove `[dotnet]`, set `config/features=PackedStringArray("4.8", "GL Compatibility")`, register Autoloads, remove `.cs` / `.csproj` / `.sln` on `gdscript-web` only.

---

## GDScript 2.0 Conventions & Parity Checks

- Static typing everywhere; avoid `:=` on `Variant` (`Dictionary.get()`, array subscripts, `max/min/clamp/abs` → use `maxi/maxf/clampf/absf`).
- **No self-inner-class inheritance** (Godot 4.8 rule).
- Run `--import`, then compile-check all `.gd` files via `check_scripts_compile.gd` (registers autoloads and `class_name` types properly, unlike `--check-only`).
- Verify behavioral parity:
  - `--headless --path TouchlineFC -- --test-match-sim`
  - `--headless --path TouchlineFC -- --test-freekicks`
  - `--path TouchlineFC -- --capture-screens=<dir>` (visual diff against `unslop_after` / `pager_verify` / `lineups_verify2`)

---

## Release Checklist (Android + Browser / itch.io)

1. Install **standard (non-Mono) Godot 4.8.stable** and matching **4.8.stable export templates**.
2. Create `export_presets.cfg` with:
   - **Android** (`arm64-v8a` + `armeabi-v7a`, Sensor Landscape, debug APK for device test)
   - **Web (HTML5 / GL Compatibility)** (single-threaded build recommended for broadest itch.io / iPhone Safari compatibility — no COOP/COEP header issues)
3. Test Android APK via `adb install` on a physical phone.
4. Push HTML5 zip to itch.io (`butler push build/web <user>/touchline-fc:html5`).
