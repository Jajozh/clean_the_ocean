-- Чистая детерминированная раскладка подводного декора по скату и столбам. Без Roblox API.
-- item: { kind, x, y, z, level, rot, size }; y точно на верхней грани. Отступ от краёв 2 (на ступени ската по z меньше: она 3.5 в глубину).
local Decor = {}
Decor.__index = Decor

local INSET, GAP, PROP_GAP = 2, 3, 8
local TAU = 2 * math.pi

local function hash(seed: number, n: number)
	local v = math.sin(n * 12.9898 + seed * 78.233) * 43758.5453
	return v - math.floor(v)
end

-- Набор kind со весами по слою.
local MIX = {
	[1] = { { "seaweed", 5 }, { "coral", 3 }, { "rock", 2 } },
	[2] = { { "coral", 4 }, { "crystal", 3 }, { "rock", 1 }, { "seaweed", 1 } },
	[3] = { { "crystal", 3 }, { "rock", 2 } },
}
-- Плотность: студов^2 на айтем и минимум на столб.
local DENSITY = { [1] = { 300, 7 }, [2] = { 250, 8 }, [3] = { 1500, 2 } }

local function pickKind(level: number, r: number)
	local mix, total = MIX[level], 0
	for _, m in mix do
		total += m[2]
	end
	r *= total
	for _, m in mix do
		r -= m[2]
		if r < 0 then
			return m[1]
		end
	end
	return mix[#mix][1]
end

function Decor.new(cfg, seabed)
	local self = setmetatable({ items_ = {} }, Decor)
	local seed, items = cfg.Seed, self.items_
	local counter = 0
	local function rnd()
		counter += 1
		return hash(seed + 31, counter)
	end
	local wreck, diver = seabed:wreck(), seabed:diver()
	local function dist(x, z, p)
		return math.sqrt((x - p.x) ^ 2 + (z - p.z) ^ 2)
	end

	-- Прямоугольник верха: центр, размеры, высота, слой.
	local function point(s)
		local ix, iz = math.min(INSET, s.sx / 2), math.min(INSET, s.sz / 2)
		return s.cx + (rnd() * 2 - 1) * (s.sx / 2 - ix), s.cz + (rnd() * 2 - 1) * (s.sz / 2 - iz)
	end
	local function add(s, kind, x, z)
		table.insert(items, { kind = kind, x = x, y = s.top, z = z, level = s.level, rot = rnd() * TAU, size = 0.8 + rnd() * 0.8 })
		s.placed[#s.placed + 1] = items[#items]
	end
	local function free(s, kind, x, z)
		if dist(x, z, wreck) < PROP_GAP or dist(x, z, diver) < PROP_GAP then
			return false
		end
		for _, o in s.placed do
			if (o.kind == kind or o.kind == "ruin" or o.kind == "skeleton") and dist(x, z, o) < (if o.kind == kind then GAP else PROP_GAP) then
				return false
			end
		end
		return true
	end
	local function scatter(s, count: number)
		for _ = 1, count do
			for _ = 1, 20 do
				local kind = pickKind(s.level, rnd())
				local x, z = point(s)
				if free(s, kind, x, z) then
					add(s, kind, x, z)
					break
				end
			end
		end
	end
	-- Одиночный предмет (руины, скелет) на столбе: от prop на расстоянии [dMin, dMax].
	local function landmark(s, kind, prop, dMin, dMax)
		for _ = 1, 200 do
			local x, z = point(s)
			local d = dist(x, z, prop)
			if d >= dMin and d <= dMax and free(s, kind, x, z) then
				add(s, kind, x, z)
				return
			end
		end
		error("no place for " .. kind)
	end

	local function surface(cx, cz, sx, sz, top, level)
		return { cx = cx, cz = cz, sx = sx, sz = sz, top = top, level = level, placed = {} }
	end
	-- Скат: по 2 айтема на ступень.
	for _, sl in seabed:slabs() do
		scatter(surface((sl.x0 + sl.x1) / 2, (sl.z0 + sl.z1) / 2, sl.x1 - sl.x0, sl.z1 - sl.z0, sl.top, 1), 2)
	end
	for _, p in seabed:pillars() do
		local s = surface(p.x, p.z, p.sizeX, p.sizeZ, p.top, p.level)
		if p.level == 2 and p.x == wreck.x and p.z == wreck.z then
			landmark(s, "ruin", wreck, 12, 40)
		elseif p.level == 3 and p.x == diver.x and p.z == diver.z then
			landmark(s, "skeleton", diver, 14, 40)
		end
		local per, min = DENSITY[p.level][1], DENSITY[p.level][2]
		scatter(s, math.max(min, math.floor(p.sizeX * p.sizeZ / per)))
	end
	return self
end

function Decor:items()
	return self.items_
end

return Decor
