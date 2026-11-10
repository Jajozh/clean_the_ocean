-- Чистый массив ступенчатых обрывов v5 в северной полосе острова (севернее Decor.WallZ).
-- Без Roblox API и без random: всё считается от cfg.Seed. Клетка (cx, cz) покрывает [cx*C, (cx+1)*C).
local Cliff = {}
Cliff.__index = Cliff

local GROUND_Y = 2

local function hash(seed: number, n: number)
	local v = math.sin(n * 12.9898 + seed * 78.233) * 43758.5453
	return v - math.floor(v)
end

function Cliff.new(cfg, shape)
	local self = setmetatable({}, Cliff)
	self.cfg, self.shape, self.layout, self.C = cfg, shape, shape.layout, cfg.Cell
	self._h = {}
	return self
end

-- Высота клетки: профиль растёт к северу и к центру, плюс шум и зубцы, квантование до Step.
function Cliff:height(cx: number, cz: number)
	local k = cz * 4096 + cx
	local cached = self._h[k]
	if cached then
		return cached
	end
	local cfg, C, seed = self.cfg, self.C, self.cfg.Seed
	local h = 0
	if cz * C < cfg.Decor.WallZ and self.shape:isLand(cx, cz) then
		local b = self.shape:bounds()
		local step, maxH = cfg.Cliff.Step, cfg.Cliff.MaxHeight
		local x, z = (cx + 0.5) * C, (cz + 0.5) * C
		local tz = math.clamp((cfg.Decor.WallZ - z) / (cfg.Decor.WallZ - b.minZ), 0, 1)
		local half = math.max(b.maxX, -b.minX)
		local cf = 1 - 0.55 * (x / half) ^ 2 -- 1 в центре, ~0.45 на краю
		local p1, p2, p3 = hash(seed, 1) * 6.28, hash(seed, 2) * 6.28, hash(seed, 3) * 6.28
		local n = 0.5 * math.sin(cx * 0.21 + p1) + 0.35 * math.sin(cx * 0.53 + cz * 0.31 + p2) + 0.25 * math.sin(cz * 0.9 + cx * 0.17 + p3)
		local raw = 8 + (maxH - 20) * tz ^ 0.75 * cf + n * 7
		h = math.floor(raw / step + 0.5) * step
		-- зубцы: редкие перепады соседних клеток на гребне
		local t = hash(seed, cx * 131 + cz * 7 + 900)
		if tz > 0.15 then
			if t > 0.9 then
				h += step
			elseif t < 0.1 then
				h -= step
			end
		end
		h = math.clamp(h, step, maxH)
		-- южная кромка полосы: ступени начинаются с Step
		if (cz + 1) * C >= cfg.Decor.WallZ then
			h = step
		end
	end
	self._h[k] = h
	return h
end

-- Склеенные по строке клетки одной высоты (кэш): { cz, cx0, cx1, h }, только h > 0, без пересечений.
function Cliff:columns()
	if self._cols then
		return self._cols
	end
	local C, b = self.C, self.shape:bounds()
	local cols, cur = {}, nil
	for cz = math.floor(b.minZ / C), math.floor(self.cfg.Decor.WallZ / C) - 1 do
		cur = nil
		for cx = math.floor(b.minX / C), math.floor((b.maxX - 0.001) / C) do
			local h = self:height(cx, cz)
			if h > 0 then
				if cur and cur.cx1 + 1 == cx and cur.h == h then
					cur.cx1 = cx
				else
					cur = { cz = cz, cx0 = cx, cx1 = cx, h = h }
					table.insert(cols, cur)
				end
			else
				cur = nil
			end
		end
	end
	self._cols = cols
	return cols
end

-- Расстояние от точки до тел хаба и баз (0 внутри).
function Cliff:_bodyDist(x: number, z: number)
	local cfg, layout, best = self.cfg, self.layout, math.huge
	for _, b in layout:hubBuildings() do
		local dx, dz = math.max(math.abs(x - b.x) - b.sizeX / 2, 0), math.max(math.abs(z - b.z) - b.sizeZ / 2, 0)
		best = math.min(best, math.sqrt(dx * dx + dz * dz))
	end
	for i = 1, 4 do
		local p, f = layout:basePosition(i), layout:baseFront(i)
		local u = (x - p.x) * f.z - (z - p.z) * f.x
		local v = (x - p.x) * f.x + (z - p.z) * f.z
		local dx, dz = math.max(math.abs(u) - cfg.Base.Width / 2, 0), math.max(math.abs(v) - cfg.Base.Depth / 2, 0)
		best = math.min(best, math.sqrt(dx * dx + dz * dz))
	end
	return best
end

-- Водопады: по одному слева и справа от центра (|x| 60..120), на южной грани террасы шириной 8 (две клетки),
-- где обе клетки одной высоты и южнее ниже. Выбирается самый высокий перепад. bottomY всегда земля.
function Cliff:waterfalls()
	if self._falls then
		return self._falls
	end
	local C, seed, cfg = self.C, self.cfg.Seed, self.cfg
	local b = self.shape:bounds()
	local out = {}
	for n = 1, cfg.Cliff.Waterfalls do
		local side = if n % 2 == 1 then -1 else 1
		local best, bestScore
		for cz = math.floor(b.minZ / C), math.floor(cfg.Decor.WallZ / C) - 2 do
			for cx = math.floor(60 / C), math.floor(120 / C) do
				local cx0 = if side < 0 then -cx - 2 else cx
				local h = self:height(cx0, cz)
				local drop = math.min(h - self:height(cx0, cz + 1), h - self:height(cx0 + 1, cz + 1))
				local x, z = (cx0 + 1) * C, (cz + 1) * C - 1
				if h > 0 and self:height(cx0 + 1, cz) == h and drop >= 8 and self:_bodyDist(x, z) >= 24 + 5 then
					local score = drop + hash(seed, cx0 * 17 + cz * 3 + n * 1000) * 3
					if not bestScore or score > bestScore then
						best, bestScore = { x = x, z = z, width = 8, topY = GROUND_Y + h, bottomY = GROUND_Y }, score
					end
				end
			end
		end
		assert(best, "no spot for a waterfall")
		table.insert(out, best)
	end
	self._falls = out
	return out
end

-- Пальмы: на верхних гранях террас (y = 2 + h) и у подножия на земле (y = 2). Жадный отбор, зазор 8 студов.
function Cliff:palms()
	if self._palms then
		return self._palms
	end
	local C, seed, cfg = self.C, self.cfg.Seed, self.cfg
	local b, wallZ = self.shape:bounds(), self.cfg.Decor.WallZ
	local out = {}
	local function try(n: number, foot: boolean)
		local x = b.minX + 8 + hash(seed, n * 3 + 5000) * (b.maxX - b.minX - 16)
		local z0, z1 = if foot then wallZ + 2 else b.minZ + 4, if foot then wallZ + 14 else wallZ - 4
		local z = z0 + hash(seed, n * 3 + 5001) * (z1 - z0)
		local cx, cz = math.floor(x / C), math.floor(z / C)
		-- не на самом ребре клетки: ступень рядом могла бы оставить ствол в воздухе
		x = (cx + 0.5) * C + (x / C - cx - 0.5) * (C - 1.2)
		z = (cz + 0.5) * C + (z / C - cz - 0.5) * (C - 1.2)
		local h = self:height(cx, cz)
		if not self.shape:isLand(cx, cz) or (h > 0) == foot or self:_bodyDist(x, z) < 8 then
			return
		end
		for _, q in out do
			if (x - q.x) ^ 2 + (z - q.z) ^ 2 < 9 * 9 then
				return
			end
		end
		table.insert(out, {
			x = x,
			y = GROUND_Y + h,
			z = z,
			height = 14 + math.floor(hash(seed, n * 3 + 5002) * 13),
			lean = 0.35 * hash(seed, n * 3 + 5003),
		})
	end
	local want, feet = cfg.Cliff.Palms, math.floor(cfg.Cliff.Palms * 0.3)
	for n = 1, 4000 do
		if #out >= feet then
			break
		end
		try(n, true)
	end
	for n = 4001, 12000 do
		if #out >= want then
			break
		end
		try(n, false)
	end
	self._palms = out
	return out
end

return Cliff
