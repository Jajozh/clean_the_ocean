-- Личный детерминированный мусор: клиент и сервер строят один список из seed. Без Roblox API.
local Loot = {}

function Loot.seedFor(userId: number, epoch: number): number
	return (userId * 2654435761 + epoch * 40503 + 12345) % 4294967296
end

-- xorshift32; возвращает число в [0,1).
local function rng(seed: number)
	local s = bit32.bor(seed % 4294967296, 1)
	return function()
		s = bit32.bxor(s, bit32.lshift(s, 13))
		s = bit32.bxor(s, bit32.rshift(s, 17))
		s = bit32.bxor(s, bit32.lshift(s, 5))
		return s / 4294967296
	end
end

-- Тип по весу: roll в [0, сумма весов).
local function pickType(types, roll: number): string
	for _, tp in types do
		roll -= tp.weight
		if roll < 0 then
			return tp.id
		end
	end
	return types[#types].id
end

-- Грунт под мусором: песок дна (sandTop), а на ровной суше (пляжные языки за линией воды) не ниже её верха, чтобы мусор не утонул в песке.
function Loot.groundFn(shape, cell: number, sandTop: (number, number) -> number)
	return function(x: number, z: number): number
		local cx, cz = math.floor(x / cell), math.floor(z / cell)
		local y = sandTop(x, z)
		return if shape:isLand(cx, cz) then math.max(y, shape:groundY(cx, cz)) else y
	end
end

-- Полуразмер предмета (по самой длинной стороне модели): столько места он занимает вокруг центра при любом повороте.
function Loot.radius(cfg, models, typeId: string, id: number): number
	local s = models[Loot.modelFor(cfg, typeId, id)].size
	for _, tp in cfg.Types do
		if tp.id == typeId then
			return math.max(s[1], s[2], s[3]) * tp.scale / 2
		end
	end
	return 1
end

-- Препятствия для мусора (растения и декор): коробки { x0, x1, z0, z1, y0, y1 } по осям мира. Сервер снимает их с деталей
-- и пишет строкой (encodeBoxes), клиент и сервер читают одну и ту же строку, поэтому раскладка у них совпадает до бита.
local OB_CELL, OB_PAD = 16, 8 -- сетка поиска; PAD — больше самого крупного предмета (шина ≈ 4) с зазором

function Loot.encodeBoxes(boxes): string
	local parts = table.create(#boxes)
	for i, b in boxes do
		parts[i] = string.format("%.1f,%.1f,%.1f,%.1f,%.1f,%.1f", b[1], b[2], b[3], b[4], b[5], b[6])
	end
	return table.concat(parts, ";")
end

function Loot.parseBoxes(s: string)
	local boxes = {}
	for item in string.gmatch(s, "[^;]+") do
		local b = {}
		for v in string.gmatch(item, "[^,]+") do
			table.insert(b, tonumber(v))
		end
		if #b == 6 then
			table.insert(boxes, b)
		end
	end
	return boxes
end

local function obKey(cx: number, cz: number): number
	return (cx + 32768) * 65536 + (cz + 32768)
end

function Loot.obstacles(boxes)
	local cells = {}
	for _, b in boxes do
		for cx = math.floor((b[1] - OB_PAD) / OB_CELL), math.floor((b[2] + OB_PAD) / OB_CELL) do
			for cz = math.floor((b[3] - OB_PAD) / OB_CELL), math.floor((b[4] + OB_PAD) / OB_CELL) do
				local k = obKey(cx, cz)
				cells[k] = cells[k] or {}
				table.insert(cells[k], b)
			end
		end
	end
	return cells
end

local GAP = 0.4 -- зазор между мусором и препятствием, студы

-- Выталкивает предмет из препятствий: к ближайшей стороне коробки (плавающий — ещё и вверх, если так ближе). Лежащий на дне после
-- сдвига снова ложится на дно (ground). Возвращает false, если за несколько шагов так и не вышел (застрял между препятствиями).
local function pushOut(cells, it, r: number, lift: number?, ground: ((number, number) -> number?)?): boolean
	if not cells then
		return true
	end
	for _ = 1, 8 do
		local hit = false
		for _, b in cells[obKey(math.floor(it.x / OB_CELL), math.floor(it.z / OB_CELL))] or {} do
			local g = r + GAP
			local bottom, top
			if lift then
				bottom, top = it.y - lift, it.y - lift + 2 * r
			else
				bottom, top = it.y - r, it.y + r
			end
			if it.x > b[1] - g and it.x < b[2] + g and it.z > b[3] - g and it.z < b[4] + g and top > b[5] and bottom < b[6] then
				local dl, dr, dn, ds = it.x - (b[1] - g), (b[2] + g) - it.x, it.z - (b[3] - g), (b[4] + g) - it.z
				local m = math.min(dl, dr, dn, ds)
				local up = if lift then math.huge else b[6] + g - it.y
				if up < m then
					it.y += up + 0.01
				elseif m == dl then
					it.x -= dl + 0.01
				elseif m == dr then
					it.x += dr + 0.01
				elseif m == dn then
					it.z -= dn + 0.01
				else
					it.z += ds + 0.01
				end
				if lift and ground then
					local gy = ground(it.x, it.z)
					if gy then
						it.y = gy + lift
					end
				end
				hit = true
				break
			end
		end
		if not hit then
			return true
		end
	end
	return false
end

-- Свободно ли место (тот же тест, что в pushOut, без сдвига).
local function isFree(cells, it, r: number, lift: number?): boolean
	local g = r + GAP
	local bottom, top
	if lift then
		bottom, top = it.y - lift, it.y - lift + 2 * r
	else
		bottom, top = it.y - r, it.y + r
	end
	for _, b in cells[obKey(math.floor(it.x / OB_CELL), math.floor(it.z / OB_CELL))] or {} do
		if it.x > b[1] - g and it.x < b[2] + g and it.z > b[3] - g and it.z < b[4] + g and top > b[5] and bottom < b[6] then
			return false
		end
	end
	return true
end

-- Выталкивание; если предмет зажат между препятствиями (толкает туда-обратно) — ищет свободное место по спирали вокруг исходной точки.
local function settle(cells, it, r: number, lift: number?, ground: ((number, number) -> number?)?): boolean
	local x0, y0, z0 = it.x, it.y, it.z
	if pushOut(cells, it, r, lift, ground) then
		return true
	end
	for ring = 1, 30 do
		local d = ring * 1.5
		for k = 0, 7 do
			local a = k * math.pi / 4
			it.x, it.z, it.y = x0 + math.cos(a) * d, z0 + math.sin(a) * d, y0
			if lift and ground then
				local gy = ground(it.x, it.z)
				if gy then
					it.y = gy + lift
				end
			end
			if isFree(cells, it, r, lift) then
				return true
			end
		end
	end
	it.x, it.y, it.z = x0, y0, z0
	return false
end

-- groundY(x, z) нужен зонам с OnGround (лежат на песке пляжа: y = groundY + Lift), остальным не нужен.
-- env (необязательно, Shared/TrashWorld): препятствия (мусор не заходит в растения и декор), дно и вода пещеры, щель-вход. Нужен
-- зонам с Place: "ground" — на дне (песок полки 2), "water" — в воде над дном, "caveFloor" — на каменном полу пещеры,
-- "caveWater" — в воде пещеры. У зон с Place сначала тип (от него размер), потом место; место перебирается, пока не подойдёт.
function Loot.generate(cfg, swim, seed: number, groundY: ((number, number) -> number)?, env)
	local r = rng(seed)
	for _ = 1, 8 do -- прогрев: близкие seed дают похожие первые значения
		r()
	end
	local totalWeight = 0
	for _, tp in cfg.Types do
		totalWeight += tp.weight
	end
	local cells = env and env.obstacles
	local list = {}
	for _, zone in cfg.Zones do
		local m = zone.Margin or 0
		local area = zone.Area or swim
		local x0, x1 = area.minX + m, area.maxX - m
		local z0, z1 = area.minZ + m, area.maxZ - m
		local d0, d1 = zone.Depth.min, zone.Depth.max
		local place = zone.Place
		for _ = 1, zone.Count do
			local i = #list + 1
			local it
			if not place then
				local x = x0 + r() * (x1 - x0)
				local y = cfg.SurfaceY - (d0 + r() * (d1 - d0))
				local z = z0 + r() * (z1 - z0)
				if zone.OnGround then
					y = (groundY :: any)(x, z) + zone.Lift
				end
				it = { id = i, zone = zone.id, x = x, y = y, z = z, type = pickType(cfg.Types, r() * totalWeight) }
				if env then
					settle(cells, it, env.radius(it.type, i), if zone.OnGround then zone.Lift else nil, groundY)
				end
			else
				local typeId = pickType(cfg.Types, r() * totalWeight)
				local rad = env.radius(typeId, i)
				local cave = place == "caveFloor" or place == "caveWater"
				local ground = if cave then env.caveFloor else groundY
				for _try = 1, 40 do
					local x, z = x0 + r() * (x1 - x0), z0 + r() * (z1 - z0)
					local t = r()
					if not cave and env.crevice(x, z, rad) then
						continue
					end
					local y
					if place == "ground" or place == "caveFloor" then
						local gy = (ground :: any)(x, z)
						if not gy or (cave and (env.caveVoid(x, gy + 2 * rad + 1, z) <= 0.5 or not env.caveFlat(x, z, gy))) then
							continue
						end
						y = gy + zone.Lift
					elseif place == "water" then
						local top, bottom = cfg.SurfaceY - d0, (groundY :: any)(x, z) + rad + 2
						if bottom >= top then
							continue
						end
						y = bottom + t * (top - bottom)
					else -- caveWater
						y = zone.Y[1] + t * (zone.Y[2] - zone.Y[1])
						if env.caveVoid(x, y, z) <= rad + 4 then -- запас: стены пещеры в Studio местами не совпадают с формулой
							continue
						end
					end
					it = { id = i, zone = zone.id, x = x, y = y, z = z, type = typeId }
					local lift = if place == "ground" or place == "caveFloor" then zone.Lift else nil
					if settle(cells, it, rad, lift, ground) and (cave or not env.crevice(it.x, it.z, rad)) then
						break
					end
				end
				it = it or { id = i, zone = zone.id, x = (x0 + x1) / 2, y = zone.Y and zone.Y[1] or cfg.SurfaceY - d0, z = (z0 + z1) / 2, type = typeId }
			end
			list[i] = it
		end
	end
	return list
end

-- Имя модели для предмета: детерминированно по id (клиенты видят одно и то же); перебирает модели типа по кругу с перемешиванием.
-- Бросить (и отдать в переработку) можно только полный мешок: count предметов при вместимости size.
function Loot.canThrow(count: number, size: number): boolean
	return count >= size and size > 0
end

function Loot.modelFor(cfg, typeId: string, id: number): string
	for _, tp in cfg.Types do
		if tp.id == typeId then
			return tp.models[1 + (id * 2654435761) % #tp.models]
		end
	end
	error("unknown type " .. typeId)
end

-- Покачивание в воде: (смещение по y, крен, рыскание) для предмета id в момент t. Фаза и скорость у каждого свои, амплитуды малы.
function Loot.drift(id: number, t: number): (number, number, number)
	local a = id * 12.9898
	local sp = 0.35 + (id % 7) * 0.06
	return 0.35 * math.sin(t * sp + a), 0.25 * math.sin(t * sp * 0.7 + a * 1.7), 0.4 * math.sin(t * sp * 0.5 + a * 2.3)
end

-- Клетки сетки (квадраты cell x cell по x и z) для подгрузки по радиусу.
function Loot.cellOf(x: number, z: number, cell: number): (number, number)
	return math.floor(x / cell), math.floor(z / cell)
end

function Loot.cellKey(cx: number, cz: number): number
	return (cx + 32768) * 65536 + (cz + 32768)
end

-- { [key] = { item, ... } }: каждый предмет в одной клетке.
function Loot.index(list, cell: number)
	local index = {}
	for _, item in list do
		local key = Loot.cellKey(Loot.cellOf(item.x, item.z, cell))
		local bucket = index[key]
		if not bucket then
			bucket = {}
			index[key] = bucket
		end
		table.insert(bucket, item)
	end
	return index
end

-- Ключи клеток, чей квадрат пересекает окружность радиуса radius вокруг (x, z) по xz. Ровно круг, а не квадрат: углы окна не создаём.
function Loot.cellsNear(x: number, z: number, radius: number, cell: number): { number }
	local keys = {}
	local cx0, cz0 = Loot.cellOf(x - radius, z - radius, cell)
	local cx1, cz1 = Loot.cellOf(x + radius, z + radius, cell)
	for cx = cx0, cx1 do
		for cz = cz0, cz1 do
			local nx = math.clamp(x, cx * cell, (cx + 1) * cell)
			local nz = math.clamp(z, cz * cell, (cz + 1) * cell)
			if (nx - x) ^ 2 + (nz - z) ^ 2 <= radius ^ 2 then
				table.insert(keys, Loot.cellKey(cx, cz))
			end
		end
	end
	return keys
end

local function dist(item, p)
	local dx, dy, dz = item.x - p.x, item.y - p.y, item.z - p.z
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

function Loot.pickup(cfg, list, state, id, charPos)
	local item = if type(id) == "number" then list[id] else nil
	if not item then
		return false, "unknown"
	end
	if state.collected[id] then
		return false, "collected"
	end
	if state.bag >= (state.capacity or cfg.BagSize) then -- capacity: вместимость мешка игрока с улучшениями
		return false, "full"
	end
	if dist(item, charPos) > cfg.PickupRadius + cfg.PickupSlack then
		return false, "far"
	end
	return true
end

-- ponytail: линейный скан ~3300 штук; клиент зовёт раз в нажатие E, сетка не нужна.
function Loot.nearest(cfg, list, collected, pos)
	local best, bestD = nil, cfg.PickupRadius
	for _, item in list do
		if not collected[item.id] then
			local d = dist(item, pos)
			if d <= bestD then
				best, bestD = item, d
			end
		end
	end
	return best
end

return Loot
