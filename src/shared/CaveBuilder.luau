-- Записывает берег и подводные уровни из Cave в Terrain вокселями (4 студа) с дробной заполненностью: склоны гладкие, внутри песка пустот нет.
-- Запускать в Edit (требует Roblox API). Пишет кусками по z, чтобы не раздувать память.
local Cave = require("./Cave")
local cfg = require("./Config/Cave")

local CELL, CHUNK = 4, 8
local MATERIAL = { Sand = Enum.Material.Sand, Rock = Enum.Material.Slate, Basalt = Enum.Material.Basalt }

return function(terrain: Terrain)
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
			local z = z0 + (zc + zi - 0.5) * CELL
			for xi = 1, nx do
				local ivs = Cave.column(cfg, x0 + (xi - 0.5) * CELL, z)
				if #ivs > 0 then
					for yi = 1, ny do
						local occ, mat = Cave.occupancy(ivs, y0 + (yi - 1) * CELL, CELL)
						if occ > 0 then
							materials[xi][yi][zi], occupancy[xi][yi][zi] = MATERIAL[mat], occ
						end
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
