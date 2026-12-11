--!strict
-- GOLDEN MASTER: WeaponRigUtil (Avatar Joint Upgrade Safe + Zero-Impulse Live Swap)
-- Verified in Playtest across Drawn <-> Sheathed swaps with UpY=1.00 (0 ragdoll/tumble, 0 script errors).
-- Visual verification: ../resources/golden_master_greatsword_drawn_sheathed.jpg

local WeaponRigUtil = {}

export type EquipMode = "Drawn" | "Sheathed"

function WeaponRigUtil.attach(character: Model, weapon: Model, mode: EquipMode): RigidConstraint
	local handle = assert(weapon.PrimaryPart, "Weapon missing PrimaryPart (Handle): " .. weapon.Name)
	local targetAttName = if mode == "Drawn" then "RightGripAttachment" else "BodyBackAttachment"
	local weaponAttName = if mode == "Drawn" then "Grip" else "SheathGrip"

	local charAtt = character:FindFirstChild(targetAttName, true)
	assert(charAtt and charAtt:IsA("Attachment"), "Character missing Attachment: " .. targetAttName)
	local wepAtt = handle:FindFirstChild(weaponAttName)
	assert(wepAtt and wepAtt:IsA("Attachment"), "Weapon Handle missing Attachment: " .. weaponAttName)

	-- 1. CRITICAL: Disable existing RigidConstraint FIRST so PivotTo NEVER drags or ragdolls the live character!
	local constraint = handle:FindFirstChild("EquipConstraint") :: RigidConstraint?
	if constraint then
		constraint.Enabled = false
		constraint.Attachment0 = nil
		constraint.Attachment1 = nil
	end

	-- 2. Enforce combat physics safety & clear residual velocities
	for _, d in ipairs(weapon:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
			d.AssemblyLinearVelocity = Vector3.zero
			d.AssemblyAngularVelocity = Vector3.zero
		end
	end

	-- 3. Align Model pivot to Handle and snap cleanly to target attachment (moves welded Visuals in Edit & Play!)
	weapon.WorldPivot = handle.CFrame
	weapon:PivotTo(charAtt.WorldCFrame * wepAtt.CFrame:Inverse())

	-- 4. Re-bind and enable RigidConstraint AFTER snapping
	if not constraint then
		constraint = Instance.new("RigidConstraint")
		constraint.Name = "EquipConstraint"
		constraint.Parent = handle
	end
	constraint.Attachment0 = charAtt
	constraint.Attachment1 = wepAtt
	constraint.Enabled = true

	if weapon.Parent ~= character then
		weapon.Parent = character
	end
	return constraint
end

function WeaponRigUtil.setTrailEnabled(weapon: Model, enabled: boolean)
	local handle = weapon.PrimaryPart
	if not handle then
		return
	end
	local trail = handle:FindFirstChild("SwingTrail")
	if trail and trail:IsA("Trail") then
		trail.Enabled = enabled
	end
end

-- Computes verified R15 Grip, OffhandGrip, and Monster Hunter diagonal SheathGrip CFrames
-- for an upright colossal greatsword where Handle +Y = blade length, +X = cutting edge, +Z = flat face.
function WeaponRigUtil.configureStandardGreatswordAttachments(handle: BasePart)
	local tilt = math.rad(22)
	local upInRG = Vector3.new(0, math.cos(tilt), math.sin(tilt)).Unit
	local rightInRG = Vector3.new(0, -math.sin(tilt), math.cos(tilt)).Unit
	local backInRG = rightInRG:Cross(upInRG).Unit

	local grip = handle:FindFirstChild("Grip") :: Attachment?
	if grip then
		grip.CFrame = CFrame.fromMatrix(Vector3.zero, rightInRG, upInRG, backInRG):Inverse()
	end

	local offhand = handle:FindFirstChild("OffhandGrip") :: Attachment?
	if offhand then
		offhand.CFrame = CFrame.new(0, -0.68, 0.02) * CFrame.Angles(math.rad(-15), math.rad(-90), 0)
	end

	local sheath = handle:FindFirstChild("SheathGrip") :: Attachment?
	if sheath then
		local handleInBack = CFrame.new(1.15, 1.35, 0.45) * CFrame.Angles(0, 0, math.rad(145))
		sheath.CFrame = handleInBack:Inverse()
	end
end

return WeaponRigUtil
