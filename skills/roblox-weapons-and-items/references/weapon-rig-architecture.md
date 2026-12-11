# Weapon Model & Rigging Architecture Contract

Standardizes every weapon so combat scripts, Trails, Shapecast Hitboxes, VFX, and sheathing work automatically on any new weapon without per-weapon code hacks.

---

## 1. Required Instance Tree

```text
WeaponModel (Model)                  -- Attributes: WeaponId, Category, WeightClass, Element, Tier
├── Handle (Part)                    -- PrimaryPart | Size=(0.2, 0.2, 0.2) | Transparency=1 | Anchored=false | CanCollide=false | Massless=true
│   ├── Grip (Attachment)            -- Matches RightHand.RightGripAttachment
│   ├── SheathGrip (Attachment)      -- Matches UpperTorso.BodyBackAttachment (angled ~35° across back)
│   ├── TrailBase (Attachment)       -- Base of blade/head where Trail starts
│   ├── TrailTip (Attachment)        -- Outer tip of blade/head where Trail ends
│   ├── HitboxStart (Attachment)     -- Start of damage Shapecast/Raycast segment
│   ├── HitboxEnd (Attachment)       -- End of damage Shapecast/Raycast segment
│   ├── Tip (Attachment)             -- Apex VFX / charge glow anchor
│   └── SwingTrail (Trail)           -- Attachment0=TrailBase, Attachment1=TrailTip, Enabled=false by default
└── Visual (MeshPart or Folder)      -- Anchored=false, CanCollide=false, CanQuery=false, CanTouch=false, Massless=true
    └── WeldConstraint               -- Part0=Handle, Part1=Visual (one per visual sub-part)
```

> **Design Rationale:** Keeping an invisible `0.2×0.2×0.2` `Handle` with `Grip`, `OffhandGrip`, `SheathGrip`, `TrailBase`, `TrailTip`, `HitboxStart`, `HitboxEnd`, and `Tip` + welded `Visual` makes weapon swapping, viewport icons, hitboxes, and VFX completely clean and decoupled from mesh pivot quirks across any game genre.

---

## 2. Equipping & Sheathing Cleanly (Avatar Joint Upgrade Safe — Empirically Verified!)

- **Rigid Equip (Default for Swords/Hammers/Axes):**
  Use a **`RigidConstraint`** with `Attachment0 = character:FindFirstChild("RightGripAttachment", true)` and `Attachment1 = weapon.Handle.Grip`.
  - Automatically works with both modern R15 `AnimationConstraint` rigs AND legacy `Motor6D` rigs!
  - Switching between **Drawn** and **Sheathed** is a one-line swap: change `Attachment0` to `character:FindFirstChild("BodyBackAttachment", true)` and `Attachment1` to `weapon.Handle.SheathGrip`!
- **CRITICAL ZERO-IMPULSE LIVE SWAP & EDIT-MODE `PivotTo` RULE (Caught by Playtest Video QA!):**
  1. **Disable `EquipConstraint` FIRST (`Enabled = false`, `Attachment0 = nil`, `Attachment1 = nil`)** and zero `AssemblyLinearVelocity` / `AssemblyAngularVelocity` on every weapon part BEFORE calling `weapon:PivotTo(...)`! Calling `PivotTo` while `RigidConstraint` is still active on a live character drags the character through the physics solver and trips/ragdolls the player!
  2. Always align `weapon.WorldPivot = handle.CFrame` and call **`weapon:PivotTo(charAtt.WorldCFrame * wepAtt.CFrame:Inverse())`**, THEN re-enable `RigidConstraint` — never set `handle.CFrame = ...` directly (leaves welded `Visual` parts behind in Edit mode).
- **Two-Handed `OffhandGrip` Attachment:**
  All two-handed weapons (Greatswords, Hammers, Spears) MUST also include an **`OffhandGrip`** `Attachment` on `Handle` positioned along the lower wrapped leather grip (e.g., `CFrame.new(0, -0.68, 0.02)`) so `roblox-combat-animation`'s `IKControl` locks the character's `LeftHand` cleanly onto the hilt!
- **Empirically Verified R15 Attachment Axes (No Guesswork!):**
  - On standard R15 `RightHand.RightGripAttachment` (idle hanging arm): **`+Y` points FORWARD** out of the fist, **`+Z` points UP** along the arm, **`+X` points OUTWARD right**.
  - For an upright weapon `Handle` (`+Y` = blade length, `+X` = cutting-edge width, `+Z` = flat blade face), compute `Grip.CFrame` cleanly:
    ```luau
    local tilt = math.rad(22) -- heroic forward-upward hold angle
    local upInRG = Vector3.new(0, math.cos(tilt), math.sin(tilt)).Unit      -- blade forward & slightly up
    local rightInRG = Vector3.new(0, -math.sin(tilt), math.cos(tilt)).Unit  -- cutting edge vertical
    local backInRG = rightInRG:Cross(upInRG).Unit                           -- flat face sideways
    gripAtt.CFrame = CFrame.fromMatrix(Vector3.zero, rightInRG, upInRG, backInRG):Inverse()
    ```
  - On standard R15 `UpperTorso.BodyBackAttachment`: **`+Z` points OUTWARD behind the back**, `+Y` is up, `+X` is right.
  - For a classic *Monster Hunter / Dauntless* diagonal back sheath (grip over right shoulder, colossal blade crossing down-left across the back):
    ```luau
    local handleInBack = CFrame.new(1.15, 1.35, 0.45) * CFrame.Angles(0, 0, math.rad(145))
    sheathAtt.CFrame = handleInBack:Inverse()
    ```
- **Animated Weapon Joint (When weapon spins/flips independently in hand):**
  Use a dedicated `Motor6D` named `WeaponMotor` connecting `RightHand` (or `UpperTorso`) → `weapon.Handle` — this is a custom gameplay joint, separate from the avatar's own `AnimationConstraint` skeleton.

---

## 3. Stylized Swing Trail Configuration

Good stylized melee trails (*Dauntless / Fortnite*) feel crisp and painterly, never muddy white rectangles:
- `FaceCamera = false` (follows actual blade arc!)
- `Lifetime = 0.16 – 0.24` (short and snappy; long trails look messy)
- `LightEmission = 0.65` (bright stylized slash without full white-out)
- `Transparency = NumberSequence` fading smoothly from `0.15` → `0.55` → `1.0`
- `WidthScale = NumberSequence` tapering from `1.0` → `0.7` → `0.0`
- **Enable ONLY during the Strike phase** (triggered by `AnimationTrack:GetMarkerReachedSignal("StrikeStart")` → `StrikeEnd`) — NEVER leave Trails active while walking or recovering!

---

## 4. Hitbox Rules (Zero `Touched` Bugs & Zero Point-Blank Whiffs)

Never use `BasePart.Touched` for melee weapon damage (it double-hits, misses fast swings, and breaks with `CanCollide = false`).
- Sample `HitboxStart.WorldPosition` → `HitboxEnd.WorldPosition` each frame during the active Strike window (plus the first `~0.06–0.08s` of Follow-Through) using a **Hybrid Sweep + Point-Blank Overlap** check against `CollectionService:GetTagged("CombatTarget")`:
  1. Run **`workspace:Spherecast(origin, radius, dir, rayParams)`** for crisp sweeping arcs from outside a target.
  2. Also check **`workspace:GetPartBoundsInRadius(tip, r, overlapParams)`** and **`(mid, r, overlapParams)`**! Roblox's `Spherecast` ignores parts that *already contain* the starting sphere — without this overlap pass, standing close to a giant boss or large enemy causes point-blank whiffs.
  3. Prioritize named weakpoint hurtboxes (`DamageMult` attribute) over generic body hulls, and track `hitTargetsThisSwing[targetModel] = true` so each target is struck at most once per swing.
