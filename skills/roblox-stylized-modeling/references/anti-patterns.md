# Stylized Modeling Anti-Patterns (Never Ship These)

1. **❌ Paper-Thin Geometry (`< 0.15` studs):**
   Blades, straps, or armor plates thinner than `0.15` studs shimmer, alias, and disappear on mobile/distant cameras. Thicken them to `0.18–0.45` studs with chamfered silhouettes.
2. **❌ Z-Fighting Coplanar Faces:**
   Two parts sharing the exact same plane flicker violently. Always offset decals, trims, straps, and plates by `>= 0.02–0.05` studs.
3. **❌ Floating / Disconnected Sub-Parts:**
   Visible air gaps between blade and guard, pommel and grip, or rock cluster and ground. Sink rocks/crystals `0.3–1.0` studs into the terrain and add physical collars/wraps at weapon junctions.
4. **❌ Un-Anchored Props or Heavy Weapons Dragging the Player:**
   Forgetting `Anchored = true` causes level props to explode on Play; forgetting `Massless = true` + `CanCollide = false` on a giant greatsword tilts or launches the player's character controller!
5. **❌ Missing `PrimaryPart` or Off-Center Pivot:**
   Models without `PrimaryPart` or with arbitrary world pivots break spawning, equipping, and procedural rotation. Always set `PrimaryPart` (`Handle` for weapons, `Base` for props) and verify `WorldPivot`.
6. **❌ "Stick-Figure" Primitive Assemblies:**
   Stacking 3 unrotated default `SmoothPlastic` blocks and calling it a sword or monster. Every model must have silhouette taper, material contrast, and visual sign-off via `screen_capture`.
7. **❌ Raw Default `Plastic` on Everything Without Baked Texture or MaterialVariant:**
   If a `MeshPart` has no `TextureID` and no `SurfaceAppearance`, it MUST use an intentional stylized `Material` + `MaterialVariant`.
8. **❌ Using a Rotated Cylinder as `PrimaryPart` (Caught by Visual QA):**
   Roblox `Cylinder` parts lie along X and are commonly rotated `90°` around Z to stand upright. If set as `PrimaryPart`, calling `model:PivotTo(CFrame.new(pos))` strips the `90°` rotation and tips the entire model onto its side! Always use an unrotated `RootBase` Part as `PrimaryPart`.
9. **❌ Accepting an AI Creature Without the Gate (the V1-V4 failure):**
   Double tails, warped faces, duplicated/melted horns and wrong proportions all come from letting
   single-image 3D reconstruction *decide* anatomy: it invents unseen sides and its symmetry prior
   mirrors off-center features. Better prompts, cleaner concepts and more segmentation tweaks only
   move the error around. *Fix:* use Hunyuan3D 2.1 (it kept one centered tail on the same concept)
   and accept nothing that fails `anatomy_qa.py`; after two failures, build from an anatomy spec.
10. **❌ A Turnaround Sheet in One Image as `hintImage`:**
    The generator reads front/side/back panels as several objects or several limbs. One view per
    image, or render the master and repaint that single view.
11. **❌ Splitting Anatomy to Dodge the Mirror Bug ("Symmetry-Split"):**
    Generating the tail separately and welding it on gives a seam, a scale jump and a texture that
    doesn't match. The tail belongs to the spine chain.
12. **❌ Fixing Anatomy by Pushing Vertices:**
    Hand edits are lost on the next build and are never symmetric. Change spec numbers and rebuild
    (15 s).
13. **❌ Skin Modifier for Branching Bodies:**
    It dropped a whole hind leg at a 4-way spine branch in testing. Use spheres + tapered cones +
    voxel remesh (what the builder does).
14. **❌ Trusting the Symmetry Check Alone:**
    Twin tails are perfectly symmetric. Only silhouette IoU against the master's top/back views (or
    per-role island counts) catches them. Always pass `--ref top=... --ref back=...` when gating a donor.
15. **❌ Shipping Without Looking:**
    `"pass": true` is necessary, not sufficient. Open `qa_sheet.png` and compare with the concept
    before calling anything a Golden Master; then the 4-angle `screen_capture` in Studio.
