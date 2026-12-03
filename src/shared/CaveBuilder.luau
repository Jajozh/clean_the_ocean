-- Записывает берег и подводные уровни из Cave в Terrain (вода над песком и в камере 3, если water ~= false) вокселями (4 студа) с дробной заполненностью: склоны гладкие, внутри песка пустот нет.
-- Запускать в Edit (требует Roblox API). Пишет кусками по z, чтобы не раздувать память.
local Cave = require("./Cave")
local cfg = require("./Config/Cave")

local CELL, CHUNK, SUB = 4, 8, 4 -- SUB: подвыборок по z внутри вокселя (площадь, а не одна точка: иначе склон идёт волнами)
local RENDER_SHIFT = CELL / 2 -- замер raycast: Terrain рисует поверхность на полвокселя выше записанной, поэтому профиль берём на RENDER_SHIFT выше
local MATERIAL = { Sand = Enum.Material.Sand, Rock = Enum.Material.Slate, Basalt = Enum.Material.Basalt }

return function(terrain: Terrain, water: boolean?)
	local L = cfg.Level1
	local x0, y0, z0 = -cfg.X - cfg.Wall - 2, cfg.Top[4] - cfg.Floor - 1, cfg.ZNorth - L.Dry -- кратно 4
	local nx, ny, nz = (-2 * x0) // CELL, (4 - y0) // CELL, (L.ZEnd - z0) // CELL
	for zc = 0, nz - 1, CHUNK do
		local n = math.min(CHUNK, nz - zc)
		local materials, occupancy = {}, {}
		for xi = 1, nx do
			materials[xi], occupancy[xi] = {}, {}
			for yi = 1, ny do
				materials[xi][yi], occupancy[xi][yi] = table.create(n, Enum.Material.Air), table.create(n, 0)
			end
		end
		for zi = 1, n do
			local zCell = z0 + (zc + zi - 1) * CELL
			for xi = 1, nx do
				local x = x0 + (xi - 0.5) * CELL
				local subs = {}
				for k = 1, SUB do
					subs[k] = Cave.column(cfg, x, zCell + (k - 0.5) * CELL / SUB)
				end
				for yi = 1, ny do
					local cellY, sum, mat = y0 + (yi - 1) * CELL, 0, nil
					for k = 1, SUB do
						local occ, m = Cave.occupancy(subs[k], cellY + RENDER_SHIFT, CELL)
						sum += occ
						mat = mat or m
					end
					if sum > 0 then
						materials[xi][yi][zi], occupancy[xi][yi][zi] = MATERIAL[mat], sum / SUB
					elseif water ~= false and math.abs(x) <= cfg.X and cellY < cfg.WaterTop then
						materials[xi][yi][zi], occupancy[xi][yi][zi] = Enum.Material.Water, math.clamp((cfg.WaterTop - cellY) / CELL, 0, 1)
					end
				end
			end
		end
		local zMin = z0 + zc * CELL
		terrain:WriteVoxels(Region3.new(Vector3.new(x0, y0, zMin), Vector3.new(x0 + nx * CELL, y0 + ny * CELL, zMin + n * CELL)), CELL, materials, occupancy)
		task.wait()
	end
	return nx * ny * nz
end
