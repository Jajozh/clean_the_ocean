-- Чистая форма острова v6: облако (эллипс с шумом на севере, прямой юг до Swim), песок/трава, пляж, стена по линии.
-- Без Roblox API и без random: всё считается от cfg.Seed.
local IslandShape = {}
IslandShape.__index = IslandShape

local LO, HI = -100, 99 -- диапазон индексов клеток (хватает с запасом)
local W = HI - LO + 1
local GROUND_Y = 2

-- Детерминированное число 0..1 от целого n.
local function hash(seed: number, n: number)
	local v = math.sin(n * 12.9898 + seed * 78.233) * 43758.5453
	return v - math.floor(v)
end

local function key(cx: number, cz: number)
	return (cz - LO) * W + (cx - LO)
end

function IslandShape.new(cfg, layout)
	local self = setmetatable({}, IslandShape)
	local C, seed, isl = cfg.Cell, cfg.Seed, cfg.Island
	local swim = layout:swim()
	local ph = {}
	for k = 1, 4 do
		ph[k] = hash(seed, k) * 2 * math.pi
	end
	local freq, amp = { 3, 5, 8, 13 }, { 0.4, 0.3, 0.2, 0.1 }

	-- Суша по центру клетки: севернее CenterZ эллипс, радиус которого смещён шумом по углу (до Island.Noise студов);
	-- южнее прямоугольник шириной 2 * SemiX (край с шумом по z) до северной кромки Swim; южнее неё суши нет.
	local function isLandAt(x: number, z: number)
		if z >= swim.minZ then
			return false
		end
		if z >= isl.CenterZ then
			local n = 0
			for k = 1, 4 do
				n += amp[k] * math.sin(freq[k] * z / 40 + ph[k])
			end
			return math.abs(x) <= isl.SemiX + isl.Noise * n
		end
		local u, v = x / isl.SemiX, (z - isl.CenterZ) / isl.SemiZ
		local t = math.atan2(v, u)
		local n = 0
		for k = 1, 4 do
			n += amp[k] * math.sin(freq[k] * t + ph[k])
		end
		local rloc = math.sqrt((isl.SemiX * math.cos(t)) ^ 2 + (isl.SemiZ * math.sin(t)) ^ 2)
		return math.sqrt(u * u + v * v) <= 1 + isl.Noise * n / rloc
	end

	local land, list = {}, {}
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for cz = LO, HI do
		for cx = LO, HI do
			if isLandAt((cx + 0.5) * C, (cz + 0.5) * C) then
				land[key(cx, cz)] = true
				table.insert(list, { cx, cz })
				minX, maxX = math.min(minX, cx * C), math.max(maxX, (cx + 1) * C)
				minZ, maxZ = math.min(minZ, cz * C), math.max(maxZ, (cz + 1) * C)
			end
		end
	end

	self.cfg, self.layout, self.C, self._seed = cfg, layout, C, seed
	self._land, self._list, self._swim = land, list, swim
	self._bounds = { minX = minX, maxX = maxX, minZ = minZ, maxZ = maxZ }
	return self
end

function IslandShape:isLand(cx: number, cz: number)
	if cx < LO or cx > HI or cz < LO or cz > HI then
		return false
	end
	return self._land[key(cx, cz)] == true
end

-- "sand" в прямоугольнике cfg.Sand (по центру клетки), "grass" на остальной суше, nil на воде.
function IslandShape:kind(cx: number, cz: number)
	if not self:isLand(cx, cz) then
		return nil
	end
	local sand, x, z = self.cfg.Sand, (cx + 0.5) * self.C, (cz + 0.5) * self.C
	return if z >= sand.MinZ and x >= sand.MinX and x <= sand.MaxX then "sand" else "grass"
end

function IslandShape:bounds()
	return self._bounds
end

-- Строковые прогоны подряд идущей суши (кэш).
function IslandShape:runs()
	if self._runs then
		return self._runs
	end
	local runs, cur = {}, nil
	for _, c in self._list do
		local cx, cz = c[1], c[2]
		local y, kind = self:groundY(cx, cz), self:kind(cx, cz)
		if cur and cur.cz == cz and cur.cx1 + 1 == cx and cur.y == y and cur.kind == kind then
			cur.cx1 = cx
		else
			cur = { cz = cz, cx0 = cx, cx1 = cx, y = y, kind = kind }
			table.insert(runs, cur)
		end
	end
	self._runs = runs
	return runs
end

-- Верх суши: 2 на ровной суше, в полосе пляжа плавно вниз до 2 - Drop (зависит только от строки).
function IslandShape:groundY(cx: number, cz: number)
	local beach, start = self.cfg.Beach, self._swim.minZ - self.cfg.Beach.Length
	local t = math.clamp(((cz + 0.5) * self.C - start) / beach.Length, 0, 1)
	return GROUND_Y - beach.Drop * t
end

-- Невидимая стена: ряд клеток по линии z = Decor.WallZ и клетки у чужой воды (не Swim) южнее неё.
function IslandShape:barrierCells()
	if self._barrier then
		return self._barrier
	end
	local C, s = self.C, self._swim
	local wallRow = math.floor(self.cfg.Decor.WallZ / C)
	local out = {}
	for _, c in self._list do
		local cx, cz = c[1], c[2]
		local wall = cz == wallRow
		if cz > wallRow then
			for dx = -1, 1 do
				for dz = -1, 1 do
					if not self:isLand(cx + dx, cz + dz) then
						local x, z = (cx + dx + 0.5) * C, (cz + dz + 0.5) * C
						if not (x >= s.minX and x <= s.maxX and z >= s.minZ and z <= s.maxZ) then
							wall = true
						end
					end
				end
			end
		end
		if wall then
			table.insert(out, { cx = cx, cz = cz })
		end
	end
	self._barrier = out
	return out
end

return IslandShape
