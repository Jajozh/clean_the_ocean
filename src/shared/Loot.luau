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

-- groundY(x, z) нужен зонам с OnGround (лежат на песке пляжа: y = groundY + Lift), остальным не нужен.
function Loot.generate(cfg, swim, seed: number, groundY: ((number, number) -> number)?)
	local r = rng(seed)
	for _ = 1, 8 do -- прогрев: близкие seed дают похожие первые значения
		r()
	end
	local totalWeight = 0
	for _, tp in cfg.Types do
		totalWeight += tp.weight
	end
	local list = {}
	for _, zone in cfg.Zones do
		local m = zone.Margin or 0
		local area = zone.Area or swim
		local x0, x1 = area.minX + m, area.maxX - m
		local z0, z1 = area.minZ + m, area.maxZ - m
		local d0, d1 = zone.Depth.min, zone.Depth.max
		for _ = 1, zone.Count do
			local i = #list + 1
			local x = x0 + r() * (x1 - x0)
			local y = cfg.SurfaceY - (d0 + r() * (d1 - d0))
			local z = z0 + r() * (z1 - z0)
			if zone.OnGround then
				y = (groundY :: any)(x, z) + zone.Lift
			end
			list[i] = {
				id = i,
				zone = zone.id,
				x = x,
				y = y,
				z = z,
				type = pickType(cfg.Types, r() * totalWeight),
			}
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
