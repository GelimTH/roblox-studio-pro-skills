--!strict
-- GOLDEN MASTER: Interactive Monster Hunter-Style Field Gathering Node Controller
-- Verified with Node_AetherCrystalVein (explicitly segmented rock base + crystal cluster, mesh asset 77347380805796).
-- Visual verification: ../resources/golden_master_aether_node.jpg
-- Expects CollectionService tag "GatheringNode" on models containing:
--   Base (PrimaryPart, stays visible when depleted)
--   Harvestable (Folder of crystal/ore/herb parts + Lights toggled off when depleted)
--   PromptAnchor (Part with GatherPrompt, CueVfx, GatherBurst, GatherAudioPlayer -> AudioWire -> GatherEmitter)

local CollectionService = game:GetService("CollectionService")

local function setNodeState(node: Model, intact: boolean)
	local harvestable = node:FindFirstChild("Harvestable")
	local anchor = node:FindFirstChild("PromptAnchor")
	if harvestable then
		for _, d in ipairs(harvestable:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Transparency = if intact then 0 else 1
				d.CanCollide = intact
			elseif d:IsA("Light") then
				d.Enabled = intact
			end
		end
	end
	if anchor then
		local cue = anchor:FindFirstChild("CueVfx")
		if cue and cue:IsA("ParticleEmitter") then
			cue.Enabled = intact
		end
		local prompt = anchor:FindFirstChild("GatherPrompt")
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Enabled = intact
		end
	end
end

local function bindNode(node: Instance)
	if not node:IsA("Model") then
		return
	end
	local anchor = node:FindFirstChild("PromptAnchor")
	local prompt = anchor and anchor:FindFirstChild("GatherPrompt")
	if not (prompt and prompt:IsA("ProximityPrompt")) then
		return
	end

	local maxCharges = (node:GetAttribute("MaxCharges") :: number?) or 3
	local respawnSec = (node:GetAttribute("RespawnSeconds") :: number?) or 25
	local displayName = (node:GetAttribute("DisplayName") :: string?) or node.Name
	node:SetAttribute("CurrentCharges", maxCharges)

	prompt.Triggered:Connect(function(player: Player)
		local charges = (node:GetAttribute("CurrentCharges") :: number?) or 0
		if charges <= 0 then
			return
		end
		charges -= 1
		node:SetAttribute("CurrentCharges", charges)

		-- Burst VFX + modern Audio API chime with ascending pitch per harvest charge
		local burst = anchor:FindFirstChild("GatherBurst")
		if burst and burst:IsA("ParticleEmitter") then
			burst:Emit(16)
		end
		local ap = anchor:FindFirstChild("GatherAudioPlayer")
		if ap and ap:IsA("AudioPlayer") and ap.Asset ~= "" then
			ap.PlaybackSpeed = 0.92 + (maxCharges - charges) * 0.12
			ap:Play()
		end

		print(
			string.format(
				"[Gather] %s harvested %s (%d/%d left)",
				player.Name,
				tostring(node:GetAttribute("ResourceId")),
				charges,
				maxCharges
			)
		)

		if charges > 0 then
			prompt.ObjectText = string.format("%s (%d/%d)", displayName, charges, maxCharges)
		else
			setNodeState(node, false)
			task.delay(respawnSec, function()
				if node.Parent then
					node:SetAttribute("CurrentCharges", maxCharges)
					prompt.ObjectText = string.format("%s (%d/%d)", displayName, maxCharges, maxCharges)
					setNodeState(node, true)
				end
			end)
		end
	end)
end

for _, n in ipairs(CollectionService:GetTagged("GatheringNode")) do
	bindNode(n)
end
CollectionService:GetInstanceAddedSignal("GatheringNode"):Connect(bindNode)
