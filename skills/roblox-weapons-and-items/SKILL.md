---
name: roblox-weapons-and-items
description: >-
  Defines clean, bug-free Roblox weapon rigs, equipment/tool attachment contracts, trails,
  point-blank-safe melee hitboxes, and interactive world objects/gathering nodes (ores, crystals,
  herbs, chests, sci-fi consoles, loot drops) across any game genre. Use when creating, rigging,
  sheathing, or scripting weapons, tools, shields, staffs, firearms, or interactive world pickups
  in Roblox Studio.
---

# Roblox Weapons, Tools & Interactive World Items

Eliminates classic amateur Roblox weapon bugs (floating/tilted `Tool` grips, oversized weapons tripping character physics, broken trails, missed point-blank hits, lifeless world pickups) through a **universal, genre-agnostic asset contract**.

## Core Weapon & Equipment Contract (Zero `Tool` Physics Bugs)

Read [weapon-rig-architecture.md](./references/weapon-rig-architecture.md) for exact R15 attachment math and rules.
- **Avoid legacy `Tool` for action combat or heavy equipment:** Wrap every weapon/item in a `Model` attached via **`RigidConstraint`** (matching `Weapon.Handle.Grip` → `RightHand.RightGripAttachment`, or `LeftGripAttachment` for dual-wield/shields) or a dedicated **`Motor6D`** when the item animates independently in hand.
- **Standardized Hierarchy for Every Weapon / Tool `Model`:**
  - `PrimaryPart = Handle` (invisible `0.2×0.2×0.2` anchor `Part`, `Transparency = 1`, `Anchored = false`, `CanCollide = false`, `Massless = true`).
  - Required `Attachment`s inside `Handle`:
    - `Grip` (main hand pivot)
    - `OffhandGrip` (lower/foregrip anchor on two-handed melee weapons, rifles, or staves for native `IKControl`)
    - `SheathGrip` (back or hip holster alignment when stowed)
    - `TrailBase` & `TrailTip` (melee slash ribbon `Trail`, disabled outside active Strike frames)
    - `HitboxStart` & `HitboxEnd` (sweep segment for melee damage queries — or `Muzzle` on ranged/staff weapons)
    - `Tip` (impact/muzzle/elemental VFX anchor)
  - Visual geometry (`Visual` `MeshPart` or `Visuals` folder) welded strictly to `Handle` via `WeldConstraint`, with `Anchored = false`, `CanCollide = false`, `CanQuery = false`, `CanTouch = false`, `Massless = true`.
- **Metadata `Attributes` on the `Model`:** `WeaponId`, `Category` (`Sword` | `Greatsword` | `Hammer` | `Axe` | `Spear` | `Dagger` | `Staff` | `Ranged` | `Shield` | `Tool`), `WeightClass` (`Light` | `Medium` | `Heavy` | `Colossal`), `Element` (optional), `Tier` (`number`).

## Interactive World Objects & Resource Nodes

Read [gathering-nodes-and-loot.md](./references/gathering-nodes-and-loot.md) for node architecture (works for ores, crystals, herbs, supply crates, chests, sci-fi terminals, loot drops):
- **Readable Silhouette (`2.5–6.0` studs tall):** Spottable across open maps without screen-cluttering floating billboards.
- **Subtle Diegetic Cue:** Soft emissive accent, gentle rising particles, or glint that turns off when depleted/looted.
- **Intact vs. Depleted State:** Keep `Base` anchored and visible while toggling the `Harvestable` / `LootVisual` folder on cooldown/respawn.
- **Modern Interaction & Audio:** `ProximityPrompt` (respecting `UserInputService.PreferredInput`) + modern Audio API (`AudioPlayer` → `Wire` → `AudioEmitter`).

## Standard Build & Verification Workflow

1. **Concept-First Sculpted Geometry (No Blocky Primitives):**
   - Author or generate a clean isolated concept image on a neutral light-grey background:
     - **Weapons/Tools:** Strictly front orthographic upright view (pommel bottom, blade/tip straight up) → `generate_mesh(segmentation="none")` or Hunyuan3D 2.1 (`roblox-stylized-modeling`) for one watertight sculpted `MeshPart`.
     - **Interactive Nodes / Chests / Crates:** Clean 3/4 view → `generate_mesh(segmentation="explicit", partNames="base, harvestable top")` so intact vs. depleted states toggle cleanly.
2. **Assemble Standardized Contract & Safe Attachment:**
   - Wrap geometry as `Visual` welded to invisible `Handle`, add attachments + `SwingTrail`, and ALWAYS equip/sheath via `WeaponRigUtil.attach` ([golden_master_weapon_rig_util.luau](./examples/golden_master_weapon_rig_util.luau)):
     - **CRITICAL:** Disable `RigidConstraint` and zero velocities BEFORE calling `weapon:PivotTo(charAtt.WorldCFrame * wepAtt.CFrame:Inverse())`, then re-enable. Never move welded weapons via `handle.CFrame = ...`.
   - For melee hit detection, pair `workspace:Spherecast(HitboxStart → HitboxEnd)` with a point-blank `workspace:GetPartBoundsInRadius(..., OverlapParams)` fallback so attacks never whiff when standing right against large targets or bosses.
   - Wire interactive nodes with [golden_master_gathering_node_controller.luau](./examples/golden_master_gathering_node_controller.luau).
3. **Structural & Visual QA:**
   - Run `validate_model.luau` (`roblox-stylized-modeling`) (`PASS, 0 issues`).
   - Verify both **Drawn** and **Sheathed** on an R15 reference rig via `screen_capture` (reference Golden Masters: `resources/golden_master_greatsword_drawn_sheathed.jpg` and `resources/golden_master_aether_node.jpg`).
