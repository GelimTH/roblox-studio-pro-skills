-- Weapon Builder & Elemental Variant Pattern
-- Adapted from Bag Hero's proven ItemModels.luau for Stylized PBR Monster-Hunting RPGs.
-- Supports:
--   1. Clean cloning from standardized Handle + Attachments + Visual templates
--   2. Safe elemental/tier visuals (tinting Metal/Neon subparts OR adding subtle translucent Aura/VFX without ruining baked MeshPart TextureIDs)
--   3. Automatic SwingTrail wiring onto TrailBase / TrailTip

export type WeaponDef = {
	id: string,
	templateName: string,
	element: ("None" | "Fire" | "Frost" | "Shock" | "Aether")?,
	tier: number?,
	trailColor: Color3?,
}

local ELEMENT_FX = {
	Fire = {
		color = Color3.fromHex("FF8A2A"),
		texture = "rbxasset://textures/particles/fire_main.dds",
		rate = 12,
		speed = 1.4,
		size = 0.32,
		light = 1.1,
	},
	Frost = {
		color = Color3.fromHex("7CE8FF"),
		texture = "rbxasset://textures/particles/sparkles_main.dds",
		rate = 9,
		speed = -0.5,
		size = 0.20,
		light = 0.8,
	},
	Shock = {
		color = Color3.fromHex("FFE45C"),
		texture = "rbxasset://textures/particles/sparkles_main.dds",
		rate = 11,
		speed = 1.8,
		size = 0.18,
		light = 1.0,
	},
	Aether = {
		color = Color3.fromHex("4AE6F5"),
		texture = "rbxasset://textures/particles/sparkles_main.dds",
		rate = 10,
		speed = 0.7,
		size = 0.22,
		light = 1.0,
	},
}

local WeaponBuilder = {}

local function ensureTrail(handle: BasePart, color: Color3)
	local base = handle:FindFirstChild("TrailBase")
	local tip = handle:FindFirstChild("TrailTip")
	if not (base and base:IsA("Attachment") and tip and tip:IsA("Attachment")) then
		return
	end
	local trail = handle:FindFirstChild("SwingTrail") :: Trail?
	if not trail then
		trail = Instance.new("Trail")
		trail.Name = "SwingTrail"
		trail.Attachment0 = base
		trail.Attachment1 = tip
		trail.FaceCamera = false
		trail.Lifetime = 0.18
		trail.LightEmission = 0.65
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(0.5, 0.50),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		trail.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.0),
			NumberSequenceKeypoint.new(0.7, 0.65),
			NumberSequenceKeypoint.new(1, 0.0),
		})
		trail.Enabled = false
		trail.Parent = handle
	end
	trail.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
end

function WeaponBuilder.build(templateFolder: Instance, def: WeaponDef, withWorldFx: boolean?): Model
	local template = assert(templateFolder:FindFirstChild(def.templateName), "Missing weapon template: " .. def.templateName)
	local model = template:Clone() :: Model
	model.Name = def.id
	model:SetAttribute("WeaponId", def.id)
	model:SetAttribute("Element", def.element or "None")
	model:SetAttribute("Tier", def.tier or 1)

	-- Enforce combat physics safety on all parts
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
		end
	end

	local handle = assert(model.PrimaryPart, "Weapon template missing PrimaryPart (Handle): " .. def.templateName)
	local fx = def.element and ELEMENT_FX[def.element] or nil
	local accentColor = def.trailColor or (fx and fx.color) or Color3.fromRGB(235, 242, 255)
	ensureTrail(handle, accentColor)

	-- Apply subtle elemental accent without destroying hand-painted albedos
	if fx and withWorldFx then
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") and d.Material == Enum.Material.Neon then
				d.Color = fx.color
			end
		end
		local tip = handle:FindFirstChild("Tip") or handle
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "ElementFx"
		emitter.Texture = fx.texture
		emitter.Color = ColorSequence.new(fx.color)
		emitter.LightEmission = 0.75
		emitter.Rate = fx.rate
		emitter.Lifetime = NumberRange.new(0.35, 0.75)
		emitter.Speed = NumberRange.new(fx.speed)
		emitter.Size = NumberSequence.new(fx.size, 0)
		emitter.Transparency = NumberSequence.new(0.2, 1)
		emitter.Parent = tip

		local light = Instance.new("PointLight")
		light.Name = "ElementGlow"
		light.Color = fx.color
		light.Brightness = fx.light
		light.Range = 7
		light.Parent = tip
	end

	return model
end

return WeaponBuilder
