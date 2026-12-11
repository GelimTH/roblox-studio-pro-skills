-- Golden Master Reference: 20-Bone Skinned Creature Procedural Animator + VFX + HUD (StarterPlayerScripts)
-- Drives Bone.Transform in RunService.PreSimulation from replicated Boss Attributes.
--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local bossFolder = workspace:WaitForChild("ModelingShowcase", 15)
local boss = bossFolder and bossFolder:WaitForChild("Behemoth_Hunyuan21", 15) :: Model?
if not boss then
	warn("[BehemothBoneAnimator] Behemoth_Hunyuan21 not found")
	return
end

local body = boss:WaitForChild("Body", 10) :: MeshPart?
if not body then
	warn("[BehemothBoneAnimator] Body MeshPart not found")
	return
end

local bossRemotes = RS:WaitForChild("BossRemotes", 10)
local debugCmdRE = bossRemotes:WaitForChild("BossDebugCommand") :: RemoteEvent
local vfxRE = bossRemotes:WaitForChild("BossEventVfx") :: RemoteEvent

local combatRemotes = RS:FindFirstChild("CombatRemotes")
local shakeBE = combatRemotes and combatRemotes:FindFirstChild("AddCameraShake") :: BindableEvent?

local function triggerShake(amount: number)
	if not shakeBE then
		combatRemotes = RS:FindFirstChild("CombatRemotes")
		shakeBE = combatRemotes and combatRemotes:FindFirstChild("AddCameraShake") :: BindableEvent?
	end
	if shakeBE then
		shakeBE:Fire(amount)
	end
end

-- Gather all 20 Bone instances by name
local BONE_NAMES = {
	"Root", "Spine_1", "Spine_2", "Neck", "Head",
	"Tail_1", "Tail_2", "Tail_3",
	"FrontUpper_L", "FrontLower_L", "FrontPaw_L",
	"FrontUpper_R", "FrontLower_R", "FrontPaw_R",
	"BackUpper_L", "BackLower_L", "BackPaw_L",
	"BackUpper_R", "BackLower_R", "BackPaw_R",
}

local bones: { [string]: Bone } = {}
local currentTransforms: { [string]: CFrame } = {}
for _, name in ipairs(BONE_NAMES) do
	local b = body:FindFirstChild(name, true)
	if b and b:IsA("Bone") then
		bones[name] = b
		currentTransforms[name] = CFrame.identity
	end
end

local rootBone = bones["Root"]
local spineGlow = body:FindFirstChild("AetherCrystalGlow", true) :: PointLight?
local roarBurst = body:FindFirstChild("RoarAetherBurst", true) :: ParticleEmitter?
local tailTrail = body:FindFirstChild("TailWhipTrail", true) :: Trail?

local pawDustL = bones["FrontPaw_L"] and bones["FrontPaw_L"]:FindFirstChild("PawSlamDust") :: ParticleEmitter?
local pawDustR = bones["FrontPaw_R"] and bones["FrontPaw_R"]:FindFirstChild("PawSlamDust") :: ParticleEmitter?
local pawSparksL = bones["FrontPaw_L"] and bones["FrontPaw_L"]:FindFirstChild("PawAetherSparks") :: ParticleEmitter?
local pawSparksR = bones["FrontPaw_R"] and bones["FrontPaw_R"]:FindFirstChild("PawAetherSparks") :: ParticleEmitter?

-- Easing helpers
local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function smoothstep(t: number): number
	t = clamp01(t)
	return t * t * (3 - 2 * t)
end

local function easeOutCubic(t: number): number
	t = clamp01(t)
	return 1 - (1 - t) ^ 3
end

local function easeInExpo(t: number): number
	t = clamp01(t)
	return if t <= 0 then 0 else math.pow(2, 10 * (t - 1))
end

local function easeOutBack(t: number): number
	t = clamp01(t)
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * (t - 1) ^ 3 + c1 * (t - 1) ^ 2
end

local function seg(elapsed: number, t0: number, t1: number): number
	if t1 <= t0 then return 1 end
	return clamp01((elapsed - t0) / (t1 - t0))
end

-- Convert Body-space offset (right=+X, up=+Y, back=+Z, forward=-Z) into Root bone's local CFrame!
local function rootLocalOffset(x: number, y: number, z: number): Vector3
	if not rootBone then return Vector3.zero end
	return rootBone.CFrame:VectorToObjectSpace(Vector3.new(x, y, z))
end

local function rot(rxDeg: number, ryDeg: number, rzDeg: number): CFrame
	return CFrame.Angles(math.rad(rxDeg), math.rad(ryDeg), math.rad(rzDeg))
end

-- === DAUNTLESS-STYLE BOSS HUD & FLOATING DAMAGE POPUPS ===
local STATE_LABELS: { [string]: { text: string, color: Color3 } } = {
	Idle       = { text = "EM GUARDA",          color = Color3.fromRGB(165, 200, 225) },
	Patrol     = { text = "PATRULHANDO",        color = Color3.fromRGB(150, 215, 190) },
	Roar       = { text = "RUGIDO AETHER!",     color = Color3.fromRGB(90, 235, 255) },
	Chase      = { text = "CAÃ‡ANDO",            color = Color3.fromRGB(255, 195, 105) },
	HornCharge = { text = "INVESTIDA DE CHIFRES", color = Color3.fromRGB(255, 125, 85) },
	GroundSlam = { text = "ESMAGAMENTO AETHER", color = Color3.fromRGB(70, 225, 255) },
	TailWhip   = { text = "CAUDADA 180Â°",       color = Color3.fromRGB(255, 165, 95) },
	Stagger    = { text = "ATORDOADO!",         color = Color3.fromRGB(255, 235, 110) },
	Defeated   = { text = "ABATIDO (RECARREGANDO)", color = Color3.fromRGB(145, 255, 185) },
}

local hpFill: Frame? = nil
local hpText: TextLabel? = nil
local stateBadge: TextLabel? = nil
local hudContainer: Frame? = nil
local damageFlash: Frame? = nil

local function createBossHud()
	local pg = player:WaitForChild("PlayerGui")
	local existing = pg:FindFirstChild("BehemothBossHud")
	if existing then existing:Destroy() end

	local gui = Instance.new("ScreenGui")
	gui.Name = "BehemothBossHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = pg

	-- Brief translucent flash when Hunter gets hit by Boss
	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.fromRGB(220, 50, 45)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Parent = gui
	damageFlash = flash

	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0)
	box.Position = UDim2.new(0.5, 0, 0, 46)
	box.Size = UDim2.fromOffset(480, 62)
	box.BackgroundColor3 = Color3.fromRGB(16, 20, 34)
	box.BackgroundTransparency = 0.22
	box.Parent = gui
	hudContainer = box

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = box

	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(92, 225, 255)
	st.Transparency = 0.35
	st.Thickness = 1.6
	st.Parent = box

	local title = Instance.new("TextLabel")
	title.Position = UDim2.fromOffset(14, 6)
	title.Size = UDim2.fromOffset(250, 22)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 15
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = Color3.fromRGB(238, 246, 255)
	title.Text = "AETHERCLAD BEHEMOTH"
	title.Parent = box

	local badge = Instance.new("TextLabel")
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Position = UDim2.new(1, -14, 0, 6)
	badge.Size = UDim2.fromOffset(200, 22)
	badge.BackgroundTransparency = 1
	badge.Font = Enum.Font.GothamBold
	badge.TextSize = 13
	badge.TextXAlignment = Enum.TextXAlignment.Right
	badge.TextColor3 = Color3.fromRGB(90, 235, 255)
	badge.Text = "EM GUARDA"
	badge.Parent = box
	stateBadge = badge

	local barBg = Instance.new("Frame")
	barBg.Position = UDim2.fromOffset(14, 34)
	barBg.Size = UDim2.new(1, -28, 0, 16)
	barBg.BackgroundColor3 = Color3.fromRGB(34, 42, 60)
	barBg.BorderSizePixel = 0
	barBg.Parent = box

	local c2 = Instance.new("UICorner")
	c2.CornerRadius = UDim.new(0, 6)
	c2.Parent = barBg

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(58, 214, 248)
	fill.BorderSizePixel = 0
	fill.Parent = barBg
	hpFill = fill

	local c3 = Instance.new("UICorner")
	c3.CornerRadius = UDim.new(0, 6)
	c3.Parent = fill

	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(45, 195, 240)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(130, 248, 255)),
	})
	grad.Parent = fill

	local hpLbl = Instance.new("TextLabel")
	hpLbl.Size = UDim2.fromScale(1, 1)
	hpLbl.BackgroundTransparency = 1
	hpLbl.Font = Enum.Font.GothamBold
	hpLbl.TextSize = 11
	hpLbl.TextColor3 = Color3.fromRGB(15, 22, 34)
	hpLbl.Text = "1200 / 1200"
	hpLbl.Parent = barBg
	hpText = hpLbl
end

createBossHud()

-- === VFX SPAWNERS ===
local function spawnShockwaveRing(worldPos: Vector3, startSize: number, endSize: number, color: Color3, duration: number)
	local ring = Instance.new("Part")
	ring.Name = "AetherShockRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Transparency = 0.22
	ring.Size = Vector3.new(0.45, startSize, startSize)
	ring.CFrame = CFrame.new(worldPos) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = workspace

	TweenService:Create(ring, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.15, endSize, endSize),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, duration + 0.08)
end

local function spawnRoarWave(worldPos: Vector3)
	local orb = Instance.new("Part")
	orb.Name = "RoarWaveOrb"
	orb.Shape = Enum.PartType.Ball
	orb.Material = Enum.Material.ForceField
	orb.Color = Color3.fromRGB(100, 240, 255)
	orb.Anchored = true
	orb.CanCollide = false
	orb.CanQuery = false
	orb.CastShadow = false
	orb.Transparency = 0.25
	orb.Size = Vector3.new(4, 4, 4)
	orb.CFrame = CFrame.new(worldPos)
	orb.Parent = workspace

	TweenService:Create(orb, TweenInfo.new(0.65, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
		Size = Vector3.new(44, 44, 44),
		Transparency = 1,
	}):Play()
	Debris:AddItem(orb, 0.72)
end

local function spawnHitPopup(worldPos: Vector3, dmg: number, label: string, isWeakpoint: boolean)
	-- Hit sparks anchor
	local p = Instance.new("Part")
	p.Size = Vector3.new(0.3, 0.3, 0.3)
	p.Position = worldPos
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Parent = workspace

	local sp = Instance.new("ParticleEmitter")
	sp.Color = ColorSequence.new(
		if isWeakpoint then Color3.fromRGB(255, 232, 115) else Color3.fromRGB(125, 242, 255),
		Color3.fromRGB(255, 165, 70)
	)
	sp.LightEmission = 1
	sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.48), NumberSequenceKeypoint.new(1, 0) })
	sp.Lifetime = NumberRange.new(0.25, 0.48)
	sp.Speed = NumberRange.new(14, 28)
	sp.SpreadAngle = Vector2.new(180, 180)
	sp.Acceleration = Vector3.new(0, -24, 0)
	sp.Rate = 0
	sp.Parent = p
	sp:Emit(if isWeakpoint then 28 else 18)

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(170, 52)
	bb.StudsOffset = Vector3.new(0, 1.8, 0)
	bb.AlwaysOnTop = true
	bb.Parent = p

	local txt = Instance.new("TextLabel")
	txt.Size = UDim2.fromScale(1, 1)
	txt.BackgroundTransparency = 1
	txt.Font = Enum.Font.GothamBlack
	txt.TextSize = if isWeakpoint then 26 else 20
	txt.TextColor3 = if isWeakpoint then Color3.fromRGB(255, 230, 96) else Color3.fromRGB(240, 248, 255)
	txt.TextStrokeTransparency = 0.2
	txt.TextStrokeColor3 = Color3.fromRGB(18, 22, 36)
	txt.Text = if isWeakpoint then string.format("%d! %s", dmg, label) else tostring(dmg)
	txt.Parent = bb

	TweenService:Create(bb, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		StudsOffset = Vector3.new(math.random(-1, 1) * 0.8, 5.2, 0),
	}):Play()
	TweenService:Create(txt, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()

	Debris:AddItem(p, 0.85)
end

-- Listen to server VFX triggers
vfxRE.OnClientEvent:Connect(function(kind: string, worldPos: Vector3, arg1: any, arg2: any, arg3: any)
	if kind == "Roar" then
		if roarBurst then roarBurst:Emit(48) end
		spawnRoarWave(worldPos)
		spawnShockwaveRing(Vector3.new(body.Position.X, 0.18, body.Position.Z), 8, 42, Color3.fromRGB(85, 232, 255), 0.72)
		triggerShake(0.95)
	elseif kind == "ChargeWindup" then
		if pawDustR then pawDustR:Emit(14) end
		if pawSparksR then pawSparksR:Emit(10) end
		task.delay(0.32, function()
			if pawDustR then pawDustR:Emit(16) end
			if pawSparksR then pawSparksR:Emit(12) end
		end)
	elseif kind == "GroundSlamImpact" then
		if pawDustL then pawDustL:Emit(30) end
		if pawDustR then pawDustR:Emit(30) end
		if pawSparksL then pawSparksL:Emit(34) end
		if pawSparksR then pawSparksR:Emit(34) end
		spawnShockwaveRing(worldPos, 4, 34, Color3.fromRGB(72, 232, 255), 0.55)
		spawnShockwaveRing(worldPos + Vector3.new(0, 0.25, 0), 3, 24, Color3.fromRGB(220, 250, 255), 0.42)
		triggerShake(1.45)
	elseif kind == "TailWhipSwing" then
		triggerShake(0.35)
	elseif kind == "BossHit" then
		spawnHitPopup(worldPos, arg1 :: number, tostring(arg2 or "CORPO"), arg3 == true)
	elseif kind == "BossStagger" then
		if roarBurst then roarBurst:Emit(24) end
		triggerShake(0.65)
	elseif kind == "BossDefeated" then
		spawnShockwaveRing(Vector3.new(worldPos.X, 0.2, worldPos.Z), 6, 40, Color3.fromRGB(130, 255, 200), 0.85)
		triggerShake(1.1)
	elseif kind == "HunterStruck" then
		triggerShake(1.25)
		if damageFlash then
			damageFlash.BackgroundTransparency = 0.62
			TweenService:Create(damageFlash, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				BackgroundTransparency = 1,
			}):Play()
		end
	end
end)

-- Showcase Hotkeys [1]-[6] so user can trigger any Behemoth animation on demand!
UIS.InputBegan:Connect(function(input: InputObject, gp: boolean)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.One then
		debugCmdRE:FireServer("Roar")
	elseif input.KeyCode == Enum.KeyCode.Two then
		debugCmdRE:FireServer("HornCharge")
	elseif input.KeyCode == Enum.KeyCode.Three then
		debugCmdRE:FireServer("GroundSlam")
	elseif input.KeyCode == Enum.KeyCode.Four then
		debugCmdRE:FireServer("TailWhip")
	elseif input.KeyCode == Enum.KeyCode.Five then
		debugCmdRE:FireServer("Stagger")
	elseif input.KeyCode == Enum.KeyCode.Six then
		debugCmdRE:FireServer("TogglePause")
	end
end)

-- === 20-BONE PROCEDURAL QUADRUPED ANIMATOR (PreSimulation!) ===
local gaitPhase = 0
local breathPhase = 0
local gallopDustTimer = 0

local function computePose(
	state: string,
	elapsed: number,
	duration: number,
	moveSpeed: number,
	turnRate: number,
	lookYaw: number,
	attackDir: number,
	hitFlinch: number,
	hitYawSign: number
): ({ [string]: CFrame }, number, boolean)
	-- Per-bone Euler angles (rx, ry, rz) in degrees + root body-space offset
	local rx: { [string]: number } = {}
	local ry: { [string]: number } = {}
	local rz: { [string]: number } = {}
	for _, n in ipairs(BONE_NAMES) do
		rx[n] = 0; ry[n] = 0; rz[n] = 0
	end
	local rootOffX, rootOffY, rootOffZ = 0, 0, 0
	local crystalGlow = 1.8
	local enableTailTrail = false

	-- Base heavy breathing + subtle organic tail sway
	local breath = math.sin(breathPhase)
	local breathLag = math.sin(breathPhase - 0.7)
	local turnDeg = math.clamp(turnRate * 16, -24, 24)
	local lookDeg = math.clamp(math.deg(lookYaw), -42, 42)

	-- Locomotion Gait Synthesizer (smoothly blends Idle <-> Walk <-> Trot <-> Gallop!)
	local speedFrac = clamp01(moveSpeed / 16)
	if state == "Idle" or state == "Patrol" or state == "Chase" then
		-- Breathing + predatory stance
		rootOffY += breath * 0.14 * (1 - speedFrac * 0.6)
		rx["Spine_1"] += breath * 2.0
		rx["Spine_2"] += breathLag * 2.4
		rx["Neck"] += -breath * 1.4
		rx["Head"] += -breathLag * 1.6

		-- Smooth head & neck tracking toward Hunter + turn curve!
		rz["Spine_1"] += -turnDeg * 0.35
		rz["Spine_2"] += -turnDeg * 0.45 + lookDeg * 0.15
		rz["Neck"] += -turnDeg * 0.35 + lookDeg * 0.42
		rz["Head"] += lookDeg * 0.45

		-- Lazy heavy overlapping tail sway
		local tailWave = math.sin(breathPhase * 0.85) * (1 - speedFrac * 0.35)
		rz["Tail_1"] += tailWave * 11 + turnDeg * 0.45
		rz["Tail_2"] += math.sin(breathPhase * 0.85 - 0.75) * 15 + turnDeg * 0.55
		rz["Tail_3"] += math.sin(breathPhase * 0.85 - 1.50) * 18 + turnDeg * 0.50
		rx["Tail_1"] += -4 + breath * 2.0
		rx["Tail_2"] += -3 + breathLag * 2.5

		-- Diagonal quadruped gait when moving!
		if speedFrac > 0.03 then
			local amp = math.pow(speedFrac, 0.75)
			local phiL = gaitPhase
			local phiR = gaitPhase + math.pi

			-- Helper for one leg stride (diagonal: FL=phiL, BR=phiL, FR=phiR, BL=phiR)
			local function applyFrontLeg(side: string, phi: number)
				local s = math.sin(phi)
				local lift = math.max(0, math.cos(phi)) -- highest while swinging forward!
				rx["FrontUpper_" .. side] += (s * 24 + lift * 8) * amp
				rx["FrontLower_" .. side] += (-lift * 36 - math.max(0, -s) * 8) * amp
				rx["FrontPaw_" .. side] += (-lift * 16 + s * 8) * amp
			end
			local function applyBackLeg(side: string, phi: number)
				local s = math.sin(phi)
				local lift = math.max(0, math.cos(phi))
				rx["BackUpper_" .. side] += (s * 22 + lift * 6) * amp
				rx["BackLower_" .. side] += (lift * 26 - s * 10) * amp
				rx["BackPaw_" .. side] += (-lift * 14) * amp
			end

			applyFrontLeg("L", phiL)
			applyFrontLeg("R", phiR)
			applyBackLeg("R", phiL + 0.25)
			applyBackLeg("L", phiR + 0.25)

			-- Weight transfer bob & roll
			rootOffY += math.abs(math.sin(gaitPhase)) * 0.42 * amp - 0.15 * amp
			rx["Root"] += math.cos(gaitPhase * 2) * 3.2 * amp
			ry["Root"] += math.sin(gaitPhase) * 2.6 * amp
			rx["Spine_1"] += -math.cos(gaitPhase * 2) * 2.8 * amp
			rx["Spine_2"] += math.sin(gaitPhase * 2) * 2.4 * amp
			rx["Neck"] += -math.sin(gaitPhase * 2) * 3.0 * amp

			-- Dynamic trotting tail counterbalance
			rz["Tail_1"] += math.sin(gaitPhase - 0.3) * 12 * amp
			rz["Tail_2"] += math.sin(gaitPhase - 1.0) * 16 * amp
			rz["Tail_3"] += math.sin(gaitPhase - 1.7) * 18 * amp
		end

	elseif state == "Roar" then
		-- 5-Phase Epic Monster Hunter Roar!
		if elapsed < 0.46 then
			-- Anticipation: crouch down inhaling deeply
			local k = smoothstep(seg(elapsed, 0, 0.46))
			rootOffY = -1.05 * k
			rx["Root"] = -7 * k
			rx["Spine_1"] = -6 * k
			rx["Spine_2"] = -8 * k
			rx["Neck"] = -12 * k
			rx["Head"] = -10 * k
			rx["FrontUpper_L"] = 16 * k; rx["FrontLower_L"] = -28 * k
			rx["FrontUpper_R"] = 16 * k; rx["FrontLower_R"] = -28 * k
			rx["BackUpper_L"] = 10 * k;  rx["BackUpper_R"] = 10 * k
			rx["Tail_1"] = 8 * k; rx["Tail_2"] = 6 * k
			crystalGlow = 1.8 + 2.5 * k
		elseif elapsed < 1.55 then
			-- Launch up & Sustained Roar Vibrato!
			local up = easeOutBack(seg(elapsed, 0.46, 0.72))
			local vib = math.sin((elapsed - 0.50) * 46) * clamp01(seg(elapsed, 0.52, 0.65))
			local sweep = math.sin((elapsed - 0.55) * 3.6) * 18
			rootOffY = -1.05 * (1 - up) + 0.55 * up
			rx["Root"] = -7 * (1 - up) + 17 * up
			rx["Spine_1"] = -6 * (1 - up) + (15 + vib * 1.4) * up
			rx["Spine_2"] = -8 * (1 - up) + (16 + vib * 1.8) * up
			rx["Neck"] = -12 * (1 - up) + (18 + vib * 2.5) * up
			rx["Head"] = -10 * (1 - up) + (17 + vib * 3.8) * up
			rz["Neck"] = sweep * 0.45 * up
			rz["Head"] = sweep * 0.65 * up
			-- Front legs lifted high & claws poised!
			rx["FrontUpper_L"] = 16 * (1 - up) + (35 + vib * 2) * up
			rx["FrontLower_L"] = -28 * (1 - up) + -46 * up
			rx["FrontPaw_L"] = -22 * up
			rx["FrontUpper_R"] = 16 * (1 - up) + (28 - vib * 2) * up
			rx["FrontLower_R"] = -28 * (1 - up) + -42 * up
			rx["FrontPaw_R"] = -20 * up
			-- Back legs counter-rotated so hind paws stay planted!
			rx["BackUpper_L"] = -16 * up; rx["BackLower_L"] = 8 * up
			rx["BackUpper_R"] = -16 * up; rx["BackLower_R"] = 8 * up
			-- Tail braces down & whips slightly
			rx["Tail_1"] = -8 * up; rx["Tail_2"] = -6 * up
			rz["Tail_1"] = -sweep * 0.4; rz["Tail_2"] = -sweep * 0.6; rz["Tail_3"] = -sweep * 0.7
			crystalGlow = 6.8 + vib * 1.4
		else
			-- Heavy Landing Recovery with crouch absorption!
			local rec = smoothstep(seg(elapsed, 1.55, 2.20))
			local slamDip = math.sin(seg(elapsed, 1.65, 2.15) * math.pi)
			local stay = 1 - rec
			rootOffY = 0.55 * stay - slamDip * 0.65
			rx["Root"] = 17 * stay - slamDip * 4
			rx["Spine_1"] = 15 * stay
			rx["Spine_2"] = 16 * stay - slamDip * 5
			rx["Neck"] = 18 * stay - slamDip * 6
			rx["Head"] = 17 * stay - slamDip * 5
			rx["FrontUpper_L"] = 35 * stay + slamDip * 12; rx["FrontLower_L"] = -46 * stay - slamDip * 20
			rx["FrontUpper_R"] = 28 * stay + slamDip * 12; rx["FrontLower_R"] = -42 * stay - slamDip * 20
			rx["BackUpper_L"] = -16 * stay; rx["BackUpper_R"] = -16 * stay
			crystalGlow = 1.8 + 4.5 * stay
		end

	elseif state == "HornCharge" then
		-- 5-Phase Bull Gore Charge!
		if elapsed < 0.85 then
			-- Anticipation: Horns down low + Right Front Paw double-scrape telegraph!
			local k = smoothstep(seg(elapsed, 0, 0.28))
			local scrape = math.sin(seg(elapsed, 0.14, 0.80) * math.pi * 4) -- 2 clear scrapes!
			rootOffY = -0.85 * k
			rx["Root"] = -7 * k
			rx["Spine_1"] = -6 * k
			rx["Spine_2"] = -12 * k
			rx["Neck"] = -16 * k
			rx["Head"] = -16 * k
			-- Left leg braced solid, Right leg scraping dirt back!
			rx["FrontUpper_L"] = 16 * k; rx["FrontLower_L"] = -22 * k
			rx["FrontUpper_R"] = (12 + scrape * 24) * k
			rx["FrontLower_R"] = (-26 - math.max(0, scrape) * 26) * k
			rx["BackUpper_L"] = -12 * k; rx["BackUpper_R"] = -12 * k
			-- Tail stiffens high behind
			rx["Tail_1"] = -16 * k; rx["Tail_2"] = -12 * k; rx["Tail_3"] = -8 * k
			crystalGlow = 2.0 + 4.5 * k
		elseif elapsed < 1.55 then
			-- Strike: Explosive Bounding Gallop with Horns Down!
			local gall = (elapsed - 0.85) * 15.5
			local frontSwing = math.sin(gall)
			local backSwing = math.sin(gall + 2.45)
			local fLift = math.max(0, math.cos(gall))
			local bLift = math.max(0, math.cos(gall + 2.45))

			rootOffY = -0.55 + math.sin(gall) * 0.72
			rx["Root"] = -4 + math.cos(gall) * 9
			rx["Spine_1"] = -5 - math.cos(gall) * 10
			rx["Spine_2"] = -12 - math.cos(gall - 0.3) * 8
			rx["Neck"] = -16
			rx["Head"] = -18

			rx["FrontUpper_L"] = frontSwing * 36 + fLift * 10
			rx["FrontLower_L"] = -fLift * 46 - 8
			rx["FrontUpper_R"] = math.sin(gall + 0.45) * 36 + math.max(0, math.cos(gall + 0.45)) * 10
			rx["FrontLower_R"] = -math.max(0, math.cos(gall + 0.45)) * 46 - 8

			rx["BackUpper_L"] = backSwing * 34
			rx["BackLower_L"] = bLift * 32 - 8
			rx["BackUpper_R"] = math.sin(gall + 2.85) * 34
			rx["BackLower_R"] = math.max(0, math.cos(gall + 2.85)) * 32 - 8

			-- Streaming tail behind charge
			rx["Tail_1"] = -18 + math.sin(gall) * 8
			rx["Tail_2"] = -14 + math.sin(gall - 0.6) * 10
			rx["Tail_3"] = -10 + math.sin(gall - 1.2) * 12
			crystalGlow = 7.2
		elseif elapsed < 1.95 then
			-- Follow-Through: Heavy Skid Brake + Horn Gore Uppercut Toss!
			local sk = easeOutCubic(seg(elapsed, 1.55, 1.82))
			local settle = smoothstep(seg(elapsed, 1.82, 1.95))
			local gore = sk * (1 - settle * 0.4)
			rootOffY = -0.8 * gore
			rx["Root"] = 10 * gore
			rx["Spine_1"] = 8 * gore
			rx["Spine_2"] = 10 * gore
			rx["Neck"] = 18 * gore
			rx["Head"] = 24 * gore -- Dramatic horn gore toss!
			rx["FrontUpper_L"] = 32 * gore; rx["FrontLower_L"] = -10 * gore
			rx["FrontUpper_R"] = 30 * gore; rx["FrontLower_R"] = -10 * gore
			rx["BackUpper_L"] = -18 * gore; rx["BackUpper_R"] = -18 * gore
			rx["Tail_1"] = -20 * gore; rx["Tail_2"] = -16 * gore
			crystalGlow = 5.0 * (1 - settle * 0.5)
		else
			-- Recovery: Ease smoothly back to neutral
			local rec = 1 - smoothstep(seg(elapsed, 1.95, 2.45))
			rx["Head"] = 12 * rec; rx["Neck"] = 8 * rec; rx["Spine_2"] = 6 * rec
			rx["FrontUpper_L"] = 14 * rec; rx["FrontUpper_R"] = 14 * rec
			crystalGlow = 1.8 + 1.5 * rec
		end

	elseif state == "GroundSlam" then
		-- 5-Phase Towering Aether Stomp!
		if elapsed < 0.92 then
			-- Anticipation: Towering rear-up onto hind legs!
			local k = easeOutCubic(seg(elapsed, 0, 0.78))
			local tension = math.sin(elapsed * 26) * clamp01(seg(elapsed, 0.60, 0.92))
			rootOffY = 0.65 * k
			rx["Root"] = 21 * k
			rx["Spine_1"] = 16 * k
			rx["Spine_2"] = (18 + tension * 1.5) * k
			rx["Neck"] = 15 * k
			rx["Head"] = (12 + tension * 2.5) * k
			rx["FrontUpper_L"] = (40 + tension * 2) * k; rx["FrontLower_L"] = -48 * k; rx["FrontPaw_L"] = -22 * k
			rx["FrontUpper_R"] = (40 - tension * 2) * k; rx["FrontLower_R"] = -48 * k; rx["FrontPaw_R"] = -22 * k
			rx["BackUpper_L"] = -20 * k; rx["BackLower_L"] = 10 * k
			rx["BackUpper_R"] = -20 * k; rx["BackLower_R"] = 10 * k
			rx["Tail_1"] = 10 * k; rx["Tail_2"] = 8 * k
			crystalGlow = 2.0 + 7.2 * k
		elseif elapsed < 1.12 then
			-- Strike: Violent 0.20s Slam Smash!
			local s = easeInExpo(seg(elapsed, 0.92, 1.08))
			local inv = 1 - s
			rootOffY = 0.65 * inv - 1.35 * s
			rx["Root"] = 21 * inv - 11 * s
			rx["Spine_1"] = 16 * inv - 10 * s
			rx["Spine_2"] = 18 * inv - 14 * s
			rx["Neck"] = 15 * inv - 18 * s
			rx["Head"] = 12 * inv - 16 * s
			rx["FrontUpper_L"] = 40 * inv + 24 * s; rx["FrontLower_L"] = -48 * inv - 30 * s
			rx["FrontUpper_R"] = 40 * inv + 24 * s; rx["FrontLower_R"] = -48 * inv - 30 * s
			rx["BackUpper_L"] = -20 * inv + 14 * s; rx["BackUpper_R"] = -20 * inv + 14 * s
			rx["Tail_1"] = 10 * inv - 24 * s; rx["Tail_2"] = 8 * inv - 22 * s; rx["Tail_3"] = -18 * s
			crystalGlow = 9.5
		elseif elapsed < 1.48 then
			-- Follow-Through: Paws buried in impact crater with shock shudder
			local sh = math.sin((elapsed - 1.12) * 42) * (1 - seg(elapsed, 1.12, 1.48))
			rootOffY = -1.35 + sh * 0.14
			rx["Root"] = -11; rx["Spine_1"] = -10; rx["Spine_2"] = -14; rx["Neck"] = -18; rx["Head"] = -16 + sh * 4
			rx["FrontUpper_L"] = 24; rx["FrontLower_L"] = -30
			rx["FrontUpper_R"] = 24; rx["FrontLower_R"] = -30
			rx["BackUpper_L"] = 14; rx["BackUpper_R"] = 14
			rx["Tail_1"] = -24; rx["Tail_2"] = -22; rx["Tail_3"] = -18
			crystalGlow = 6.5 * (1 - seg(elapsed, 1.12, 1.48)) + 1.8
		else
			-- Recovery: Slowly heaves armored chest back up (Punish window!)
			local stay = 1 - smoothstep(seg(elapsed, 1.48, 2.35))
			rootOffY = -1.35 * stay
			rx["Root"] = -11 * stay; rx["Spine_1"] = -10 * stay; rx["Spine_2"] = -14 * stay
			rx["Neck"] = -18 * stay; rx["Head"] = -16 * stay
			rx["FrontUpper_L"] = 24 * stay; rx["FrontLower_L"] = -30 * stay
			rx["FrontUpper_R"] = 24 * stay; rx["FrontLower_R"] = -30 * stay
			rx["BackUpper_L"] = 14 * stay; rx["BackUpper_R"] = 14 * stay
			rx["Tail_1"] = -24 * stay; rx["Tail_2"] = -22 * stay; rx["Tail_3"] = -18 * stay
			crystalGlow = 1.8 + 1.4 * stay
		end

	elseif state == "TailWhip" then
		-- 5-Phase 180-deg Sweeping Armored Club Tail Whip!
		local d = attackDir
		if elapsed < 0.65 then
			-- Anticipation: Coil tightly away from whip direction & glance back!
			local k = easeOutCubic(seg(elapsed, 0, 0.62))
			rootOffY = -0.65 * k
			rz["Spine_1"] = -18 * d * k
			rz["Spine_2"] = -22 * d * k
			rz["Neck"] = -26 * d * k
			rz["Head"] = -24 * d * k
			rz["Tail_1"] = -32 * d * k
			rz["Tail_2"] = -38 * d * k
			rz["Tail_3"] = -36 * d * k
			rx["Tail_1"] = -10 * k; rx["Tail_2"] = -8 * k
			rx["FrontUpper_L"] = 14 * k; rx["FrontLower_L"] = -20 * k
			rx["FrontUpper_R"] = 14 * k; rx["FrontLower_R"] = -20 * k
			crystalGlow = 2.0 + 3.2 * k
		elseif elapsed < 1.05 then
			-- Strike: Whip snaps violently across!
			local s = easeOutCubic(seg(elapsed, 0.65, 0.96))
			enableTailTrail = elapsed >= 0.66 and elapsed <= 1.02
			rootOffY = -0.55
			rz["Spine_1"] = (-18 + 44 * s) * d
			rz["Spine_2"] = (-22 + 52 * s) * d
			rz["Neck"] = (-26 + 44 * s) * d
			rz["Head"] = (-24 + 34 * s) * d
			-- Delayed whip wave along the 3 tail segments!
			local s1 = easeOutCubic(seg(elapsed, 0.65, 0.90))
			local s2 = easeOutCubic(seg(elapsed, 0.69, 0.95))
			local s3 = easeOutCubic(seg(elapsed, 0.73, 1.00))
			rz["Tail_1"] = (-32 + 78 * s1) * d
			rz["Tail_2"] = (-38 + 90 * s2) * d
			rz["Tail_3"] = (-36 + 86 * s3) * d
			rx["Tail_1"] = -14; rx["Tail_2"] = -10
			crystalGlow = 5.5
		else
			-- Follow-Through + Recovery
			local stay = 1 - smoothstep(seg(elapsed, 1.05, 1.95))
			local wobble = math.sin((elapsed - 1.05) * 14) * stay * 14
			rootOffY = -0.55 * stay
			rz["Spine_1"] = 26 * d * stay
			rz["Spine_2"] = 30 * d * stay
			rz["Neck"] = 18 * d * stay
			rz["Head"] = 10 * d * stay
			rz["Tail_1"] = (46 * d + wobble * 0.5) * stay
			rz["Tail_2"] = (52 * d + wobble * 0.8) * stay
			rz["Tail_3"] = (50 * d + wobble) * stay
			crystalGlow = 1.8 + 2.5 * stay
		end

	elseif state == "Stagger" then
		-- Heavy Recoil Stagger (Huge Monster Hunter Punish Opening!)
		local d = attackDir
		if elapsed < 0.42 then
			local k = easeOutBack(seg(elapsed, 0, 0.40))
			rootOffY = -1.25 * k
			rx["Root"] = -8 * k
			ry["Root"] = 14 * d * k
			rz["Spine_1"] = 18 * d * k
			rz["Spine_2"] = 22 * d * k
			rz["Neck"] = 24 * d * k; rx["Neck"] = -16 * k
			rz["Head"] = 22 * d * k; rx["Head"] = -18 * k
			rx["FrontUpper_L"] = 22 * k; rx["FrontLower_L"] = -34 * k
			rx["FrontUpper_R"] = -14 * k; rx["FrontLower_R"] = -18 * k
			rz["Tail_1"] = -20 * d * k; rz["Tail_2"] = -24 * d * k
		elseif elapsed < 1.55 then
			local sway = math.sin((elapsed - 0.42) * 7.5)
			rootOffY = -1.25 + sway * 0.22
			rx["Root"] = -8
			ry["Root"] = 12 * d + sway * 4
			rz["Spine_1"] = 15 * d + sway * 5
			rz["Spine_2"] = 18 * d + sway * 6
			rz["Neck"] = 16 * d + sway * 10; rx["Neck"] = -18 + sway * 4
			rz["Head"] = 14 * d + sway * 14; rx["Head"] = -20 + sway * 5
			rx["FrontUpper_L"] = 20; rx["FrontLower_L"] = -32
			rx["FrontUpper_R"] = -10; rx["FrontLower_R"] = -18
			rz["Tail_1"] = -16 * d; rz["Tail_2"] = -18 * d
		else
			-- Fierce head-shake recovery!
			local stay = 1 - smoothstep(seg(elapsed, 1.55, 2.15))
			local shake = math.sin((elapsed - 1.55) * 32) * stay
			rootOffY = -1.25 * stay
			rx["Root"] = -8 * stay
			ry["Root"] = 10 * d * stay
			rz["Spine_1"] = 12 * d * stay
			rz["Spine_2"] = 14 * d * stay
			rz["Neck"] = shake * 22
			rz["Head"] = shake * 28
			rx["FrontUpper_L"] = 18 * stay; rx["FrontLower_L"] = -28 * stay
		end
		crystalGlow = 0.9

	elseif state == "Defeated" then
		-- Heavy Collapse on MeadowGround then surge back up!
		local k = easeOutCubic(seg(elapsed, 0, 0.85))
		local fade = 1 - smoothstep(seg(elapsed, 3.65, 4.20))
		local w = k * fade
		local faintBreath = math.sin(breathPhase * 1.4) * w
		rootOffY = -2.45 * w + faintBreath * 0.08
		rx["Root"] = -10 * w
		ry["Root"] = 18 * attackDir * w
		rx["Spine_1"] = -8 * w; rx["Spine_2"] = -12 * w
		rx["Neck"] = -16 * w; rx["Head"] = -14 * w
		rz["Neck"] = 18 * attackDir * w; rz["Head"] = 22 * attackDir * w
		rx["FrontUpper_L"] = 34 * w; rx["FrontLower_L"] = -52 * w
		rx["FrontUpper_R"] = 28 * w; rx["FrontLower_R"] = -48 * w
		rx["BackUpper_L"] = 24 * w; rx["BackLower_L"] = -30 * w
		rx["BackUpper_R"] = 20 * w; rx["BackLower_R"] = -26 * w
		rx["Tail_1"] = 14 * w; rx["Tail_2"] = 10 * w
		crystalGlow = 0.35 + 1.45 * (1 - w)
	end

	-- Additive Hit-Flinch shudder on ANY Greatsword strike!
	if hitFlinch > 0.01 then
		rx["Spine_2"] += -7 * hitFlinch
		rz["Spine_2"] += 11 * hitYawSign * hitFlinch
		rz["Neck"] += 14 * hitYawSign * hitFlinch
		rz["Head"] += 18 * hitYawSign * hitFlinch
		rx["Head"] += -8 * hitFlinch
		rootOffY -= 0.28 * hitFlinch
		crystalGlow += 2.2 * hitFlinch
	end

	-- Assemble final CFrames
	local targets: { [string]: CFrame } = {}
	for _, n in ipairs(BONE_NAMES) do
		if n == "Root" then
			targets[n] = CFrame.new(rootLocalOffset(rootOffX, rootOffY, rootOffZ)) * rot(rx[n], ry[n], rz[n])
		else
			targets[n] = rot(rx[n], ry[n], rz[n])
		end
	end
	return targets, crystalGlow, enableTailTrail
end

-- Main PreSimulation GPU-Skinning Loop!
RunService.PreSimulation:Connect(function(dt: number)
	dt = math.min(dt, 0.05)

	local now = workspace:GetServerTimeNow()
	local state = (boss:GetAttribute("BossState") :: string?) or "Idle"
	local stateStart = (boss:GetAttribute("StateStartTime") :: number?) or now
	local stateDur = (boss:GetAttribute("StateDuration") :: number?) or 3.0
	local moveSpeed = (boss:GetAttribute("MoveSpeed") :: number?) or 0
	local turnRate = (boss:GetAttribute("TurnRate") :: number?) or 0
	local lookYaw = (boss:GetAttribute("LookYaw") :: number?) or 0
	local attackDir = (boss:GetAttribute("AttackDir") :: number?) or 1
	local lastHitTime = (boss:GetAttribute("LastHitTime") :: number?) or 0
	local lastHitYaw = (boss:GetAttribute("LastHitYaw") :: number?) or 0
	local aiPaused = boss:GetAttribute("AiPaused") == true

	local elapsed = math.max(0, now - stateStart)

	-- Advance organic oscillators
	breathPhase += dt * (2.6 + math.min(moveSpeed, 14) * 0.14)
	if moveSpeed > 0.4 then
		gaitPhase += dt * (3.2 + moveSpeed * 0.34)
	end

	-- Emit light dust clouds while galloping during HornCharge!
	if state == "HornCharge" and elapsed >= 0.85 and elapsed <= 1.85 then
		gallopDustTimer += dt
		if gallopDustTimer >= 0.11 then
			gallopDustTimer = 0
			if pawDustL then pawDustL:Emit(6) end
			if pawDustR then pawDustR:Emit(6) end
		end
	else
		gallopDustTimer = 0
	end

	-- Additive hit-flinch pulse (0.28s sharp recoil decay!)
	local dtHit = now - lastHitTime
	local hitFlinch = 0
	if dtHit >= 0 and dtHit < 0.28 then
		local t = dtHit / 0.28
		hitFlinch = math.sin(t * math.pi) * (1 - t * 0.4)
	end
	local hitYawSign = if lastHitYaw >= 0 then -1 else 1

	local targets, glowTarget, enableTrail = computePose(
		state, elapsed, stateDur, moveSpeed, turnRate, lookYaw, attackDir, hitFlinch, hitYawSign
	)

	-- Faster blend during snappy attack strikes, silky organic blend during locomotion!
	local blendRate = if (state == "GroundSlam" or state == "TailWhip" or state == "HornCharge") then 24 else 14
	local alpha = 1 - math.exp(-dt * blendRate)

	for _, name in ipairs(BONE_NAMES) do
		local bone = bones[name]
		local tgt = targets[name]
		if bone and tgt then
			local cur = currentTransforms[name]:Lerp(tgt, alpha)
			currentTransforms[name] = cur
			bone.Transform = cur
		end
	end

	-- Update Dorsal Crystal Glow & Tail Sweep Trail
	if spineGlow then
		spineGlow.Brightness += (glowTarget - spineGlow.Brightness) * (1 - math.exp(-dt * 12))
	end
	if tailTrail then
		tailTrail.Enabled = enableTrail
	end

	-- Update Dauntless Boss HUD cleanly
	if hudContainer and hpFill and hpText and stateBadge then
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local showHud = true
		if hrp and hrp:IsA("BasePart") then
			showHud = (hrp.Position - body.Position).Magnitude < 115
		end
		hudContainer.Visible = showHud

		local hp = (boss:GetAttribute("BossHP") :: number?) or 1200
		local maxHp = math.max(1, (boss:GetAttribute("BossMaxHP") :: number?) or 1200)
		local frac = math.clamp(hp / maxHp, 0, 1)
		hpFill.Size = UDim2.fromScale(frac, 1)
		hpText.Text = string.format("%d / %d", math.floor(hp + 0.5), math.floor(maxHp + 0.5))

		local meta = STATE_LABELS[state] or { text = string.upper(state), color = Color3.fromRGB(200, 220, 240) }
		stateBadge.Text = if aiPaused then (meta.text .. " (IA PAUSADA)") else meta.text
		stateBadge.TextColor3 = meta.color
	end
end)

