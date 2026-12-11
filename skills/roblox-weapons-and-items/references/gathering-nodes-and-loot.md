# Interactive World Objects, Gathering Nodes & Loot Architecture

Designing world interactables (ores, crystals, herbs, supply crates, treasure chests, sci-fi terminals, boss drops) that players can spot naturally across any stylized map — without cluttering the screen with floating UI icons.

---

## 1. Interactive Object Archetypes & Visual Language

| Object Type | Target Scale (Studs) | Stylized Shape Language | Diegetic Cue (Spottable at 60–80 Studs) | Depleted / Opened State |
| :--- | :--- | :--- | :--- | :--- |
| **Ore Vein** | `4.0 × 3.8 × 4.0` | Chunky dark rock mound pierced by 3–5 angled metallic ore shards | Metallic glint + tiny intermittent spark flecks | Rock base stays; ore shards hide/shrink |
| **Crystal / Energy Cluster** | `4.5 × 5.5 × 4.5` | 3–4 asymmetric faceted prisms tilted outward (Rule of Three) | Translucent shell + emissive inner core + soft `PointLight` (`Range=12–16`) + slow rising motes | Base rock stays; glowing prisms hide |
| **Herb / Flora Patch** | `3.5 × 2.6 × 3.5` | Bold oversized stylized broad leaves (4–6 blades) with vibrant blossom/berry center | Clean color pop against terrain + subtle floating pollen specks | Small stem nub remains |
| **Chest / Supply Crate / Terminal** | `3.5 × 3.0 × 4.5` | Bold beveled lid/trim, metallic clasps or emissive status strip | Warm lantern glow or status indicator light | Lid swung open / screen dimmed |
| **Dropped Loot / Boss Breakable** | `2.5 – 5.0` | Distinct thematic silhouette (broken horn, energy core, relic, coin satchel) | Soft vertical light wisp + subtle ground ring | Fades out cleanly on pickup |

---

## 2. Node Instance Structure

```text
Node_AetherCrystal (Model)           -- Attributes: ResourceId, MaxCharges=3, RespawnSeconds=90, GatherTool="Any"
├── Base (Part / MeshPart)           -- PrimaryPart | Anchored=true | CanCollide=true | Stays visible when depleted
├── Harvestable (Folder)             -- All visible crystal/ore/herb parts toggled off when depleted
│   ├── Shard_1 ...
│   └── Core_1 ...
├── PromptAnchor (Part)              -- Invisible centered part holding ProximityPrompt & AudioEmitter
│   ├── GatherPrompt (ProximityPrompt)
│   ├── CueVfx (ParticleEmitter)     -- Disabled when depleted
│   ├── GatherEmitter (AudioEmitter) -- Connected via Wire to AudioPlayer for 3D gather chime/crunch
│   └── AudioWire (Wire)
```

---

## 3. Interaction & Audio Polish (Modern Roblox APIs)

- **Audio:** Use the modern **Audio API** (`AudioPlayer` → `Wire` → `AudioEmitter`, with `SoundService.DefaultListenerLocation = Enum.ListenerLocation.Camera` or `Character`) instead of legacy `Sound` objects so gathering chimes and pickaxe impacts benefit from 3D attenuation and acoustics.
- **ProximityPrompt Tuning:**
  - `HoldDuration = 0.45 – 0.8s` (quick enough to grab mid-hunt without feeling tedious!)
  - `MaxActivationDistance = 9`
  - `RequiresLineOfSight = false` (prevents annoying angle blockers on uneven cliffs)
  - Respect `UserInputService.PreferredInput` for custom prompt HUD icons.
- **Juice on Gather:** Play a short crouch/swing gather animation (`Action` priority), burst 8–12 matching colored fragments from `PromptAnchor`, flash a brief scale squash-and-stretch on `Harvestable`, and play an ascending pitch chime on consecutive charges (`1/3`, `2/3`, `3/3`).
