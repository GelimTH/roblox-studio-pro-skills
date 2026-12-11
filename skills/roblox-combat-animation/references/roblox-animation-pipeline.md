# Modern Roblox Animation Pipeline (2026 Standards)

Always follow current Roblox engine best practices rather than legacy 2020 patterns.

---

## 1. Avatar Joint Upgrade (`AnimationConstraint` vs. `Motor6D`)

- Starting **Feb 18, 2027**, ALL R15 avatars use **`AnimationConstraint`** + `BallSocketConstraint` joints (not `Motor6D`). R6 and custom saved `Motor6D` rigs remain `Motor6D`.
- **Rules for Luau Code:**
  - Never assume `IsA("Motor6D")` or write `C0`/`C1`/`Part0`/`Part1` on `AnimationConstraint` (it throws an error!).
  - Never move `RigAttachment` CFrames for poses.
  - Support both cleanly:
    - If `joint:IsA("AnimationConstraint")`: apply additive offsets in `RunService.PreSimulation` via `joint.Transform = offset * joint.Transform` (skip when `animator.EvaluationThrottled` is true).
    - If `joint:IsA("Motor6D")`: apply to `joint.Transform` (in `PreSimulation`) or relative to saved base `C0`.
  - Use **`IKControl`** for head look-at, weapon-hand alignment, and uneven terrain foot placement.
  - For ragdoll/boss deaths, set `StarterPlayer.CharacterBreakJointsOnDeath = false`.

## 2. Animation Graphs (`AnimationTrack:SetParameter`)

- Prefer **Animation Graphs** over manually calling `AdjustWeight()` across dozens of loose tracks or hacking the default `Animate` script.
- Drive locomotion/combat states from scripts using `track:SetParameter(name, value)` (keep `<= 16` numeric/boolean parameters: e.g., `MoveSpeed`, `WeaponEquipped`, `ChargeRatio`, `IsBlocking`, `ComboStep`).
- Always load tracks on **`Animator:LoadAnimation()`**, never deprecated `Humanoid:LoadAnimation()`.

## 3. Strict `AnimationPriority` Hierarchy

| Layer | `Enum.AnimationPriority` | Usage |
| :--- | :--- | :--- |
| Idle / Breathing / Stance | `Idle` | Weapon-sheathed & weapon-drawn combat stance |
| Walk / Run / Sprint | `Movement` | Locomotion blend tree |
| Gathering / Drinking / Equip | `Action` | Utility interactions |
| Light / Medium Combo Swings | `Action2` | Standard attacks |
| Heavy / Charged / Finisher / Dodge Roll | `Action3` | Committed high-weight combat moves |
| Hit-React / Stagger / Knockdown / Roar Flinch | `Action4` | Highest priority interrupts |

## 4. Using `generate_animation` Effectively (and Fixing Flat Pacing)

Always load Studio's built-in `rbx-generate-animation` skill before calling `generate_animation`.
- **Prompt Formula for Heavy Combat:** Name exact sequential actions, limbs, travel vs. in-place, and style word (`heavy`, `powerful`):
  - *Good Greatsword Overhead:* `"a warrior stands in place gripping a heavy two-handed greatsword with both hands, twists torso back lifting both arms high over the right shoulder, steps forward with the left foot and slams both arms straight down hard, holds low briefly, then slowly pulls both arms back to a ready stance, heavy and powerful"`
  - *Good Dodge Roll:* `"a person crouches low, dives forward into a fast athletic shoulder roll on the ground, then springs quickly back up into a low combat crouch, agile and grounded"`
- **External MCP Caveats:**
  - Do NOT pass `instance_path` from external MCP clients.
  - Each call publishes an Animation asset automatically — confirm before regenerating repeatedly.
- **Local Retiming Trick (Zero Extra Generation!):**
  `generate_animation` saves a `KeyframeSequence` under `ServerStorage.RBX_ASSISTANT_ANIMGEN`. If the swing feels floaty or evenly paced, **clone the `KeyframeSequence` and non-linearly remap `Keyframe.Time`** via `execute_luau` (stretch wind-up ×1.35, compress strike ×0.55, stretch recovery ×1.25) and re-preview in the Animation Clip Editor!

## 5. Runtime Game-Feel Polish & Empirically Verified Engine Gotchas

Even a great animation feels "weightless" or "buggy" without these verified rules:
- **CRITICAL `IKControl` + `PreSimulation` Order Rule:**
  When locking `LeftHand` to `Weapon.Handle.OffhandGrip` via `IKControl` (`Type = Position`, `ChainRoot = LeftUpperArm`, `EndEffector = LeftHand`, `Pole = LeftElbowPole` at `(-2.2, -1.4, -0.4)` on `UpperTorso`), **SKIP writing `LeftShoulder`, `LeftElbow`, and `LeftWrist` `AnimationConstraint.Transform` inside `PreSimulation`** whenever `ikControl.Weight > 0.1`! Otherwise `PreSimulation` overwrites the IK solve and detaches the left hand from the hilt.
- **Zero-Ragdoll Combat Balance Envelope:**
  Keep `Root.Transform` translational offsets modest (`py ∈ [-0.28, 0]`, `pz ∈ [-0.28, +0.16]`) and disable `Humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)` + `Ragdoll = false` during active melee states so heavy follow-throughs never trip the avatar.
- **Natural Running Legs + Heavy Upper-Body Carry:**
  When `horizSpeed > 1.0` and not in a committed attack segment, skip overriding leg `AnimationConstraint`s (`LeftHip/Knee`, `RightHip/Knee`) so Roblox's locomotion Animator drives the stride cleanly while the upper body maintains the over-the-shoulder greatsword carry + spring sway!
- **Hitstop (`0.05–0.13s`):** On hit confirmation, freeze the attack motion (`attackTrack:AdjustSpeed(0)` or `heavyRig:freeze(0.11)`), burst radial sparks, apply directional `addKick`, flinch the target, and pulse subtle camera impact shake.
- **Synchronized Audio & VFX:** Trigger swing whoosh at Strike start, and impact crunch + sparks + hitstop on Spherecast hit — using modern `AudioPlayer` + `Wire` + `AudioEmitter`.
- **Golden Master Implementation:** See [golden_master_heavy_weapon_animator.luau](../examples/golden_master_heavy_weapon_animator.luau).
