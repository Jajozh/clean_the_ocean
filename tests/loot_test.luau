-- Контракт мусора: детерминированный личный список из seed и серверная проверка сбора.
local harness = require("./harness")
local islandCfg = require("../src/shared/Config/Island")
local cfg = require("../src/shared/Config/Loot")
local Layout = require("../src/shared/Layout")
local Loot = require("../src/shared/Loot")
local caveCfg = require("../src/shared/Config/Cave")
local Cave = require("../src/shared/Cave")
local Models = require("../src/shared/Config/TrashModels")

local test = harness.test
local swim = Layout.new(islandCfg):swim()

local shape = require("../src/shared/IslandShape").new(islandCfg, Layout.new(islandCfg))
local ground = Loot.groundFn(shape, islandCfg.Cell, function(x, z)
	return Cave.sandTop(caveCfg, x, z)
end)

-- Окружение без препятствий (их снимает сервер с мира); для проверки выталкивания — одна коробка в зоне 6.
local TrashWorld = require("../src/shared/TrashWorld")
local env = TrashWorld("")
local BOX = { -10, 10, 400, 420, -80, -60 } -- коробка на дне уровня 1 (дно ≈ -70)

local cache = {}
local function listFor(userId: number, epoch: number?)
	local key = userId .. ":" .. (epoch or 1)
	cache[key] = cache[key] or Loot.generate(cfg, swim, Loot.seedFor(userId, epoch or 1), ground, env)
	return cache[key]
end

test("loot: same seed gives the same list (client and server agree)", function()
	local a, b = listFor(123), Loot.generate(cfg, swim, Loot.seedFor(123, 1), ground, TrashWorld(""))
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
		local zone = if i <= 1500 then 1 elseif i <= 1900 then 3 elseif i <= 2600 then 2 elseif i <= 3300 then 4 elseif i <= 3550 then 5 elseif i <= 13550 then 6 else nil
		assert(zone == nil or item.zone == zone, "bad zone at " .. i)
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

test("loot: zones are appended in order 1,3,2,4,5,6,7,8,9,10,11", function()
	local order = {}
	for _, z in cfg.Zones do
		table.insert(order, z.id)
	end
	assert(table.concat(order, ",") == "1,3,2,4,5,6,7,8,9,10,11", table.concat(order, ","))
end)

test("loot: no gap on level 1: every 50-stud band from the shore to the drop has trash on the seabed", function()
	local bands = {}
	for _, it in listFor(7) do
		if it.zone == 5 or it.zone == 6 or it.zone == 11 then
			local b = math.floor(it.z / 50)
			bands[b] = (bands[b] or 0) + 1
		end
	end
	for b = 2, 29 do -- z 100..1500
		assert((bands[b] or 0) > 200, ("band z %d..%d has %d"):format(b * 50, b * 50 + 50, bands[b] or 0))
	end
end)

-- Уровни 2 и 3: дно, вода, пол и вода пещеры.
test("loot: level 2 seabed (zone 7) lies on the ground, never in the crevice", function()
	local n = 0
	for _, it in listFor(7) do
		if it.zone == 7 then
			n += 1
			assert(math.abs(it.x) <= 120 and it.z >= 1500 and it.z <= 1975, "outside level 2")
			assert(math.abs(it.y - (ground(it.x, it.z) + 0.6)) < 1e-9, "not on the ground")
			assert(not env.crevice(it.x, it.z, 0), "in the crevice")
		end
	end
	assert(n == 3850, "count " .. n)
end)

test("loot: level 2 water (zone 8) floats between the seabed and the surface", function()
	for _, it in listFor(7) do
		if it.zone == 8 then
			assert(it.y < cfg.SurfaceY - 4 + 1e-9 and it.y > ground(it.x, it.z), ("bad height %.1f"):format(it.y))
		end
	end
end)

test("loot: cave floor (zone 9) lies on the floor with water above; cave water (zone 10) is inside the cave", function()
	local n9, n10 = 0, 0
	for _, it in listFor(7) do
		if it.zone == 9 then
			n9 += 1
			local f = Cave.caveFloor(caveCfg, it.x, it.z)
			assert(f and math.abs(it.y - (f + 0.6)) < 1e-6, "not on the cave floor")
		elseif it.zone == 10 then
			n10 += 1
			assert(Cave.chamberVoid(caveCfg, it.x, it.y, it.z, caveCfg.Top[3]) > 0, "inside rock")
		end
	end
	assert(n9 == 3700 and n10 == 7150, n9 .. " " .. n10)
end)

test("loot: trash is pushed out of obstacles (plants, decor) and stays on the ground", function()
	local boxed = TrashWorld(Loot.encodeBoxes({ BOX }))
	local list = Loot.generate(cfg, swim, Loot.seedFor(7, 1), ground, boxed)
	local moved = 0
	for i, it in list do
		if it.zone == 6 then
			local r = boxed.radius(it.type, it.id)
			local inside = it.x > BOX[1] - r and it.x < BOX[2] + r and it.z > BOX[3] - r and it.z < BOX[4] + r
			assert(not inside, ("item %d is inside the box"):format(i))
			assert(math.abs(it.y - (ground(it.x, it.z) + 0.6)) < 1e-9, "pushed item left the ground")
			local plain = listFor(7)[i]
			if plain.x ~= it.x or plain.z ~= it.z then
				moved += 1
			end
		end
	end
	assert(moved > 0, "nothing was in the box")
end)

-- Golden: значения seed(7,1); позиции зон 1 и 3 не должны меняться (тип пересчитан при добавлении типа food).
test("loot: zones 1 and 3 keep their golden items", function()
	local golden = {
		{ 1, 1, -23.273357385769486, -23.098741114139557, 100.40937958657742, "shoe" },
		{ 2, 1, -37.050214498303831, -56.672643855214119, 235.07235367875546, "food" },
		{ 1500, 1, 75.920698982663453, -23.104216322302818, 138.43238571286201, "food" },
		{ 1501, 3, -39.567024651914835, -304.89646097272635, 482.2783677559346, "bag" },
		{ 1502, 3, 70.849282164126635, -303.14408540353179, 574.94193577207625, "food" },
		{ 1900, 3, -15.529517512768507, -304.48918854445219, 448.59949376434088, "can" },
	}
	local list = listFor(7)
	for _, g in golden do
		local it = list[g[1]]
		assert(it.zone == g[2] and it.type == g[6], "zone/type at " .. g[1])
		assert(math.abs(it.x - g[3]) < 1e-9 and math.abs(it.y - g[4]) < 1e-9 and math.abs(it.z - g[5]) < 1e-9, "pos at " .. g[1])
	end
end)

-- Линия, с которой начинается мусор: кромка воды перед базами (красная линия пользователя).
local SHORE_Z = 52

test("loot: nothing lies on the beach: all trash starts at the shore line", function()
	for _, item in listFor(7) do
		assert(item.z >= SHORE_Z, ("zone %d item on the beach at z %.1f"):format(item.zone, item.z))
	end
end)

test("loot: shore zone 5 runs from the line to the level-1 seabed and lies on the ground, never buried under the beach", function()
	local n, nearest, onLand = 0, math.huge, 0
	for _, item in listFor(7) do
		if item.zone == 5 then
			n += 1
			nearest = math.min(nearest, item.z)
			assert(item.z <= 90 and math.abs(item.x) <= 120, "outside the shore strip")
			assert(math.abs(item.y - (ground(item.x, item.z) + 0.6)) < 1e-9, "not on the ground")
			local cx, cz = math.floor(item.x / islandCfg.Cell), math.floor(item.z / islandCfg.Cell)
			if shape:isLand(cx, cz) then
				onLand += 1
				assert(item.y >= shape:groundY(cx, cz), "buried in the beach")
			end
		end
	end
	assert(n == 250, "count " .. n)
	assert(nearest < SHORE_Z + 2, "gap after the line: first at " .. nearest)
	assert(onLand > 0, "expected some trash on the sand tongues past the line")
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

test("models: every type lists existing models with a mesh, texture and positive size; one global scale keeps real proportions", function()
	for _, tp in cfg.Types do
		assert(#tp.models >= 1, "no models for " .. tp.id)
		for _, name in tp.models do
			local m = Models[name]
			assert(m, "unknown model " .. name)
			assert(m.mesh:match("^rbxassetid://%d+$") and m.tex:match("^rbxassetid://%d+$"), "bad ids " .. name)
			assert(m.size[1] > 0 and m.size[2] > 0 and m.size[3] > 0, "size " .. name)
		end
	end
end)

test("loot: type frequencies follow weights, big tires are rare", function()
	local counts, n, wsum = {}, 0, 0
	for _, it in listFor(7) do
		counts[it.type] = (counts[it.type] or 0) + 1
		n += 1
	end
	for _, tp in cfg.Types do
		wsum += tp.weight
	end
	for _, tp in cfg.Types do
		local share = (counts[tp.id] or 0) / n
		assert(math.abs(share - tp.weight / wsum) < 0.02, ("%s share %.3f"):format(tp.id, share))
	end
	assert((counts.tire or 0) / n < 0.06, "too many tires")
end)

test("models: per-type scale gives real proportions: tire > shoe > bottle > can, every model 1..9 studs long", function()
	local function longest(name, tp)
		return math.max(table.unpack(Models[name].size)) * tp.scale
	end
	local byId = {}
	for _, tp in cfg.Types do
		byId[tp.id] = tp
		assert(type(tp.scale) == "number" and tp.scale > 0, "scale of " .. tp.id)
		for _, name in tp.models do
			local l = longest(name, tp)
			assert(l >= 1 and l <= 9, ("%s is %.1f studs"):format(name, l))
		end
	end
	local tire = longest("Tire_Voxel_Flat", byId.tire)
	local shoe = longest("Sneaker_Voxel_Black", byId.shoe)
	local bottle = longest("Bottle_Voxel", byId.bottle)
	local can = longest("Can_Voxel_Tuna_Blue", byId.can)
	assert(tire > shoe and shoe > bottle and bottle > can, ("%.1f %.1f %.1f %.1f"):format(tire, shoe, bottle, can))
	assert(Models.Can_Voxel_Tuna_Blue.size[1] * byId.can.scale < Models.Bottle_Voxel.size[2] * byId.bottle.scale, "can wider than a bottle is tall")
end)

test("models: Loot.modelFor is deterministic by item id and uses every model of the type", function()
	for _, tp in cfg.Types do
		local seen, n = {}, 0
		for id = 1, 600 do
			local a, b = Loot.modelFor(cfg, tp.id, id), Loot.modelFor(cfg, tp.id, id)
			assert(a == b, "not deterministic")
			if not seen[a] then
				seen[a], n = true, n + 1
			end
		end
		assert(n == #tp.models, ("%s uses %d of %d models"):format(tp.id, n, #tp.models))
	end
end)

test("drift: water sway is deterministic, bounded and differs between items and over time", function()
	local maxY, maxA = 0, 0
	local differs, moves = false, false
	for id = 1, 200 do
		for t = 0, 30, 0.5 do
			local dy, roll, yaw = Loot.drift(id, t)
			maxY, maxA = math.max(maxY, math.abs(dy)), math.max(maxA, math.abs(roll), math.abs(yaw))
			local dy2 = Loot.drift(id, t)
			assert(dy == dy2, "not deterministic")
		end
		differs = differs or Loot.drift(id, 1) ~= Loot.drift(id + 1, 1)
		moves = moves or Loot.drift(id, 0) ~= Loot.drift(id, 3)
	end
	assert(maxY <= 0.6 and maxA <= 0.5, ("too wide: %.2f %.2f"):format(maxY, maxA))
	assert(differs and moves, "static or in lockstep")
end)

test("zone 6: 10000 pieces on the level-1 seabed, under water, inside x and z of level 1", function()
	local n = 0
	for _, item in listFor(7) do
		if item.zone == 6 then
			n += 1
			assert(math.abs(item.x) <= 120 and item.z >= 90 and item.z <= 1240, "outside level 1")
			assert(math.abs(item.y - (Cave.sandTop(caveCfg, item.x, item.z) + 0.6)) < 1e-9, "not on the seabed")
			assert(item.y < cfg.SurfaceY, "above water")
		end
	end
	assert(n == 10000, "count " .. n)
end)

test("stream: index puts every item in exactly one cell and cellsNear covers every item within the radius", function()
	local list = listFor(7)
	local S = cfg.Stream
	local index = Loot.index(list, S.Cell)
	local seen = {}
	for _, items in index do
		for _, it in items do
			assert(not seen[it.id], "item in two cells")
			seen[it.id] = true
		end
	end
	assert(#list == (function() local c = 0 for _ in seen do c += 1 end return c end)(), "item missing from index")
	for _, p in { { 0, 30 }, { -120, 600 }, { 55, 1200 }, { 3, 3 } } do
		local keys = {}
		for _, k in Loot.cellsNear(p[1], p[2], S.Radius, S.Cell) do
			keys[k] = true
		end
		for _, it in list do
			if (it.x - p[1]) ^ 2 + (it.z - p[2]) ^ 2 <= S.Radius ^ 2 then
				local cx, cz = Loot.cellOf(it.x, it.z, S.Cell)
				assert(keys[Loot.cellKey(cx, cz)], "item in radius but its cell is not returned")
			end
		end
	end
end)

test("stream: the radius window holds a bounded number of pieces anywhere on level 1", function()
	local list, S = listFor(7), cfg.Stream
	local index = Loot.index(list, S.Cell)
	local worst = 0
	for z = 20, 1240, 90 do
		local n = 0
		for _, k in Loot.cellsNear(0, z, S.Radius, S.Cell) do
			n += if index[k] then #index[k] else 0
		end
		worst = math.max(worst, n)
	end
	assert(worst <= 3500, "too many pieces around the player: " .. worst)
end)

test("loot: only a full bag can be thrown", function()
	assert(Loot.canThrow(25, 25) and Loot.canThrow(30, 25), "full or over capacity (capacity lowered) is full")
	assert(not Loot.canThrow(24, 25) and not Loot.canThrow(0, 25))
	assert(not Loot.canThrow(0, 0), "a zero-size bag is not a full bag")
end)

return true
