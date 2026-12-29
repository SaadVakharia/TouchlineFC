![Touchline FC](media/logo_banner.png)

# Touchline FC — Design System & Visual Spec

> **Single source of truth** for all visual design, branding, UI tokens, typography, pixel art, shaders, motion, audio, and Godot Theme Type Variations.  
> **Direction:** *Dugout Graphite* — floodlit night-match tactical clipboard. Sharp, restrained, tactile, zero AI slop.  
> **Engine Implementation:** [`res://assets/theme/dugout_theme.tres`](../assets/theme/dugout_theme.tres) + [`res://scripts/ui/ui_theme.gd`](../scripts/ui/ui_theme.gd)

---

## 1. Brand Identity & Logo Suite

| Asset | Path | Size / Format | Usage |
| --- | --- | --- | --- |
| **Primary Crest** | `assets/branding/touchline_crest.png` | `512×512` PNG RGBA (transparent) | Docs, splash screens, store art, marketing |
| **App Icon** | `assets/branding/app_icon.png` | `512×512` PNG RGBA (rounded tile) | `project.godot` `config/icon`, desktop window, Android launcher, Web favicon |
| **Adaptive Foreground** | `assets/branding/app_icon_foreground.png` | `432×432` PNG RGBA (60% safe zone) | Android adaptive icon foreground |
| **Header Banner** | `docs/media/logo_banner.png` | `1280×360` PNG RGB (`2×` supersampled) | GitHub READMEs, itch.io cover header |

- **Crest Anatomy:** Hexagonal-tapered shield with **vertical mowed-pitch emerald/charcoal stripes**, crisp **chalk white diagonal touchline stripe**, and classic minimal **soccer ball**. Zero embedded text inside the emblem so it stays razor-sharp down to `32×32` favicon size.
- **Wordmark:** `TOUCHLINE` in Chalk White (`#EEF1EF`) + `FC` in Pitch Emerald (`#34B36E`), rendered strictly with the game's real font **`Jersey 15`** (never AI-generated text).
- **Clear Space:** Minimum padding equal to **15%** of crest width on all sides. Always place on dark graphite (`#0E100F`–`#1A1E1C`) or clean high-contrast solid surfaces.
- **Provenance:** Recorded in [`assets/branding/asset_manifest.json`](../assets/branding/asset_manifest.json).

---

## 2. Color Palette (*Dugout Graphite*)

### 2.1 Neutral Surface Ramp (Ultra-Low Saturation Stadium Slate)

| Token | Hex / RGBA | Role |
| --- | --- | --- |
| `BG_DEEP` | `#0E100F` | Top nav bar, deep recesses, pitch frame backing, tooltip outer chrome |
| `BG_CANVAS` | `#141716` | Main application canvas behind panels |
| `BG_CARD` | `#1A1E1C` | Standard cards, sidebar containers, modal bodies |
| `BG_RAISED` | `#232825` | Secondary buttons, inputs, dropdowns, active neutral tabs, HUD pills |
| `BG_HOVER` | `#2B312E` | Hover state for raised controls |
| `HAIRLINE` | `rgba(238, 241, 239, 0.08)` | Subtle `1px` borders, dividers, chalk rules |
| `HAIRLINE_STRONG` | `rgba(238, 241, 239, 0.18)` | Hover borders, tooltip frame, focused container outlines |

### 2.2 Text Roles (3 Levels Only)

| Token | Hex | Usage |
| --- | --- | --- |
| `TEXT_PRIMARY` | `#EEF1EF` | Headings, active tabs, player names, primary button fill, big stat figures |
| `TEXT_SECONDARY` | `#A3ACA7` | Body copy, inactive nav tabs, sublabels |
| `TEXT_MUTED` | `#76807B` | Hints, disabled labels, metadata, compact unit captions |
| `DARK_INK` | `#0E100F` | Text drawn on top of off-white primary buttons |

### 2.3 Brand Accent & Semantic Colors

| Token | Hex | Usage |
| --- | --- | --- |
| `ACCENT` | `#34B36E` | Pitch Emerald — active tab underline, selected border, key highlights, brand `FC` |
| `ACCENT_DARK` | `#248550` | Secondary emerald depth |
| `POSITIVE` | `#4CC38A` | Wins, role pros (`+`), stamina healthy, stat bar (Home) |
| `NEGATIVE` | `#E5484D` *(bar tone `#C4555A`)* | Losses, role cons (`-`), red cards, Away comparison bars |
| `WARNING` | `#D9A441` | Yellow cards, moderate fatigue, caution notices |
| `TOKENS_CYAN` | `#67E8F9` | Collection tokens ledger pill |
| `TURF_BG` | `#1F4E32` | Base 16-bit mowed pitch green |
| `TURF_LINE` | `rgba(238, 241, 239, 0.14)` | Chalk pitch markings & tactical overlays |

### 2.4 Rarity Tiers (High-Contrast Color Separation)

| Tier | Border / Accent | Card Surface Tint | Foil Shine Shader (`card_shine.gdshader`) |
| --- | --- | --- | --- |
| **Common** | `#8A9490` (Slate) | `#1A1E1C` | None (matte) |
| **Rare** | `#22D3EE` (Cyan-Blue) | `#132329` | `#38BDF8`, `intensity=0.06`, single band (`speed=0.14`, `bw=0.13`) |
| **Epic** | `#E845A8` (Magenta-Pink) | `#281623` | `#F472B6`, `intensity=0.11`, double band (`speed=0.18`, `bw=0.14`) |
| **Legendary** | `#F2B738` (Gold) | `#261F13` | `#FDE047`, `intensity=0.16`, double band (`speed=0.22`, `bw=0.16`) |

> **Why Magenta-Pink for Epic + Cyan-Blue for Rare?** Ensures instant visual distinction across small cards, subs lists, and colorblind-friendly luminance separation.

---

## 3. Typography

- **Primary Font:** **`Jersey 15`** (`res://assets/fonts/Jersey15-Regular.ttf`, SIL OFL 1.1) — set project-wide via `gui/theme/custom="res://assets/theme/dugout_theme.tres"` and `theme/custom_font`.
- **Fallback / Mono feel:** Tabular alignment for numbers (`OVR`, clock, stats, coins/tokens).

| Role | Size | Height / Weight Notes |
| --- | --- | --- |
| Card OVR (Hero) | `40px` | Left rail hero figure on collectible `CardView` |
| Section Title | `32px` | Top-left view headers (`Open packs`, `Club album`, `Squad & tactics`) |
| Brand Wordmark | `26px` | Top navigation bar club name |
| eFootball Card OVR | `27px` | Compact pitch slot & bench cards |
| Card Nameplate | `20px` | Player name inside cards & modals |
| Primary Button / Nav Tab | `18px` | `40–44px` minimum height |
| Secondary Button / Inputs / Dropdowns | `16px` | `32–40px` minimum height |
| Body / Stat Labels | `14–16px` | Never use illegible `< 11px` prose |
| Micro Badges (`POS`, role pill, chips) | `11–12px` | Hard floor: short uppercase codes only (`GK`, `BPD`, `ST`) |

**Copy Rules (from `/unslop`):**
- Sentence case everywhere (`Open packs`, `Squad & tactics`, `Kick off`).
- Zero exclamation spam or hype filler subtitles.
- Quiet en-dash stat strips (`Corners 0–0 · FK 0–0 · Throws 0–0 · Off 0–0 · VAR 0`).

---

## 4. Spacing, Radii & Elevation

- **Spacing Grid:** Strict **`4px` / `8px` multiples** (`4, 6, 8, 12, 16, 20, 24`).
- **Nested Corner Radii:** Outer panels are rounder than inner elements so corners curve concentrically:
  - Modals / outer containers: **`16px`**
  - Cards / major panels: **`12px`**
  - Inner buttons, inputs, dropdowns, preview frames, tooltip panels: **`8px`** (tooltip `10px`)
  - Flag frames / micro chips / role tags: **`2–6px`**
- **Elevation:** Flat hierarchy driven by **surface luminance steps** (`#0E100F` → `#141716` → `#1A1E1C` → `#232825`) + crisp **`1px` hairline borders** (`HAIRLINE`). Heavy drop shadows are reserved strictly for floating **Tooltips** (`rgba(0,0,0,0.65)`, `size=12`, `offset=(0,4)`) and **Modals**.

---

## 5. Dual-Scale 16-Bit Pixel Art & Icon System

### 5.1 Footballer Sprites (`CharacterRenderer`)
- **Dual Scale:** Both scales derive deterministically from the **exact same `AppearanceConfig`**:
  - **`Card48` (`48×48`):** Bust/full card portraits (`2×`–`4×` integer scale).
  - **`Pitch24` (`24×24`):** Live matchday players & mini-pitch markers.
- **Filtering:** Strictly **`TEXTURE_FILTER_NEAREST`** + `snap_2d_transforms_to_pixel=true` + `snap_2d_vertices_to_pixel=true` (never linear/mipmaps!).
- **16-Bit 3-Tone Palette Shader (`assets/shaders/pixel_palette.gdshader`):**
  - `luma < 0.25` → dark-indigo outline (`#181A2E`)
  - `0.25..0.70` → cool-shifted shadow (`tint * 0.62` mixed 18% toward deep indigo)
  - `0.70..0.92` → pure `tint_color` midtone
  - `luma >= 0.92` → warm-shifted highlight (mixed 34% toward `#FFFA DB`)
- **Natural Facial Hair Lock:** Eyebrows and beards remain natural dark/brown (`#3A2B22`) even when Epic/Legendary players roll dyed hairstyles.
- **40 Country Flags:** `12×8` crisp pixel PNGs in `assets/flags/`, rendered at `2×` (`24×16`, `Nearest`) inside a `26×18` bordered frame.

### 5.2 UI Line Icons (`assets/icons/`)
- **34 icons** generated at `384×384` supersampled → **`48×48` Lanczos PNG** on a unified `24×24` grid (`2.0px` stroke, rounded caps/joins).
- **Filtering:** Strictly **`TEXTURE_FILTER_LINEAR`** with **`icon_max_width = 16`** on buttons and `16×16` on labels/headers (never `Nearest` on line icons!).
- **Rule:** Pixel art, flags, and foil pack sprites = `Nearest`. UI line icons & brand crest/banner = `Linear`.

---

## 6. Component Specifications

- **Primary Button (`PrimaryButton`):** Off-white fill (`#EEF1EF`), dark ink (`#0E100F`), `8px` radius, `44px` height, `18px` font, hover `#DCE2DF`, pressed `#C8D0CC`, focus `2px` `#34B36E` outline. Use sparingly — **one primary CTA per view** (e.g., `Kick off`, `Train`).
- **Secondary Button (`SecondaryButton`):** Raised graphite (`#232825`), `#EEF1EF` text, `1px` `HAIRLINE`, `8px` radius, `40px` height.
- **Nav Tab (`NavTabButton` / `NavTabActiveButton`):** Transparent idle; active gets `#232825` fill + **`2px` bottom Pitch Emerald underline** + `8px` top corner radii.
- **Neutral Active Tab (`Matchday` sidebar):** Clean graphite/subtle emerald outline (`StyleNeutralActiveTab`) so it doesn't compete with the primary top bar.
- **Cards (`CardView` & eFootball Squad Cards):**
  - Collectible `CardView` (`236×324`): Left rating rail (`OVR`, `POS`, rule, flag, nation, `Lv.X`), centered `Card48` sprite, recessed nameplate (name + role), 2-column FIFA stat sheet (`3 | 1px rule | 3`), top rarity strip, rounded `12px` border, foil overlay clipped to exact `12px` SDF.
  - eFootball Squad Card (`PitchSlotChip` & `BenchPlayerCard`): Left rail (`POS #num`, `27px` OVR, flag), right `2×` bust portrait, `2px`-inset bottom rounded surname bar, role tag pill top-right, click-to-inspect (no floating `(i)` icon), unobstructed drag-and-drop.
- **Tooltips (`TooltipPanel`):** `98%` opaque `#131715`, `10px` radius, `2px` top border, `1px` hairline sides, `12×9px` padding, `272px` fixed-width structured BBCode cards on `(i)` info badges.
- **Pitch & Lineups:** Mowed alternating vertical turf stripes, center circle & penalty boxes drawn crisply. `Lineups` mini-pitch uses **anti-overlap role bands** (`GK 87.5%`, `DEF 63.5%`, `MID 39.5%`, `ATT 15.5%`).

---

## 7. Responsive Layout & Platform Spec

- **Base Viewport:** `1280×720`, `stretch/mode="canvas_items"`, `stretch/aspect="expand"`.
- **Target Platforms:** **Android (APK, Sensor Landscape locked: `orientation=4`)** + **Browser (HTML5 / WebGL 2 single-threaded on itch.io)**.
- **Mobile Breakpoint (`< 920px` width):** Top nav switches to a thumb-friendly **bottom tab bar**; split panes stack cleanly; sliders include **`±10` touch steppers** (`-` / `+`).
- **Safe Layout Test Sizes (`tests/test_ui_layout.gd`):** `1280×720`, `1600×720` (20:9 mobile landscape), `1024×600` (small tablet/phone).
- **Renderer:** `gl_compatibility` on both desktop and mobile for identical WebGL 2 / Android visuals.

---

## 8. Motion, Game Feel & Audio

- **Card Flip:** Crisp `Cubic` ease-out; Epic/Legendary add subtle anticipation squeeze + settle bounce (`Back` ease-out).
- **Trauma Screen Shake (`PackOpeningView`):** `trauma²` summed sines decaying at `2.4/s` (max `14×10px`). Intensity by rarity: Common `0.14`, Rare `0.34`, Epic `0.58`, Legendary `0.88`, pack-drop `0.20`.
- **Pixel Spark Bursts:** WebGL 2-safe `CPUParticles2D` crisp `6×6` squares (`8 / 16 / 26 / 36+16` count by rarity).
- **Stage Flash:** Restrained WCAG-safe alpha (Epic `0.14`, Legendary `0.22`).
- **Accessibility:** **`Reduce motion`** toggle disables card foil sweeps, screen shake, and impact flashes.
- **Matchday Motion:** Procedural `Pitch24` stride hop/lean, kick lunge, GK dive stretch, celebration jumps, tunnel/dugout walks, `0.60×` slow-mo goal replays.
- **Audio (`audio_manager.gd`):** Zero external asset bloat — procedural `AudioStreamWAV` stadium crowd ambience loop + 5-player pooled pitch foley (pass, long kick, shot, tackle, save/parry, post clang, trilled whistle, goal roar, near-miss gasp) with global `SFX` toggle.

---

## 9. Godot Theme Type Variations (`res://assets/theme/dugout_theme.tres`)

When editing scenes in the Godot Editor, pick these values from **Control → Theme Type Variation** so styling stays centralized:

| Base Type | Variation Name | Visual Style |
| --- | --- | --- |
| `Button` | `PrimaryButton` | Off-white `#EEF1EF` fill, dark ink, `44px`, `18px` font |
| `Button` | `SecondaryButton` | Raised `#232825`, hairline border, `40px`, `16px` font |
| `Button` | `NavTabButton` | Transparent idle nav tab, `18px` font |
| `Button` | `NavTabActiveButton` | Raised `#232825` + `2px` `#34B36E` bottom underline |
| `Button` | `EmeraldPillButton` | Subtle emerald-bordered active toggle pill |
| `Button` | `NeutralActiveTabButton` | Subtle active sidebar tab matching top bar |
| `PanelContainer` | `DeepPanel` | `#0E100F` surface, `1px` hairline, `12px` radius |
| `PanelContainer` | `CardPanel` | `#1A1E1C` surface, `1px` hairline, `12px` radius |
| `PanelContainer` | `RaisedPanel` | `#232825` surface, `1px` hairline, `8px` radius |
| `PanelContainer` | `HudPill` | `#1A1E1C` compact ledger pill (`Coins`/`Tokens`/`Album`) |
| `PanelContainer` | `ModalPanel` | `#141716` surface, `16px` radius, `HAIRLINE_STRONG`, shadow |
| `Label` | `SectionTitle` | `32px` `#EEF1EF` |
| `Label` | `CardHeading` | `20px` `#EEF1EF` |
| `Label` | `OvrLabel` | `40px` `#EEF1EF` |
| `Label` | `SecondaryLabel` | `16px` `#A3ACA7` |
| `Label` | `MutedLabel` | `14px` `#76807B` |
| `OptionButton` | *(default)* | Styled automatically (`#232825`, `8px`, `HAIRLINE`) |
| `LineEdit` | *(default)* | Styled automatically (`#232825`, `8px`, `ACCENT` focus) |
| `TooltipPanel` / `TooltipLabel` | *(default)* | `98%` `#131715`, `10px` radius, `2px` top bar, shadow |
