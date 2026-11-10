-- Чистая геометрия морского дна под Swim: скат от пляжа и столбы-плато на трёх этажах. Без Roblox API.
-- Столбы: сетка 6 x 4 ячеек южнее ската, в каждой ячейке не более одного столба с отступом 6 от краёв
-- (так зазор >= 12 гарантирован). Ряд 0: этаж 1; ряд 1 и одна ячейка ряда 2: этаж 2; остальное: этаж 3.
local Seabed = {}
Seabed.__index = Seabed

local COLS, ROWS, PAD = 6, 4, 6
local WATER_Y = -2

local function hash(seed: number, n: number)
	local v = math.sin(n * 12.9898 + seed * 78.233) * 43758.5453
	return v - math.floor(v)
end

function Seabed.new(cfg, layout)
	local self = setmetatable({ slabs_ = {}, pillars_ = {} }, Seabed)
	local Sea, seed, swim = cfg.Sea, cfg.Seed, layout:swim()
	local bottom = WATER_Y - Sea.Bottom

	-- Скат: от северной кромки Swim на Slope.Length на юг. Первая ступень на Step ниже пляжа (2 - Drop),
	-- дальше каждая на Step ниже; последняя точно на уровне первого этажа.
	local floorY = WATER_Y - Sea.Floors[1]
	local beachY = 2 - cfg.Beach.Drop
	local n = math.ceil((beachY - floorY) / Sea.Slope.Step)
	local w = Sea.Slope.Length / n
	for i = 1, n do
		local top = math.max(beachY - Sea.Slope.Step * i, floorY)
		table.insert(self.slabs_, { x0 = swim.minX, x1 = swim.maxX, z0 = swim.minZ + w * (i - 1), z1 = swim.minZ + w * i, top = top, bottom = bottom })
	end
	local zEnd = swim.minZ + Sea.Slope.Length

	-- Сетка ячеек: x внутри Swim с отступом 8, z от конца ската (ряд 0 начинается на 2 южнее) до maxZ - 8.
	local cw = (swim.maxX - swim.minX - 16) / COLS
	local z0 = zEnd + 2
	local ch = (swim.maxZ - 8 - z0) / ROWS
	local function pick(row: number, skip: number)
		return math.floor(hash(seed, 100 + row * 10 + skip) * COLS) + 1
	end
	local skip1 = pick(0, 0)
	local down2 = pick(2, 1) -- ячейка ряда 2 с этажом 2
	local skip3a, skip3b = pick(3, 2), pick(3, 3)
	if skip3b == skip3a then
		skip3b = skip3a % COLS + 1
	end

	local function level(r: number, c: number)
		if r == 0 then
			return if c == skip1 then nil else 1
		elseif r == 1 then
			return 2
		elseif r == 2 then
			return if c == down2 then 2 else 3
		end
		return if c == skip3a or c == skip3b then nil else 3
	end

	for r = 0, ROWS - 1 do
		for c = 1, COLS do
			local l = level(r, c)
			if l then
				local k = r * COLS + c
				local innerW, innerH = cw - 2 * PAD, ch - 2 * PAD
				local sx = 30 + hash(seed, k * 4 + 1) * (math.min(innerW, 70) - 30)
				local sz = 30 + hash(seed, k * 4 + 2) * (math.min(innerH, 70) - 30)
				local offX = hash(seed, k * 4 + 3) * (innerW - sx)
				local offZ = if r == 0 then 0 else hash(seed, k * 4 + 4) * (innerH - sz) -- ряд 0 вплотную к скату
				local x0 = swim.minX + 8 + (c - 1) * cw + PAD + offX
				local zz0 = z0 + r * ch + PAD + offZ
				table.insert(self.pillars_, {
					level = l, x = x0 + sx / 2, z = zz0 + sz / 2, sizeX = sx, sizeZ = sz,
					top = WATER_Y - Sea.Floors[l], bottom = bottom,
				})
			end
		end
	end

	local function prop(l: number, salt: number)
		local list = {}
		for _, p in self.pillars_ do
			if p.level == l then
				table.insert(list, p)
			end
		end
		local p = list[math.floor(hash(seed, salt) * #list) + 1]
		return { x = p.x, z = p.z, y = p.top, level = l }
	end
	self.wreck_ = prop(2, 900)
	self.diver_ = prop(3, 901)
	return self
end

function Seabed:slabs()
	return self.slabs_
end

function Seabed:pillars()
	return self.pillars_
end

function Seabed:wreck()
	return self.wreck_
end

function Seabed:diver()
	return self.diver_
end

return Seabed
