-- Расклад бутафории вокруг острова: скалы, островки с пальмами, корабли, маяк, буи и пальмы на ярусах. Детерминированно по Config/Scenery.Seed. Без Roblox API.
-- Предмет: { kind, x, z, rot (радианы), size (по виду) }; островки несут palms = { { dx, dz, h, lean } }.
local Scenery = {}

local function rng(seed: number)
	local s = seed % 2147483647
	if s <= 0 then
		s += 2147483646
	end
	return function()
		s = (s * 48271) % 2147483647
		return s / 2147483647
	end
end

local function lerp(r: { number }, t: number): number
	return r[1] + (r[2] - r[1]) * t
end

-- Сетка для проверки зазора между предметами одного вида.
local function spacing(cell: number)
	local g = {}
	return function(x: number, z: number, gap: number): boolean -- true: место свободно
		local cx, cz = math.floor(x / cell), math.floor(z / cell)
		local reach = math.ceil(gap / cell)
		for i = cx - reach, cx + reach do
			for j = cz - reach, cz + reach do
				for _, p in g[i * 100003 + j] or {} do
					if (p[1] - x) ^ 2 + (p[2] - z) ^ 2 < gap * gap then
						return false
					end
				end
			end
		end
		return true
	end, function(x: number, z: number)
		local cx, cz = math.floor(x / cell), math.floor(z / cell)
		local k = cx * 100003 + cz
		g[k] = g[k] or {}
		table.insert(g[k], { x, z })
	end
end

-- dist(x, z): расстояние до суши в студах (большое, если дальше карты). Возвращает список предметов океана.
function Scenery.ocean(cfg, dist: (number, number) -> number): { any }
	local r = rng(cfg.Seed)
	local ex, cx, cz = cfg.Exclude, cfg.Center[1], cfg.Center[2]
	local items = {}
	local function scatter(kind: string, spec, extra: ((x: number, z: number) -> any)?)
		local free, add = spacing(math.max(8, spec.gap))
		local placed, tries = 0, 0
		while placed < spec.count and tries < spec.count * 60 do
			tries += 1
			local a, rad = r() * 2 * math.pi, lerp(spec.ring, r())
			local x, z = cx + math.cos(a) * rad, cz + math.sin(a) * rad
			local d = dist(x, z)
			local inExclude = x >= ex.x0 and x <= ex.x1 and z >= ex.z0 and z <= ex.z1
			if not inExclude and z >= cfg.NorthZ and d >= spec.clear and (spec.clearMax == nil or d <= spec.clearMax) and free(x, z, spec.gap) then
				add(x, z)
				local it = { kind = kind, x = x, z = z, rot = r() * 2 * math.pi }
				if extra then
					extra(it)
				end
				table.insert(items, it)
				placed += 1
			end
		end
	end
	scatter("rock", cfg.Rocks, function(it)
		it.size = lerp(cfg.Rocks.size, r() ^ 1.6)
	end)
	scatter("islet", cfg.Islets, function(it)
		it.size = lerp(cfg.Islets.radius, r())
		it.palms = {}
		for _ = 1, math.floor(lerp(cfg.Islets.palms, r()) + 0.5) do
			local pa, pr = r() * 2 * math.pi, r() * it.size * 0.55
			table.insert(it.palms, { dx = math.cos(pa) * pr, dz = math.sin(pa) * pr, h = lerp(cfg.Palms.height, r()), lean = (r() - 0.5) * 0.5 })
		end
	end)
	scatter("ship", cfg.Ships, function(it)
		it.size = lerp(cfg.Ships.length, r())
		it.sunk = r() < 0.5 -- половина кораблей сидит на мели с креном
	end)
	scatter("lighthouse", cfg.Lighthouse, function(it)
		it.size = cfg.Lighthouse.radius
	end)
	scatter("buoy", cfg.Buoys, function(it)
		it.size = 3
	end)
	return items
end

-- Зелень на горах (пальмы, кусты): cells = список { x, z, y } клеток уступов (центр клетки, верх y), spec = { count, gap, height, salt }.
function Scenery.onTiers(seed: number, spec, cells: { { number } }): { any }
	local r = rng(seed)
	local order = {}
	for i = 1, #cells do
		order[i] = i
	end
	for i = #order, 2, -1 do -- детерминированное перемешивание
		local j = math.floor(r() * i) + 1
		order[i], order[j] = order[j], order[i]
	end
	local free, add = spacing(math.max(8, spec.gap))
	local out = {}
	for _, i in order do
		local c = cells[i]
		if #out >= spec.count then
			break
		end
		if free(c[1], c[2], spec.gap) then
			add(c[1], c[2])
			table.insert(out, { x = c[1], z = c[2], y = c[3], rot = r() * 2 * math.pi, h = lerp(spec.height, r()), lean = (r() - 0.5) * 0.4 })
		end
	end
	return out
end

return Scenery
