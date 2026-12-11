-- GOLDEN MASTER V3: Dauntless Hand-Painted Gouache PBR Material Pack
-- Run via execute_luau in Edit mode to instantly install the 5 verified Dauntless MaterialVariants
-- into MaterialService.DauntlessPBR in any Roblox Studio project!
-- (Generated via Tier 1 Gouache Pipeline + forge_dauntless_pbr.py + upload_image)

local MaterialService = game:GetService("MaterialService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local folder = MaterialService:FindFirstChild("DauntlessPBR")
if folder then
	folder:Destroy()
end
folder = Instance.new("Folder")
folder.Name = "DauntlessPBR"
folder.Parent = MaterialService

local GOLDEN_PACK = {
	{
		name = "Dauntless_MeadowGrass",
		base = Enum.Material.Grass,
		pattern = Enum.MaterialPattern.Organic,
		tile = 16,
		color = "rbxassetid://89448682784333",
		normal = "rbxassetid://71839112835491",
		rough = "rbxassetid://92642937848571",
		metal = "",
	},
	{
		name = "Dauntless_CarvedWood",
		base = Enum.Material.Wood,
		pattern = Enum.MaterialPattern.Regular,
		tile = 10,
		color = "rbxassetid://107091088350151",
		normal = "rbxassetid://86811658438105",
		rough = "rbxassetid://108546325175759",
		metal = "",
	},
	{
		name = "Dauntless_HunterLeather",
		base = Enum.Material.Leather,
		pattern = Enum.MaterialPattern.Organic,
		tile = 6,
		color = "rbxassetid://94030341135610",
		normal = "rbxassetid://86484952366763",
		rough = "rbxassetid://85040837451517",
		metal = "",
	},
	{
		name = "Dauntless_ForgedSteel",
		base = Enum.Material.Metal,
		pattern = Enum.MaterialPattern.Organic,
		tile = 6,
		color = "rbxassetid://115933786723749",
		normal = "rbxassetid://140558910360571",
		rough = "rbxassetid://96435176004042",
		metal = "rbxassetid://74651500068896",
	},
	{
		name = "Dauntless_CliffRock",
		base = Enum.Material.Rock,
		pattern = Enum.MaterialPattern.Organic,
		tile = 20,
		color = "rbxassetid://117461505384486",
		normal = "rbxassetid://76063550329569",
		rough = "rbxassetid://81510865208410",
		metal = "",
	},
}

for _, s in ipairs(GOLDEN_PACK) do
	local mv = Instance.new("MaterialVariant")
	mv.Name = s.name
	mv.BaseMaterial = s.base
	mv.MaterialPattern = s.pattern
	mv.StudsPerTile = s.tile
	mv.ColorMap = s.color
	mv.NormalMap = s.normal
	mv.RoughnessMap = s.rough
	mv.MetalnessMap = s.metal
	mv.Parent = folder
end

ChangeHistoryService:SetWaypoint("Install DauntlessPBR Golden Master Material Pack (V3)")
return "Installed 5 Golden Master DauntlessPBR MaterialVariants into MaterialService.DauntlessPBR!"
