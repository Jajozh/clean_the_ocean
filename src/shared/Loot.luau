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

function Loot.generate(cfg, swim, seed: number)
	local r = rng(seed)
	for _ = 1, 8 do -- прогрев: близкие seed дают похожие первые значения
		r()
	end
	local nTypes = #cfg.Types
	local list = {}
	for _, zone in cfg.Zones do
		local m = zone.Margin or 0
		local area = zone.Area or swim
		local x0, x1 = area.minX + m, area.maxX - m
		local z0, z1 = area.minZ + m, area.maxZ - m
		local d0, d1 = zone.Depth.min, zone.Depth.max
		for _ = 1, zone.Count do
			local i = #list + 1
			list[i] = {
				id = i,
				zone = zone.id,
				x = x0 + r() * (x1 - x0),
				y = cfg.SurfaceY - (d0 + r() * (d1 - d0)),
				z = z0 + r() * (z1 - z0),
				type = cfg.Types[math.min(nTypes, 1 + math.floor(r() * nTypes))].id,
			}
		end
	end
	return list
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
	if state.bag >= cfg.BagSize then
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
