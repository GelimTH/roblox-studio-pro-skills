# Golden Master: Behemoth_Aetherclad V5 (spec-built)

Concept: `../resources/concept_behemoth_aetherclad.jpg`. Spec: [behemoth_aetherclad.spec.json](./behemoth_aetherclad.spec.json).
Build outputs: `behemoth_v5_build/` (`.blend` with role materials, skinned `.glb`, colour + emissive maps, `qa.json`).

## Result (2026-12-10, Blender 5.2.3 headless, ~15 s incl. rig + 1024 bake)
| Check | Value |
|---|---|
| counts | body 1 island, horns 2, eyes 2, claws 14 (12 + 2 tusks), crystals 12, plates 66 |
| symmetry | 0.08% of vertices off mirror (gate < 2%) |
| bbox | 9.67 x 25.21 x 15.06 studs vs 9.8 x 25.5 x 14.0 target (max err 7.6%, gate 8%) |
| tris | 19,040 (budget 19,500, Roblox 20,000) |
| rig | 25 bones; rotating `spine_8` moves 512/564 tail verts, 0 head verts |

Sheets: `../resources/golden_master_behemoth_v5_qa_sheet.png` (role colours) and
`../resources/golden_master_behemoth_v5_baked_sheet.png` (baked gouache map).

## Donor test (stage D), on purpose with a broken AI-style mesh
Donor = this master with **twin tails swung +-28 degrees**, a pushed-out right cheek, noise sculpt and a
green-shifted texture (`../resources/conform_test_bad_donor_twin_tails.png`).
- Raw donor gated against the master views: symmetry **passed** (twin tails are symmetric),
  silhouette `top` IoU **0.72 -> FAIL**. This is why `--ref top/back` is mandatory for donors.
- After `conform_donor.py`: coverage 0.96, one tail, symmetric, top IoU 0.93, all counts intact,
  rig weights intact; donor colours used on 30% of the map where it matched, gouache bake elsewhere
  (`../resources/conform_test_result_single_tail.png`).

## Known gaps of this master (honest list)
- Blockout-level face: muzzle and brow are ellipsoids; the concept's plated skull mask and fangs
  need a donor pass (stage D) or more `masses`/`parts`.
- The shell reads as overlapping slabs, not the concept's continuous carapace.
- Not yet imported into Studio: the GLB needs the `rbx-import-asset` upload, which publishes an
  asset to the account.

## Breakable hurtboxes
[golden_master_boss_hurtbox_builder.luau](./golden_master_boss_hurtbox_builder.luau) still applies
(Head, CrystalSpines, Tail, front legs). Its boxes are bbox-relative and static; on the skinned V5
they do not follow animated bones yet.

## History
V1-V4 used `generate_mesh` as the master (V4 = body and tail generated separately and welded).
Their sheets stay in `../resources/golden_master_behemoth_v4_*.jpg` as the "before".
