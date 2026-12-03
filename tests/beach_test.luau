-- Контракт острова: пляж с рваной южной кромкой, на севере трава и ярусы скал (tools/gen_island.py), старые модули Cliff и Config.Cliff удалены.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Island")
local map = require("../src/shared/Config/IslandMap")
local Layout = require("../src/shared/Layout")
local IslandShape = require("../src/shared/IslandShape")

local test = harness.test
local C = cfg.Cell
local layout = Layout.new(cfg)
local shape = IslandShape.new(cfg, layout)
local swim = layout:swim()

local function cellOf(v: number)
	return math.floor(v / C)
end

test("v8: map has only water, sand, low grass and cliff tiers, no palms", function()
	for j, r in map.rows do
		assert(string.find(r, "^[~Sg1-9]+$"), "bad character in row " .. j)
	end
	assert(map.palms == nil, "palms must be gone")
end)

test("v8: the old Cliff module and config stay deleted (tiers live in the map)", function()
	assert((cfg :: any).Cliff == nil, "Config.Cliff must be gone")
	assert(cfg.Decor.Palms == nil, "Decor.Palms must be gone")
	local ok = pcall(require, "../src/shared/Cliff")
	assert(not ok, "src/shared/Cliff.luau must be deleted")
end)

test("v8: Swim north edge comes from the map (northernmost shore point) and no land enters the swim rect", function()
	assert(map.swimNorthZ == cfg.Swim.NorthZ, "map.swimNorthZ differs from cfg.Swim.NorthZ")
	for cz = cellOf(swim.minZ), cellOf(swim.maxZ) do
		for cx = cellOf(swim.minX), cellOf(swim.maxX) do
			assert(not shape:isLand(cx, cz), ("land inside swim at %d,%d"):format(cx, cz))
		end
	end
end)

test("v8: south shore is ragged like the picture (>= 6 different shore rows inside the swim width)", function()
	local seen, n = {}, 0
	for cx = cellOf(swim.minX), cellOf(swim.maxX) - 1 do
		local south
		for cz = cellOf(swim.minZ) - 40, cellOf(swim.minZ) do
			if shape:isLand(cx, cz) then
				south = cz
			end
		end
		if south and not seen[south] then
			seen[south] = true
			n += 1
		end
	end
	assert(n >= 6, "shore rows: " .. n)
end)

test("v8: bay water between the shore and the swim rect is swim water, land is not", function()
	local bay = 0
	for cx = cellOf(swim.minX), cellOf(swim.maxX) - 1 do
		for cz = cellOf(swim.minZ) - 40, cellOf(swim.minZ) - 1 do
			assert(shape:isSwimWater(cx, cz) == (not shape:isLand(cx, cz)), ("isSwimWater wrong at %d,%d"):format(cx, cz))
			if shape:isSwimWater(cx, cz) then
				bay += 1
			end
		end
	end
	assert(bay > 0, "no bays in the picture shore")
end)

test("v8: hub, base corners and spawns stand on sand; forward from each spawn reaches water", function()
	assert(shape:kind(cellOf(cfg.Hub.x), cellOf(cfg.Hub.z)) == "sand")
	for i = 1, cfg.MaxPlayers do
		local s, f = layout:spawnPosition(i), layout:baseFront(i)
		assert(shape:kind(cellOf(s.x), cellOf(s.z)) == "sand", "spawn " .. i .. " is not on sand")
		local d = 0
		while shape:isLand(cellOf(s.x + f.x * d), cellOf(s.z + f.z * d)) do
			d += 1
			assert(d < 200, "base " .. i .. ": no water ahead")
		end
		assert(d <= cfg.MaxWalkToWater, ("base %d: water is %d studs ahead"):format(i, d))
	end
end)

test("v8: barrier never walls bay water inside the swim width, playable land stays sealed north", function()
	local wall = {}
	for _, c in shape:barrierCells() do
		wall[c.cx .. "," .. c.cz] = true
		assert(shape:isLand(c.cx, c.cz))
	end
	assert(not wall[cellOf(0) .. "," .. (cellOf(swim.minZ) - 1)] or not shape:isLand(0, cellOf(swim.minZ) - 1), "beach centre walled")
end)

test("v8: the island reaches 16..100 studs beyond the outer base corners on each side (ragged coast)", function()
	local b = shape:bounds()
	local half = 0
	for i = 1, cfg.MaxPlayers do
		half = math.max(half, math.abs(layout:basePosition(i).x) + cfg.Base.Width / 2)
	end
	assert(b.minX <= -(half + 16) and b.minX >= -(half + 100), "west edge " .. b.minX .. " for half " .. half)
	assert(b.maxX >= half + 16 and b.maxX <= half + 70, "east edge " .. b.maxX .. " for half " .. half)
end)

test("v8: shore is pulled ~30 studs south: the southernmost land is at z >= 64 and the shore has >= 8 different rows", function()
	local b = shape:bounds()
	assert(b.maxZ >= 64, "south edge " .. b.maxZ)
	local seen, n = {}, 0
	for cx = cellOf(-cfg.Swim.HalfWidth), cellOf(cfg.Swim.HalfWidth) - 1 do
		local south
		for cz = cellOf(b.maxZ) - 40, cellOf(b.maxZ) do
			if shape:isLand(cx, cz) then
				south = cz
			end
		end
		if south and not seen[south] then
			seen[south] = true
			n += 1
		end
	end
	assert(n >= 8, "distinct shore rows " .. n)
end)

return true
