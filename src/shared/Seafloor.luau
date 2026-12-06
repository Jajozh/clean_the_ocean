-- Детерминированная раскладка подводного мира по дну (без Roblox API): валуны, галька, камни камеры 3 и заглушки растений по уровням.
-- item: { kind, x, y, z, rot, size, tilt }; y лежит на поверхности дна Cave.floorY (камни слегка вкопаны). Растения — см. Seafloor.plants.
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
					if not k.skip then
						table.insert(items, { kind = name, x = x, y = y - sink, z = z, rot = rot, size = size, tilt = tilt })
					end
					placed += 1
				end
			end
		end
	end
	for _, it in Seafloor.plants(cave, cfg) do
		table.insert(items, it)
	end
	return items
end

-- Заглушки растений по уровням (cfg.Plants): item { kind = "plant", species, variant, shape, w, h, x, y, z, rot, level, cave? }.
-- w × h × w — размер заглушки (у "box" w == h). Вид выбирается по весу уровня среди тех, кто растёт на этой глубине.
function Seafloor.plants(cave, cfg)
	local P = cfg.Plants
	local out = {}
	if not P then
		return out
	end
	local n = 0
	local function rnd(): number
		n += 1
		return hash(P.Seed, n)
	end
	-- Виды по алфавиту (порядок не зависит от таблицы), расцветки тоже.
	local names = {}
	for name in P.Species do
		table.insert(names, name)
	end
	table.sort(names)
	local variants = {}
	for _, name in names do
		local list = {}
		for v in P.Species[name].Variants do
			table.insert(list, v)
		end
		table.sort(list)
		variants[name] = list
	end
	local function pickSpecies(level: number, depth: number): string?
		local total = 0
		for _, name in names do
			local s = P.Species[name]
			if s.weight[level] > 0 and depth >= s.depth[1] and depth <= s.depth[2] then
				total += s.weight[level]
			end
		end
		if total <= 0 then
			return nil
		end
		local r = rnd() * total
		for _, name in names do
			local s = P.Species[name]
			if s.weight[level] > 0 and depth >= s.depth[1] and depth <= s.depth[2] then
				r -= s.weight[level]
				if r <= 0 then
					return name
				end
			end
		end
		return names[#names]
	end
	local function make(level: number, name: string, x: number, y: number, z: number)
		local s = P.Species[name]
		local list = variants[name]
		local variant = list[math.floor(rnd() * #list) % #list + 1]
		local w, h
		if s.shape == "tall" then
			w, h = s.w[1] + rnd() * (s.w[2] - s.w[1]), s.h[1] + rnd() * (s.h[2] - s.h[1])
		else
			w = s.size[1] + rnd() * (s.size[2] - s.size[1])
			h = w
		end
		return { kind = "plant", species = name, variant = variant, shape = s.shape, w = w, h = h, x = x, y = y, z = z, rot = rnd() * TAU, level = level }
	end
	local L = cave.Level1
	local halfX = cave.X - cfg.Margin
	-- Уровни 1 и 2: случайная точка дна в своей полосе z, вид — по глубине точки.
	local bands = { { cave.ZNorth + L.Surf.Length, L.Plateau1End }, { L.Plateau1End, P.Levels[2].zTo } }
	for level = 1, 2 do
		local placed, z0, z1 = 0, bands[level][1], bands[level][2]
		for _ = 1, P.Levels[level].count * 40 do
			if placed >= P.Levels[level].count then
				break
			end
			local x, z = (rnd() * 2 - 1) * halfX, z0 + rnd() * (z1 - z0)
			if not nearCrevice(cave, x, z, cfg.CreviceGap) then
				local y = Cave.floorY(cave, x, z)
				local name = pickSpecies(level, cave.WaterTop - y)
				if name then
					table.insert(out, make(level, name, x, y, z))
					placed += 1
				end
			end
		end
	end
	-- Уровень 3: дно пещеры; Inner — в пятне света под входом, остальные по кольцу до Outer, не ближе Gap друг к другу.
	local C = P.Levels[3]
	local lx, lz = Seafloor.lightSpot(cave)
	local placed, spread = 0, {}
	for _ = 1, C.count * 60 do
		if placed >= C.count then
			break
		end
		local inner = placed < C.Inner
		local r0, r1 = if inner then 0 else C.Radius, if inner then C.Radius else C.Outer
		local a, d = rnd() * TAU, math.sqrt(r0 * r0 + rnd() * (r1 * r1 - r0 * r0))
		local x, z = lx + math.cos(a) * d, lz + math.sin(a) * d
		local y = Cave.chamberFloorY(cave, x, z)
		local free = true
		if not inner then
			for _, o in spread do
				if (o.x - x) ^ 2 + (o.z - z) ^ 2 < C.Gap * C.Gap then
					free = false
				end
			end
		end
		-- дно неровное: не в толще стены и не на высоких уступах
		if free and y and y <= cave.Top[4] + cave.Chamber.FloorLift + 24 then
			local name = pickSpecies(3, cave.WaterTop - y)
			if name then
				local it = make(3, name, x, y, z)
				it.cave = true
				table.insert(out, it)
				if not inner then
					table.insert(spread, it)
				end
				placed += 1
			end
		end
	end
	return out
end

-- Центр пятна света на дне пещеры: под входом, со сдвигом на юг, как уходит шахта (Chamber.Entrance.Lean).
function Seafloor.lightSpot(cave): (number, number)
	local zc = (cave.Crevices[1].z0 + cave.Crevices[1].z1) / 2
	return 0, zc + cave.Chamber.Entrance.Lean
end

return Seafloor
