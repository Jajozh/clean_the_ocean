-- Бутафория вокруг острова: расклад детерминирован, держится вне острова и южной зоны сбора, виды в нужном числе. Без Roblox API.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Scenery")
local ocean = require("../src/shared/Config/Ocean")
local islandCfg = require("../src/shared/Config/Island")
local OceanFloor = require("../src/shared/OceanFloor")
local Layout = require("../src/shared/Layout")
local IslandShape = require("../src/shared/IslandShape")
local Scenery = require("../src/shared/Scenery")

local test = harness.test

local shape = IslandShape.new(islandCfg, Layout.new(islandCfg))
local N = ocean.Near
local C = islandCfg.Cell
local cx0, cz0, nx, nz = N.x0 // C, N.z0 // C, (N.x1 - N.x0) // C, (N.z1 - N.z0) // C
local field = OceanFloor.distance(function(cx, cz)
	return shape:isLand(cx, cz)
end, cx0, cz0, nx, nz, C)
local function dist(x: number, z: number): number
	local i, j = math.floor(x / C) - cx0, math.floor(z / C) - cz0
	if i < 0 or j < 0 or i >= nx or j >= nz then
		return 1e9
	end
	return field[j * nx + i + 1]
end

local items = Scenery.ocean(cfg, dist)

local function count(kind: string)
	local n = 0
	for _, it in items do
		if it.kind == kind then
			n += 1
		end
	end
	return n
end

test("scenery: deterministic for a seed and different for another", function()
	local again = Scenery.ocean(cfg, dist)
	assert(#again == #items and again[7].x == items[7].x and again[#again].z == items[#items].z)
	local other = Scenery.ocean(setmetatable({ Seed = cfg.Seed + 1 }, { __index = cfg }), dist)
	assert(other[1].x ~= items[1].x or other[1].z ~= items[1].z)
end)

test("scenery: every kind is there in a sensible number, one lighthouse", function()
	assert(count("lighthouse") == 1, "lighthouses " .. count("lighthouse"))
	assert(count("ship") >= 2 and count("islet") >= 6 and count("buoy") >= 12 and count("rock") >= 70, "rocks " .. count("rock") .. " buoys " .. count("buoy"))
	assert(#items <= 400, "too many scenery items " .. #items)
end)

test("scenery: nothing stands on the island, inside the clear distance, or in the southern collection zone", function()
	local ex = cfg.Exclude
	local clear = { rock = cfg.Rocks.clear, islet = cfg.Islets.clear, ship = cfg.Ships.clear, lighthouse = cfg.Lighthouse.clear, buoy = cfg.Buoys.clear }
	for _, it in items do
		assert(not (it.x >= ex.x0 and it.x <= ex.x1 and it.z >= ex.z0 and it.z <= ex.z1), ("%s at %d,%d is in the exclusion zone"):format(it.kind, it.x, it.z))
		assert(dist(it.x, it.z) >= clear[it.kind], ("%s too close to the shore: %.0f"):format(it.kind, dist(it.x, it.z)))
		assert(not OceanFloor.inRect(ocean.Skip, it.x, it.z), "scenery in the cave zone")
		assert(it.x > N.x0 and it.x < N.x1 and it.z > N.z0 and it.z < N.z1, "scenery outside the ocean box")
	end
	assert(ex.x0 <= ocean.Skip.x0 and ex.x1 >= ocean.Skip.x1 and ex.z1 >= ocean.Skip.z1, "exclusion must cover the whole cave zone")
end)

test("scenery: nothing behind the island (the player never sees it)", function()
	local north = shape:bounds().minZ
	assert(cfg.NorthZ >= north - 16 and cfg.NorthZ <= north + 16, "cut line must be at the north edge of the island")
	for _, it in items do
		assert(it.z >= cfg.NorthZ, ("%s behind the island at z %.0f"):format(it.kind, it.z))
	end
end)

test("scenery: items of one kind keep their gap, buoys stay near the coast", function()
	local spec = { rock = cfg.Rocks, islet = cfg.Islets, ship = cfg.Ships, buoy = cfg.Buoys }
	for i, a in items do
		for j = i + 1, #items do
			local b = items[j]
			if a.kind == b.kind and spec[a.kind] then
				assert((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2 >= spec[a.kind].gap ^ 2 - 1e-6, a.kind .. " too close")
			end
		end
		if a.kind == "buoy" then
			assert(dist(a.x, a.z) <= cfg.Buoys.clearMax, "buoy too far from the coast")
		end
	end
end)

test("scenery: islets carry palms inside their radius", function()
	for _, it in items do
		if it.kind == "islet" then
			assert(#it.palms >= cfg.Islets.palms[1] - 1 and #it.palms <= cfg.Islets.palms[2] + 1)
			for _, p in it.palms do
				assert(math.sqrt(p.dx ^ 2 + p.dz ^ 2) <= it.size, "palm off the islet")
				assert(p.h >= cfg.Palms.height[1] and p.h <= cfg.Palms.height[2])
			end
		end
	end
end)

test("greenery: a few big palms and many bushes on the mountain tops, spaced, deterministic", function()
	local cells = {}
	for _, r in shape:runs() do
		if r.y > 2 then
			for cx = r.cx0, r.cx1 do
				table.insert(cells, { (cx + 0.5) * C, (r.cz + 0.5) * C, r.y })
			end
		end
	end
	for _, spec in { cfg.Palms, cfg.Bushes } do
		local list = Scenery.onTiers(cfg.Seed + spec.salt, spec, cells)
		assert(#list == spec.count, "count " .. #list .. " of " .. spec.count)
		for i, p in list do
			assert(p.y > 2)
			for j = i + 1, #list do
				assert((p.x - list[j].x) ^ 2 + (p.z - list[j].z) ^ 2 >= spec.gap ^ 2 - 1e-6, "too close")
			end
			assert(p.h >= spec.height[1] and p.h <= spec.height[2])
		end
		local again = Scenery.onTiers(cfg.Seed + spec.salt, spec, cells)
		assert(again[5].x == list[5].x and again[#again].z == list[#list].z)
	end
	assert(cfg.Palms.count <= 30, "the picture has few big palms, not a forest")
end)

return true
