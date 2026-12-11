--!strict
-- GOLDEN MASTER: BossHurtboxBuilder (Monster Hunter Breakable Weak-Point Zones)
-- Attaches clean invisible breakable hurtbox zones + Aether aura VFX to a high-fidelity
-- Symmetry-Split Giant Behemoth model so melee Spherecast hits detect exact body parts!

local CollectionService = game:GetService("CollectionService")

export type ZoneSpec = {
	name: string,
	relOffset: Vector3, -- fraction of bounding box size (-0.5..+0.5)
	relSize: Vector3,   -- fraction of bounding box size
	hp: number,
	weakMultiplier: number,
	breakable: boolean,
}

local DEFAULT_QUADRUPED_ZONES: { ZoneSpec } = {
	{ name = "HeadHurtbox",          relOffset = Vector3.new(0,     0.06, -0.38), relSize = Vector3.new(0.42, 0.36, 0.28), hp = 350, weakMultiplier = 1.6, breakable = true },
	{ name = "CrystalSpinesHurtbox", relOffset = Vector3.new(0,     0.32, -0.05), relSize = Vector3.new(0.40, 0.30, 0.50), hp = 300, weakMultiplier = 1.8, breakable = true },
	{ name = "TailHurtbox",          relOffset = Vector3.new(0,    -0.05,  0.42), relSize = Vector3.new(0.28, 0.28, 0.28), hp = 280, weakMultiplier = 1.3, breakable = true },
	{ name = "FrontLeftLegHurtbox",  relOffset = Vector3.new(-0.26,-0.28, -0.22), relSize = Vector3.new(0.26, 0.44, 0.28), hp = 220, weakMultiplier = 1.1, breakable = true },
	{ name = "FrontRightLegHurtbox", relOffset = Vector3.new( 0.26,-0.28, -0.22), relSize = Vector3.new(0.26, 0.44, 0.28), hp = 220, weakMultiplier = 1.1, breakable = true },
}

local BossHurtboxBuilder = {}

function BossHurtboxBuilder.attachQuadrupedZones(bossModel: Model, aetherColor: Color3?)
	local primary = assert(bossModel.PrimaryPart, "Boss model missing PrimaryPart: " .. bossModel.Name)
	local oldFolder = bossModel:FindFirstChild("Hurtboxes")
	if oldFolder then oldFolder:Destroy() end

	local folder = Instance.new("Folder")
	folder.Name = "Hurtboxes"
	folder.Parent = bossModel

	local cf, sz = bossModel:GetBoundingBox()
	local glowCol = aetherColor or Color3.fromRGB(78, 238, 255)

	for _, z in ipairs(DEFAULT_QUADRUPED_ZONES) do
		local hb = Instance.new("Part")
		hb.Name = z.name
		hb.Size = Vector3.new(sz.X * z.relSize.X, sz.Y * z.relSize.Y, sz.Z * z.relSize.Z)
		hb.CFrame = cf * CFrame.new(sz.X * z.relOffset.X, sz.Y * z.relOffset.Y, sz.Z * z.relOffset.Z)
		hb.Transparency = 1
		hb.Anchored = primary.Anchored
		hb.CanCollide = false
		hb.CanTouch = false
		hb.CanQuery = true
		hb.Massless = true
		hb:SetAttribute("Breakable", z.breakable)
		hb:SetAttribute("PartHP", z.hp)
		hb:SetAttribute("WeakMultiplier", z.weakMultiplier)
		hb.Parent = folder

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = primary
		weld.Part1 = hb
		weld.Parent = hb

		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "ImpactSparks"
		sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparks.Color = ColorSequence.new(Color3.fromRGB(255, 224, 128), glowCol)
		sparks.LightEmission = 1
		sparks.Enabled = false
		sparks.Lifetime = NumberRange.new(0.25, 0.55)
		sparks.Speed = NumberRange.new(8, 18)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Size = NumberSequence.new(0.45, 0)
		sparks.Transparency = NumberSequence.new(0, 1)
		sparks.Parent = hb

		if z.name == "CrystalSpinesHurtbox" then
			local glow = Instance.new("PointLight")
			glow.Name = "AetherSpineGlow"
			glow.Color = glowCol
			glow.Brightness = 2.4
			glow.Range = 22
			glow.Shadows = true
			glow.Parent = hb

			local mist = Instance.new("ParticleEmitter")
			mist.Name = "AetherAura"
			mist.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			mist.Color = ColorSequence.new(glowCol, Color3.fromRGB(195, 215, 255))
			mist.LightEmission = 0.9
			mist.Rate = 14
			mist.Lifetime = NumberRange.new(1.2, 2.2)
			mist.Speed = NumberRange.new(1.2, 2.5)
			mist.EmissionDirection = Enum.NormalId.Top
			mist.SpreadAngle = Vector2.new(35, 35)
			mist.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.3, 0.42),
				NumberSequenceKeypoint.new(1, 0),
			})
			mist.Transparency = NumberSequence.new(0.15, 1)
			mist.Parent = hb
		end
	end

	CollectionService:AddTag(bossModel, "CombatTarget")
	CollectionService:AddTag(bossModel, "GiantMonster")
end

return BossHurtboxBuilder
