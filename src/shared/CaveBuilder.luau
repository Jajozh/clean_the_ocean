-- Заполняет Terrain подводными уровнями из Cave (вода во всём объёме, поверх твёрдые коробки). Запускать в Edit или на сервере.
local Cave = require("./Cave")
local cfg = require("./Config/Cave")

local MATERIAL = { Sand = Enum.Material.Sand, Rock = Enum.Material.Slate, Basalt = Enum.Material.Basalt }

local function fill(terrain: Terrain, x0, x1, y0, y1, z0, z1, material: Enum.Material)
	terrain:FillBlock(CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), Vector3.new(x1 - x0, y1 - y0, z1 - z0), material)
end

return function(terrain: Terrain)
	local boxes = Cave.boxes(cfg)
	fill(terrain, -cfg.X, cfg.X, cfg.Top[4], cfg.WaterTop, cfg.ZNorth, cfg.ZSouth, Enum.Material.Water)
	for _, b in boxes do
		fill(terrain, b.x0, b.x1, b.y0, b.y1, b.z0, b.z1, MATERIAL[b.material])
		task.wait()
	end
	return #boxes
end
