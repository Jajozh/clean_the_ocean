-- Косяки рыб (слои 1-2) и медузы (слой 3): положение живёт как чистая функция времени, состояния нет. Без Roblox API.
-- Рыбы кружат вокруг центра косяка: слой 1 над всеми столбами, слой 2 вне прямоугольников столбов 1-го этажа (+4).
-- Медузы висят над столбами 3-го этажа.
local Fauna = {}

local WATER_Y = -2
local FISH_LAYERS, FISH_SCHOOLS, JELLY_GROUPS, JELLY_EXTRA = 2, 4, 5, 3

local function hash(seed: number, n: number)
	local v = math.sin(n * 12.9898 + seed * 78.233) * 43758.5453
	return v - math.floor(v)
end

function Fauna.schools(cfg, seabed)
	local seed, sea, s = cfg.Seed, cfg.Sea, cfg.Swim
	local minX, maxX, minZ, maxZ = -s.HalfWidth, s.HalfWidth, s.NorthZ, s.NorthZ + s.Length
	local zStart = minZ + sea.Slope.Length + 4 -- южнее ската
	local pillars = seabed:pillars()
	local list = {}
	local function add(level, kind, count, cx, depth, cz, radius, speed, phase)
		table.insert(list, { id = #list + 1, level = level, kind = kind, count = count, cx = cx, cy = WATER_Y - depth, cz = cz, radius = radius, speed = speed, phase = phase })
	end

	for level = 1, FISH_LAYERS do
		local from, to = if level == 1 then 0 else sea.Floors[level - 1], sea.Floors[level]
		for k = 1, FISH_SCHOOLS do
			local n = level * 100000 + k * 10000
			local radius = 14 + hash(seed, n + 1) * 8
			local cx, cz
			for try = 0, 299 do
				local x = minX + 6 + radius + hash(seed, n + 2 + try * 7) * (maxX - minX - 12 - 2 * radius)
				local z = zStart + radius + hash(seed, n + 3 + try * 7) * (maxZ - 6 - zStart - 2 * radius)
				local clear = true
				for _, p in pillars do
					if p.level < level and math.abs(x - p.x) < p.sizeX / 2 + 4 + radius and math.abs(z - p.z) < p.sizeZ / 2 + 4 + radius then
						clear = false
						break
					end
				end
				cx, cz = x, z
				if clear then
					break
				end
			end
			local depth = from + 8 + hash(seed, n + 4) * (to - from - 16)
			add(level, "fish", 6 + math.floor(hash(seed, n + 5) * 7), cx, depth, cz, radius, 4 + hash(seed, n + 6) * 4, hash(seed, n + 7) * 6.28)
		end
	end

	-- Медузы: JELLY_GROUPS столбов 3-го этажа по порядку хеша, в первых JELLY_EXTRA удачных группах по 2.
	local tops = {}
	for _, p in pillars do
		if p.level == 3 then
			table.insert(tops, p)
		end
	end
	local order = {}
	for i = 1, #tops do
		order[i] = i
	end
	table.sort(order, function(a, b)
		return hash(seed, 7000 + a) < hash(seed, 7000 + b)
	end)
	local extras = 0
	for g = 1, math.min(JELLY_GROUPS, #tops) do
		local p = tops[order[g]]
		local count = 1
		if extras < JELLY_EXTRA and hash(seed, 7100 + g) < 0.6 then
			count, extras = 2, extras + 1
		end
		local depth = sea.Floors[3] - 12 - hash(seed, 7200 + g) * 12 -- над верхом столба, покачивание +-4
		add(3, "jelly", count, p.x, depth, p.z, 8, 2 + hash(seed, 7300 + g) * 2, hash(seed, 7400 + g) * 6.28)
	end
	return list
end

-- Член косяка i (1..count) в момент t. yaw: поворот вокруг Y, при котором локальная ось +X смотрит по движению.
-- Скорость: горизонтально <= 0.7*speed, вертикально <= 0.26*speed, шаг за dt не больше speed*dt.
function Fauna.positionAt(school, i: number, t: number)
	local R = school.radius
	local w = school.speed / R
	local jelly = school.kind == "jelly"
	local f = i * 0.618
	local r = R * (0.4 + 0.3 * (f - math.floor(f)))
	local a = w * t + school.phase + i * 2.399
	local amp, fy = if jelly then 0.5 * R else 0.12 * R, if jelly then 0.5 * w else 1.7 * w
	return {
		x = school.cx + r * math.cos(a),
		y = school.cy + amp * math.sin(fy * t + school.phase * 2 + i),
		z = school.cz + r * math.sin(a),
		yaw = if jelly then 0 else math.atan2(-math.cos(a), -math.sin(a)),
	}
end

return Fauna
