---
name: roblox-stylized-pbr-art
description: >-
  Eliminates the generic Roblox plastic and noisy AI look by directing cohesive Stylized PBR
  and Hand-Painted art direction in Roblox Studio across any genre (RPG, action, anime, cozy,
  sci-fi, pirate, horror). Covers intentional multi-genre Lighting/Atmosphere presets,
  warm-to-cool shadow harmony, seamless 4-map PBR MaterialVariant forging, SurfaceAppearance
  workflows, and mandatory visual LookDev verification. Use whenever calibrating lighting,
  creating custom textures/materials, or polishing a Roblox game's visual identity.
---

# Roblox Stylized PBR & Anti-Generic Art Direction

Establishes a cohesive, studio-grade **Stylized PBR / Hand-Painted** visual identity in Roblox Studio for **any game genre** — eliminating BOTH raw default Roblox plastic AND generic noisy semi-realistic AI surfaces.

## Universal Anti-Generic Pillars (Works Across Any Theme)

1. **Match the Style, Kill Micro-Noise:** Generic Roblox builds fail because they mix raw plastic parts with noisy photographic textures. Favor intentional broad shapes, clean readable value contrast, and simplified sculptural bevels (whether painterly fantasy, crisp anime, cozy pastel, or sleek sci-fi).
2. **Never Shade With Pure Grey or `#000000` Black:** Always create warm-to-cool contrast between key light and shadow fill (e.g., warm sun + cool indigo/teal `Ambient`, or cool neon rim + deep slate-violet `Ambient`). Keep albedo luminance floored above `0.04`.
3. **Material Separation Through Calibrated Roughness:**
   - **Matte Organics & Stone (`0.60–0.94`):** Grass, terrain, wood, cloth, plaster, and rock stay matte/chalky so light wraps form softly without greasy plastic glare.
   - **Satin Metals & Trim (`0.26–0.48`):** Forged steel, brass, and sci-fi hulls catch broad controlled highlights — avoid mirror chrome (`0.05`) unless intentionally glass/water.
4. **Low-Frequency Clean Normal Maps:** Strip photographic grain when forging `NormalMap`s — only chunky bevels, plank seams, panel lines, or bold brush ridges should catch directional light.
5. **Atmospheric Depth First:** Never judge materials under flat default Roblox midday lighting. Always configure `Lighting` + `Atmosphere` + `ColorCorrectionEffect` + restrained `BloomEffect` (`Threshold >= 1.30`) + subtle ambient `ParticleEmitter`s before evaluating any asset.

---

## Workflow (Always Follow in Order)

### Step 1: Lock Lighting & Atmosphere Before Judging Any Texture
- Choose the preset closest to the user's game genre in [lighting-presets.md](./references/lighting-presets.md) (`DauntlessTwilightAether`, `ShatteredIslesDay`, `GoldenHourHunt`, `NightBossArena`, `CozyPastelMorning`, `CyberNeonNoir`, `HauntedFogDusk`), then tailor palette/fog to their theme.
- Apply cleanly in Edit mode via [apply_stylized_lighting.luau](./scripts/apply_stylized_lighting.luau).
- Always end Studio mutations with `game:GetService("ChangeHistoryService"):SetWaypoint("<description>")`.

### Step 2: Choose the Texture Pipeline (2-Tier Strategy)
Read [handpainted-pbr-guide.md](./references/handpainted-pbr-guide.md) before generating materials:

- **Tier 1 (PRIMARY — Seamless Hand-Painted / Stylized 4-Map PBR):**
  Built-in material generators often drift toward noisy semi-realism on wood, leather, grass, fabric, and stylized metal. For cohesive stylized surfaces:
  1. Generate or author a **flat 2D orthographic square albedo (`1024×1024`)** using your available image-generation tool (any AI image generator or digital painting app) with the orthographic prompt wrapper in [handpainted-pbr-guide.md](./references/handpainted-pbr-guide.md) — zero 3D perspective, zero horizon, zero objects/characters.
  2. Convert the albedo into a **100% seamless 4-map PBR set** (`_albedo`, `_normal`, `_roughness`, `_metalness`) with [forge_dauntless_pbr.py](./scripts/forge_dauntless_pbr.py) using `uv` (or Python 3 with `pillow` + `numpy`):
     ```bash
     uv run --with pillow --with numpy python scripts/forge_dauntless_pbr.py <input.png> <out_dir> <stem> <grass|wood|leather|metal|rock|fabric|ceramic|scifi_panel>
     ```
  3. Upload the generated PNGs to Roblox (`upload_image`, Open Cloud Assets API `assetType="Image"`, or Studio Asset Manager — skip `metalness` on non-metals).
  4. Assemble `MaterialVariant`s in `MaterialService` with calibrated `StudsPerTile` and keep `BasePart.Color` near-white (`RGB(244–252)`) so the painted albedo stays clean.

- **Tier 2 (Fast Studio-Native Fallback — Great for Flagstones, Concrete, Brick, Basic Stone):**
  Use Studio's `generate_material` in batches of **at most 3–4 concurrent jobs** using the **Pure-Surface Prompt Formula** in [handpainted-pbr-guide.md](./references/handpainted-pbr-guide.md) (never include game franchise names or character/object nouns, which cause literal hallucinations).

- **Unique Hero 3D Meshes (Weapons, Props, Characters, Creatures):**
  Use `SurfaceAppearance` (authored via Hunyuan3D 2.1 / Blender / Substance PBR maps, or Studio `generate_texture` with `model: "Quality"` and a style `hintImage`).

### Step 3: Mandatory Visual Verification Loop (No Blind Delivery)
1. Use [create_lookdev_calibrator.luau](./scripts/create_lookdev_calibrator.luau) to stage swatches & geometry under the chosen lighting preset.
2. Capture **at least 2 views** (`screen_capture`: wide establishing + close-up material swatches) and inspect against the QA checklist.
3. Reference Golden Master targets included in this skill (calibrated *Stylized Gouache Fantasy* benchmark): `resources/golden_master_dauntless_v3_wide.jpg`, `resources/golden_master_dauntless_v3_closeup.jpg`, and negative pitfall reference `resources/v1_prompt_pitfalls.jpg`.

---

## Visual QA Checklist

- [ ] **Cohesive intentional art direction:** Zero raw Roblox plastic next to realistic photo-noise.
- [ ] **Warm-to-cool shadow harmony:** Shadow faces carry intentional color (never flat grey or black crush).
- [ ] **Clean silhouette readability:** Surface patterns support large forms instead of creating noisy visual static.
- [ ] **Calibrated Roughness separation:** Organics/stone stay matte; metals/accents catch broad controlled highlights.
- [ ] **Seamless tiling & real-world `StudsPerTile`:** `18–22` cliffs/walls, `14–18` terrain/grass, `10–14` tiles/planks/panels, `5–8` leather/fabric/metal.
- [ ] **Restrained Bloom:** Emissive focal points glow cleanly (`Threshold ~1.30–1.65`) without washing out the scene.
