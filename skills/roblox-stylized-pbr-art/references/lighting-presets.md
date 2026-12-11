# Stylized PBR Lighting & Atmosphere Presets (Multi-Genre)

All presets assume modern Future/unified lighting (`GlobalShadows = true`, calibrated `EnvironmentDiffuseScale` and `EnvironmentSpecularScale`) and replace conflicting old `Lighting` post-processing children cleanly. Pick the preset closest to the game's genre, then adjust hues to fit the project's palette.

---

## 1. Stylized Fantasy Twilight (`DauntlessTwilightAether`)
*Reference Golden Master (`../resources/golden_master_dauntless_v3_wide.jpg`).*
Dreamy 3D-watercolor atmosphere: warm coral-peach twilight sunlight contrasting luminous indigo-teal shadows, violet-lavender horizon decay, and soft magical bloom. Ideal for fantasy RPGs, floating islands, and stylized adventures.
- `ClockTime = 17.55`, `GeographicLatitude = 28`, `Brightness = 2.45`, `ShadowSoftness = 0.32`
- `Ambient = RGB(84, 96, 152)`, `OutdoorAmbient = RGB(118, 134, 192)`
- `ColorShift_Top = RGB(255, 212, 174)`, `ColorShift_Bottom = RGB(86, 118, 176)`
- `EnvironmentDiffuseScale = 0.72`, `EnvironmentSpecularScale = 0.78`, `ExposureCompensation = 0.08`
- **Atmosphere:** `Density = 0.33`, `Offset = 0.22`, `Color = RGB(146, 186, 238)`, `Decay = RGB(134, 96, 174)`, `Glare = 0.42`, `Haze = 2.1`
- **ColorCorrection:** `Brightness = 0.02`, `Contrast = 0.13`, `Saturation = 0.14`, `TintColor = RGB(250, 245, 255)`
- **Bloom:** `Intensity = 0.46`, `Size = 28`, `Threshold = 1.38` | **SunRays:** `Intensity = 0.12`, `Spread = 0.78`

---

## 2. Vibrant Stylized Daylight (`ShatteredIslesDay`)
Bright open-world daylight kept crisp and painterly with cool cerulean shadow fill and airy sky haze. Ideal for anime action games, open-world RPGs, pirate islands, and adventure hubs.
- `ClockTime = 10.4`, `GeographicLatitude = 34`, `Brightness = 2.6`, `ShadowSoftness = 0.22`
- `Ambient = RGB(78, 96, 134)`, `OutdoorAmbient = RGB(118, 140, 180)`
- `ColorShift_Top = RGB(255, 238, 210)`, `ColorShift_Bottom = RGB(90, 118, 158)`
- `EnvironmentDiffuseScale = 0.65`, `EnvironmentSpecularScale = 0.80`, `ExposureCompensation = 0.05`
- **Atmosphere:** `Density = 0.28`, `Offset = 0.22`, `Color = RGB(168, 212, 246)`, `Decay = RGB(104, 128, 182)`, `Glare = 0.22`, `Haze = 1.5`
- **ColorCorrection:** `Brightness = 0.01`, `Contrast = 0.11`, `Saturation = 0.08`, `TintColor = RGB(255, 250, 244)`
- **Bloom:** `Intensity = 0.34`, `Size = 24`, `Threshold = 1.55` | **SunRays:** `Intensity = 0.08`, `Spread = 0.68`

---

## 3. Warm Golden-Hour Drama (`GoldenHourHunt`)
Warm amber sunset contrasting violet shadows — ideal for canyons, savannas, pirate coves, westerns, or dramatic boss arenas.
- `ClockTime = 16.9`, `GeographicLatitude = 26`, `Brightness = 2.75`, `ShadowSoftness = 0.20`
- `Ambient = RGB(88, 74, 118)`, `OutdoorAmbient = RGB(132, 104, 144)`
- `ColorShift_Top = RGB(255, 202, 148)`, `ColorShift_Bottom = RGB(98, 82, 130)`
- `EnvironmentDiffuseScale = 0.58`, `EnvironmentSpecularScale = 0.85`, `ExposureCompensation = 0.02`
- **Atmosphere:** `Density = 0.32`, `Offset = 0.18`, `Color = RGB(238, 184, 144)`, `Decay = RGB(128, 86, 136)`, `Glare = 0.38`, `Haze = 1.95`
- **ColorCorrection:** `Brightness = 0.01`, `Contrast = 0.14`, `Saturation = 0.12`, `TintColor = RGB(255, 246, 236)`
- **Bloom:** `Intensity = 0.40`, `Size = 26`, `Threshold = 1.45` | **SunRays:** `Intensity = 0.11`, `Spread = 0.74`

---

## 4. Luminous Night Arena (`NightBossArena`)
Readable stylized night with cool indigo ambient fill instead of pitch-black shadows. Pair with a 3-point stage rig (warm key, cool fill, crisp rim light) for arenas or dungeons.
- `ClockTime = 19.4`, `GeographicLatitude = 30`, `Brightness = 1.6`, `ShadowSoftness = 0.25`
- `Ambient = RGB(68, 76, 118)`, `OutdoorAmbient = RGB(98, 108, 158)`
- `ColorShift_Top = RGB(170, 205, 255)`, `ColorShift_Bottom = RGB(52, 56, 88)`
- **Atmosphere:** `Density = 0.31`, `Offset = 0.16`, `Color = RGB(88, 96, 148)`, `Decay = RGB(44, 38, 76)`, `Glare = 0.10`, `Haze = 1.7`
- **Bloom:** `Intensity = 0.42`, `Size = 22`, `Threshold = 1.55`

---

## 5. Cozy Pastel Morning (`CozyPastelMorning`)
Soft, inviting warm-morning palette for tycoons, simulators, town hubs, cozy crafting/farming games, and lighthearted RPGs.
- `ClockTime = 8.6`, `GeographicLatitude = 36`, `Brightness = 2.35`, `ShadowSoftness = 0.38`
- `Ambient = RGB(112, 122, 156)`, `OutdoorAmbient = RGB(154, 168, 202)`
- `ColorShift_Top = RGB(255, 242, 224)`, `ColorShift_Bottom = RGB(128, 144, 184)`
- `EnvironmentDiffuseScale = 0.78`, `EnvironmentSpecularScale = 0.65`, `ExposureCompensation = 0.08`
- **Atmosphere:** `Density = 0.24`, `Offset = 0.25`, `Color = RGB(204, 226, 250)`, `Decay = RGB(166, 160, 204)`, `Glare = 0.18`, `Haze = 1.3`
- **ColorCorrection:** `Brightness = 0.03`, `Contrast = 0.07`, `Saturation = 0.10`, `TintColor = RGB(255, 250, 246)`
- **Bloom:** `Intensity = 0.30`, `Size = 26`, `Threshold = 1.50`

---

## 6. Cyber Neon Noir (`CyberNeonNoir`)
Deep blue-violet urban night engineered so emissive signage, holograms, and wet satin metal panels pop cleanly without turning the street unreadable.
- `ClockTime = 21.8`, `GeographicLatitude = 32`, `Brightness = 1.15`, `ShadowSoftness = 0.20`
- `Ambient = RGB(46, 56, 94)`, `OutdoorAmbient = RGB(68, 86, 134)`
- `ColorShift_Top = RGB(120, 210, 255)`, `ColorShift_Bottom = RGB(78, 42, 114)`
- `EnvironmentDiffuseScale = 0.52`, `EnvironmentSpecularScale = 0.95`, `ExposureCompensation = 0.04`
- **Atmosphere:** `Density = 0.36`, `Offset = 0.12`, `Color = RGB(58, 82, 132)`, `Decay = RGB(36, 22, 62)`, `Glare = 0.15`, `Haze = 2.2`
- **ColorCorrection:** `Brightness = 0.0`, `Contrast = 0.18`, `Saturation = 0.16`, `TintColor = RGB(238, 244, 255)`
- **Bloom:** `Intensity = 0.62`, `Size = 28`, `Threshold = 1.28`

---

## 7. Haunted Fog Dusk (`HauntedFogDusk`)
Atmospheric horror/survival twilight using muted teal-sage mist and cool moonlight silhouettes — spooky without blind black screen crush.
- `ClockTime = 18.7`, `GeographicLatitude = 44`, `Brightness = 1.25`, `ShadowSoftness = 0.35`
- `Ambient = RGB(52, 64, 72)`, `OutdoorAmbient = RGB(74, 92, 100)`
- `ColorShift_Top = RGB(182, 206, 214)`, `ColorShift_Bottom = RGB(38, 46, 54)`
- `EnvironmentDiffuseScale = 0.48`, `EnvironmentSpecularScale = 0.68`, `ExposureCompensation = -0.04`
- **Atmosphere:** `Density = 0.48`, `Offset = 0.08`, `Color = RGB(104, 126, 132)`, `Decay = RGB(46, 56, 66)`, `Glare = 0.08`, `Haze = 3.2`
- **ColorCorrection:** `Brightness = -0.02`, `Contrast = 0.15`, `Saturation = -0.18`, `TintColor = RGB(234, 246, 244)`
- **Bloom:** `Intensity = 0.32`, `Size = 22`, `Threshold = 1.50`
