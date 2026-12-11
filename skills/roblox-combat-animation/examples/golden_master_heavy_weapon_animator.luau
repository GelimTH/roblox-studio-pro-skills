--!strict
-- GOLDEN MASTER: HeavyWeaponAnimator (Monster Hunter / Dauntless Weight & Feel)
-- Features:
--   1. Over-the-Shoulder Colossal Greatsword Combat Stance (grounded wide warrior stance + torso counterbalance)
--   2. Breathing Weapon Idle with overlapping blade weight lag
--   3. Native IKControl locking LeftHand onto Weapon.Handle.OffhandGrip (never overwritten by PreSimulation!)
--   4. 2nd-Order Spring-Damper Weapon Sway & Follow-Through (camera turn lag + braking inertia)
--   5. Full 5-Phase Heavy Combat Attacks (Anticipation -> Strike -> Hitstop -> Follow-Through -> Recovery)
--   6. Modern R15 AnimationConstraint.Transform (in PreSimulation) + Motor6D compatibility

local TweenService = game:GetService("TweenService")

export type JointPose = { number } -- { rx, ry, rz, px?, py?, pz? } in degrees / studs
export type PoseTable = { [string]: JointPose }

export type PhaseSegment = {
	name: string?,
	pose: PoseTable,
	dur: number,
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?,
	tremble: number?,
	trail: boolean?,
	hitbox: boolean?,
	ikWeight: number?,
	onStart: (() -> ())?,
	onDone: (() -> ())?,
}

local R15_JOINTS: { [string]: string } = {
	Root = "LowerTorso",
	Waist = "UpperTorso",
	Neck = "Head",
	RightShoulder = "RightUpperArm",
	RightElbow = "RightLowerArm",
	RightWrist = "RightHand",
	LeftShoulder = "LeftUpperArm",
	LeftElbow = "LeftLowerArm",
	LeftWrist = "LeftHand",
	RightHip = "RightUpperLeg",
	RightKnee = "RightLowerLeg",
	LeftHip = "LeftUpperLeg",
	LeftKnee = "LeftLowerLeg",
}

local LEFT_ARM_IK: { [string]: boolean } = {
	LeftShoulder = true,
	LeftElbow = true,
	LeftWrist = true,
}

local UPPER_BODY: { [string]: boolean } = {
	Waist = true,
	Neck = true,
	RightShoulder = true,
	RightElbow = true,
	RightWrist = true,
	LeftShoulder = true,
	LeftElbow = true,
	LeftWrist = true,
}

local POSES: { [string]: PoseTable } = {
	-- Combat Stance: Wide grounded warrior knees, hips angled right, torso counter-leaning left,
	-- colossal blade resting diagonally over right shoulder, BOTH hands firmly gripping the leather hilt!
	CombatStance = {
		Root          = { -3,  -22,   3,   0, -0.24, 0 },
		Waist         = {  5,  -14,   7 },
		Neck          = { -4,   34,  -5 },
		RightShoulder = { 56,   10,   8 },
		RightElbow    = { 64,    0, -16 },
		RightWrist    = { 28,  -14, -18 },
		LeftShoulder  = { 48,   34,  18 },
		LeftElbow     = { 58,    0,   0 },
		LeftWrist     = {  0,    0,   0 },
		LeftHip       = { 22,   14,  -6 },
		LeftKnee      = {-28,    0,   0 },
		RightHip      = {-18,  -10,   8 },
		RightKnee     = {-18,    0,   0 },
	},

	-- Phase 1: Heavy Anticipation (Deep crouch + spine coil back + colossal blade heaved HIGH behind head!)
	Overhead_Anticipation = {
		Root          = {  4,  -34,   5,   0, -0.24, 0.14 },
		Waist         = { 24,  -24,  10 },
		Neck          = {-20,   48,  -6 },
		RightShoulder = {142,   -8,  20 },
		RightElbow    = { 40,    0, -10 },
		RightWrist    = { 32,  -10, -12 },
		LeftShoulder  = {124,   24,  12 },
		LeftElbow     = { 46,    0,   0 },
		LeftWrist     = {  0,    0,   0 },
		LeftHip       = { 32,   16,  -8 },
		LeftKnee      = {-44,    0,   0 },
		RightHip      = {-22,  -12,  10 },
		RightKnee     = {-28,    0,   0 },
	},

	-- Phase 2: Explosive Downward Vertical Strike (Forward lunge + violent spine snap!)
	Overhead_Strike = {
		Root          = {-10,   22,  -4,   0, -0.26, -0.24 },
		Waist         = {-34,   20,  -8 },
		Neck          = { 24,  -36,   5 },
		RightShoulder = { 18,   12,  -6 },
		RightElbow    = { 14,    0,   0 },
		RightWrist    = {-32,    0,   6 },
		LeftShoulder  = { 20,  -16,  14 },
		LeftElbow     = { 20,    0,   0 },
		LeftWrist     = {  0,    0,   0 },
		LeftHip       = { 44,   -8,  -4 },
		LeftKnee      = {-54,    0,   0 },
		RightHip      = {-36,   10,   6 },
		RightKnee     = {-22,    0,   0 },
	},

	-- Phase 4: Heavy Follow-Through Overshoot (Blade slams near flagstones, dragging torso low!)
	Overhead_FollowThrough = {
		Root          = {-12,   26,  -5,   0, -0.28, -0.28 },
		Waist         = {-38,   24,  -9 },
		Neck          = { 26,  -42,   6 },
		RightShoulder = {  8,   16, -10 },
		RightElbow    = { 12,    0,   0 },
		RightWrist    = {-40,    0,   8 },
		LeftShoulder  = { 12,  -18,  16 },
		LeftElbow     = { 18,    0,   0 },
		LeftWrist     = {  0,    0,   0 },
		LeftHip       = { 48,   -8,  -4 },
		LeftKnee      = {-58,    0,   0 },
		RightHip      = {-38,   12,   6 },
		RightKnee     = {-24,    0,   0 },
	},

	-- Horizontal Sweep: Wide Right Coil
	Sweep_Anticipation = {
		Root          = { -4,  -52,   6,   0, -0.22, 0.12 },
		Waist         = {  4,  -36,   8 },
		Neck          = { -4,   72,  -6 },
		RightShoulder = { 34,  -54,  58 },
		RightElbow    = { 22,    0,  -8 },
		RightWrist    = {-16,  -20, -45 },
		LeftShoulder  = { 42,   52,  24 },
		LeftElbow     = { 44,    0,   0 },
		LeftWrist     = {  0,    0,   0 },
		LeftHip       = { 26,   20,  -8 },
		LeftKnee      = {-36,    0,   0 },
		RightHip      = {-24,  -16,  10 },
		RightKnee     = {-30,    0,   0 },
	},

	-- Horizontal Sweep: Explosive 180-deg Cleave Across Left
	Sweep_FollowThrough = {
		Root          = { -8,   48,  -6,   0, -0.24, -0.22 },
		Waist         = {-16,   44,  -8 },
		Neck          = { 12,  -72,   6 },
		RightShoulder = { 56,   44, -36 },
		RightElbow    = { 24,    0,   0 },
		RightWrist    = {-24,   22,  52 },
		LeftShoulder  = { 48,  -36, -18 },
		LeftElbow     = { 34,    0,   0 },
		LeftWrist     = {  0,    0,   0 },
		LeftHip       = { 38,  -18,  -6 },
		LeftKnee      = {-46,    0,   0 },
		RightHip      = {-32,   18,   8 },
		RightKnee     = {-24,    0,   0 },
	},

	-- Reach Over Right Shoulder (Draw / Sheath Midpoint)
	Sheath_Reach = {
		Root          = {  0,  -16,   2,   0, -0.10, 0 },
		Waist         = {  6,  -14,   4 },
		Neck          = { -4,   22,  -3 },
		RightShoulder = {148,  -18,  26 },
		RightElbow    = { 82,    0, -14 },
		RightWrist    = { 12,    0,   0 },
		LeftShoulder  = {  6,    0,  -8 },
		LeftElbow     = { 18,    0,   0 },
		LeftWrist     = {  0,    0,   0 },
		LeftHip       = {  6,    4,  -2 },
		LeftKnee      = {-10,    0,   0 },
		RightHip      = { -6,   -4,   2 },
		RightKnee     = {-10,    0,   0 },
	},
}

local function toCFrame(v: JointPose?): CFrame
	if not v then
		return CFrame.identity
	end
	return CFrame.new(v[4] or 0, v[5] or 0, v[6] or 0)
		* CFrame.Angles(math.rad(v[1] or 0), math.rad(v[2] or 0), math.rad(v[3] or 0))
end

local HeavyWeaponAnimator = {}
HeavyWeaponAnimator.__index = HeavyWeaponAnimator
HeavyWeaponAnimator.Poses = POSES

function HeavyWeaponAnimator.new(character: Model, weapon: Model?)
	local self = setmetatable({}, HeavyWeaponAnimator)
	self.character = character
	self.weapon = weapon
	self.humanoid = character:FindFirstChildOfClass("Humanoid")
	self.animator = self.humanoid and self.humanoid:FindFirstChildOfClass("Animator")
	self.hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?

	self.joints = {} :: { [string]: { kind: string, inst: Instance, baseC0: CFrame, from: CFrame, to: CFrame, cur: CFrame } }
	for name, partName in pairs(R15_JOINTS) do
		local part = character:FindFirstChild(partName)
		local joint = part and part:FindFirstChild(name)
		if joint and joint:IsA("AnimationConstraint") then
			self.joints[name] = {
				kind = "AC",
				inst = joint,
				baseC0 = CFrame.identity,
				from = CFrame.identity,
				to = CFrame.identity,
				cur = CFrame.identity,
			}
		elseif joint and joint:IsA("Motor6D") then
			self.joints[name] = {
				kind = "M6D",
				inst = joint,
				baseC0 = joint.C0,
				from = CFrame.identity,
				to = CFrame.identity,
				cur = CFrame.identity,
			}
		end
	end

	self.drawn = true
	self.stance = POSES.CombatStance :: PoseTable
	self.queue = {} :: { PhaseSegment }
	self.segment = nil :: PhaseSegment?
	self.elapsed = 0
	self.frozenUntil = 0
	self.idleTime = 0
	self.hitboxActive = false

	-- 2nd-Order Spring-Damper Weapon Sway & Follow-Through State
	self.swayYaw = 0
	self.swayYawVel = 0
	self.swayPitch = 0
	self.swayPitchVel = 0
	self.swayRoll = 0
	self.swayRollVel = 0
	self.prevLook = if self.hrp then self.hrp.CFrame.LookVector else Vector3.new(0, 0, -1)
	self.prevVel = Vector3.zero
	self.kick = CFrame.identity

	self.ikControl = nil :: IKControl?
	self.ikTargetWeight = 0.95
	self.ikCurrentWeight = 0.95
	if weapon then
		self:bindWeapon(weapon)
	end

	for name, j in pairs(self.joints) do
		j.cur = toCFrame(self.stance[name])
		j.from = j.cur
		j.to = j.cur
	end

	return self
end

function HeavyWeaponAnimator:bindWeapon(weapon: Model)
	self.weapon = weapon
	if not self.humanoid then return end

	local oldIk = self.humanoid:FindFirstChild("OffhandGripIK")
	if oldIk then oldIk:Destroy() end

	local handle = weapon.PrimaryPart
	local offhandAtt = handle and handle:FindFirstChild("OffhandGrip")
	local leftUpper = self.character:FindFirstChild("LeftUpperArm")
	local leftHand = self.character:FindFirstChild("LeftHand")
	local upperTorso = self.character:FindFirstChild("UpperTorso")
	if not (offhandAtt and offhandAtt:IsA("Attachment") and leftUpper and leftHand and upperTorso) then
		return
	end

	local pole = upperTorso:FindFirstChild("LeftElbowPole") :: Attachment?
	if not pole then
		pole = Instance.new("Attachment")
		pole.Name = "LeftElbowPole"
		pole.Parent = upperTorso
	end
	pole.Position = Vector3.new(-2.2, -1.4, -0.4)

	local ik = Instance.new("IKControl")
	ik.Name = "OffhandGripIK"
	ik.Type = Enum.IKControlType.Position
	ik.ChainRoot = leftUpper
	ik.EndEffector = leftHand
	ik.Target = offhandAtt
	ik.Pole = pole
	ik.SmoothTime = 0.04
	ik.Priority = 10
	ik.Weight = if self.drawn then 0.95 else 0
	ik.Enabled = true
	ik.Parent = self.humanoid
	self.ikControl = ik
end

function HeavyWeaponAnimator:isBusy(): boolean
	return self.segment ~= nil
end

function HeavyWeaponAnimator:freeze(seconds: number)
	self.frozenUntil = math.max(self.frozenUntil, os.clock() + seconds)
end

function HeavyWeaponAnimator:addKick(offset: CFrame)
	self.kick = self.kick * offset
end

function HeavyWeaponAnimator:_setTrail(enabled: boolean)
	local w = self.weapon
	local h = w and w.PrimaryPart
	local tr = h and h:FindFirstChild("SwingTrail")
	if tr and tr:IsA("Trail") then
		tr.Enabled = enabled
	end
end

function HeavyWeaponAnimator:play(segments: { PhaseSegment })
	self.queue = table.clone(segments)
	self:_next()
end

function HeavyWeaponAnimator:_next()
	local prev = self.segment
	if prev and prev.trail then
		self:_setTrail(false)
	end
	if prev and prev.hitbox then
		self.hitboxActive = false
	end

	local seg = table.remove(self.queue, 1)
	self.segment = seg
	self.elapsed = 0
	if not seg then
		self.hitboxActive = false
		self:_setTrail(false)
		self.ikTargetWeight = if self.drawn then 0.95 else 0
		return
	end

	for name, j in pairs(self.joints) do
		j.from = j.cur
		local targetPose = seg.pose[name] or (if self.drawn then self.stance[name] else nil)
		j.to = toCFrame(targetPose)
	end

	if seg.trail ~= nil then
		self:_setTrail(seg.trail)
	end
	self.hitboxActive = seg.hitbox == true
	if seg.ikWeight ~= nil then
		self.ikTargetWeight = seg.ikWeight
	end
	if seg.onStart then
		seg.onStart()
	end
end

function HeavyWeaponAnimator:playOverheadCleave(onStrikeStart: (() -> ())?)
	if not self.drawn or self:isBusy() then return end
	self:play({
		{
			name = "Anticipation",
			pose = POSES.Overhead_Anticipation,
			dur = 0.50,
			style = Enum.EasingStyle.Cubic,
			direction = Enum.EasingDirection.Out,
			tremble = 0.85,
			trail = false,
			hitbox = false,
			ikWeight = 0.95,
		},
		{
			name = "Strike",
			pose = POSES.Overhead_Strike,
			dur = 0.12,
			style = Enum.EasingStyle.Exponential,
			direction = Enum.EasingDirection.In,
			trail = true,
			hitbox = true,
			ikWeight = 0.95,
			onStart = onStrikeStart,
		},
		{
			name = "FollowThrough",
			pose = POSES.Overhead_FollowThrough,
			dur = 0.30,
			style = Enum.EasingStyle.Back,
			direction = Enum.EasingDirection.Out,
			trail = false,
			hitbox = false,
			ikWeight = 0.92,
		},
		{
			name = "Recovery",
			pose = POSES.CombatStance,
			dur = 0.56,
			style = Enum.EasingStyle.Sine,
			direction = Enum.EasingDirection.InOut,
			trail = false,
			hitbox = false,
			ikWeight = 0.95,
		},
	})
end

function HeavyWeaponAnimator:playHorizontalSweep(onStrikeStart: (() -> ())?)
	if not self.drawn or self:isBusy() then return end
	self:play({
		{
			name = "Anticipation",
			pose = POSES.Sweep_Anticipation,
			dur = 0.46,
			style = Enum.EasingStyle.Cubic,
			direction = Enum.EasingDirection.Out,
			tremble = 0.70,
			trail = false,
			hitbox = false,
			ikWeight = 0.92,
		},
		{
			name = "Strike",
			pose = POSES.Sweep_FollowThrough,
			dur = 0.14,
			style = Enum.EasingStyle.Exponential,
			direction = Enum.EasingDirection.In,
			trail = true,
			hitbox = true,
			ikWeight = 0.92,
			onStart = onStrikeStart,
		},
		{
			name = "FollowThroughHold",
			pose = POSES.Sweep_FollowThrough,
			dur = 0.24,
			style = Enum.EasingStyle.Quad,
			direction = Enum.EasingDirection.Out,
			trail = false,
			hitbox = false,
			ikWeight = 0.88,
		},
		{
			name = "Recovery",
			pose = POSES.CombatStance,
			dur = 0.52,
			style = Enum.EasingStyle.Sine,
			direction = Enum.EasingDirection.InOut,
			trail = false,
			hitbox = false,
			ikWeight = 0.95,
		},
	})
end

function HeavyWeaponAnimator:playToggleSheath(onSwap: (boolean) -> ())
	if self:isBusy() then return end
	local nextDrawn = not self.drawn
	self:play({
		{
			name = "Reach",
			pose = POSES.Sheath_Reach,
			dur = 0.24,
			style = Enum.EasingStyle.Cubic,
			direction = Enum.EasingDirection.Out,
			ikWeight = 0,
			onDone = function()
				self.drawn = nextDrawn
				onSwap(nextDrawn)
			end,
		},
		{
			name = "Settle",
			pose = if nextDrawn then POSES.CombatStance else {},
			dur = 0.34,
			style = Enum.EasingStyle.Back,
			direction = Enum.EasingDirection.Out,
			ikWeight = if nextDrawn then 0.95 else 0,
		},
	})
end

function HeavyWeaponAnimator:update(dt: number)
	if self.animator and self.animator.EvaluationThrottled then
		return
	end
	dt = math.min(dt, 0.05)

	local frozen = os.clock() < self.frozenUntil
	local hrp = self.hrp
	local horizSpeed = 0

	-- 1. 2nd-Order Spring-Damper Weapon Sway & Follow-Through
	if hrp and not frozen then
		local cf = hrp.CFrame
		local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
		if look.Magnitude > 0.01 then look = look.Unit end
		local prev = Vector3.new(self.prevLook.X, 0, self.prevLook.Z)
		if prev.Magnitude > 0.01 then prev = prev.Unit end

		local crossY = prev:Cross(look).Y
		local dot = math.clamp(prev:Dot(look), -1, 1)
		local turnRate = math.atan2(crossY, dot) / math.max(dt, 1e-3)
		self.prevLook = look

		local vel = hrp.AssemblyLinearVelocity
		local horizVel = Vector3.new(vel.X, 0, vel.Z)
		horizSpeed = horizVel.Magnitude
		local accelWorld = (vel - self.prevVel) / math.max(dt, 1e-3)
		self.prevVel = vel
		local accelLocal = cf:VectorToObjectSpace(accelWorld)

		local stiffness = 46.0
		local damping = 7.2

		local targetYaw = math.clamp(-turnRate * 0.14 - accelLocal.X * 0.012, -0.45, 0.45)
		local targetPitch = math.clamp(accelLocal.Z * 0.015, -0.38, 0.38)
		local targetRoll = math.clamp(-accelLocal.X * 0.014 - turnRate * 0.06, -0.32, 0.32)

		self.swayYawVel += ((targetYaw - self.swayYaw) * stiffness - self.swayYawVel * damping) * dt
		self.swayYaw += self.swayYawVel * dt

		self.swayPitchVel += ((targetPitch - self.swayPitch) * stiffness - self.swayPitchVel * damping) * dt
		self.swayPitch += self.swayPitchVel * dt

		self.swayRollVel += ((targetRoll - self.swayRoll) * stiffness - self.swayRollVel * damping) * dt
		self.swayRoll += self.swayRollVel * dt
	end

	-- 2. Advance 5-Phase Segment Queue (frozen cleanly during Hitstop!)
	if not frozen then
		self.idleTime += dt
		local seg = self.segment
		if seg then
			self.elapsed += dt
			local alpha = math.clamp(self.elapsed / math.max(seg.dur, 1e-3), 0, 1)
			local eased = TweenService:GetValue(
				alpha,
				seg.style or Enum.EasingStyle.Quad,
				seg.direction or Enum.EasingDirection.Out
			)
			for _, j in pairs(self.joints) do
				j.cur = j.from:Lerp(j.to, eased)
			end
			if alpha >= 1 then
				local done = seg.onDone
				self:_next()
				if done then done() end
			end
		else
			local settleAlpha = math.min(1, dt * 8)
			for name, j in pairs(self.joints) do
				local rest = if self.drawn then toCFrame(self.stance[name]) else CFrame.identity
				j.cur = j.cur:Lerp(rest, settleAlpha)
			end
		end
		self.kick = self.kick:Lerp(CFrame.identity, math.min(1, dt * 11))
	end

	if self.ikControl then
		self.ikCurrentWeight += (self.ikTargetWeight - self.ikCurrentWeight) * math.min(1, dt * 12)
		self.ikControl.Weight = math.clamp(self.ikCurrentWeight, 0, 1)
	end

	if not self.drawn and not self.segment then
		return
	end

	-- 3. Apply Final Transforms + Overlapping Action Spring Sway + Breathing Idle
	local t = self.idleTime
	local busy = self.segment ~= nil
	local moveAlpha = math.clamp((horizSpeed - 1.0) / 10.0, 0, 1)
	local breathScale = if busy then 0.25 else 1.0
	local swayScale = if busy then 0.35 else 1.0

	local trembleAmp = (self.segment and self.segment.tremble or 0) * math.clamp(self.elapsed / math.max((self.segment and self.segment.dur or 1), 0.1), 0, 1)
	local trembleX = if trembleAmp > 0 then math.sin(t * 58) * math.rad(trembleAmp * 1.4) else 0
	local trembleZ = if trembleAmp > 0 then math.cos(t * 64) * math.rad(trembleAmp * 1.1) else 0

	local strideBob = math.sin(t * 9.5) * moveAlpha
	local strideSway = math.cos(t * 4.75) * moveAlpha

	local ikActive = self.ikControl ~= nil and self.ikCurrentWeight > 0.1

	for name, j in pairs(self.joints) do
		-- CRITICAL: Never overwrite LeftArm joints in PreSimulation when IKControl owns OffhandGrip!
		if ikActive and LEFT_ARM_IK[name] then
			continue
		end
		-- While walking/running (not attacking), keep legs driven by Animator locomotion
		if not busy and not UPPER_BODY[name] and name ~= "Root" and moveAlpha > 0.05 then
			continue
		end

		local offset = j.cur

		if name == "Root" then
			local breathY = math.sin(t * 1.65) * 0.055 * breathScale
			if not busy and moveAlpha > 0.05 then
				local runRoot = CFrame.new(0, -0.10 + math.abs(strideBob) * 0.06, 0) * CFrame.Angles(math.rad(-6 * moveAlpha), 0, math.rad(strideSway * 3.5))
				offset = self.kick * offset:Lerp(runRoot, moveAlpha)
			else
				offset = self.kick * CFrame.new(0, breathY, 0) * offset
			end
		elseif name == "Waist" then
			local breathPitch = math.rad(math.sin(t * 1.65 - 0.45) * 2.3 * breathScale)
			local carryLean = math.rad(-8.5 * moveAlpha) * (if busy then 0 else 1)
			local swayCF = CFrame.Angles(
				self.swayPitch * 0.35 * swayScale + breathPitch + carryLean + trembleX * 0.4,
				self.swayYaw * 0.35 * swayScale + math.rad(strideSway * 5.0 * (if busy then 0 else 1)),
				self.swayRoll * 0.35 * swayScale + trembleZ * 0.4
			)
			offset = offset * swayCF
		elseif name == "RightShoulder" then
			local breathArm = math.rad(math.sin(t * 1.65 - 0.90) * 2.6 * breathScale)
			local carryRock = math.rad(strideBob * 4.2 * (if busy then 0 else 1))
			local swayCF = CFrame.Angles(
				self.swayPitch * 0.80 * swayScale + breathArm + carryRock + trembleX,
				self.swayYaw * 0.80 * swayScale,
				self.swayRoll * 0.80 * swayScale + trembleZ
			)
			offset = offset * swayCF
		elseif name == "RightWrist" then
			local breathTip = math.rad(math.sin(t * 1.65 - 1.35) * 3.2 * breathScale)
			local swayCF = CFrame.Angles(
				self.swayPitch * 1.15 * swayScale + breathTip + trembleX * 1.2,
				self.swayYaw * 1.15 * swayScale,
				self.swayRoll * 1.15 * swayScale + trembleZ * 1.2
			)
			offset = offset * swayCF
		end

		if j.kind == "AC" then
			local ac = j.inst :: AnimationConstraint
			if not busy and not UPPER_BODY[name] and moveAlpha > 0.05 then
				ac.Transform = offset * ac.Transform
			else
				ac.Transform = offset
			end
		else
			local m6d = j.inst :: Motor6D
			m6d.C0 = j.baseC0 * offset
		end
	end
end

return HeavyWeaponAnimator
