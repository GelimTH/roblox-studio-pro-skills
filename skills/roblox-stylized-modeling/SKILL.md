---
name: roblox-stylized-modeling
description: >-
  Builds non-generic stylized 3D assets for Roblox Studio across any game genre: creatures,
  bosses, mounts, pets, props, weapons, interactive nodes, and modular architecture. Uses
  Tencent Hunyuan3D 2.1 (via scripts/ai3d/generate_hunyuan.py) with an automated Blender
  anatomy QA gate (symmetry, silhouette IoU, <=20k tris, 6-view sheet), portable Blender
  auto-rigging (autorig_quadruped.py with angle smoothing, Laplacian weight smoothing, and
  Roblox max-4-bone limit), deterministic spec-built Blender fallback, and ProceduralModel
  architecture. Use for any 3D model, creature, character prop, or environment asset in Roblox.
---

# Roblox Stylized 3D Modeling & Auto-Rigging

Eliminates the "blocky beginner build" and "broken AI-mesh anatomy" pitfalls in Roblox Studio across **any game theme** (fantasy, sci-fi, anime, pirate, cozy, survival, horror) through a **measure-first modeling + rigging pipeline**.

## Core Principle: The Generator Proposes, The Gate Decides

Single-image in-Studio mesh generators frequently mirror off-center features into double tails, warped faces, or duplicate horns. Follow this verified workflow instead:
1. **Hunyuan3D 2.1** generates clean textured 3D creatures/characters from a single concept image (or 4 orthographic views).
2. **`anatomy_qa.py` decides.** No mesh enters Roblox Studio until it passes triangle budget (`<= 20,000` tris), symmetry checks, and visual inspection of its 6-view sheet.
3. **Blender Auto-Rigging (`autorig_quadruped.py`)** turns a static creature into a clean GPU-skinned Roblox rig (20 bones, `shade_smooth_by_angle(42°)`, Laplacian weight smoothing, max 4 bone influences, 3-pose deformation QA).
4. **Deterministic Fallback:** If two AI attempts fail the gate, build structure procedurally via the Blender anatomy spec pipeline (`build_from_spec.py`), which guarantees exact limb/horn/tail counts.

---

## Creature / Boss / Mount Pipeline

All script paths are relative to this skill folder. Set `$BLENDER` to your installed Blender 4.x/5.x executable (e.g., `blender` on PATH, or `"C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"`).
One-time setup for Hunyuan3D 2.1: `uvx hf auth login` with a free Hugging Face **read** token.

### Step A: Prepare a Clean Concept Image
One subject, full body visible (all limbs & tail), flat neutral light background, zero text or multi-view grids in one image. A clean 3/4 hero angle works great.

### Step B: Fast Shape Anatomy Gate (~17s GPU)
```bash
uv run --with gradio_client python scripts/ai3d/generate_hunyuan.py --image concept.png --out OUT/creature.glb --shape-only
"$BLENDER" -b --factory-startup -P scripts/blender/anatomy_qa.py -- --import OUT/creature_shape.glb --out OUT/qa_shape
```
Inspect `OUT/qa_shape/qa_sheet.png`:
- **Top view:** single centered tail / clean spine alignment.
- **Front view:** symmetric face, accurate horn/ear/eye count.
- **Side view:** matches concept proportions, all feet planted.
- `symmetry.pass` must be `true`. If it fails, try one alternate `--seed`; if it fails again, pass multiview images (`--front --back --left --right`) or switch to the spec fallback.

### Step C: Textured Generation (~110s GPU) + Roblox 20k Triangle Budget
```bash
uv run --with gradio_client python scripts/ai3d/generate_hunyuan.py --image concept.png --out OUT/creature.glb
"$BLENDER" -b --factory-startup -P scripts/blender/decimate_glb.py -- OUT/creature_textured.glb OUT/creature_roblox.glb 19500
"$BLENDER" -b OUT/creature_roblox.blend -P scripts/blender/anatomy_qa.py -- --out OUT/qa_final
```
Gate: `"pass": true` (`tris <= 20,000`, symmetry clean) and silhouette/textures stay readable after decimation.

### Step D: Optional Auto-Rigging in Blender (For Living Animated Creatures!)
Turn the static `<creature>_roblox.glb` into a smooth GPU-skinned Roblox rig (preserving PBR maps):
```bash
"$BLENDER" -b --factory-startup -P scripts/blender/autorig_quadruped.py -- \
  --input OUT/creature_roblox.glb \
  --out OUT/creature_rigged.glb \
  --qa-dir OUT/rig_qa \
  --smooth-angle 42 \
  --smooth-passes 3
```
Inspect `OUT/rig_qa/pose1_neutral.png`, `pose2_walk.png`, and `pose3_roar_whip.png` before importing into Roblox: verify smooth joint flexion, crisp faceted armor/crystals, and zero vertex spikes!

### Step E: Import & Calibrate in Roblox Studio
- Import `creature_rigged.glb` (or `creature_roblox.glb` for static statues) via **Import 3D** or Open Cloud `rbx-import-asset`.
- Scale cleanly with `Model:ScaleTo(...)` to target gameplay stud height/length (see [silhouette-and-proportions.md](./references/silhouette-and-proportions.md); Hunyuan outputs ~2 units long by default).
- Verify `SurfaceAppearance` PBR maps (`ColorMap`, `RoughnessMap`, `MetalnessMap`) and all `Bone` instances arrived intact.
- Ground paws cleanly on the floor, run [validate_model.luau](./scripts/validate_model.luau), and inspect **4 angles** (`screen_capture`) under calibrated lighting (`roblox-stylized-pbr-art`).
- Animate the imported `Bone` hierarchy using the `Bone.Transform` pattern in `roblox-combat-animation`, and wire breakable/weakpoint zones via [golden_master_boss_hurtbox_builder.luau](./examples/golden_master_boss_hurtbox_builder.luau).

### Hunyuan3D Quota Notes
- Runs on Hugging Face ZeroGPU via `gradio_client` + the user's HF login (anonymous calls are refused for textured runs).
- Free HF account: ~1 textured creature/day (~130s GPU). HF PRO raises daily quota significantly.
- Never retry in a loop — inspect the cheap `--shape-only` pass before spending textured quota.

---

## Fallback: Deterministic Spec-Built Blender Pipeline
When AI generation fails anatomy twice (or exact symmetrical/mechanical part counts are required):
```bash
"$BLENDER" -b --factory-startup -P scripts/blender/build_from_spec.py -- --spec my.spec.json --out OUT --rig --bake 1024
"$BLENDER" -b OUT/<name>.blend -P scripts/blender/anatomy_qa.py -- --spec my.spec.json --out OUT/qa
```
See [anatomy-spec-format.md](./references/anatomy-spec-format.md) and [golden_master_behemoth_boss_spec.md](./examples/golden_master_behemoth_boss_spec.md).

---

## Other Asset Classes (Right Tool for Every Job)
Read [pipeline-decision-tree.md](./references/pipeline-decision-tree.md):
- **Modular / Repeatable Architecture & Props** (arches, watchtowers, fences, sci-fi corridors, crates, bridges): use **`ProceduralModel`** (see [golden_master_aether_archway_procedural.luau](./examples/golden_master_aether_archway_procedural.luau)).
- **Rigid Single Objects** (weapons, rocks, crystal/ore nodes, furniture, trophies): Studio `generate_mesh` (`segmentation="none"` or `"explicit"` for 2–3 pieces) OR Hunyuan3D 2.1 when extra sculptural detail is needed.
- **Any Creature / Character / Boss / Mount:** Always use the Hunyuan3D 2.1 + QA Gate + Blender Rig pipeline above.

## Universal Stylized Design Rules
- **Silhouette First:** Must read instantly at 40+ studs; nothing thinner than `0.15` studs.
- **60-30-10 Detail Hierarchy:** 60% calm resting surfaces, 30% structural bevels/transitions, 10% focal accents/glow.
- **Scale Against R15 (`~5.4` studs tall):** Always check doors, weapons, props, and monsters against a standing R15 reference rig.
- **Anti-Patterns:** Read [anti-patterns.md](./references/anti-patterns.md).

## Included Calibrated Reference Examples
- **Stylized Quadruped Boss (Hunyuan3D 2.1 + 20-Bone Rig):** `resources/benchmark_hunyuan21_textured_sheet.png`, `examples/behemoth_aetherclad.spec.json`, `examples/golden_master_boss_hurtbox_builder.luau`.
- **Modular Ruin Archway (`ProceduralModel`):** `examples/golden_master_aether_archway_procedural.luau`, `resources/golden_master_archway_vista.jpg`.
