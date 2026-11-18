-- Детерминированная раскладка подводного мира по дну (без Roblox API): морская трава, келп, валуны, галька, кораллы, камни камеры 3.
-- item: { kind, x, y, z, rot, size, tilt }; y лежит на поверхности дна Cave.floorY (камни слегка вкопаны).
local Cave = require("./Cave")

local Seafloor = {}

local TAU = 2 * math.pi

local function hash(seed: number, n: number): number
	local v = math.sin(n * 12.9898 + seed * 78.233) * 43758.5453
	return v - math.floor(v)
end

local function nearCrevice(cave, x: number, z: number, gap: number): boolean
	for _, cr in cave.Crevices do
		if math.abs(x) < cr.half + gap and z > cr.z0 - gap and z < cr.z1 + gap then
			return true
		end
	end
	return false
end

function Seafloor.generate(cave, cfg)
	local items, counter = {}, 0
	local function rnd(): number
		counter += 1
		return hash(cfg.Seed, counter)
	end
	local L = cave.Level1
	local zMin, zChamber = cave.ZNorth + L.Surf.Length, Cave.chamberStart(cave)
	-- Порядок видов фиксирован (по алфавиту), чтобы добавление вида не сдвигало остальные.
	local names = {}
	for name in cfg.Kinds do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		local k = cfg.Kinds[name]
		local placed = 0
		for _ = 1, k.count * 40 do
			if placed >= k.count then
				break
			end
			local x = (rnd() * 2 - 1) * (cave.X - cfg.Margin)
			local size = k.size[1] + rnd() * (k.size[2] - k.size[1])
			local rot, tilt = rnd() * TAU, (rnd() - 0.5) * 0.4
			local z, y
			if k.region == "chamber" then
				z = zChamber + 10 + rnd() * (L.ZEnd - zChamber - 20)
				y = cave.Top[4]
			else
				z = zMin + rnd() * (zChamber - 4 - zMin)
				y = Cave.floorY(cave, x, z)
				local depth = cave.WaterTop - y
				if depth < k.depth[1] or depth > k.depth[2] then
					continue
				end
			end
			if k.region == "chamber" or z < zChamber then
				if not nearCrevice(cave, x, z, cfg.CreviceGap) then
					local sink = if name == "rock" or name == "deepRock" then size * 0.25 else 0
					table.insert(items, { kind = name, x = x, y = y - sink, z = z, rot = rot, size = size, tilt = tilt })
					placed += 1
				end
			end
		end
	end
	return items
end

return Seafloor
