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

test("cave: sun shaft is full over crevice 1, fades out at Margin, never inside slab-free far areas", function()
	local cr = cfg.Crevices[1]
	local zc = (cr.z0 + cr.z1) / 2
	assert(Cave.shaft(cfg, 0, zc) == 1)
	assert(Cave.shaft(cfg, 0, cr.z1 + cfg.Shaft.Margin) == 0 and Cave.shaft(cfg, 0, cr.z0 - 1) > 0.9)
	assert(Cave.shaft(cfg, 0, 200) == 0)
end)

test("depthlight: shaftDepth lets light reach farther below the slab and is neutral otherwise", function()
	local DL = require("../src/shared/DepthLight")
	assert(DL.shaftDepth(50, 1, 68, 0.25) == 50, "above the slab nothing changes")
	assert(DL.shaftDepth(140, 0, 68, 0.25) == 140, "outside the shaft nothing changes")
	assert(DL.shaftDepth(140, 1, 68, 0.25) == 68 + 72 * 0.25)
	assert(DL.at(DL.shaftDepth(140, 1, 68, 0.25)).brightness > DL.at(140).brightness)
end)

test("cave: sun beam covers crevice 1 from the surface to the floor of chamber 2, fading with depth", function()
	local b, cr = Cave.beam(cfg), cfg.Crevices[1]
	assert(b.y1 == 0 and b.y0 == cfg.Top[3] and b.z0 == cr.z0 and b.z1 == cr.z1 and b.x1 == cr.half and b.x0 == -cr.half)
	assert(b.to > b.from and b.from > 0 and b.to < 1)
end)

test("beach: profile dry -> surf -> shallows -> flat, never rises, gentle", function()
	local L = cfg.Level1
	local prev = math.huge
	for z = cfg.ZNorth - L.Dry, L.ZEnd, 2 do
		local t = Cave.beachTop(cfg, z)
		assert(t <= prev + 1e-9, "rises at z " .. z)
		prev = t
	end
	local zS = cfg.ZNorth + L.Surf.Length
	assert(Cave.beachTop(cfg, cfg.ZNorth - 10) == cfg.Top[1], "dry beach is level under the land")
	assert(Cave.beachTop(cfg, cfg.ZNorth + 1) > cfg.WaterTop and Cave.beachTop(cfg, zS) < cfg.WaterTop, "waterline inside the surf zone")
	assert(Cave.beachTop(cfg, zS + L.SlopeLength) == cfg.Top[2] and Cave.beachTop(cfg, L.ZEnd) == cfg.Top[2], "flat deeper floor")
	local maxSlope = 0
	for z = cfg.ZNorth, L.ZEnd - 1 do
		maxSlope = math.max(maxSlope, math.abs(Cave.beachTop(cfg, z + 1) - Cave.beachTop(cfg, z)))
	end
	assert(maxSlope < 0.3, "slope per stud " .. maxSlope)
end)

test("beach: occupancy is a smooth fraction at the surface, full below, empty above", function()
	assert(Cave.occupancy(-10, -20, 4) == 1 and Cave.occupancy(-30, -20, 4) == 0)
	assert(math.abs(Cave.occupancy(-18, -20, 4) - 0.5) < 1e-9)
end)

return true
