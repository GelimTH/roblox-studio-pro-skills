# Anatomy Spec (creature.spec.json)

The spec is the Golden Master. The mesh is just its current render. Full example:
[behemoth_aetherclad.spec.json](../examples/behemoth_aetherclad.spec.json).

## Conventions
- 1 Blender unit = 1 stud. Creature faces **-Y**, up is **+Z**, mirror plane is **X = 0**.
- Author only the **+X** side of anything paired, and set `"mirror": true`. Code makes the -X copy.
- Anything on the centerline (spine, tail, dorsal crystals, muzzle) has `x = 0` and `"mirror": false`.
- Points are `[x, y, z, radius]`, radius in studs.

## Fields
| Field | Meaning |
|---|---|
| `name` | object/file name |
| `tri_budget` | total triangles; body is decimated to fit after the parts (Roblox max 20,000 per MeshPart) |
| `expect_bbox` | target `[width X, length Y, height Z]` in studs, from the scale table; QA allows 8% |
| `palette` | role -> linear RGB 0..1; one material per role until the bake |
| `emissive` | roles baked white into `<name>_emissive.png` (Aether crystals, eyes) |
| `chains` | skeleton chains. `spine` first (snout -> tail tip). Others: `mirror`, `parent`, `parent_index` (spine point they hang from). Each segment becomes a bone. |
| `masses` | ellipsoids `{at, radii, mirror, tilt}` fused into the body: shoulders, haunches, jaw, brow, chest, belly, paws |
| `parts` | rigid pieces, each with a `role` (see types) |
| `expect` | `{role: count}` for every counted feature. Build aborts and QA fails on mismatch |

### Part types
| type | keys | use |
|---|---|---|
| `tube` | `points [[x,y,z,r]...]` | horns, tusks, curled spikes (bezier, tapered by r) |
| `spike` | `at[]`, `dir`, `length`, `radius`, `sides` | claws, tusks, tail-club spikes |
| `crystal` | same, but `dir/length/radius` may be lists per `at` | faceted Aether crystals (prism + point) |
| `sphere` | `at[]`, `radius` | eyes, gems |
| `scatter_plates` | `count, x[], y[], z_min, size[], spacing, thickness, seed` | stone/bone armor cast straight down onto the body; plates near X=0 become single centered plates |

Spikes and crystals sink 35% of their length into the body so they never float.

## Authoring a spec from a concept (do it in this order)
1. **Scale.** Pick the size class in `silhouette-and-proportions.md` (giant monster: 14-24 tall,
   24-38 long). Write `expect_bbox`.
2. **Side view -> spine.** Trace the back line from snout to tail tip with 10-14 points. Radius =
   half the body thickness there. The tail is the end of this chain: one chain, one tail.
3. **Front view -> widths.** Leg chains (shoulder, elbow, wrist, paw) at their real X; hang them
   from the spine point above the shoulder/hip with `parent_index`.
4. **Masses for character.** Stocky = big shoulder/haunch ellipsoids; snout/jaw/brow give the face.
   Volumes must overlap the body or they become islands (QA reports it).
5. **Parts.** Horns as `tube` with an air gap of at least one horn radius from the head masses.
   Count everything and fill `expect`.
6. **Build, gate, look, adjust numbers.** 2-4 rounds is normal; each is ~15 s.

## Why these mechanisms (do not "simplify" them away)
- **Spheres + cones + voxel remesh** instead of the Skin modifier: the Skin modifier dropped a hind
  leg at a 4-way branch in testing, non-deterministically.
- **Symmetric decimate + symmetrize** after the remesh: the voxel grid and decimation are not
  symmetric on their own.
- **Counts from islands per role material**: works on any mesh exported with role materials,
  including a hand-edited one.
- **Silhouette IoU vs top/back views**: twin tails are symmetric and pass the symmetry test; only the
  silhouette catches them.
