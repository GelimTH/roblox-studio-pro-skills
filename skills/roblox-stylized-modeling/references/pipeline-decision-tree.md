# Modeling Pipeline Decision Tree (Roblox Studio 2026)

Choose the simplest tool that delivers clean silhouette and topology for the asset type.

---

## 1. When to Use `ProceduralModel` (Recommended for Repeatable Builds)
Per Roblox best practices, use `ProceduralModel` (or `generate_procedural_model`) instead of one-off part-placing loops for:
- Camp structures, wooden watchtowers, fences, stairs, bridges, ruined arches, shrines, crates, weapon racks.
- **Why:** Exposes tunable `Attributes` (width, height, wear, color) and regenerates cleanly when resized without rewriting scripts.
- **Rules:**
  - Parent generated parts only to `targetContainer` inside `OnGenerate(params, targetContainer)`.
  - Build centered around origin from `params.Size` and `params.Attributes`.
  - Call `params:Pause()` inside heavy loops and check `ProceduralModel.GenerationError`.
  - Pair every primitive with calibrated `MaterialVariant`s from `roblox-stylized-pbr-art`.

## 2. Anything with anatomy (creatures, bosses, mounts, pets)
- **Primary:** Hunyuan3D 2.1 via `scripts/ai3d/generate_hunyuan.py` (HF login), then `decimate_glb.py`, then the `anatomy_qa.py` gate. See `SKILL.md` and `examples/benchmark_ai3d/README.md`.
- **Fallback:** the spec pipeline (`build_from_spec.py`) when two attempts (another seed, then multiview) fail the gate.
- **Never** Studio `generate_mesh` as the master of a creature: single-image reconstruction there mirrored off-center features into twin tails (V1-V4). Splitting body and tail (V4) only traded that for seams.

## 3. When `generate_mesh` (AI mesh in Studio) is the right tool
Rigid, single objects with no anatomy to get wrong:
- Oversized monster-bone weapons, sculpted pauldrons, ore/crystal nodes, skull trophies, gnarled trees.
- Also: a *donor* for step D of the creature pipeline (export it as GLB/FBX first).
- **Parameters:**
  - `size`: real stud bounding box from `silhouette-and-proportions.md`.
  - `segmentation`: `"none"` for weapons, statues, rocks, donors. `"explicit"` + `partNames` only for
    2-3 cleanly separated mechanical/mineral pieces (gathering node `rock base, crystal cluster`).
  - `maxTriangles`: 3,500-4,500 weapons; 5,000-6,000 gathering nodes.
  - `hintImage`: one view of one object on a flat light-grey background (`store_image`).
    **Never** a turnaround sheet with several views in one image.
- **Prompt:** `stylized PBR 3D game asset, <match your game's art direction — e.g. hand-painted fantasy / crisp anime / sleek stylized sci-fi>, bold chunky beveled silhouette, clean readable forms, game-ready`. Weapons: `upright, handle at bottom, blade pointing up`.
- Muddy texture after generation: `generate_texture` (`model: "Quality"`) with a prompt from `roblox-stylized-pbr-art`.

## 3b. Blender + `rbx-import-asset` (import protocol for every Blender asset)
- Export **GLB** (the builder does it). Import with Studio's `rbx-import-asset` skill, File Dimensions = Studs.
- One mesh <= 20,000 tris, one UV set, one material -> one `SurfaceAppearance` (ColorMap, EmissiveMaskContent).
- Skinned meshes: bones come in as `Bone` instances under the MeshPart; animate them per `roblox-combat-animation`.
- Verify after insertion: size vs a 5.46-stud Hunter, facing, colours, emissive.

## 4. Collision & Performance Rules
- **Static Props:** Set `CollisionFidelity = Enum.CollisionFidelity.Box` or `Hull` on complex `MeshPart`s (never `PreciseConvexDecomposition` unless the player walks *inside* a hollow arch/cave).
- **Weapons & Decorative Armor:** `CanCollide = false`, `CanQuery = false` (unless raycast hit-target), `CanTouch = false`, `Massless = true`.
- **Distant Giant Landmarks / Monsters:** Prefer Roblox **SLIM** model LOD over legacy `StreamingMesh`.
