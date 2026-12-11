# Heavy Combat Animation Principles (Monster Hunter World / Dauntless)

What separates "weighty, visceral hunting combat" from "floaty, dry Roblox swinging."

---

## 1. Timing Blueprint by Weapon Weight Class

| Class | Examples | Total Clip | Anticipation (Wind-up) | Strike (Active) | Follow-Through | Recovery | Runtime Hitstop (on hit) |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Light / Agile** | Dual Blades, Dagger | `0.45 – 0.60s` | `0.12 – 0.16s` | `0.06 – 0.08s` | `0.10 – 0.14s` | `0.15 – 0.22s` | `0.03 – 0.04s` |
| **Medium** | Longsword, Sword & Shield, Spear | `0.75 – 0.95s` | `0.24 – 0.32s` | `0.08 – 0.10s` | `0.16 – 0.22s` | `0.25 – 0.32s` | `0.05 – 0.07s` |
| **Heavy** | Greatsword Light, Battleaxe | `1.15 – 1.45s` | `0.45 – 0.58s` | `0.08 – 0.12s` | `0.22 – 0.30s` | `0.38 – 0.48s` | `0.08 – 0.10s` |
| **Colossal / Charged** | True Charged Slash, Hammer Slam | `1.65 – 2.20s` | `0.70 – 0.95s` (hold + tremble) | `0.10 – 0.14s` | `0.30 – 0.40s` (ground slam) | `0.50 – 0.70s` (heave weapon up) | `0.11 – 0.15s` |
| **Giant Monster Sweep** | Behemoth Tail Whip / Claw Slam | `1.80 – 2.80s` | `0.75 – 1.30s` (clear telegraph!) | `0.18 – 0.28s` | `0.35 – 0.50s` | `0.50 – 0.75s` | `0.06s` (on player block/hit) |

> **Golden Rule of Weight:** You communicate heaviness NOT by making the *swing* slow, but by making the **Anticipation and Recovery slow & strained** while the **Strike snap stays fast and violent**!

---

## 2. Full-Body Posing Checklist (Anti-Stiffness Rules)

Never animate an attack with only `RightShoulder` + `RightElbow`. Every key pose must coordinate:
- **Center of Gravity (`Root` / `LowerTorso`):**
  - *Wind-up:* Drop `Root` slightly (`-0.2` to `-0.4` studs) and shift back; coil hips (`±20° to 35°` Y-rotation).
  - *Strike:* Lunge forward (`+0.4` to `+0.8` studs), whip hips *before* shoulders (*lead-and-follow*).
  - *Follow-Through:* Sink into the front knee (`LeftKnee`/`RightKnee` bend) to absorb momentum.
- **Spine Twist (`Waist` / `UpperTorso`):**
  - Counter-rotate shoulders `25°–45°` away during wind-up, then snap `30°–50°` through on strike.
  - Pitch forward `15°–25°` on overhead slams; lean back `-10° to -18°` when heaving a giant blade onto the shoulder.
- **Off-Hand Counterbalance (`LeftShoulder`/`LeftElbow`):**
  - On one-handed attacks, throw the off-hand back/out to counterbalance torso torque.
  - On two-handed greatswords/hammers, keep both hands anchored along the hilt arc so shoulders crunch forward under weight.
- **Head Lock (`Neck`):**
  - Counter-rotate the head so the Hunter's eyes stay locked forward on the monster throughout torso twist.

---

## 3. Easing Curves Cheat Sheet

| Phase | Recommended `EasingStyle` | `EasingDirection` | Why |
| :--- | :--- | :--- | :--- |
| **Wind-up (Load)** | `Cubic` or `Sine` | `Out` (slows into apex hold) | Builds tension; player reads the peak of the load |
| **Strike (Swing)** | `Expo` or `Quint` | `In` → sharp stop (or `Out` snap) | Accelerates brutally into the impact frame |
| **Follow-Through** | `Cubic` or `Back` | `Out` | Carries inertia past target with subtle spring settle |
| **Recovery** | `Quad` or `Sine` | `InOut` | Smooth heave back into combat stance |
| **Stagger / Flinch** | `Back` or `Quint` | `Out` | Immediate jolt away from hit vector, slow regain of balance |

---

## 4. Combat Stance, Weapon Idle & Spring-Damper Weapon Weight (Golden Master Spec)

Weight begins **before the first swing** — the moment the hunter draws the weapon:

### A. Archetype Combat Stances (Never Default Stiff R15!)
| Weapon Archetype | Combat Stance Silhouette | Grip & Off-Hand | Movement Carry Feel |
| :--- | :--- | :--- | :--- |
| **Colossal Greatsword** | Wide planted knees, lowered `Root (-0.24)`, torso counter-leaning left (`+7°`), blade resting diagonally **over right shoulder**, head locked forward | Right hand on upper grip + Left hand locked via `IKControl` on `OffhandGrip` (`-0.68` below grip) | Reduced `WalkSpeed (~13.5)`, forward carry lean (`-8.5°`), rhythmic heavy shoulder rock |
| **War Hammer** | Low grounded crouch, head of hammer hanging low-right or braced across both hands | Two-handed wide spacing (`OffhandGrip` near shaft midpoint) | Heavy low pendulum sway |
| **Sword & Shield** | Squared compact guard, shield raised slightly forward-left, blade angled back-right | One-hand weapon + left-arm shield mount | Crisp compact bob |
| **Dual Blades** | Low agile predator crouch, elbows tucked wide, blades swept back (reverse or low forward) | Dual independent `RightGrip` + `LeftGrip` | High-cadence snappy lean |

### B. Alive Weapon Idle (Overlapping Heavy Breathing)
Use a slow composed breathing frequency (`ω = 1.65 rad/s` for Colossal weapons) with staggered phase lags so mass ripples from core to blade tip:
- `Root`: `py += sin(ωt) * 0.055` studs (weight settling into knees)
- `Waist`: `rx += sin(ωt - 0.45) * 2.3°` (chest heave lags hips)
- `RightShoulder`: `rx += sin(ωt - 0.90) * 2.6°` (shoulder lifts lazily after chest)
- `RightWrist`: `rx += sin(ωt - 1.35) * 3.2°` (massive blade tip lags last!)

### C. 2nd-Order Spring-Damper Weapon Sway & Follow-Through
Simulate real inertia when turning the camera or accelerating/braking:
- Inputs every `PreSimulation` frame: character yaw turn rate (`turnRate`) and local-space linear acceleration/deceleration (`accelLocal = hrp.CFrame:VectorToObjectSpace((vel - prevVel)/dt)`).
- Calibrated Colossal Spring Constants: **`stiffness = 46.0`**, **`damping = 7.2`** (under-damped enough for noticeable weighty lag + subtle Follow-Through overshoot when stopping from a sprint!).
- **Overlapping Action Distribution:**
  - `Waist` receives **`35%`** of spring sway (`pitch / yaw / roll`)
  - `RightShoulder` receives **`80%`**
  - `RightWrist` receives **`115%`** (amplified inertia at the weapon tip!)
- Scale sway down to `~35%` during committed Attack segments so strikes stay sharp and readable while preserving subtle weight.

---

## 5. Giant Monster Telegraphing Rules (Fair & Epic Bosses)

Players love *Monster Hunter* because massive attacks feel **fair, readable, and terrifying**:
1. **Silhouette Change:** During wind-up, dramatically change the monster's height or width (rear up high before a slam; curl sideways and lift tail high before a tail sweep; puff chest and draw head back before a beam/roar).
2. **Audio + VFX Pairing:** Trigger a distinctive inhale/growl (`AudioPlayer` → `AudioEmitter`) + eye/horn glow at `t = 0.1s` of wind-up, giving `0.7s+` reaction window for dodge rolls.
3. **Committed Recovery Window:** Every massive monster attack must end with `0.8–1.5s` of vulnerable recovery (claw stuck in ground, panting, regaining footing) so Hunters have clear punish openings!
