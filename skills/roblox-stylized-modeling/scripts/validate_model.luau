-- Automated Structural QA Validator for Stylized Models (Run via execute_luau in Edit mode)
-- Edit TARGET_PATH and EXPECTED_ROLE ("Weapon" | "Prop" | "GatheringNode" | "Creature") before running.

local TARGET_PATH = "Workspace.LookDevDiorama"
local EXPECTED_ROLE = "Prop"

local function resolvePath(pathStr: string): Instance?
	local cur: Instance = game
	for seg in string.gmatch(pathStr, "[^%.]+") do
		if seg ~= "game" then
			local nxt = cur:FindFirstChild(seg)
			if not nxt then return nil end
			cur = nxt
		end
	end
	return cur
end

local target = resolvePath(TARGET_PATH)
if not target or not target:IsA("Model") then
	return "ERROR: Model not found at " .. TARGET_PATH
end

local issues = {}
local stats = { parts = 0, meshes = 0, surfaceApps = 0, attachments = 0, welds = 0, thinParts = 0, untexturedPlastic = 0 }

if not target.PrimaryPart then
	table.insert(issues, "MISSING PrimaryPart (required for reliable pivoting/equipping)")
end

local cf, size = target:GetBoundingBox()

for _, d in ipairs(target:GetDescendants()) do
	if d:IsA("BasePart") then
		stats.parts += 1
		if d:IsA("MeshPart") then
			stats.meshes += 1
		end
		local minAxis = math.min(d.Size.X, d.Size.Y, d.Size.Z)
		if d.Transparency < 0.9 and minAxis < 0.12 then
			stats.thinParts += 1
			table.insert(issues, string.format("THIN PART (<0.12 studs): %s Size=(%.2f,%.2f,%.2f)", d.Name, d.Size.X, d.Size.Y, d.Size.Z))
		end
		if EXPECTED_ROLE == "Weapon" then
			if d.Anchored then
				table.insert(issues, "WEAPON PART ANCHORED: " .. d.Name)
			end
			if d.CanCollide then
				table.insert(issues, "WEAPON PART CanCollide=true: " .. d.Name)
			end
			if not d.Massless and d ~= target.PrimaryPart then
				table.insert(issues, "WEAPON PART Massless=false: " .. d.Name)
			end
		elseif EXPECTED_ROLE == "Prop" or EXPECTED_ROLE == "GatheringNode" then
			if not d.Anchored then
				table.insert(issues, "STATIC PROP UNANCHORED: " .. d.Name)
			end
		end
		local hasSA = d:FindFirstChildOfClass("SurfaceAppearance") ~= nil
		local hasTex = d:IsA("MeshPart") and d.TextureID ~= ""
		if d.Transparency < 0.9 and not hasSA and not hasTex and d.Material == Enum.Material.Plastic and d.MaterialVariant == "" then
			stats.untexturedPlastic += 1
		end
	elseif d:IsA("SurfaceAppearance") then
		stats.surfaceApps += 1
	elseif d:IsA("Attachment") then
		stats.attachments += 1
	elseif d:IsA("WeldConstraint") then
		stats.welds += 1
	end
end

if stats.untexturedPlastic > 0 then
	table.insert(issues, string.format("%d visible part(s) still using raw default Plastic without TextureID/SurfaceAppearance/MaterialVariant", stats.untexturedPlastic))
end

if EXPECTED_ROLE == "Weapon" and target.PrimaryPart then
	for _, reqAtt in ipairs({ "Grip", "TrailBase", "TrailTip", "Tip" }) do
		if not target.PrimaryPart:FindFirstChild(reqAtt) then
			table.insert(issues, "MISSING standard weapon Attachment on PrimaryPart: " .. reqAtt)
		end
	end
end

local report = {
	string.format("=== MODEL QA: %s (%s) ===", target:GetFullName(), EXPECTED_ROLE),
	string.format("BoundingBox Size: (%.2f, %.2f, %.2f) studs | Center: (%.1f, %.1f, %.1f)", size.X, size.Y, size.Z, cf.Position.X, cf.Position.Y, cf.Position.Z),
	string.format("Counts: Parts=%d | MeshParts=%d | SurfaceAppearances=%d | Attachments=%d | Welds=%d", stats.parts, stats.meshes, stats.surfaceApps, stats.attachments, stats.welds),
	string.format("Recommended screen_capture look_at: [%.1f, %.1f, %.1f]", cf.Position.X, cf.Position.Y, cf.Position.Z),
}

if #issues == 0 then
	table.insert(report, "STATUS: PASS (0 structural issues found). Proceed to 3-angle screen_capture visual QA.")
else
	table.insert(report, string.format("STATUS: %d ISSUE(S) FOUND:", #issues))
	for _, msg in ipairs(issues) do
		table.insert(report, "  - " .. msg)
	end
end

return table.concat(report, "\n")
