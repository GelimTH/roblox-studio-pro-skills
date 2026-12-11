---
name: roblox-combat-animation
description: >-
  Eliminates stiff, weightless, and buggy Roblox combat across any game genre (action RPG,
  anime fighter, adventure, survival, boss battles). Covers grounded Combat Stances &
  Two-Handed Grip IK (IKControl), breathing Weapon Idles, 2nd-order spring-damper Weapon Sway
  & Follow-Through, 5-phase attack timing across Light/Medium/Heavy/Colossal weight classes,
  modern AnimationConstraint + Animation Graphs APIs, and real-time GPU-skinned Creature/Boss
  animation via Bone.Transform. Use when animating characters, weapons, combat hitstop, or
  rigged creatures/NPCs in Roblox Studio.
---

# Roblox Combat, Character & Creature Animation

Eliminates the "stiff, weightless, paper-sword, or ragdoll-buggy" look of default Roblox combat by enforcing **three animation pillars** plus **modern 2026 Roblox rigging standards** — adaptable to any genre (fast anime combos, tactical sword-and-shield, colossal weapons, or rigged bosses/creatures).

## Pillar 1: Stance, Idle Pose & Exact Grip (Weight Before the First Swing)
Never let a character stand in a stiff default R15 idle holding a weapon out like a cardboard tube.
- **Distinct Combat Stance by Archetype:** Every weapon class defines a readable full-body silhouette (grounded knees, hip/torso counter-lean, deliberate weapon carry, forward eye lock — see table in [heavy-combat-principles.md](./references/heavy-combat-principles.md)).
- **Alive Breathing Idle & Two-Handed `IKControl`:**
  - Layer subtle overlapping breathing (`Root` → `Waist` → `RightShoulder` → `RightWrist` with staggered phase lags) so the character and weapon feel alive even standing still.
  - On two-handed weapons, staves, or rifles, place an **`OffhandGrip`** `Attachment` on the weapon handle and bind native **`IKControl`** (`ChainRoot = LeftUpperArm`, `EndEffector = LeftHand`, `Target = OffhandGrip`, outward-down `Pole`) so BOTH hands stay locked across every pose.

## Pillar 2: Mass, Inertia & 5-Phase Combat Timing
Scale spring stiffness and phase durations to the weapon's `WeightClass` (`Light` / `Medium` / `Heavy` / `Colossal`):
- **Weapon Sway & Follow-Through (2nd-Order Spring-Damper):** Feed character turn angular velocity (`turnRate`) and local acceleration/braking (`accelLocal`) into an under-damped spring (e.g., Light: `stiffness ~95, damping ~12`; Heavy/Colossal: `stiffness ~46, damping ~7.2`), distributed progressively up the chain (`Waist 35% → Shoulder 80% → Wrist 115%`).
- **5-Phase Attack Structure:**
  1. **Anticipation (`Cubic Out` + optional charge tremble):** Grounded load, coiled hips/torso, unmistakable silhouette telegraph.
  2. **Strike (`Expo In` + `SwingTrail` ON + Hybrid `Spherecast` + `OverlapParams` Hitbox):** Fast, decisive arc through impact.
  3. **Hitstop (`0.03–0.13s` freeze on hit):** Synchronized with impact sparks, recoil `addKick`, target flinch, and subtle camera shake.
  4. **Follow-Through (`Back Out`):** Momentum carries torso and weapon past impact before settling.
  5. **Recovery (`Sine InOut`):** Deliberate return to Combat Stance (and clear punish window on boss attacks).

## Pillar 3: Skinned Mesh Creature & Boss Animation (`Bone.Transform`)
Read [skinned-creature-animation.md](./references/skinned-creature-animation.md) for any rigged `.glb` creature, boss, mount, or pet:
- **Kinematic Server + GPU-Skinned Client:** Drive root world movement cleanly on the server (`Model:PivotTo`, anchored body + separate hit/hurtboxes, replicating `BossState`, `StateStartTime`, `MoveSpeed`, `TurnRate`, `LookYaw`, `LastHitTime` via Attributes — zero ragdoll tipping, zero RemoteEvent spam!).
- **Client `RunService.PreSimulation` Bone Solver:** Inspect `Bone.TransformedWorldCFrame` axes once, convert root vertical/forward offsets with `rootBone.CFrame:VectorToObjectSpace(offset)`, counter-rotate planted legs against `Root` pitch during rear-ups, blend diagonal/biped gaits from `MoveSpeed`, curve spine/tail from `TurnRate`, and layer additive hit-flinch springs on incoming hits.

## Critical 2026 Roblox Engine Rules (Empirically Verified)
Read [roblox-animation-pipeline.md](./references/roblox-animation-pipeline.md) and [heavy-combat-principles.md](./references/heavy-combat-principles.md):
- **Modern Joints:** Support `AnimationConstraint.Transform` (inside `RunService.PreSimulation`, respecting `Animator.EvaluationThrottled`) with `Motor6D` fallback — never assume `IsA("Motor6D")` or mutate `RigAttachment`s.
- **`IKControl` + `PreSimulation` Guard (CRITICAL):** Whenever `OffhandGripIK` is active (`Weight > 0.1`), **skip writing `LeftShoulder`, `LeftElbow`, and `LeftWrist` inside `PreSimulation`** — otherwise `PreSimulation` clobbers `IKControl`'s solved arm.
- **Walk/Run Leg Blend:** Outside committed attacks, let Roblox's locomotion `Animator` drive the legs while the upper body maintains combat carry + spring sway (zero foot-skating).
- **Anti-Ragdoll Balance Envelope:** Keep `Root.Transform` offsets bounded (`py ∈ [-0.28, 0]`, `pz ∈ [-0.28, +0.16]`), disable `FallingDown`/`Ragdoll` during normal swings, and disable `RigidConstraint` before any `PivotTo` sheath swap.
- **Animation Graphs & Priorities:** Prefer Animation Graphs (`AnimationTrack:SetParameter`) for authored clip state machines; enforce `Idle < Movement < Action < Action2 < Action3 < Action4`.

## Golden Master Reference Implementations
- **Character Combat Stance + IK + Spring Sway + 5-Phase Attacks:** [golden_master_heavy_weapon_animator.luau](./examples/golden_master_heavy_weapon_animator.luau) (`resources/golden_master_greatsword_combat_stance.jpg`).
- **Skinned 20-Bone Boss Animation + VFX + HUD:** [golden_master_boss_bone_animator.luau](./examples/golden_master_boss_bone_animator.luau) & [golden_master_boss_ai_controller.luau](./examples/golden_master_boss_ai_controller.luau).
- **Lightweight Procedural Recoil/Breathing Pattern:** [bag_hero_rig_animator.luau](./examples/bag_hero_rig_animator.luau).
