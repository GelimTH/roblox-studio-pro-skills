-- Spawns a Stylized PBR Look-Dev Calibration Diorama in Workspace.LookDevDiorama
-- Used to visually calibrate lighting, MaterialVariants, roughness contrast, and hunter scale.

local ChangeHistoryService = game:GetService("ChangeHistoryService")

local existing = workspace:FindFirstChild("LookDevDiorama")
if existing then
	existing:Destroy()
end

local diorama = Instance.new("Model")
diorama.Name = "LookDevDiorama"

local function makePart(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

-- 1. Layered Stylized Hunting Island Plateau (Grass + Beveled Cliff Rim + Flagstone Shrine)
local meadow = makePart({
	Name = "MeadowGround",
	Size = Vector3.new(120, 4, 120),
	CFrame = CFrame.new(0, -2, 0),
	Material = Enum.Material.Grass,
	Color = Color3.fromRGB(154, 198, 118),
}, diorama)

local shrineBase = makePart({
	Name = "FlagstonePlaza",
	Shape = Enum.PartType.Cylinder,
	Size = Vector3.new(1.2, 34, 34),
	CFrame = CFrame.new(0, 0.55, 0) * CFrame.Angles(0, 0, math.rad(90)),
	Material = Enum.Material.Slate,
	Color = Color3.fromRGB(228, 224, 218),
}, diorama)

-- 2. Chunky Stylized Cliff Monoliths (for macro shadows & aerial depth)
local cliffSpecs = {
	{ pos = Vector3.new(-22, 9, -20), size = Vector3.new(16, 22, 14), rot = Vector3.new(6, 24, -8) },
	{ pos = Vector3.new(-10, 6, -24), size = Vector3.new(12, 15, 11), rot = Vector3.new(-4, -18, 5) },
	{ pos = Vector3.new(24, 12, -26), size = Vector3.new(20, 28, 16), rot = Vector3.new(-5, -32, 7) },
	{ pos = Vector3.new(38, 18, -52), size = Vector3.new(32, 42, 24), rot = Vector3.new(4, 15, -6) },
	{ pos = Vector3.new(-44, 22, -62), size = Vector3.new(38, 50, 28), rot = Vector3.new(-6, -22, 4) },
}
for i, c in ipairs(cliffSpecs) do
	makePart({
		Name = "StylizedCliff_" .. i,
		Size = c.size,
		CFrame = CFrame.new(c.pos) * CFrame.Angles(math.rad(c.rot.X), math.rad(c.rot.Y), math.rad(c.rot.Z)),
		Material = Enum.Material.Rock,
		Color = Color3.fromRGB(224, 218, 210),
	}, diorama)
end

-- 3. Material Swatch Pedestals (Spheres + Chunky Blocks to read Roughness/Metalness/Normal cleanly)
local swatches = {
	{ name = "Swatch_Rock", x = -12, mat = Enum.Material.Rock, color = Color3.fromRGB(235, 232, 226) },
	{ name = "Swatch_Grass", x = -6, mat = Enum.Material.Grass, color = Color3.fromRGB(235, 242, 228) },
	{ name = "Swatch_Timber", x = 0, mat = Enum.Material.Wood, color = Color3.fromRGB(236, 224, 208) },
	{ name = "Swatch_Leather", x = 6, mat = Enum.Material.Leather, color = Color3.fromRGB(225, 206, 192) },
	{ name = "Swatch_ForgedMetal", x = 12, mat = Enum.Material.Metal, color = Color3.fromRGB(232, 238, 246) },
}

for _, s in ipairs(swatches) do
	-- Plinth
	makePart({
		Name = s.name .. "_Plinth",
		Size = Vector3.new(3.6, 1.8, 3.6),
		CFrame = CFrame.new(s.x, 2.0, -4),
		Material = Enum.Material.Slate,
		Color = Color3.fromRGB(215, 212, 206),
	}, diorama)
	-- Sphere (best for checking specular lobe & shadow terminator)
	makePart({
		Name = s.name .. "_Sphere",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(3.2, 3.2, 3.2),
		CFrame = CFrame.new(s.x, 4.7, -4),
		Material = s.mat,
		Color = s.color,
	}, diorama)
	-- Angled slab (best for checking tiling scale & normal catch)
	makePart({
		Name = s.name .. "_Slab",
		Size = Vector3.new(3.4, 2.4, 1.2),
		CFrame = CFrame.new(s.x, 2.3, 1.5) * CFrame.Angles(math.rad(-22), 0, 0),
		Material = s.mat,
		Color = s.color,
	}, diorama)
end

-- 4. Aether Crystal Cluster (tests Bloom threshold + focal color pop)
local crystalBase = Vector3.new(-12, 1.2, 7)
local shards = {
	{ off = Vector3.new(0, 2.2, 0), size = Vector3.new(1.6, 5.2, 1.6), rot = Vector3.new(8, 15, -10) },
	{ off = Vector3.new(1.3, 1.5, 0.5), size = Vector3.new(1.1, 3.6, 1.1), rot = Vector3.new(-14, 35, 18) },
	{ off = Vector3.new(-1.1, 1.2, -0.6), size = Vector3.new(1.0, 2.8, 1.0), rot = Vector3.new(18, -25, -22) },
}
for i, sh in ipairs(shards) do
	-- Translucent crystal shell
	makePart({
		Name = "AetherCrystal_" .. i,
		Size = sh.size,
		CFrame = CFrame.new(crystalBase + sh.off) * CFrame.Angles(math.rad(sh.rot.X), math.rad(sh.rot.Y), math.rad(sh.rot.Z)),
		Material = Enum.Material.Glass,
		Transparency = 0.25,
		Color = Color3.fromRGB(72, 224, 245),
	}, diorama)
	-- Inner emissive core (triggers subtle Bloom without blowing out scene)
	makePart({
		Name = "AetherCrystalCore_" .. i,
		Size = sh.size * Vector3.new(0.42, 0.72, 0.42),
		CFrame = CFrame.new(crystalBase + sh.off) * CFrame.Angles(math.rad(sh.rot.X), math.rad(sh.rot.Y), math.rad(sh.rot.Z)),
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(130, 248, 255),
	}, diorama)
end

local crystalLight = Instance.new("PointLight")
crystalLight.Color = Color3.fromRGB(80, 230, 255)
crystalLight.Brightness = 1.6
crystalLight.Range = 16
crystalLight.Shadows = true
crystalLight.Parent = diorama:FindFirstChild("AetherCrystalCore_1")

-- 5. Hunter Scale Reference Silhouette (5.4 studs tall R15-equivalent blockout)
local refPos = Vector3.new(11, 1.15, 7)
makePart({ Name = "HunterScaleRef_Legs", Size = Vector3.new(1.8, 2.2, 1.0), CFrame = CFrame.new(refPos + Vector3.new(0, 1.1, 0)), Material = Enum.Material.Leather, Color = Color3.fromRGB(92, 82, 98) }, diorama)
makePart({ Name = "HunterScaleRef_Torso", Size = Vector3.new(2.0, 2.0, 1.1), CFrame = CFrame.new(refPos + Vector3.new(0, 3.2, 0)), Material = Enum.Material.Fabric, Color = Color3.fromRGB(168, 72, 62) }, diorama)
makePart({ Name = "HunterScaleRef_Head", Shape = Enum.PartType.Ball, Size = Vector3.new(1.2, 1.2, 1.2), CFrame = CFrame.new(refPos + Vector3.new(0, 4.8, 0)), Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(235, 202, 174) }, diorama)

diorama.PrimaryPart = shrineBase
diorama.Parent = workspace

ChangeHistoryService:SetWaypoint("Create Stylized PBR Look-Dev Diorama")
return "Created Workspace.LookDevDiorama with 5 material swatches, cliffs, Aether crystal, and Hunter scale reference."
