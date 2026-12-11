-- Golden Master Reference: Kinematic Skinned Boss AI Controller (ServerScriptService)
-- Adapt boss path, arena bounds, HP, and attack intervals for any rigged boss/creature.
--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")

local bossFolder = workspace:WaitForChild("ModelingShowcase", 15)
local boss = bossFolder and bossFolder:WaitForChild("Behemoth_Hunyuan21", 15) :: Model?
if not boss then
	warn("[BehemothAI] Behemoth_Hunyuan21 not found in Workspace.ModelingShowcase")
	return
end

local body = boss:WaitForChild("Body", 10) :: MeshPart?
if not body then
	warn("[BehemothAI] Body MeshPart not found")
	return
end

local bossRemotes = RS:WaitForChild("BossRemotes", 10)
local debugCmdRE = bossRemotes:WaitForChild("BossDebugCommand") :: RemoteEvent
local vfxRE = bossRemotes:WaitForChild("BossEventVfx") :: RemoteEvent
local damagedBE = bossRemotes:WaitForChild("BossDamaged") :: BindableEvent

-- Arena bounds on MeadowGround (keeps Behemoth in the open hunting ground beyond AetherRuinArchway)
local ARENA_MIN_X, ARENA_MAX_X = -46, 42
local ARENA_MIN_Z, ARENA_MAX_Z = 34, 92
local HOME_POS = Vector3.new(-2, body.Position.Y, 56)
local HOME_Y = body.Position.Y

-- State tracking
local pos = HOME_POS
local yaw = 0 -- 0 rad => LookVector (0, 0, -1) facing toward AetherRuinArchway & PlazaSpawn!
local moveSpeed = 0
local turnRate = 0
local lookYaw = 0

local state = "Idle"
local stateSeq = 0
local stateStartTime = workspace:GetServerTimeNow()
local stateDuration = 3.0
local attackDir = 1
local aiPaused = false
local hasAggroRoared = false

local bossMaxHP = 1200
local bossHP = bossMaxHP
local staggerAccum = 0
local STAGGER_THRESHOLD = 340

local attackCooldown = 0
local patrolTarget = Vector3.new(10, HOME_Y, 64)
local attackHitDone = false
local vfxFiredForState = false
local hitPlayersThisAttack: { [Player]: boolean } = {}
local lastAttackName = ""

-- Helper angle utilities
local function wrapAngle(a: number): number
	while a > math.pi do a -= math.pi * 2 end
	while a < -math.pi do a += math.pi * 2 end
	return a
end

local function forwardFromYaw(y: number): Vector3
	-- At yaw=0, Body faces -Z (0, 0, -1). CFrame.Angles(0, y, 0).LookVector = (-sin(y), 0, -cos(y))
	return Vector3.new(-math.sin(y), 0, -math.cos(y))
end

local function yawToward(fromPos: Vector3, toPos: Vector3): number
	local dx = toPos.X - fromPos.X
	local dz = toPos.Z - fromPos.Z
	if dx * dx + dz * dz < 1e-4 then
		return yaw
	end
	return math.atan2(-dx, -dz)
end

local function clampArena(p: Vector3): Vector3
	return Vector3.new(
		math.clamp(p.X, ARENA_MIN_X, ARENA_MAX_X),
		HOME_Y,
		math.clamp(p.Z, ARENA_MIN_Z, ARENA_MAX_Z)
	)
end

local function enterState(newState: string, duration: number, dir: number?)
	state = newState
	stateSeq += 1
	stateStartTime = workspace:GetServerTimeNow()
	stateDuration = duration
	if dir then
		attackDir = dir
	end
	attackHitDone = false
	vfxFiredForState = false
	table.clear(hitPlayersThisAttack)

	boss:SetAttribute("BossState", state)
	boss:SetAttribute("StateSeq", stateSeq)
	boss:SetAttribute("StateStartTime", stateStartTime)
	boss:SetAttribute("StateDuration", stateDuration)
	boss:SetAttribute("AttackDir", attackDir)
end

local function getClosestPlayer(maxDist: number): (Player?, Vector3?, number)
	local bestPlr: Player? = nil
	local bestPos: Vector3? = nil
	local bestDist = maxDist
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hrp and hrp:IsA("BasePart") and hum and hum.Health > 0 then
			local d = (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude
			if d < bestDist then
				bestDist = d
				bestPlr = plr
				bestPos = hrp.Position
			end
		end
	end
	return bestPlr, bestPos, bestDist
end

local function damageAndKnockPlayer(plr: Player, dmg: number, knockDir: Vector3, knockSpeed: number, liftSpeed: number, hitLabel: string)
	if hitPlayersThisAttack[plr] then return end
	hitPlayersThisAttack[plr] = true

	local char = plr.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (hrp and hrp:IsA("BasePart") and hum and hum.Health > 0) then return end

	-- Keep player alive at >= 15 HP in showcase mode so combat testing flows smoothly!
	local newHp = math.max(15, hum.Health - dmg)
	hum.Health = newHp

	local flat = Vector3.new(knockDir.X, 0, knockDir.Z)
	if flat.Magnitude < 0.01 then
		flat = forwardFromYaw(yaw)
	else
		flat = flat.Unit
	end

	-- Clean temporary impulse without locking Humanoid into ugly ragdoll
	local vel = flat * knockSpeed + Vector3.new(0, liftSpeed, 0)
	hrp.AssemblyLinearVelocity = vel

	vfxRE:FireClient(plr, "HunterStruck", hrp.Position, hitLabel, dmg)
end

local function pickPatrolWaypoint(): Vector3
	for _ = 1, 8 do
		local cand = Vector3.new(
			math.random(ARENA_MIN_X + 6, ARENA_MAX_X - 6),
			HOME_Y,
			math.random(50, ARENA_MAX_Z - 6)
		)
		if (cand - pos).Magnitude > 18 then
			return cand
		end
	end
	return HOME_POS
end

-- Handle Greatsword hits from CombatShowcaseServer
damagedBE.Event:Connect(function(player: Player, targetModel: Model, dmg: number, hitPos: Vector3, partLabel: string, isWeakpoint: boolean)
	if targetModel ~= boss then return end
	if state == "Defeated" then return end

	bossHP = math.max(0, bossHP - dmg)
	staggerAccum += dmg
	boss:SetAttribute("BossHP", bossHP)

	local hitRelYaw = wrapAngle(yawToward(pos, hitPos) - yaw)
	boss:SetAttribute("LastHitTime", workspace:GetServerTimeNow())
	boss:SetAttribute("LastHitYaw", hitRelYaw)

	vfxRE:FireAllClients("BossHit", hitPos, dmg, partLabel, isWeakpoint)

	-- Wake up immediately if idle/patrolling
	hasAggroRoared = true

	if bossHP <= 0 then
		staggerAccum = 0
		enterState("Defeated", 4.2, if hitRelYaw >= 0 then -1 else 1)
		vfxRE:FireAllClients("BossDefeated", pos)
	elseif staggerAccum >= STAGGER_THRESHOLD and state ~= "Stagger" then
		staggerAccum = 0
		attackCooldown = 1.1
		enterState("Stagger", 2.15, if hitRelYaw >= 0 then -1 else 1)
		vfxRE:FireAllClients("BossStagger", pos)
	end
end)

-- Optional live showcase hotkeys from client ([1]-[6]) so user can inspect any animation on demand!
debugCmdRE.OnServerEvent:Connect(function(player: Player, cmd: string)
	if typeof(cmd) ~= "string" then return end
	local _, pPos = getClosestPlayer(120)
	local dirToPlr = 1
	if pPos then
		local rel = wrapAngle(yawToward(pos, pPos) - yaw)
		dirToPlr = if rel >= 0 then 1 else -1
	end

	if cmd == "Roar" then
		enterState("Roar", 2.20, 1)
	elseif cmd == "HornCharge" then
		if pPos then yaw = yawToward(pos, pPos) end
		enterState("HornCharge", 2.45, 1)
	elseif cmd == "GroundSlam" then
		if pPos then yaw = yawToward(pos, pPos) end
		enterState("GroundSlam", 2.35, 1)
	elseif cmd == "TailWhip" then
		enterState("TailWhip", 1.95, dirToPlr)
	elseif cmd == "Stagger" then
		enterState("Stagger", 2.15, -dirToPlr)
	elseif cmd == "TogglePause" then
		aiPaused = not aiPaused
		boss:SetAttribute("AiPaused", aiPaused)
		if aiPaused then
			enterState("Idle", 999, 1)
		else
			enterState("Idle", 1.5, 1)
		end
	elseif cmd == "ResetPos" then
		pos = HOME_POS
		yaw = 0
		bossHP = bossMaxHP
		staggerAccum = 0
		boss:SetAttribute("BossHP", bossHP)
		enterState("Idle", 2.5, 1)
	end
end)

-- Gentle passive Hunter HP regen so showcase combat never stalls
task.spawn(function()
	while true do
		task.wait(1.0)
		for _, plr in ipairs(Players:GetPlayers()) do
			local char = plr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 and hum.Health < hum.MaxHealth then
				hum.Health = math.min(hum.MaxHealth, hum.Health + 6)
			end
		end
	end
end)

-- Start alive in Idle!
boss:SetAttribute("BossHP", bossHP)
boss:SetAttribute("BossMaxHP", bossMaxHP)
enterState("Idle", 2.4, 1)

RunService.Heartbeat:Connect(function(dt: number)
	dt = math.min(dt, 0.05)
	local now = workspace:GetServerTimeNow()
	local elapsed = now - stateStartTime
	attackCooldown = math.max(0, attackCooldown - dt)

	local targetPlr, targetPos, targetDist = getClosestPlayer(72)
	local desiredMoveSpeed = 0
	local desiredTurnRate = 0
	local desiredLookYaw = 0

	if targetPos then
		local relToPlr = wrapAngle(yawToward(pos, targetPos) - yaw)
		desiredLookYaw = math.clamp(relToPlr, -math.rad(50), math.rad(50))
	end

	-- === STATE MACHINE ===
	if state == "Defeated" then
		desiredMoveSpeed = 0
		desiredTurnRate = 0
		if elapsed >= stateDuration then
			-- Auto-revive with full HP and dramatic Roar for continuous showcase testing!
			bossHP = bossMaxHP
			staggerAccum = 0
			boss:SetAttribute("BossHP", bossHP)
			enterState("Roar", 2.20, 1)
		end

	elseif state == "Stagger" then
		-- Brief recoil backward during first 0.35s
		if elapsed < 0.35 then
			local back = -forwardFromYaw(yaw)
			pos = clampArena(pos + back * (10 * (1 - elapsed / 0.35)) * dt)
		end
		if elapsed >= stateDuration then
			if targetPlr and not aiPaused then
				enterState("Chase", 6.0, 1)
			else
				enterState("Idle", 2.5, 1)
			end
		end

	elseif state == "Roar" then
		-- Turn slowly toward hunter during windup
		if targetPos and elapsed < 0.45 then
			local rel = wrapAngle(yawToward(pos, targetPos) - yaw)
			desiredTurnRate = math.clamp(rel * 3.0, -2.0, 2.0)
			yaw = wrapAngle(yaw + desiredTurnRate * dt)
		end
		if not vfxFiredForState and elapsed >= 0.50 then
			vfxFiredForState = true
			local headWorld = pos + forwardFromYaw(yaw) * 7.5 + Vector3.new(0, 3.5, 0)
			vfxRE:FireAllClients("Roar", headWorld)
		end
		if elapsed >= stateDuration then
			attackCooldown = 1.15
			if targetPlr and not aiPaused then
				enterState("Chase", 8.0, 1)
			else
				enterState("Idle", 3.0, 1)
			end
		end

	elseif state == "HornCharge" then
		if elapsed < 0.85 then
			-- 0.00-0.62s track Hunter while paw-scraping, then lock direction!
			if targetPos and elapsed < 0.62 then
				local rel = wrapAngle(yawToward(pos, targetPos) - yaw)
				desiredTurnRate = math.clamp(rel * 3.4, -2.2, 2.2)
				yaw = wrapAngle(yaw + desiredTurnRate * dt)
			end
			if not vfxFiredForState and elapsed >= 0.18 then
				vfxFiredForState = true
				vfxRE:FireAllClients("ChargeWindup", pos + forwardFromYaw(yaw) * 6.0)
			end
		elseif elapsed < 1.55 then
			-- Explosive galloping forward charge!
			local tCharge = (elapsed - 0.85) / 0.70
			desiredMoveSpeed = 38 + 6 * math.sin(tCharge * math.pi)
			local fwd = forwardFromYaw(yaw)
			local nextPos = pos + fwd * desiredMoveSpeed * dt
			pos = clampArena(nextPos)
			-- Frontal gore hitbox!
			local gorePoint = pos + fwd * 9.5
			for _, plr in ipairs(Players:GetPlayers()) do
				local char = plr.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				if hrp and hrp:IsA("BasePart") then
					local flatD = (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(gorePoint.X, 0, gorePoint.Z)).Magnitude
					if flatD < 7.8 then
						local push = (hrp.Position - pos)
						damageAndKnockPlayer(plr, 22, push + fwd * 8, 52, 24, "INVESTIDA DE CHIFRES")
					end
				end
			end
		elseif elapsed < 1.95 then
			-- Heavy braking skid follow-through
			local tBrake = (elapsed - 1.55) / 0.40
			desiredMoveSpeed = 28 * (1 - tBrake) * (1 - tBrake)
			pos = clampArena(pos + forwardFromYaw(yaw) * desiredMoveSpeed * dt)
		end

		if elapsed >= stateDuration then
			attackCooldown = 1.45
			if targetPlr and not aiPaused then
				enterState("Chase", 7.0, 1)
			else
				enterState("Idle", 2.5, 1)
			end
		end

	elseif state == "GroundSlam" then
		if targetPos and elapsed < 0.65 then
			local rel = wrapAngle(yawToward(pos, targetPos) - yaw)
			desiredTurnRate = math.clamp(rel * 2.8, -1.8, 1.8)
			yaw = wrapAngle(yaw + desiredTurnRate * dt)
		end
		if not vfxFiredForState and elapsed >= 0.96 then
			vfxFiredForState = true
			local impactPos = pos + forwardFromYaw(yaw) * 7.2
			impactPos = Vector3.new(impactPos.X, 0.15, impactPos.Z)
			vfxRE:FireAllClients("GroundSlamImpact", impactPos)
			-- Radial shockwave hitbox!
			for _, plr in ipairs(Players:GetPlayers()) do
				local char = plr.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				if hrp and hrp:IsA("BasePart") then
					local flatD = (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(impactPos.X, 0, impactPos.Z)).Magnitude
					if flatD < 16.5 then
						damageAndKnockPlayer(plr, 24, hrp.Position - impactPos, 46, 26, "ESMAGAMENTO AETHER")
					end
				end
			end
		end
		if elapsed >= stateDuration then
			attackCooldown = 1.55
			if targetPlr and not aiPaused then
				enterState("Chase", 7.0, 1)
			else
				enterState("Idle", 2.5, 1)
			end
		end

	elseif state == "TailWhip" then
		if elapsed >= 0.65 and elapsed <= 1.02 then
			-- Fast sweeping body spin!
			local spinSpeed = (math.rad(165) / 0.37) * attackDir
			desiredTurnRate = spinSpeed
			yaw = wrapAngle(yaw + spinSpeed * dt)
			if not vfxFiredForState then
				vfxFiredForState = true
				vfxRE:FireAllClients("TailWhipSwing", pos)
			end
			-- Sweeping tail hitbox
			local tailCenter = pos - forwardFromYaw(yaw) * 8.5
			for _, plr in ipairs(Players:GetPlayers()) do
				local char = plr.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				if hrp and hrp:IsA("BasePart") then
					local dTail = (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(tailCenter.X, 0, tailCenter.Z)).Magnitude
					local dBody = (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude
					if dTail < 10.5 or (dBody < 15.5 and dBody > 5.0) then
						damageAndKnockPlayer(plr, 20, hrp.Position - pos, 54, 20, "CAUDADA 180Â°")
					end
				end
			end
		end
		if elapsed >= stateDuration then
			attackCooldown = 1.35
			if targetPlr and not aiPaused then
				enterState("Chase", 7.0, 1)
			else
				enterState("Idle", 2.5, 1)
			end
		end

	elseif state == "Chase" then
		if aiPaused or not targetPlr or not targetPos or targetDist > 68 then
			enterState("Idle", 2.8, 1)
		else
			local rel = wrapAngle(yawToward(pos, targetPos) - yaw)
			local maxTurn = 2.25
			desiredTurnRate = math.clamp(rel * 3.0, -maxTurn, maxTurn)
			yaw = wrapAngle(yaw + desiredTurnRate * dt)

			-- Choose positional attack when cooldown is ready!
			if attackCooldown <= 0 then
				if math.abs(rel) > math.rad(68) and targetDist < 22 then
					lastAttackName = "TailWhip"
					enterState("TailWhip", 1.95, if rel >= 0 then 1 else -1)
				elseif targetDist < 17.5 and math.abs(rel) <= math.rad(62) then
					if lastAttackName == "GroundSlam" and math.random() < 0.35 then
						lastAttackName = "TailWhip"
						enterState("TailWhip", 1.95, if math.random() < 0.5 then 1 else -1)
					else
						lastAttackName = "GroundSlam"
						enterState("GroundSlam", 2.35, 1)
					end
				elseif targetDist >= 18 and targetDist <= 40 and math.abs(rel) <= math.rad(36) then
					lastAttackName = "HornCharge"
					enterState("HornCharge", 2.45, 1)
				end
			end

			if state == "Chase" then
				-- Stalk / trot toward Hunter, slowing down slightly on sharp turns
				local turnFactor = math.clamp(1 - math.abs(rel) / math.pi, 0.35, 1.0)
				if targetDist > 12.5 then
					desiredMoveSpeed = 14.0 * turnFactor
					pos = clampArena(pos + forwardFromYaw(yaw) * desiredMoveSpeed * dt)
				else
					desiredMoveSpeed = 4.0 * turnFactor
				end
			end
		end

	elseif state == "Patrol" then
		if not aiPaused and targetPlr and targetPos and targetPos.Z >= 18 and targetDist < 42 then
			if not hasAggroRoared then
				hasAggroRoared = true
				enterState("Roar", 2.20, 1)
			else
				enterState("Chase", 8.0, 1)
			end
		else
			local toWp = Vector3.new(patrolTarget.X - pos.X, 0, patrolTarget.Z - pos.Z)
			if toWp.Magnitude < 4.0 or elapsed >= stateDuration then
				enterState("Idle", 2.8 + math.random() * 1.8, 1)
			else
				local rel = wrapAngle(yawToward(pos, patrolTarget) - yaw)
				desiredTurnRate = math.clamp(rel * 2.2, -1.45, 1.45)
				yaw = wrapAngle(yaw + desiredTurnRate * dt)
				desiredMoveSpeed = 8.2 * math.clamp(1 - math.abs(rel) / math.pi, 0.4, 1.0)
				pos = clampArena(pos + forwardFromYaw(yaw) * desiredMoveSpeed * dt)
			end
		end

	else -- Idle
		if not aiPaused then
			if targetPlr and targetPos and targetPos.Z >= 18 and targetDist < 42 then
				if not hasAggroRoared then
					hasAggroRoared = true
					enterState("Roar", 2.20, 1)
				else
					enterState("Chase", 8.0, 1)
				end
			elseif elapsed >= stateDuration then
				patrolTarget = pickPatrolWaypoint()
				enterState("Patrol", 8.5, 1)
			end
		end
	end

	-- Smoothly replicate locomotion scalars for silky client Bone animation
	local lerpA = 1 - math.exp(-dt * 10)
	moveSpeed += (desiredMoveSpeed - moveSpeed) * lerpA
	turnRate += (desiredTurnRate - turnRate) * lerpA
	lookYaw += (desiredLookYaw - lookYaw) * (1 - math.exp(-dt * 5))

	boss:SetAttribute("MoveSpeed", moveSpeed)
	boss:SetAttribute("TurnRate", turnRate)
	boss:SetAttribute("LookYaw", lookYaw)

	-- Move rigid root CFrame cleanly on MeadowGround (keeps all hurtboxes + BodySolidCore synced!)
	boss:PivotTo(CFrame.new(pos) * CFrame.Angles(0, yaw, 0))
end)

