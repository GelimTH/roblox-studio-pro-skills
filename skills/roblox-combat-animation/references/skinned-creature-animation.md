# Skinned Mesh Creature & Boss Animation (`Bone.Transform` Pattern)

A battle-tested architecture for bringing any rigged `.glb` creature, boss, NPC, mount, or pet to life in Roblox Studio with **zero ragdoll bugs**, **silky 60–144 FPS GPU skinning**, and **zero required pre-published Animation asset IDs** (while staying compatible with `AnimationController` tracks when desired).

---

## 1. Server / Client Split (Zero Lag, Zero Tipping)

- **Server (`AIController` Script):**
  - Keep the skinned `MeshPart` (`Body`) `Anchored = true`, `CanCollide = false`, `CanQuery = true`, `PrimaryPart = Body`.
  - Add an inner solid core `Part` (`BodySolidCore`, `CanCollide = true`, `CanQuery = false`, `Transparency = 1`) so players cannot ghost through the center of large enemies, plus separate anatomical `Hurtboxes` (`CanCollide = false`, `CanQuery = true`, `DamageMult` and `PartLabel` attributes for weakpoints).
  - Step world position and heading smoothly in `RunService.Heartbeat` via `model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, yaw, 0))`.
  - Replicate compact state scalars as **Attributes on the Boss `Model`** (zero RemoteEvent per-frame spam):
    - `BossState` (`"Idle" | "Patrol" | "Roar" | "Chase" | "<Attack>" | "Stagger" | "Defeated"`)
    - `StateStartTime` (`workspace:GetServerTimeNow()` — locks client 5-phase strike timing identically to server hitboxes!)
    - `StateDuration`, `MoveSpeed`, `TurnRate`, `LookYaw`, `AttackDir`, `LastHitTime`, `LastHitYaw`, `BossHP`, `BossMaxHP`.
  - Fire a single `RemoteEvent` only on discrete moments (`"Roar"`, `"SlamImpact"`, `"BossHit"`, `"BossStagger"`) for VFX rings, bursts, damage popups, and camera shake.

- **Client (`BoneAnimator` LocalScript):**
  - Runs in `RunService.PreSimulation`, computes target `CFrame` for every `Bone`, and smoothly blends with exponential smoothing (`alpha = 1 - math.exp(-dt * blendRate)`), writing `bone.Transform`.

---

## 2. Mandatory First Step: Inspect Imported `Bone` Local Axes

Blender-exported GLB bones preserve each bone's head→tail orientation (`UpVector = bone direction`, `RightVector = local +X`). **Never guess rotation signs!** Print `TransformedWorldCFrame` vectors (`RightVector`, `UpVector`, `LookVector`) for every `Bone` once in Edit mode and test a single pose before authoring all states:
- In a standard `-Z`-forward quadruped rig (`autorig_quadruped.py`), every bone's `RightVector ≈ (+1, 0, 0)`, so:
  - `CFrame.Angles(+rx, 0, 0)` pitches spine/neck/head **UP** and swings legs **FORWARD**.
  - `CFrame.Angles(0, 0, +rz)` produces clean horizontal **YAW** on spine, neck, head, and tail segments.
  - **Root Translation Rule (CRITICAL):** Because the `Root` bone's local axes are tilted along its bone vector, ALWAYS convert body-space vertical/forward offsets into `Root`'s local frame:
    ```luau
    local function rootLocalOffset(x: number, y: number, z: number): Vector3
        return rootBone.CFrame:VectorToObjectSpace(Vector3.new(x, y, z))
    end
    ```

---

## 3. Making Creatures Feel Alive & Weighty

1. **Counter-Rotate Planted Limbs on Rear-Up:** When pitching `Root` upward (`+18° to +22°`) for a Roar or Ground Slam anticipation, counter-rotate the hind upper legs by `-RootPitch * 0.9` so the back feet stay planted firmly on the ground while the chest heaves skyward.
2. **Diagonal Quadruped Gait & Speed Blending:** Pair `Front_L + Back_R` (`phi`) opposite `Front_R + Back_L` (`phi + pi`). Bend lower knees (`FrontLower` / `BackLower`) primarily during the lifted swing (`max(0, cos(phi))`) so feet visibly clear the ground, and scale `gaitPhase` rate smoothly from `MoveSpeed` (Walk → Trot → Bounding Gallop).
3. **Spine Turn-Banking & Live Head Tracking:** Feed `TurnRate` into `Spine_1/2` and `Tail_1/2/3` yaw so the creature curves organically into turns instead of rotating like a rigid statue; feed `LookYaw` into `Neck` (45%) + `Head` (45%) so it locks eyes on the player.
4. **Overlapping Multi-Segment Tail / Wing / Cloak Wave:** Offset each child segment's sine phase by `0.6–0.75 rad` (`Tail_1(t)` → `Tail_2(t - 0.7)` → `Tail_3(t - 1.4)`) so mass trails naturally with whip inertia.
5. **Additive Hit-Flinch + Threshold Stagger:** Apply a short `0.25–0.30s` additive bone flinch spring on every incoming hit (`LastHitTime`) so attacks always feel physically connected without unfair stunlock, and trigger a full dramatic `Stagger` opening when cumulative stagger damage crosses a threshold.
6. **Bone-Parented VFX:** `PointLight`, `ParticleEmitter`, and `Trail` `Attachment`s parented directly under `Bone` instances (`Spine_2`, `Head`, `FrontPaw_L/R`, `Tail_2/Tail_3`) automatically track GPU-skinned bone motion on the client!

---

## 4. Complete Verified Reference Examples
- Client 20-Bone Animator + VFX + Boss HUD: [golden_master_boss_bone_animator.luau](../examples/golden_master_boss_bone_animator.luau)
- Server Kinematic Boss AI + Positional Attack Selection: [golden_master_boss_ai_controller.luau](../examples/golden_master_boss_ai_controller.luau)
