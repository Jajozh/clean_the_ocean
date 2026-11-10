-- Чистый массив обрывов v7: высоты клеток, пальмы берутся из карты Config/IslandMap (цифра = ярус в шагах Step над землёй),
-- водопады на самых резких южных уступах ярусов 2 и 3, пучки травы, лесенка. Без Roblox API и без random: шум только от cfg.Seed.
-- Клетка (cx, cz) покрывает [cx*C, (cx+1)*C). Высота h = толщина над землёй (верх y = 2 + h).
local Cliff = {}
Cliff.__index = Cliff

local GROUND_Y = 2
local HEIGHT_CHARS = "123456789abc"

local function hash(seed: number, n: number)
	local v = math.sin(n * 12.9898 + seed * 78.233) * 43758.5453
	return v - math.floor(v)
end

function Cliff.new(cfg, shape)
	local self = setmetatable({}, Cliff)
	self.cfg, self.shape, self.layout, self.C = cfg, shape, shape.layout, cfg.Cell
	return self
end

-- Ярус по высоте клетки: 1..3 по Tiers[i].maxH, nil для h = 0.
function Cliff:_tierOfHeight(h: number)
	if h <= 0 then
		return nil
	end
	local tiers = self.cfg.Cliff.Tiers
	for i, t in tiers do
		if h <= t.maxH then
			return i
		end
	end
	return #tiers
end

-- Блоки (кэш): склеенные по вертикали колонки одинаковой ширины и высоты: { cx0, cx1, cz0, cz1, h, tier }.
function Cliff:blocks()
	if self._blocks then
		return self._blocks
	end
	local blocks, open = {}, {}
	for _, c in self:columns() do
		local k = c.cx0 .. "," .. c.cx1 .. "," .. c.h
		local b = open[k]
		if b and b.cz1 + 1 == c.cz then
			b.cz1 = c.cz
		else
			b = { cx0 = c.cx0, cx1 = c.cx1, cz0 = c.cz, cz1 = c.cz, h = c.h, tier = self:_tierOfHeight(c.h) }
			table.insert(blocks, b)
			open[k] = b
		end
	end
	self._blocks = blocks
	return blocks
end

-- Высота клетки над землёй: 0 на песке, в низине и вне суши, иначе (номер цифры карты) * Step.
function Cliff:height(cx: number, cz: number)
	local ch = self.shape:char(cx, cz)
	local n = if ch then string.find(HEIGHT_CHARS, ch, 1, true) else nil
	return if n then n * self.cfg.Cliff.Step else 0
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
			do
				for cx0 = math.floor(b.minX / C), math.floor(b.maxX / C) do
					local h = self:height(cx0, cz)
					local drop = math.min(h - self:height(cx0, cz + 1), h - self:height(cx0 + 1, cz + 1))
					local x, z = (cx0 + 1) * C, (cz + 1) * C - 1
					if self:_tierOfHeight(h) == tier and self:height(cx0 + 1, cz) == h and drop > 0 and math.abs(x) <= 200 and self:_bodyDist(x, z) >= 24 then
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

-- Пальмы из карты: x, z, height как в карте, y = верх клетки, lean от Seed, tier по высоте клетки (0 в низине).
function Cliff:palms()
	if self._palms then
		return self._palms
	end
	local C, seed = self.C, self.cfg.Seed
	local out = {}
	for n, p in self.shape.map.palms do
		local cx, cz = math.floor(p.x / C), math.floor(p.z / C)
		local h = self:height(cx, cz)
		table.insert(out, {
			x = p.x,
			y = GROUND_Y + h,
			z = p.z,
			height = p.height,
			lean = 0.35 * hash(seed, n * 3 + 5003),
			tier = self:_tierOfHeight(h) or 0,
		})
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
