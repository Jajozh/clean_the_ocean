-- Общий детерминированный блестящий декор воды. Без Roblox API.
local Debris = {}

-- xorshift32 как в Loot.luau; возвращает число в [0,1).
local function rng(seed: number)
	local s = bit32.bor(seed % 4294967296, 1)
	return function()
		s = bit32.bxor(s, bit32.lshift(s, 13))
		s = bit32.bxor(s, bit32.rshift(s, 17))
		s = bit32.bxor(s, bit32.lshift(s, 5))
		return s / 4294967296
	end
end

function Debris.generate(cfg, seed: number)
	local r = rng(seed)
	for _ = 1, 8 do
		r()
	end
	local n = #cfg.Kinds
	local list = {}
	for _, z in cfg.Zones do
		local a, d = z.Area, z.Depth
		for _ = 1, z.Count do
			local kind = cfg.Kinds[math.min(n, 1 + math.floor(r() * n))]
			local i = #list + 1
			list[i] = {
				id = i,
				x = a.minX + r() * (a.maxX - a.minX),
				y = cfg.SurfaceY - (d.min + r() * (d.max - d.min)),
				z = a.minZ + r() * (a.maxZ - a.minZ),
				kind = kind.id,
				rx = r() * 360,
				ry = r() * 360,
				rz = r() * 360,
				size = kind.size.min + r() * (kind.size.max - kind.size.min),
			}
		end
	end
	return list
end

-- ids ближайших в радиусе, по возрастанию расстояния, не больше maxActive.
function Debris.visible(list, pos, radius: number, maxActive: number)
	local found = {}
	local r2 = radius * radius
	-- ponytail: линейный проход ~1500 штук раз в 0.3 с; сетка, если понадобится больше.
	for _, d in list do
		local dx, dy, dz = d.x - pos.x, d.y - pos.y, d.z - pos.z
		local q = dx * dx + dy * dy + dz * dz
		if q <= r2 then
			table.insert(found, { d.id, q })
		end
	end
	table.sort(found, function(a, b)
		return a[2] < b[2]
	end)
	local ids = {}
	for i = 1, math.min(#found, maxActive) do
		ids[i] = found[i][1]
	end
	return ids
end

return Debris
