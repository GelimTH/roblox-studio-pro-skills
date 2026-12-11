-- Reusable Stylized PBR Lighting Preset Applier for Roblox Studio (Edit mode via execute_luau)
-- Set PRESET to:
--   "DauntlessTwilightAether" | "ShatteredIslesDay" | "GoldenHourHunt" | "NightBossArena"
--   "CozyPastelMorning" | "CyberNeonNoir" | "HauntedFogDusk"

local PRESET = "DauntlessTwilightAether"

local Lighting = game:GetService("Lighting")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local PRESETS = {
	DauntlessTwilightAether = {
		Lighting = {
			ClockTime = 17.55, GeographicLatitude = 28, Brightness = 2.45,
			GlobalShadows = true, ShadowSoftness = 0.32,
			Ambient = Color3.fromRGB(84, 96, 152), OutdoorAmbient = Color3.fromRGB(118, 134, 192),
			ColorShift_Top = Color3.fromRGB(255, 212, 174), ColorShift_Bottom = Color3.fromRGB(86, 118, 176),
			EnvironmentDiffuseScale = 0.72, EnvironmentSpecularScale = 0.78, ExposureCompensation = 0.08,
		},
		Atmosphere = {
			Density = 0.33, Offset = 0.22,
			Color = Color3.fromRGB(146, 186, 238), Decay = Color3.fromRGB(134, 96, 174),
			Glare = 0.42, Haze = 2.1,
		},
		ColorCorrection = { Enabled = true, Brightness = 0.02, Contrast = 0.13, Saturation = 0.14, TintColor = Color3.fromRGB(250, 245, 255) },
		Bloom = { Enabled = true, Intensity = 0.46, Size = 28, Threshold = 1.38 },
		SunRays = { Enabled = true, Intensity = 0.12, Spread = 0.78 },
		Sky = { CelestialBodiesShown = true, SunAngularSize = 20, StarCount = 2200 },
	},
	ShatteredIslesDay = {
		Lighting = {
			ClockTime = 10.4, GeographicLatitude = 34, Brightness = 2.6,
			GlobalShadows = true, ShadowSoftness = 0.22,
			Ambient = Color3.fromRGB(78, 96, 134), OutdoorAmbient = Color3.fromRGB(118, 140, 180),
			ColorShift_Top = Color3.fromRGB(255, 238, 210), ColorShift_Bottom = Color3.fromRGB(90, 118, 158),
			EnvironmentDiffuseScale = 0.65, EnvironmentSpecularScale = 0.80, ExposureCompensation = 0.05,
		},
		Atmosphere = {
			Density = 0.28, Offset = 0.22,
			Color = Color3.fromRGB(168, 212, 246), Decay = Color3.fromRGB(104, 128, 182),
			Glare = 0.22, Haze = 1.5,
		},
		ColorCorrection = { Enabled = true, Brightness = 0.01, Contrast = 0.11, Saturation = 0.08, TintColor = Color3.fromRGB(255, 250, 244) },
		Bloom = { Enabled = true, Intensity = 0.34, Size = 24, Threshold = 1.55 },
		SunRays = { Enabled = true, Intensity = 0.08, Spread = 0.68 },
		Sky = { CelestialBodiesShown = true, SunAngularSize = 14, StarCount = 1200 },
	},
	GoldenHourHunt = {
		Lighting = {
			ClockTime = 16.9, GeographicLatitude = 26, Brightness = 2.75,
			GlobalShadows = true, ShadowSoftness = 0.20,
			Ambient = Color3.fromRGB(88, 74, 118), OutdoorAmbient = Color3.fromRGB(132, 104, 144),
			ColorShift_Top = Color3.fromRGB(255, 202, 148), ColorShift_Bottom = Color3.fromRGB(98, 82, 130),
			EnvironmentDiffuseScale = 0.58, EnvironmentSpecularScale = 0.85, ExposureCompensation = 0.02,
		},
		Atmosphere = {
			Density = 0.32, Offset = 0.18,
			Color = Color3.fromRGB(238, 184, 144), Decay = Color3.fromRGB(128, 86, 136),
			Glare = 0.38, Haze = 1.95,
		},
		ColorCorrection = { Enabled = true, Brightness = 0.01, Contrast = 0.14, Saturation = 0.12, TintColor = Color3.fromRGB(255, 246, 236) },
		Bloom = { Enabled = true, Intensity = 0.40, Size = 26, Threshold = 1.45 },
		SunRays = { Enabled = true, Intensity = 0.11, Spread = 0.74 },
		Sky = { CelestialBodiesShown = true, SunAngularSize = 18, StarCount = 1500 },
	},
	NightBossArena = {
		Lighting = {
			ClockTime = 19.4, GeographicLatitude = 30, Brightness = 1.6,
			GlobalShadows = true, ShadowSoftness = 0.25,
			Ambient = Color3.fromRGB(68, 76, 118), OutdoorAmbient = Color3.fromRGB(98, 108, 158),
			ColorShift_Top = Color3.fromRGB(170, 205, 255), ColorShift_Bottom = Color3.fromRGB(52, 56, 88),
			EnvironmentDiffuseScale = 0.50, EnvironmentSpecularScale = 0.85, ExposureCompensation = 0.05,
		},
		Atmosphere = {
			Density = 0.31, Offset = 0.16,
			Color = Color3.fromRGB(88, 96, 148), Decay = Color3.fromRGB(44, 38, 76),
			Glare = 0.10, Haze = 1.7,
		},
		ColorCorrection = { Enabled = true, Brightness = 0.02, Contrast = 0.14, Saturation = 0.04, TintColor = Color3.fromRGB(244, 246, 255) },
		Bloom = { Enabled = true, Intensity = 0.42, Size = 22, Threshold = 1.55 },
		SunRays = { Enabled = false, Intensity = 0.0, Spread = 0.5 },
		Sky = { CelestialBodiesShown = true, SunAngularSize = 8, StarCount = 2600 },
	},
	CozyPastelMorning = {
		Lighting = {
			ClockTime = 8.6, GeographicLatitude = 36, Brightness = 2.35,
			GlobalShadows = true, ShadowSoftness = 0.38,
			Ambient = Color3.fromRGB(112, 122, 156), OutdoorAmbient = Color3.fromRGB(154, 168, 202),
			ColorShift_Top = Color3.fromRGB(255, 242, 224), ColorShift_Bottom = Color3.fromRGB(128, 144, 184),
			EnvironmentDiffuseScale = 0.78, EnvironmentSpecularScale = 0.65, ExposureCompensation = 0.08,
		},
		Atmosphere = {
			Density = 0.24, Offset = 0.25,
			Color = Color3.fromRGB(204, 226, 250), Decay = Color3.fromRGB(166, 160, 204),
			Glare = 0.18, Haze = 1.3,
		},
		ColorCorrection = { Enabled = true, Brightness = 0.03, Contrast = 0.07, Saturation = 0.10, TintColor = Color3.fromRGB(255, 250, 246) },
		Bloom = { Enabled = true, Intensity = 0.30, Size = 26, Threshold = 1.50 },
		SunRays = { Enabled = true, Intensity = 0.07, Spread = 0.70 },
		Sky = { CelestialBodiesShown = true, SunAngularSize = 16, StarCount = 900 },
	},
	CyberNeonNoir = {
		Lighting = {
			ClockTime = 21.8, GeographicLatitude = 32, Brightness = 1.15,
			GlobalShadows = true, ShadowSoftness = 0.20,
			Ambient = Color3.fromRGB(46, 56, 94), OutdoorAmbient = Color3.fromRGB(68, 86, 134),
			ColorShift_Top = Color3.fromRGB(120, 210, 255), ColorShift_Bottom = Color3.fromRGB(78, 42, 114),
			EnvironmentDiffuseScale = 0.52, EnvironmentSpecularScale = 0.95, ExposureCompensation = 0.04,
		},
		Atmosphere = {
			Density = 0.36, Offset = 0.12,
			Color = Color3.fromRGB(58, 82, 132), Decay = Color3.fromRGB(36, 22, 62),
			Glare = 0.15, Haze = 2.2,
		},
		ColorCorrection = { Enabled = true, Brightness = 0.0, Contrast = 0.18, Saturation = 0.16, TintColor = Color3.fromRGB(238, 244, 255) },
		Bloom = { Enabled = true, Intensity = 0.62, Size = 28, Threshold = 1.28 },
		SunRays = { Enabled = false, Intensity = 0.0, Spread = 0.5 },
		Sky = { CelestialBodiesShown = true, SunAngularSize = 6, StarCount = 2400 },
	},
	HauntedFogDusk = {
		Lighting = {
			ClockTime = 18.7, GeographicLatitude = 44, Brightness = 1.25,
			GlobalShadows = true, ShadowSoftness = 0.35,
			Ambient = Color3.fromRGB(52, 64, 72), OutdoorAmbient = Color3.fromRGB(74, 92, 100),
			ColorShift_Top = Color3.fromRGB(182, 206, 214), ColorShift_Bottom = Color3.fromRGB(38, 46, 54),
			EnvironmentDiffuseScale = 0.48, EnvironmentSpecularScale = 0.68, ExposureCompensation = -0.04,
		},
		Atmosphere = {
			Density = 0.48, Offset = 0.08,
			Color = Color3.fromRGB(104, 126, 132), Decay = Color3.fromRGB(46, 56, 66),
			Glare = 0.08, Haze = 3.2,
		},
		ColorCorrection = { Enabled = true, Brightness = -0.02, Contrast = 0.15, Saturation = -0.18, TintColor = Color3.fromRGB(234, 246, 244) },
		Bloom = { Enabled = true, Intensity = 0.32, Size = 22, Threshold = 1.50 },
		SunRays = { Enabled = false, Intensity = 0.0, Spread = 0.5 },
		Sky = { CelestialBodiesShown = true, SunAngularSize = 10, StarCount = 1800 },
	},
}

local cfg = assert(PRESETS[PRESET], "Unknown preset: " .. tostring(PRESET))

for prop, val in pairs(cfg.Lighting) do
	(Lighting :: any)[prop] = val
end

local function ensureEffect(className: string, name: string, props: { [string]: any })
	for _, child in ipairs(Lighting:GetChildren()) do
		if child.ClassName == className and child.Name ~= name then
			child:Destroy()
		end
	end
	local inst = Lighting:FindFirstChild(name)
	if not inst or inst.ClassName ~= className then
		if inst then inst:Destroy() end
		inst = Instance.new(className)
		inst.Name = name
		inst.Parent = Lighting
	end
	for prop, val in pairs(props) do
		(inst :: any)[prop] = val
	end
end

ensureEffect("Atmosphere", "Stylized_Atmosphere", cfg.Atmosphere)
ensureEffect("ColorCorrectionEffect", "Stylized_Grade", cfg.ColorCorrection)
ensureEffect("BloomEffect", "Stylized_Bloom", cfg.Bloom)
ensureEffect("SunRaysEffect", "Stylized_SunRays", cfg.SunRays)
ensureEffect("Sky", "Stylized_Sky", cfg.Sky)

ChangeHistoryService:SetWaypoint("Apply Stylized PBR Lighting: " .. PRESET)
return "Applied Stylized PBR Lighting preset: " .. PRESET
