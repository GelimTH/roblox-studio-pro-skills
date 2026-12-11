-- Extracted proven pattern from Bag Hero (bag-herov9part1.rbxl -> ReplicatedStorage.BagHero.Client.Stage.RigAnimator)
-- Demonstrates:
--   1. Dual compatibility with both modern R15 AnimationConstraint.Transform AND legacy Motor6D.C0
--   2. Segmented pose queue with per-segment EasingStyle
--   3. Built-in hit-stop freeze(), impact recoil addKick(), and additive idle breathing layer
-- Great for rapid combat prototyping, recoil layering, or creature pivot bounce before/alongside AnimationClip assets.

local TweenService = game:GetService("TweenService")

local R15_JOINTS = {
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

export type Pose = { [string]: { number } } -- {rx, ry, rz, px?, py?, pz?} in degrees/studs
export type Segment = { pose: Pose, dur: number, style: Enum.EasingStyle?, direction: Enum.EasingDirection?, onDone: (() -> ())? }

local RigAnimator = {}
RigAnimator.__index = RigAnimator

local function toCFrame(v: { number }?): CFrame
	if not v then
		return CFrame.identity
	end
	return CFrame.new(v[4] or 0, v[5] or 0, v[6] or 0)
		* CFrame.Angles(math.rad(v[1] or 0), math.rad(v[2] or 0), math.rad(v[3] or 0))
end

function RigAnimator.new(model: Model)
	local self = setmetatable({}, RigAnimator)
	self.model = model
	self.joints = {}
	self.stance = {} :: Pose
	self.queue = {} :: { Segment }
	self.segment = nil
	self.elapsed = 0
	self.speed = 1
	self.frozenUntil = 0
	self.kick = CFrame.identity
	self.idleTime = math.random() * 10
	self.idleAmount = 1
	self.isRig = model:GetAttribute("Rig") == "R15" or model:FindFirstChild("UpperTorso") ~= nil

	if self.isRig then
		for name, partName in R15_JOINTS do
			local part = model:FindFirstChild(partName)
			local joint = part and part:FindFirstChild(name)
			if joint and joint:IsA("AnimationConstraint") then
				self.joints[name] = {
					apply = function(offset: CFrame)
						joint.Transform = offset
					end,
					from = CFrame.identity,
					to = CFrame.identity,
					cur = CFrame.identity,
				}
			elseif joint and joint:IsA("Motor6D") then
				local c0 = joint.C0
				self.joints[name] = {
					apply = function(offset: CFrame)
						joint.C0 = c0 * offset
					end,
					from = CFrame.identity,
					to = CFrame.identity,
					cur = CFrame.identity,
				}
			end
		end
	else
		local base = model:GetPivot()
		self.joints.Root = {
			apply = function(offset: CFrame)
				model:PivotTo(base * offset)
			end,
			from = CFrame.identity,
			to = CFrame.identity,
			cur = CFrame.identity,
		}
	end
	return self
end

function RigAnimator:setStance(pose: Pose, dur: number?)
	self.stance = pose
	if not self.segment then
		self:play({ { pose = {}, dur = dur or 0.25, style = Enum.EasingStyle.Sine } })
	end
end

function RigAnimator:play(segments: { Segment })
	self.queue = table.clone(segments)
	self:_next()
end

function RigAnimator:_next()
	local segment = table.remove(self.queue, 1)
	self.segment = segment
	self.elapsed = 0
	if not segment then
		return
	end
	for name, joint in self.joints do
		joint.from = joint.cur
		joint.to = toCFrame(segment.pose[name] or self.stance[name])
	end
end

function RigAnimator:freeze(seconds: number)
	self.frozenUntil = os.clock() + seconds
end

function RigAnimator:addKick(offset: CFrame)
	self.kick = self.kick * offset
end

-- Call inside RunService.PreSimulation for clean AnimationConstraint evaluation
function RigAnimator:update(dt: number)
	local frozen = os.clock() < self.frozenUntil
	if not frozen then
		self.idleTime += dt
		local segment = self.segment
		if segment then
			self.elapsed += dt * self.speed
			local alpha = math.clamp(self.elapsed / math.max(segment.dur, 1e-3), 0, 1)
			local eased = TweenService:GetValue(
				alpha,
				segment.style or Enum.EasingStyle.Quad,
				segment.direction or Enum.EasingDirection.Out
			)
			for _, joint in self.joints do
				joint.cur = joint.from:Lerp(joint.to, eased)
			end
			if alpha >= 1 then
				local done = segment.onDone
				self:_next()
				if done then
					done()
				end
			end
		end
		self.kick = self.kick:Lerp(CFrame.identity, math.min(1, dt * 12))
	end

	-- Subtle additive breathing layer
	local t = self.idleTime
	local amount = self.idleAmount
	for name, joint in self.joints do
		local offset = joint.cur
		if name == "Root" then
			local bob = if self.isRig then math.sin(t * 2.2) * 0.06 else math.sin(t * 2.6) * 0.18
			offset = self.kick * CFrame.new(0, bob * amount, 0) * offset
		elseif name == "Waist" then
			offset = CFrame.Angles(math.rad(math.sin(t * 2.2 + 0.6) * 2 * amount), 0, 0) * offset
		elseif name == "RightShoulder" or name == "LeftShoulder" then
			offset = CFrame.Angles(math.rad(math.sin(t * 2.2 + 1.2) * 2.5 * amount), 0, 0) * offset
		end
		joint.apply(offset)
	end
end

return RigAnimator
