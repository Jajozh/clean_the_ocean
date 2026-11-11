-- Чистая форма острова v8: суша (песок/трава) берётся из карты Config/IslandMap (трассировка картинки), пляж опускается от рваной кромки, стена по линии.
-- Без Roblox API и без random. Суша не заходит в Swim, бухты между кромкой и Swim считаются плавательной водой.
local IslandShape = {}
IslandShape.__index = IslandShape

local LO, HI = -125, 124 -- диапазон индексов клеток (хватает с запасом)
local W = HI - LO + 1
local GROUND_Y = 2

local function key(cx: number, cz: number)
	return (cz - LO) * W + (cx - LO)
end

-- Карта: в Roblox лежит в Config рядом с модулем, в luau CLI (тесты) по относительному пути.
local function loadMap()
	local scr = (script :: any)
	if scr then
		return require(scr.Parent.Config.IslandMap)
	end
	return require("./Config/IslandMap")
end

function IslandShape.new(cfg, layout, map)
	local self = setmetatable({}, IslandShape)
	map = map or loadMap()
	local C = cfg.Cell
	assert(map.cell == C and map.originX % C == 0 and map.originZ % C == 0, "island map does not fit the cell grid")
	local swim = layout:swim()
	local cx0, cz0 = map.originX // C, map.originZ // C

	local land, list, chars = {}, {}, {}
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for j, row in map.rows do
		local cz = cz0 + j - 1
		for i = 1, #row do
			local ch, cx = string.sub(row, i, i), cx0 + i - 1
			if ch ~= "~" then
				local k = key(cx, cz)
				land[k], chars[k] = true, ch
				table.insert(list, { cx, cz })
				minX, maxX = math.min(minX, cx * C), math.max(maxX, (cx + 1) * C)
				minZ, maxZ = math.min(minZ, cz * C), math.max(maxZ, (cz + 1) * C)
			end
		end
	end

	self.cfg, self.layout, self.C, self.map = cfg, layout, C, map
	self._land, self._chars, self._list, self._swim = land, chars, list, swim
	self._bounds = { minX = minX, maxX = maxX, minZ = minZ, maxZ = maxZ }

	-- Расстояние до воды в клетках (8 соседей), только до Beach.Length: от всех клеток воды волной.
	local reach = math.ceil(cfg.Beach.Length / C) + 1
	local dist, front = {}, {}
	for _, c in list do
		for dx = -1, 1 do
			for dz = -1, 1 do
				if not land[key(c[1] + dx, c[2] + dz)] and not dist[key(c[1], c[2])] then
					dist[key(c[1], c[2])] = 1
					table.insert(front, c)
				end
			end
		end
	end
	for d = 2, reach do
		local nextFront = {}
		for _, c in front do
			for dx = -1, 1 do
				for dz = -1, 1 do
					local nx, nz = c[1] + dx, c[2] + dz
					if land[key(nx, nz)] and not dist[key(nx, nz)] then
						dist[key(nx, nz)] = d
						table.insert(nextFront, { nx, nz })
					end
				end
			end
		end
		front = nextFront
	end
	self._dist = dist
	return self
end

-- Символ карты клетки: "S" песок, "g" трава; nil вне суши.
function IslandShape:char(cx: number, cz: number)
	if cx < LO or cx > HI or cz < LO or cz > HI then
		return nil
	end
	return self._chars[key(cx, cz)]
end

function IslandShape:isLand(cx: number, cz: number)
	if cx < LO or cx > HI or cz < LO or cz > HI then
		return false
	end
	return self._land[key(cx, cz)] == true
end

-- "sand" на песке карты, "grass" на остальной суше, nil на воде.
function IslandShape:kind(cx: number, cz: number)
	local ch = self:char(cx, cz)
	return if ch == nil then nil elseif ch == "S" then "sand" else "grass"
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

-- Верх суши: 2 вдали от воды, у кромки (клетка рядом с водой) 2 - Drop, между ними линейно по расстоянию до воды.
function IslandShape:groundY(cx: number, cz: number)
	local beach = self.cfg.Beach
	local d = self._dist[key(cx, cz)]
	if not d then
		return GROUND_Y
	end
	return GROUND_Y - beach.Drop * math.clamp(1 - (d - 1) * self.C / beach.Length, 0, 1)
end

-- Вода, где можно плавать: не суша, |x| <= Swim.HalfWidth и z не севернее NorthZ - 40 клеток (бухты между кромкой и Swim).
function IslandShape:isSwimWater(cx: number, cz: number)
	if self:isLand(cx, cz) then
		return false
	end
	local s, x, z = self.cfg.Swim, (cx + 0.5) * self.C, (cz + 0.5) * self.C
	return math.abs(x) <= s.HalfWidth and z >= s.NorthZ - 40 * self.C
end

-- Невидимая стена: ряд клеток по линии z = Decor.WallZ и клетки у чужой воды (не плавательной) южнее неё.
function IslandShape:barrierCells()
	if self._barrier then
		return self._barrier
	end
	local C = self.C
	local wallRow = math.floor(self.cfg.Decor.WallZ / C)
	local out = {}
	for _, c in self._list do
		local cx, cz = c[1], c[2]
		local wall = cz == wallRow
		if cz > wallRow then
			for dx = -1, 1 do
				for dz = -1, 1 do
					if not self:isLand(cx + dx, cz + dz) and not self:isSwimWater(cx + dx, cz + dz) then
						wall = true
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
