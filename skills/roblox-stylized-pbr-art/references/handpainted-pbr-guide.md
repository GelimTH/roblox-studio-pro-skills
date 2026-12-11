# Stylized & Hand-Painted PBR Texture Guide (Roblox Studio)

Empirically calibrated across 3 LookDev iterations (`V1 → V2 → V3`):
> **Visual Progression in `../resources/`:**
> - `v1_prompt_pitfalls.jpg` — Studio `generate_material` given game franchise/character nouns (caused literal hallucinations: figures on leather, purple flowers, blue water cliffs).
> - `golden_master_lookdev_v2.jpg` — Studio `generate_material` with pure-surface prompts (clean tiling on stone, but organics/metal drifted back toward semi-realistic photo grain).
> - `golden_master_dauntless_v3_closeup.jpg` & `golden_master_dauntless_v3_wide.jpg` — **Golden Master V3**: Flat 2D orthographic stylized albedo + `forge_dauntless_pbr.py` seamless 4-map Stylized PBR + calibrated lighting!

---

## 1. Why Default AI Textures Look Generic (and How to Fix It)

1. **Broad Intentional Forms (Albedo):** Use confident flat-bristle strokes, clean panel blocking, or simplified sculpted facets with warm-to-cool gradients — zero photographic pores, noisy dust speckles, or thin realistic grass hairs.
2. **Painted Edge / Curvature Highlights:** Put subtle warm or crisp edge highlights along stone bevels, wood plank seams, and metal panels right in the albedo so silhouettes stay readable at gameplay camera distance.
3. **Controlled Roughness Bands:** Keep organics/stone chalky-matte (`0.58–0.94`), painted wood/leather warm-matte (`0.56–0.86`), and stylized metals/sci-fi alloys broad satin (`0.26–0.48`).
4. **Low-Frequency Soft Normals:** Strip high-frequency photo grain via multi-scale Gaussian smoothing (`forge_dauntless_pbr.py`) so only macro shapes catch engine sunlight.

---

## 2. Tier 1 Pipeline (RECOMMENDED — Seamless Stylized 4-Map PBR)

### Step A: Generate or Paint a Flat 2D Orthographic Albedo (`1024×1024`)
Use any available image-generation tool (AI image generator, Gemini/OpenAI image API, or digital painting in Krita/Photoshop). Avoid free watermarked text-to-image fallbacks that ignore orthographic constraints.

**Mandatory Prompt Wrapper (Adapt Style Clause to Your Game's Theme!):**
> `Flat 2D orthographic seamless stylized game texture (<insert style: hand-painted gouache / clean anime painterly / stylized sci-fi matte>, filling 100% of the canvas edge-to-edge, NO 3D perspective, NO horizon, NO borders, NO objects, NO characters, zero photorealistic micro-grain or noise.`

**Calibrated Reference Prompt Examples (Swap Palette for Any Theme):**
- **Meadow Grass (`preset = grass`, `StudsPerTile = 16`):**
  > `Stylized hand-painted meadow grass texture. Broad chunky painterly tufted grass strokes in rich emerald-green, warm sunlit chartreuse highlights, and soft cool teal-blue shadow valleys. Clean illustrative brushwork, NO flowers, NO tiny realistic grass hairs.`
- **Carved Wood Planks (`preset = wood`, `StudsPerTile = 10`):**
  > `Stylized hand-painted oak wood planks texture. Broad chunky painterly wood grain brushstrokes in warm honey-ochre and caramel chestnut with soft muted plum-brown bevel seams between wide timber planks and soft warm rim highlights along plank edges. Zero photorealistic splinters.`
- **Tanned Leather (`preset = leather`, `StudsPerTile = 6`):**
  > `Stylized hand-painted tanned leather texture. Smooth broad painterly shading in warm terracotta-chestnut and deep russet brown with soft cool plum-violet fold crevices, subtle satin highlights, and minimal chunky hand-painted stitch accents. Zero photorealistic pores, no armor objects.`
- **Forged Metal (`preset = metal`, `StudsPerTile = 6`):**
  > `Stylized hand-painted forged metal surface texture. Broad smooth painted metal planes in cool slate-blue gunmetal steel with subtle cool shadow shifts, gentle hammered facets, and crisp soft bevel edge highlights. Zero realistic rust, no gritty noise.`
- **Cliff / Ruin Stone (`preset = rock`, `StudsPerTile = 20`):**
  > `Stylized hand-painted cliff rock texture. Large chunky sculpted angular stone facets with broad color washes in warm sandy taupe and dusty stone grey shifting into cool teal-indigo crevices, with crisp pale-cream painted edge highlights along bevels. Zero photorealistic grit.`
- **Sci-Fi Hull / Armor Panels (`preset = scifi_panel`, `StudsPerTile = 10`):**
  > `Stylized sci-fi matte armor hull panel texture. Clean beveled geometric plating in satin slate-white and cool gunmetal grey with subtle recessed panel seams, restrained wear streaks, and clean painted edge bevels. Zero noisy grunge, zero text.`

### Step B: Forge Seamless 4-Map PBR Set (`forge_dauntless_pbr.py`)
Run with `uv` (zero manual venv setup) or any Python 3 environment with `pillow` and `numpy`:
```bash
uv run --with pillow --with numpy python scripts/forge_dauntless_pbr.py <input.png> <out_dir> <stem> <preset>
```
Available presets: `grass` | `wood` | `leather` | `metal` | `rock` | `fabric` | `ceramic` | `scifi_panel`.

Outputs 100% seamless `1024×1024` `_albedo.png`, `_normal.png`, `_roughness.png`, and `_metalness.png` tuned to clean stylized bands.

### Step C: Upload to Roblox Studio & Assemble `MaterialVariant`
1. Upload via Roblox Studio `upload_image` (serving `<out_dir>` briefly on `127.0.0.1`), Open Cloud Assets API (`assetType: "Image"`), or Studio Asset Manager. Skip uploading `_metalness.png` on non-metal presets (`metal_max == 0`).
2. Create `MaterialVariant`s in `MaterialService` (setting `BaseMaterial`, `ColorMap`, `NormalMap`, `RoughnessMap`, optional `MetalnessMap`, and `StudsPerTile`).
3. Keep `BasePart.Color` near-white (`RGB(244–252)`) so the painted albedo isn't muddied by tint multiplication.

---

## 3. Tier 2 Pipeline (Fast Studio-Native `generate_material` Fallback)

Best for flagstones, concrete, cobblestones, brick, and quick greybox upgrades directly inside Studio:
- **Pure-Surface Rule:** NEVER put game franchise names (`Dauntless`, `Fortnite`, `Minecraft`) or subject nouns (`knight`, `sword`, `flower`) into `generate_material` — Studio's Material Generator takes them literally and hallucinates objects.
- **Batch Limit:** Never launch more than **3–4 concurrent `generate_material` jobs** (5+ can fail in `MaterialGenTool`).
- **Verified Studio-Native Stone Tile Prompt (`Slate`, `Regular`, `StudsPerTile = 12`):**
  > `hand-painted stylized PBR ancient temple flagstones, wide chunky weathered stone tiles with soft dusty sage-grey mortar between stones, gentle warm and cool stone color variation, matte worn stone surface, subtle beveled edges, no dark black grout`

---

## 4. Common Pitfalls & Fixes

- **Realistic Grain Drift:** Avoid phrases like `fine pebble grain`, `photorealistic`, `high-detail pores`, or `gritty rust` — they break stylized cohesion. Use Tier 1 forging when built-in generators drift too realistic.
- **Black Grout / Pitch-Black Shadows:** Never paint `#000000` cracks. Keep albedo value floor `>= 0.04` and let `Lighting.Ambient` carry cool shadow color.
- **Visible Seams / Tiling Repetition:** Always run edge-feather quilting (`forge_dauntless_pbr.py`) and tune `StudsPerTile` generously (`14–22` for large terrain/cliffs, `8–12` for architecture).
