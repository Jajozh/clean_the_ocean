-- Контракт мусора: детерминированный личный список из seed и серверная проверка сбора.
local harness = require("./harness")
local islandCfg = require("../src/shared/Config/Island")
local cfg = require("../src/shared/Config/Loot")
local Layout = require("../src/shared/Layout")
local Loot = require("../src/shared/Loot")

local test = harness.test
local swim = Layout.new(islandCfg):swim()

local function listFor(userId: number, epoch: number?)
	return Loot.generate(cfg, swim, Loot.seedFor(userId, epoch or 1))
end

test("loot: same seed gives the same list (client and server agree)", function()
	local a, b = listFor(123), listFor(123)
	assert(#a == #b)
	for i = 1, #a do
		assert(a[i].id == b[i].id and a[i].x == b[i].x and a[i].y == b[i].y and a[i].z == b[i].z and a[i].type == b[i].type)
	end
end)

test("loot: different players get different lists", function()
	local a, b = listFor(1), listFor(2)
	local diff = 0
	for i = 1, math.min(#a, #b) do
		if a[i].x ~= b[i].x or a[i].z ~= b[i].z then
			diff += 1
		end
	end
	assert(diff > #a * 0.9, "lists are too similar: " .. diff)
	assert(Loot.seedFor(1, 1) ~= Loot.seedFor(1, 2), "epoch does not change the seed")
end)

local function total()
	local n = 0
	for _, z in cfg.Zones do
		n += z.Count
	end
	return n
end

local function zoneOf(n: number)
	for _, z in cfg.Zones do
		if z.id == n then
			return z
		end
	end
	error("no zone " .. n)
end

test("loot: total = sum of zone Counts, ids 1..N, known types, zone 1 first", function()
	local list = listFor(7)
	assert(#list == total(), "count " .. #list)
	assert(zoneOf(3).Count == 400 and zoneOf(1).Count == 1500)
	local types = {}
	for _, t in cfg.Types do
		types[t.id] = true
	end
	for i, item in list do
		assert(item.id == i, "id is not the index at " .. i)
		assert(types[item.type], "unknown type " .. tostring(item.type))
		assert(item.zone == (if i <= zoneOf(1).Count then 1 else 3), "bad zone at " .. i)
	end
end)

test("loot: zone 1 is inside the swim zone and its depth range", function()
	local z = zoneOf(1)
	for _, item in listFor(7) do
		if item.zone == 1 then
			assert(item.x >= swim.minX + z.Margin and item.x <= swim.maxX - z.Margin, "x outside swim zone")
			assert(item.z >= swim.minZ + z.Margin and item.z <= swim.maxZ - z.Margin, "z outside swim zone")
			local depth = cfg.SurfaceY - item.y
			assert(depth >= z.Depth.min and depth <= z.Depth.max, "bad depth " .. depth)
		end
	end
end)

test("loot: zone 3 is inside its own area and depth range", function()
	local z, n = zoneOf(3), 0
	assert(z.Area.minX == -120 and z.Area.maxX == 120 and z.Area.minZ == 330 and z.Area.maxZ == 610)
	assert(z.Depth.min == 296 and z.Depth.max == 304)
	for _, item in listFor(7) do
		if item.zone == 3 then
			n += 1
			assert(item.x >= z.Area.minX and item.x <= z.Area.maxX, "x outside area")
			assert(item.z >= z.Area.minZ and item.z <= z.Area.maxZ, "z outside area")
			local depth = cfg.SurfaceY - item.y
			assert(depth >= z.Depth.min and depth <= z.Depth.max, "bad depth " .. depth)
		end
	end
	assert(n == z.Count, "zone 3 count " .. n)
end)

test("loot: items are spread over the zone, not clumped", function()
	local list = {}
	for _, item in listFor(7) do
		if item.zone == 1 then
			table.insert(list, item)
		end
	end
	local cx, cz = (swim.minX + swim.maxX) / 2, (swim.minZ + swim.maxZ) / 2
	local q = { 0, 0, 0, 0 }
	for _, item in list do
		local i = (if item.x < cx then 1 else 2) + (if item.z < cz then 0 else 2)
		q[i] += 1
	end
	for i = 1, 4 do
		assert(q[i] > #list * 0.15, "quadrant " .. i .. " is almost empty: " .. q[i])
	end
end)

local function state(bag: number?, collected: { [number]: boolean }?)
	return { bag = bag or 0, collected = collected or {} }
end

test("pickup: accepts a near, not collected item", function()
	local list = listFor(9)
	local it = list[5]
	local ok = Loot.pickup(cfg, list, state(), it.id, { x = it.x + 1, y = it.y, z = it.z })
	assert(ok == true)
end)

test("pickup: rejects repeat, far, unknown id and a full bag, with a reason", function()
	local list = listFor(9)
	local it = list[5]
	local near = { x = it.x, y = it.y, z = it.z }
	local ok, why = Loot.pickup(cfg, list, state(0, { [it.id] = true }), it.id, near)
	assert(ok == false and why == "collected", tostring(why))
	ok, why = Loot.pickup(cfg, list, state(), it.id, { x = it.x + cfg.PickupRadius + cfg.PickupSlack + 20, y = it.y, z = it.z })
	assert(ok == false and why == "far", tostring(why))
	ok, why = Loot.pickup(cfg, list, state(), 999999, near)
	assert(ok == false and why == "unknown", tostring(why))
	ok, why = Loot.pickup(cfg, list, state(cfg.BagSize), it.id, near)
	assert(ok == false and why == "full", tostring(why))
end)

test("pickup: another player's item id does not match another player's list", function()
	local mine, theirs = listFor(1), listFor(2)
	local it = theirs[10]
	local ok = Loot.pickup(cfg, mine, state(), it.id, { x = it.x, y = it.y, z = it.z })
	assert(ok == false, "foreign position must not be reachable through the same id")
end)

test("nearest: picks the closest, skips collected, respects the radius", function()
	local list = listFor(11)
	local a = list[20]
	local pos = { x = a.x, y = a.y, z = a.z }
	local got = Loot.nearest(cfg, list, {}, pos)
	assert(got and got.id == a.id)
	local skipped = Loot.nearest(cfg, list, { [a.id] = true }, pos)
	assert(skipped == nil or skipped.id ~= a.id)
	assert(Loot.nearest(cfg, list, {}, { x = swim.minX - 500, y = 0, z = swim.minZ - 500 }) == nil)
end)

test("loot: every type has a material, at least 3 types are shiny so the flashlight glints off the trash", function()
	local shiny = { Glass = true, Metal = true, Foil = true, Marble = true, Ice = true }
	local known = { Glass = true, Metal = true, Foil = true, SmoothPlastic = true, Plastic = true, Fabric = true, Rubber = true }
	local n = 0
	for _, tp in cfg.Types do
		assert(type(tp.material) == "string" and known[tp.material], "bad material for " .. tp.id)
		if shiny[tp.material] then
			n += 1
		end
	end
	assert(n >= 3, "shiny types: " .. n)
end)

return true
