-- Подводные уровни: плиты закрывают воду, расщелины открывают проход вниз, дно на глубине 3 уровня.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Cave")
local Cave = require("../src/shared/Cave")

local test = harness.test
local boxes = Cave.boxes(cfg)

local function solid(x, y, z)
	return Cave.solidAt(boxes, x, y, z)
end

test("cave: slab 1 and slab 2 are solid away from the crevices", function()
	assert(solid(0, cfg.Top[2] - 3, 250) and solid(0, cfg.Top[3] - 3, 250))
	assert(solid(0, cfg.Top[2] - 3, 600) and solid(0, cfg.Top[3] - 3, 600))
end)

test("cave: crevice 1 is an open shaft from level 1 down into the chamber below slab 1", function()
	local cr = cfg.Crevices[1]
	local zc = (cr.z0 + cr.z1) / 2
	for y = cfg.Top[2] - cfg.Slab + 1, cfg.Top[2] - 1 do
		assert(not solid(0, y, zc), "blocked at y " .. y)
	end
	assert(solid(cr.half + 5, cfg.Top[2] - 3, zc), "crevice has rock on both sides in x")
end)

test("cave: crevice 2 is an open shaft through slab 2", function()
	local cr = cfg.Crevices[2]
	local zc = (cr.z0 + cr.z1) / 2
	for y = cfg.Top[3] - cfg.Slab + 1, cfg.Top[3] - 1 do
		assert(not solid(0, y, zc), "blocked at y " .. y)
	end
end)

test("cave: the chambers between the slabs are open water", function()
	assert(not solid(0, (cfg.Top[2] - cfg.Slab + cfg.Top[3] - cfg.Slab) / 2, 250))
	assert(not solid(0, (cfg.Top[3] - cfg.Slab + cfg.Top[4]) / 2, 250))
	assert(not solid(0, -30, 250), "level 1 water is open above slab 1")
end)

test("cave: floor top is the level-3 depth, slope reaches slab 1 top, walls enclose the sides", function()
	assert(solid(0, cfg.Top[4] - 1, 250) and not solid(0, cfg.Top[4] + 1, 250))
	local zEnd = cfg.ZNorth + cfg.Slope.Length
	assert(solid(0, cfg.Top[2] - 1, zEnd - 1) and not solid(0, cfg.Top[2] + 3, zEnd - 1))
	assert(solid(cfg.X + 5, -50, 250) and solid(-cfg.X - 5, -150, 250) and solid(0, -150, cfg.ZSouth + 5))
end)

return true
