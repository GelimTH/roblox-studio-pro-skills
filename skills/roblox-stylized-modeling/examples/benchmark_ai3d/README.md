# AI 3D benchmark: Behemoth_Aetherclad (2026-12-11)

Input for every model: `../../resources/concept_behemoth_aetherclad.jpg` (single 3/4 view, the
image that produced twin tails with Studio `generate_mesh` in V1-V4). Gate: `anatomy_qa.py --import`.

| | Hunyuan3D 2.1 | TRELLIS.2 (4B) | Studio generate_mesh (V1-V4) |
|---|---|---|---|
| Ran? | yes (official Space, HF free login) | **no**: official Space requests 360 s/run, over the free cap; mirror `cpuai/TRELLIS-2` ran once but the result was lost to a client crash, then the daily quota ran out | yes |
| Tail | **1, centered** | - | 2 (mirrored) until split by hand |
| Horns | 2, symmetric; bull-style, not the concept's curled ram horns | - | warped/fused in V1 |
| Face / legs / shell | clean face, 4 legs with claws, plates + crystals + tail club | - | squashed face in V1 |
| Symmetry (verts off mirror) | 0.0% raw, 0.08% after decimation | - | not measured |
| Texture | stylized, close to concept palette (brown body, stone plates, cyan crystals, glowing eyes) | - | ok |
| GPU time | shape 17 s, shape+texture 111 s | - | - |
| Output | 168k faces raw shape; textured 40k -> 19,110 tris after `decimate_glb.py` | - | 18.5k |

Files: `hunyuan21_behemoth_shape.glb`, `hunyuan21_behemoth_textured.glb`,
`Behemoth_Hunyuan21_roblox.glb/.blend`, `*_qa.json`; sheets in `../../resources/benchmark_hunyuan21_*.png`.

## Verdict so far
Hunyuan3D 2.1 is the creature generator of the skill. It is provisional against TRELLIS.2 until the
same test runs there (needs HF PRO, or a fresh daily free quota on `cpuai/TRELLIS-2` with
`run_trellis_mirror.py ... cpuai/TRELLIS-2 1024`).

## Known gaps
- Horn shape drifts from the concept (ram curl -> bull horns). Try another seed or multiview
  (front/side views showing the curl) before accepting.
- Not yet imported into Roblox Studio (the place was unpublished, so Open Cloud uploads failed).
