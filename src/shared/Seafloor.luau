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
				y = Cave.chamberFloorY(cave, x, z)
				-- Дно пещеры неровное: камни только там, где у колонки есть дно (не в толще стены) и не на высоких уступах.
				if not y or y > cave.Top[4] + cave.Chamber.FloorLift + 24 then
					continue
				end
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
	-- Редкие растения пещеры: только в пятне света под входом (cave = true).
	local cp, n2 = cfg.CavePlants, 0
	if cp then
		local function rnd2(): number
			n2 += 1
			return hash(cfg.Seed + 1, n2)
		end
		local lx, lz = Seafloor.lightSpot(cave)
		local outer = {} -- редкие растения дальше от света: держим расстояние Gap между ними
		-- r0..r1: кольцо радиусов; gap: мин. расстояние до других редких растений (0 = без ограничения).
		local function scatter(counts, r0: number, r1: number, gap: number)
			for _, name in { "kelp", "seagrass" } do
				local k, placed = cfg.Kinds[name], 0
				local range = if name == "kelp" then cp.KelpSize else k.size
				for _ = 1, counts[name] * 40 do
					if placed >= counts[name] then
						break
					end
					local a, d = rnd2() * TAU, math.sqrt(r0 * r0 + rnd2() * (r1 * r1 - r0 * r0))
					local x, z = lx + math.cos(a) * d, lz + math.sin(a) * d
					local size, rot, tilt = range[1] + rnd2() * (range[2] - range[1]), rnd2() * TAU, (rnd2() - 0.5) * 0.4
					local y = Cave.chamberFloorY(cave, x, z)
					local free = true
					for _, o in outer do
						if (o.x - x) ^ 2 + (o.z - z) ^ 2 < gap * gap then
							free = false
						end
					end
					if free and y and y <= cave.Top[4] + cave.Chamber.FloorLift + 24 then
						local it = { kind = name, x = x, y = y, z = z, rot = rot, size = size, tilt = tilt, cave = true }
						table.insert(items, it)
						if gap > 0 then
							table.insert(outer, it)
						end
						placed += 1
					end
				end
			end
		end
		scatter(cp, 0, cp.Radius, 0)
		if cp.Outer then
			scatter(cp.Outer, cp.Radius, cp.Outer.Radius, cp.Outer.Gap)
		end
	end
	return items
end

-- Центр пятна света на дне пещеры: под входом, со сдвигом на юг, как уходит шахта (Chamber.Entrance.Lean).
function Seafloor.lightSpot(cave): (number, number)
	local zc = (cave.Crevices[1].z0 + cave.Crevices[1].z1) / 2
	return 0, zc + cave.Chamber.Entrance.Lean
end

return Seafloor
