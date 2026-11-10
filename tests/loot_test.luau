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

test("loot: Count items, ids 1..Count, known types", function()
	local list = listFor(7)
	assert(#list == cfg.Count, "count " .. #list)
	local types = {}
	for _, t in cfg.Types do
		types[t.id] = true
	end
	for i, item in list do
		assert(item.id == i, "id is not the index at " .. i)
		assert(types[item.type], "unknown type " .. tostring(item.type))
	end
end)

test("loot: every item is inside the swim zone and the depth range", function()
	for _, item in listFor(7) do
		assert(item.x >= swim.minX + cfg.Margin and item.x <= swim.maxX - cfg.Margin, "x outside swim zone")
		assert(item.z >= swim.minZ + cfg.Margin and item.z <= swim.maxZ - cfg.Margin, "z outside swim zone")
		local depth = cfg.SurfaceY - item.y
		assert(depth >= cfg.Depth.min and depth <= cfg.Depth.max, "bad depth " .. depth)
	end
end)

test("loot: items are spread over the zone, not clumped", function()
	local list = listFor(7)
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

return true
