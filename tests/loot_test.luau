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
	assert(zoneOf(3).Count == 400 and zoneOf(1).Count == 1500 and zoneOf(2).Count == 700 and zoneOf(4).Count == 700)
	local types = {}
	for _, t in cfg.Types do
		types[t.id] = true
	end
	for i, item in list do
		assert(item.id == i, "id is not the index at " .. i)
		assert(types[item.type], "unknown type " .. tostring(item.type))
		assert(item.zone == (if i <= 1500 then 1 elseif i <= 1900 then 3 elseif i <= 2600 then 2 else 4), "bad zone at " .. i)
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

-- Дно по всей глубине: зоны 2 и 4 добавлены в конец, поэтому id зон 1 и 3 не сдвинулись.
local function checkZone(n: number, a, d0: number, d1: number)
	local z, c = zoneOf(n), 0
	assert(z.Area.minX == a[1] and z.Area.maxX == a[2] and z.Area.minZ == a[3] and z.Area.maxZ == a[4], "area of zone " .. n)
	assert(z.Depth.min == d0 and z.Depth.max == d1, "depth of zone " .. n)
	for _, item in listFor(7) do
		if item.zone == n then
			c += 1
			assert(item.x >= a[1] and item.x <= a[2] and item.z >= a[3] and item.z <= a[4], "xz outside zone " .. n)
			local depth = cfg.SurfaceY - item.y
			assert(depth >= d0 and depth <= d1, "bad depth " .. depth)
		end
	end
	assert(c == 700, "zone " .. n .. " count " .. c)
end

test("loot: zone 2 (shelf 2 and water above)", function()
	checkZone(2, { -120, 120, 110, 320 }, 40, 134)
end)

test("loot: zone 4 (water column above shelf 3)", function()
	checkZone(4, { -120, 120, 330, 610 }, 140, 296)
end)

test("loot: zones are appended in order 1,3,2,4", function()
	local order = {}
	for _, z in cfg.Zones do
		table.insert(order, z.id)
	end
	assert(table.concat(order, ",") == "1,3,2,4", table.concat(order, ","))
end)

-- Golden: значения seed(7,1) до добавления зон 2 и 4; зоны 1 и 3 не должны измениться.
test("loot: zones 1 and 3 keep their golden items", function()
	local golden = {
		{ 1, 1, -23.273357385769486, -23.098741114139557, 100.40937958657742, "shoe" },
		{ 2, 1, -37.050214498303831, -56.672643855214119, 235.07235367875546, "tire" },
		{ 1500, 1, 75.920698982663453, -23.104216322302818, 138.43238571286201, "tire" },
		{ 1501, 3, -39.567024651914835, -304.89646097272635, 482.2783677559346, "bag" },
		{ 1502, 3, 70.849282164126635, -303.14408540353179, 574.94193577207625, "tire" },
		{ 1900, 3, -15.529517512768507, -304.48918854445219, 448.59949376434088, "can" },
	}
	local list = listFor(7)
	for _, g in golden do
		local it = list[g[1]]
		assert(it.zone == g[2] and it.type == g[6], "zone/type at " .. g[1])
		assert(math.abs(it.x - g[3]) < 1e-9 and math.abs(it.y - g[4]) < 1e-9 and math.abs(it.z - g[5]) < 1e-9, "pos at " .. g[1])
	end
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
