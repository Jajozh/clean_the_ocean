-- Чистый массив обрывов v6: три яруса неровных блоков севернее Lowland.MinZ, водопады, пальмы, пучки травы, лесенка.
-- Без Roblox API и без random: всё считается от cfg.Seed. Клетка (cx, cz) покрывает [cx*C, (cx+1)*C), ярус по z центра клетки.
-- Высота h = толщина над землёй (верх y = 2 + h); блоки: полосы по x шириной 3..8 клеток режутся по z на блоки глубиной 3..6.
local Cliff = {}
Cliff.__index = Cliff

local GROUND_Y = 2
local WIDTHS = { 4, 6, 7, 8, 8, 8, 8 } -- клетки, в сторону широких: меньше колонок
local DEPTHS = { 3, 4, 4, 5, 6 }
local PALMS = { [1] = 3, [2] = 4, [3] = 2, [0] = 3 } -- по ярусам, 0 = низина (сумма = Decor.Palms)

local function hash(seed: number, n: number)
	local v = math.sin(n * 12.9898 + seed * 78.233) * 43758.5453
	return v - math.floor(v)
end

function Cliff.new(cfg, shape)
	local self = setmetatable({}, Cliff)
	self.cfg, self.shape, self.layout, self.C = cfg, shape, shape.layout, cfg.Cell
	return self
end

local function key(cx: number, cz: number)
	return cz * 4096 + cx
end

-- Ярус по z (центр клетки или точка): 1..3, земля севернее последнего яруса относится к нему; nil южнее Tiers[1].maxZ.
function Cliff:_tier(z: number)
	local tiers = self.cfg.Cliff.Tiers
	if z >= tiers[1].maxZ then
		return nil
	end
	for i, t in tiers do
		if z >= t.minZ then
			return i
		end
	end
	return #tiers
end

-- Раскладка блоков (кэш): self._h[key] = h, self._blocks = { cx0, cx1, cz0, cz1, h, tier }.
function Cliff:_build()
	if self._blocks then
		return
	end
	local C, cfg, shape = self.C, self.cfg, self.shape
	local seed, step, tiers = cfg.Seed, cfg.Cliff.Step, cfg.Cliff.Tiers
	local b = shape:bounds()
	local x0, x1 = math.floor(b.minX / C), math.floor((b.maxX - 0.001) / C)
	local rows = {} -- по ярусам: { z0, z1 }
	for cz = math.floor(b.minZ / C), math.floor(b.maxZ / C) do
		local t = self:_tier((cz + 0.5) * C)
		if t then
			rows[t] = rows[t] or { cz, cz }
			rows[t][2] = cz
		end
	end
	local hs, blocks, n = {}, {}, 0
	local function pick(list, k)
		n += 1
		return list[1 + math.floor(hash(seed, n * 7 + k) * #list)]
	end
	for t, tier in tiers do
		local r = rows[t]
		local cx = x0
		while cx <= x1 do
			local w = math.min(pick(WIDTHS, 1), x1 - cx + 1)
			local cz = r[1]
			while cz <= r[2] do
				local d = math.min(pick(DEPTHS, 2), r[2] - cz + 1)
				local ban = {}
				for z = cz, cz + d - 1 do
					ban[hs[key(cx - 1, z)] or -1] = true
				end
				for x = cx, cx + w - 1 do
					ban[hs[key(x, cz - 1)] or -1] = true
				end
				local ok = {}
				for h = tier.minH, tier.maxH, step do
					if not ban[h] then
						table.insert(ok, h)
					end
				end
				if #ok == 0 then
					for h = tier.minH, tier.maxH, step do
						if h ~= hs[key(cx - 1, cz)] then
							table.insert(ok, h)
						end
					end
				end
				local h = pick(ok, 3)
				local land = false
				for z = cz, cz + d - 1 do
					for x = cx, cx + w - 1 do
						hs[key(x, z)] = h
						land = land or shape:isLand(x, z)
					end
				end
				if land then
					table.insert(blocks, { cx0 = cx, cx1 = cx + w - 1, cz0 = cz, cz1 = cz + d - 1, h = h, tier = t })
				end
				cz += d
			end
			cx += w
		end
	end
	self._hs, self._blocks = hs, blocks
end

-- Блоки (кэш): { cx0, cx1, cz0, cz1, h, tier }; клетки вне суши внутри прямоугольника имеют height 0.
function Cliff:blocks()
	self:_build()
	return self._blocks
end

-- Высота клетки над землёй: 0 на песке, в низине и вне суши; на ярусах кратна Step в диапазоне яруса.
function Cliff:height(cx: number, cz: number)
	self:_build()
	if not self.shape:isLand(cx, cz) then
		return 0
	end
	return self._hs[key(cx, cz)] or 0
end

-- Склеенные по строке клетки одной высоты (кэш): { cz, cx0, cx1, h }, только h > 0, без пересечений.
function Cliff:columns()
	if self._cols then
		return self._cols
	end
	local C, b = self.C, self.shape:bounds()
	local cols = {}
	for cz = math.floor(b.minZ / C), math.floor(b.maxZ / C) do
		local cur = nil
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
	for i = 1, cfg.MaxPlayers do
		local p, f = layout:basePosition(i), layout:baseFront(i)
		local u = (x - p.x) * f.z - (z - p.z) * f.x
		local v = (x - p.x) * f.x + (z - p.z) * f.z
		local dx, dz = math.max(math.abs(u) - cfg.Base.Width / 2, 0), math.max(math.abs(v) - cfg.Base.Depth / 2, 0)
		best = math.min(best, math.sqrt(dx * dx + dz * dz))
	end
	return best
end

-- Водопады: по одному на стене яруса 2 и яруса 3, на южной грани двух соседних клеток одной высоты (ширина 2 клетки),
-- перед обеими клетка строго ниже. Лучший перепад с шумом; не ближе 24 до тел и 40 друг до друга. bottomY = земля.
function Cliff:waterfalls()
	if self._falls then
		return self._falls
	end
	local C, seed = self.C, self.cfg.Seed
	local b = self.shape:bounds()
	local out = {}
	for n = 1, self.cfg.Cliff.Waterfalls do
		local tier = n + 1
		local best, bestScore
		for cz = math.floor(b.minZ / C), math.floor(b.maxZ / C) do
			if self:_tier((cz + 0.5) * C) == tier then
				for cx0 = math.floor(b.minX / C), math.floor(b.maxX / C) do
					local h = self:height(cx0, cz)
					local drop = math.min(h - self:height(cx0, cz + 1), h - self:height(cx0 + 1, cz + 1))
					local x, z = (cx0 + 1) * C, (cz + 1) * C - 1
					if h > 0 and self:height(cx0 + 1, cz) == h and drop > 0 and math.abs(x) <= 200 and self:_bodyDist(x, z) >= 24 then
						local far = true
						for _, o in out do
							far = far and (x - o.x) ^ 2 + (z - o.z) ^ 2 >= 40 * 40
						end
						local score = drop + hash(seed, cx0 * 17 + cz * 3 + n * 1000) * 3
						if far and (not bestScore or score > bestScore) then
							best, bestScore = { x = x, z = z, width = 8, topY = GROUND_Y + h, bottomY = GROUND_Y }, score
						end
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

-- Пальмы: PALMS по ярусам 1/2/3 (y = верх блока) и в низине (y = 2, tier 0). Жадный отбор: зазор 9, не ближе 8 до тел
-- и лесенки, только трава. Всего Decor.Palms.
function Cliff:palms()
	if self._palms then
		return self._palms
	end
	local C, seed, cfg = self.C, self.cfg.Seed, self.cfg
	local b, tiers = self.shape:bounds(), cfg.Cliff.Tiers
	local stairs = self:stairs()
	local out = {}
	local n = 0
	for _, t in { 3, 2, 1, 0 } do
		local z0, z1
		if t == 0 then
			z0, z1 = cfg.Lowland.MinZ + 2, cfg.Decor.WallZ - 6
		else
			z0, z1 = if t == 3 then b.minZ + 4 else tiers[t].minZ, tiers[t].maxZ - 2
		end
		local got = 0
		for _ = 1, 4000 do
			if got >= PALMS[t] then
				break
			end
			n += 1
			local x = b.minX + 8 + hash(seed, n * 3 + 5000) * (b.maxX - b.minX - 16)
			local z = z0 + hash(seed, n * 3 + 5001) * (z1 - z0)
			local cx, cz = math.floor(x / C), math.floor(z / C)
			-- не на самом ребре клетки: ступень рядом могла бы оставить ствол в воздухе
			x = (cx + 0.5) * C + (x / C - cx - 0.5) * (C - 1.2)
			z = (cz + 0.5) * C + (z / C - cz - 0.5) * (C - 1.2)
			local h = self:height(cx, cz)
			local ok = self.shape:kind(cx, cz) == "grass" and (h > 0) == (t > 0) and (t == 0 or self:_tier(z) == t) and self:_bodyDist(x, z) >= 8
			for _, s in stairs do
				ok = ok and (x - s.x) ^ 2 + (z - s.z) ^ 2 >= 8 * 8
			end
			for _, q in out do
				ok = ok and (x - q.x) ^ 2 + (z - q.z) ^ 2 >= 9 * 9
			end
			if ok then
				got += 1
				table.insert(out, {
					x = x,
					y = GROUND_Y + h,
					z = z,
					height = 14 + math.floor(hash(seed, n * 3 + 5002) * 13),
					lean = 0.35 * hash(seed, n * 3 + 5003),
					tier = t,
				})
			end
		end
	end
	self._palms = out
	return out
end

-- Пучки травы: до Cliff.Tufts штук, по одному на клетку верха, у кромки (рядом клетка ниже); y = верх.
function Cliff:tufts()
	if self._tufts then
		return self._tufts
	end
	local C, seed = self.C, self.cfg.Seed
	local cand = {}
	for _, c in self:columns() do
		for cx = c.cx0, c.cx1 do
			local low = self:height(cx - 1, c.cz) < c.h or self:height(cx + 1, c.cz) < c.h or self:height(cx, c.cz + 1) < c.h or self:height(cx, c.cz - 1) < c.h
			if low then
				table.insert(cand, { cx = cx, cz = c.cz, h = c.h, r = hash(seed, cx * 131 + c.cz * 7 + 9000) })
			end
		end
	end
	table.sort(cand, function(a, b)
		return a.r < b.r or (a.r == b.r and (a.cz < b.cz or (a.cz == b.cz and a.cx < b.cx)))
	end)
	local out = {}
	for i = 1, math.min(self.cfg.Cliff.Tufts, #cand) do
		local c = cand[i]
		table.insert(out, {
			x = (c.cx + 0.5) * C + (hash(seed, i * 3 + 9100) - 0.5) * (C - 1.5),
			y = GROUND_Y + c.h,
			z = (c.cz + 0.5) * C + (hash(seed, i * 3 + 9101) - 0.5) * (C - 1.5),
		})
	end
	self._tufts = out
	return out
end

-- Лесенка слева у границы песка и низины: 4 ступени 4 студа по z, идут на север; y = верх ступени = 2 + номер.
function Cliff:stairs()
	local z0 = self.cfg.Sand.MinZ - 4
	local out = {}
	for i = 1, 4 do
		table.insert(out, { x = self.cfg.Sand.MinX + 20, z = z0 - 4 * (i - 1), y = GROUND_Y + i })
	end
	return out
end

return Cliff
