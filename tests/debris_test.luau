-- Контракт блестящего «разного» в воде: общий детерминированный список и выбор видимых.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Debris")
local Debris = require("../src/shared/Debris")

local test = harness.test
local SHINY = { Glass = true, Metal = true, Foil = true, Ice = true, Marble = true }
local list = Debris.generate(cfg, cfg.Seed)

test("debris: deterministic", function()
	local b = Debris.generate(cfg, cfg.Seed)
	assert(#b == #list)
	for i = 1, #list do
		assert(list[i].x == b[i].x and list[i].y == b[i].y and list[i].z == b[i].z and list[i].kind == b[i].kind and list[i].rx == b[i].rx)
	end
end)

test("debris: count is sum of zone counts", function()
	local n = 0
	for _, z in cfg.Zones do
		n += z.Count
	end
	assert(#list == n)
end)

test("debris: points inside their zones", function()
	local i = 0
	for _, z in cfg.Zones do
		for _ = 1, z.Count do
			i += 1
			local d, depth = list[i], cfg.SurfaceY - list[i].y
			assert(d.x >= z.Area.minX and d.x <= z.Area.maxX, "x")
			assert(d.z >= z.Area.minZ and d.z <= z.Area.maxZ, "z")
			assert(depth >= z.Depth.min and depth <= z.Depth.max, "depth")
		end
	end
end)

test("debris: >=5 kinds, all shiny, sizes 0.8..3.5", function()
	assert(#cfg.Kinds >= 5)
	for _, k in cfg.Kinds do
		assert(SHINY[k.material], k.id)
		assert(k.size.min >= 0.8 and k.size.max <= 3.5, k.id)
	end
	for _, d in list do
		assert(d.size >= 0.8 and d.size <= 3.5)
	end
end)

test("debris: >=50 per depth band", function()
	local bands = { 0, 0, 0 }
	for _, d in list do
		local depth = cfg.SurfaceY - d.y
		local b = if depth < 70 then 1 elseif depth < 210 then 2 else 3
		bands[b] += 1
	end
	for b = 1, 3 do
		assert(bands[b] >= 50, "band " .. b)
	end
end)

test("debris: visible is capped, sorted and within radius", function()
	local p = { x = 0, y = -30, z = 60 }
	local ids = Debris.visible(list, p, 90, 20)
	assert(#ids > 0 and #ids <= 20)
	local last = 0
	for _, id in ids do
		local d = list[id]
		local dist = math.sqrt((d.x - p.x) ^ 2 + (d.y - p.y) ^ 2 + (d.z - p.z) ^ 2)
		assert(dist <= 90 and dist >= last)
		last = dist
	end
end)
return true
