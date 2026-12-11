--!strict
-- GOLDEN MASTER ProceduralModel Generator: Dauntless Aether Ruin Archway
-- Verified in Roblox Studio (Size=22x18x6.5, 30 Parts, GenerationError="", PASS 0 structural issues).
-- Visual target: ../resources/golden_master_archway_vista.jpg
-- Usage:
--   1. Place this ModuleScript in ReplicatedStorage (e.g. ProceduralGenerators.AetherRuinArchwayGenerator)
--   2. Insert a ProceduralModel, set Size = Vector3.new(22, 18, 6.5), Generator = this ModuleScript
--   3. Resize or tweak Attributes live in Studio Properties — it rebuilds automatically!

local ArchGenerator = {}

ArchGenerator.Attributes = {
	PillarLeanDeg = 6,
	PillarThicknessRatio = 0.16,
	RubbleCount = 6,
	AetherColor = Color3.fromRGB(76, 236, 255),
	HasTimberCrossbeam = true,
	HasMetalClasps = true,
	Seed = 42,
}

type Params = {
	Size: Vector3,
	Attributes: typeof(ArchGenerator.Attributes),
	Pause: (self: any) -> (),
}

local function makePart(container: Instance, props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		(p :: any)[k] = v
	end
	p.Parent = container
	return p
end

local function makeWedge(container: Instance, props: { [string]: any }): WedgePart
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		(w :: any)[k] = v
	end
	w.Parent = container
	return w
end

function ArchGenerator.OnGenerate(params: Params, targetContainer: GeneratedFolder)
	local sz = params.Size
	local attr = params.Attributes

	local W = math.max(10, sz.X)
	local H = math.max(8, sz.Y)
	local D = math.max(3, sz.Z)

	local halfW = W * 0.5
	local halfH = H * 0.5
	local baseY = -halfH

	local leanDeg = math.clamp(attr.PillarLeanDeg or 6, 0, 14)
	local thick = math.clamp(W * (attr.PillarThicknessRatio or 0.16), 1.8, W * 0.30)
	local depth = math.min(D * 0.78, thick * 1.15)
	local spanHalf = halfW - thick * 0.65
	local pillarH = H * 0.72
	local aetherCol = attr.AetherColor or Color3.fromRGB(76, 236, 255)
	local rng = Random.new(attr.Seed or 42)

	local rockCol = Color3.fromRGB(242, 238, 232)
	local rockShade = Color3.fromRGB(224, 220, 214)
	local woodCol = Color3.fromRGB(246, 240, 232)
	local steelCol = Color3.fromRGB(238, 244, 252)

	-- Build Left (-1) and Right (+1) Stylized Leaning Ruin Pillars
	for _, side in ipairs({ -1, 1 }) do
		params:Pause()
		local xBase = side * spanHalf
		local leanRad = math.rad(side * leanDeg)

		-- Stepped outward-flaring plinth (2 chunky tiers, sunk -0.15 studs for grounding)
		makePart(targetContainer, {
			Name = (side < 0 and "Left" or "Right") .. "_PlinthLower",
			Size = Vector3.new(thick * 1.48, H * 0.10, depth * 1.42),
			CFrame = CFrame.new(xBase, baseY + H * 0.05 - 0.15, 0),
			Material = Enum.Material.Rock,
			MaterialVariant = "Dauntless_CliffRock",
			Color = rockShade,
		})
		makePart(targetContainer, {
			Name = (side < 0 and "Left" or "Right") .. "_PlinthUpper",
			Size = Vector3.new(thick * 1.24, H * 0.08, depth * 1.20),
			CFrame = CFrame.new(xBase, baseY + H * 0.13, 0),
			Material = Enum.Material.Rock,
			MaterialVariant = "Dauntless_CliffRock",
			Color = rockCol,
		})

		-- Lower + Upper tapered stone shaft segments leaning inward
		local shaftBottomY = baseY + H * 0.16
		local shaftMidCF = CFrame.new(xBase - side * (pillarH * 0.25 * math.sin(math.abs(leanRad))), shaftBottomY + pillarH * 0.5, 0)
			* CFrame.Angles(0, 0, leanRad)

		makePart(targetContainer, {
			Name = (side < 0 and "Left" or "Right") .. "_ShaftLower",
			Size = Vector3.new(thick, pillarH * 0.56, depth),
			CFrame = shaftMidCF * CFrame.new(0, -pillarH * 0.22, 0),
			Material = Enum.Material.Rock,
			MaterialVariant = "Dauntless_CliffRock",
			Color = rockCol,
		})
		makePart(targetContainer, {
			Name = (side < 0 and "Left" or "Right") .. "_ShaftUpper",
			Size = Vector3.new(thick * 0.88, pillarH * 0.48, depth * 0.90),
			CFrame = shaftMidCF * CFrame.new(0, pillarH * 0.26, 0),
			Material = Enum.Material.Rock,
			MaterialVariant = "Dauntless_CliffRock",
			Color = rockCol,
		})

		-- Forged Steel Mid-Collar Band (offset proud to prevent Z-fighting!)
		if attr.HasMetalClasps then
			makePart(targetContainer, {
				Name = (side < 0 and "Left" or "Right") .. "_SteelCollar",
				Size = Vector3.new(thick * 1.06, math.max(0.55, H * 0.045), depth * 1.06),
				CFrame = shaftMidCF * CFrame.new(0, 0.05, 0),
				Material = Enum.Material.Metal,
				MaterialVariant = "Dauntless_ForgedSteel",
				Color = steelCol,
			})
		end

		-- Flared Beveled Stone Capital + Inner Wedge Corbel
		local topX = xBase - side * (pillarH * 0.5 * math.sin(math.abs(leanRad)))
		local capY = shaftBottomY + pillarH
		makePart(targetContainer, {
			Name = (side < 0 and "Left" or "Right") .. "_Capital",
			Size = Vector3.new(thick * 1.32, H * 0.085, depth * 1.24),
			CFrame = CFrame.new(topX, capY, 0),
			Material = Enum.Material.Rock,
			MaterialVariant = "Dauntless_CliffRock",
			Color = rockShade,
		})

		local corbelW = thick * 0.72
		local corbelH = H * 0.14
		local corbelYaw = if side < 0 then math.rad(-90) else math.rad(90)
		makeWedge(targetContainer, {
			Name = (side < 0 and "Left" or "Right") .. "_Corbel",
			Size = Vector3.new(depth * 0.82, corbelH, corbelW),
			CFrame = CFrame.new(topX - side * (thick * 0.62), capY - corbelH * 0.65, 0)
				* CFrame.Angles(0, corbelYaw, math.rad(180)),
			Material = Enum.Material.Rock,
			MaterialVariant = "Dauntless_CliffRock",
			Color = rockShade,
		})
	end

	-- Arch Crown: Split Angled Stone Lintel + Carved Timber Crossbeam + Glowing Aether Keystone
	local lintelY = baseY + H * 0.88
	local innerSpan = spanHalf * 2
	local sideLintelW = innerSpan * 0.44

	for _, side in ipairs({ -1, 1 }) do
		params:Pause()
		local lx = side * (innerSpan * 0.27)
		makePart(targetContainer, {
			Name = (side < 0 and "Left" or "Right") .. "_LintelStone",
			Size = Vector3.new(sideLintelW, H * 0.13, depth * 1.16),
			CFrame = CFrame.new(lx, lintelY + H * 0.02, 0) * CFrame.Angles(0, 0, math.rad(-side * 7)),
			Material = Enum.Material.Rock,
			MaterialVariant = "Dauntless_CliffRock",
			Color = rockCol,
		})
		makeWedge(targetContainer, {
			Name = (side < 0 and "Left" or "Right") .. "_CrownBevel",
			Size = Vector3.new(depth * 0.92, H * 0.08, sideLintelW * 0.72),
			CFrame = CFrame.new(lx, lintelY + H * 0.105, 0)
				* CFrame.Angles(0, if side < 0 then math.rad(90) else math.rad(-90), 0),
			Material = Enum.Material.Rock,
			MaterialVariant = "Dauntless_CliffRock",
			Color = rockShade,
		})
	end

	if attr.HasTimberCrossbeam then
		makePart(targetContainer, {
			Name = "TimberCrossbeam",
			Size = Vector3.new(innerSpan * 0.96, H * 0.065, depth * 0.62),
			CFrame = CFrame.new(0, lintelY - H * 0.075, 0),
			Material = Enum.Material.Wood,
			MaterialVariant = "Dauntless_CarvedWood",
			Color = woodCol,
		})
		if attr.HasMetalClasps then
			for _, side in ipairs({ -1, 1 }) do
				makePart(targetContainer, {
					Name = (side < 0 and "Left" or "Right") .. "_BeamClasp",
					Size = Vector3.new(math.max(0.65, W * 0.04), H * 0.085, depth * 0.72),
					CFrame = CFrame.new(side * innerSpan * 0.34, lintelY - H * 0.075, 0),
					Material = Enum.Material.Metal,
					MaterialVariant = "Dauntless_ForgedSteel",
					Color = steelCol,
				})
			end
		end
	end

	-- Focal 10%: Forged-Steel Keystone Frame + Glowing Translucent Aether Core
	local keyY = lintelY + H * 0.05
	makePart(targetContainer, {
		Name = "KeystoneFrame",
		Size = Vector3.new(W * 0.14, H * 0.20, depth * 1.28),
		CFrame = CFrame.new(0, keyY, 0) * CFrame.Angles(0, 0, math.rad(45)),
		Material = Enum.Material.Metal,
		MaterialVariant = "Dauntless_ForgedSteel",
		Color = steelCol,
	})
	makePart(targetContainer, {
		Name = "AetherKeystoneShell",
		Size = Vector3.new(W * 0.085, H * 0.14, depth * 1.38),
		CFrame = CFrame.new(0, keyY, 0) * CFrame.Angles(0, 0, math.rad(45)),
		Material = Enum.Material.Glass,
		Transparency = 0.22,
		Color = aetherCol,
	})
	local core = makePart(targetContainer, {
		Name = "AetherKeystoneCore",
		Size = Vector3.new(W * 0.045, H * 0.09, depth * 1.42),
		CFrame = CFrame.new(0, keyY, 0) * CFrame.Angles(0, 0, math.rad(45)),
		Material = Enum.Material.Neon,
		Color = aetherCol:Lerp(Color3.new(1, 1, 1), 0.35),
	})
	local light = Instance.new("PointLight")
	light.Color = aetherCol
	light.Brightness = 2.0
	light.Range = math.max(18, H * 1.2)
	light.Shadows = true
	light.Parent = core

	-- Rule of Three Seeded Asymmetric Rubble Stones
	local rubbleCount = math.clamp(math.floor(attr.RubbleCount or 6), 0, 14)
	for i = 1, rubbleCount do
		params:Pause()
		local side = if (i % 2 == 1) then -1 else 1
		local tier = (i - 1) % 3
		local scale = if tier == 0 then 1.0 elseif tier == 1 then 0.65 else 0.42
		local rx = side * (spanHalf + rng:NextNumber(-thick * 0.9, thick * 1.15))
		local rz = rng:NextNumber(-depth * 0.95, depth * 0.95)
		local rSize = Vector3.new(
			thick * 0.72 * scale * rng:NextNumber(0.85, 1.25),
			thick * 0.56 * scale * rng:NextNumber(0.8, 1.2),
			thick * 0.48 * scale * rng:NextNumber(0.85, 1.25)
		)
		makePart(targetContainer, {
			Name = "Rubble_" .. i,
			Size = rSize,
			CFrame = CFrame.new(rx, baseY + rSize.Y * 0.34, rz)
				* CFrame.Angles(
					math.rad(rng:NextNumber(-14, 14)),
					math.rad(rng:NextNumber(0, 360)),
					math.rad(rng:NextNumber(-14, 14))
				),
			Material = Enum.Material.Rock,
			MaterialVariant = "Dauntless_CliffRock",
			Color = if tier == 1 then rockShade else rockCol,
		})
	end
end

return ArchGenerator
