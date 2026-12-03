-- Берег и подводные уровни: профиль (полого -> полка -> уход на глубину -> полка), камера 3 с расщелиной, без пустот в песке.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Cave")
local Cave = require("../src/shared/Cave")

local test = harness.test
local L = cfg.Level1

local function solid(x, y, z)
	return Cave.solidAt(cfg, x, y, z)
end

test("profile: dry level, then gently down to shelf 1, shelf 1 flat, smooth drop to shelf 2, flat", function()
	local prev = math.huge
	for z = cfg.ZNorth - L.Dry, L.ZEnd, 1 do
		local t = Cave.surfaceTop(cfg, z)
		assert(t <= prev + 1e-9, "profile rises at z " .. z)
		prev = t
	end
	assert(Cave.surfaceTop(cfg, cfg.ZNorth - 10) == cfg.Top[1], "dry sand level under the land")
	assert(Cave.surfaceTop(cfg, cfg.ZNorth + 1) > cfg.WaterTop and Cave.surfaceTop(cfg, cfg.ZNorth + L.Surf.Length) < cfg.WaterTop, "waterline in the surf")
	local zShelf = cfg.ZNorth + L.Surf.Length + L.SlopeLength
	assert(Cave.surfaceTop(cfg, zShelf) == cfg.Top[2] and Cave.surfaceTop(cfg, L.Plateau1End) == cfg.Top[2], "shelf 1 flat")
	assert(Cave.surfaceTop(cfg, Cave.chamberStart(cfg)) == cfg.Top[3] and Cave.surfaceTop(cfg, L.ZEnd) == cfg.Top[3], "shelf 2 flat")
	for z = cfg.ZNorth, zShelf - 1 do
		assert(math.abs(Cave.surfaceTop(cfg, z + 1) - Cave.surfaceTop(cfg, z)) < 0.3, "shallows are not gentle at z " .. z)
	end
	for z = zShelf, L.Plateau1End + L.DropLength - 1 do
		assert(math.abs(Cave.surfaceTop(cfg, z + 1) - Cave.surfaceTop(cfg, z)) < 0.45, "drop steeper than ~24 deg at z " .. z)
	end
	assert(math.abs(Cave.surfaceTop(cfg, zShelf - 1) - Cave.surfaceTop(cfg, zShelf - 700)) / 699 < 0.07, "shelf slope above ~4 deg")
	local mid = Cave.surfaceTop(cfg, L.Plateau1End + L.DropLength / 2)
	assert(math.abs(mid - (cfg.Top[2] + cfg.Top[3]) / 2) < 1e-9, "drop is symmetric (S-curve)")
end)

test("columns before the chamber are solid sand from the base up to the profile (no voids)", function()
	local base = cfg.Top[4] - cfg.Floor
	for z = cfg.ZNorth - L.Dry + 1.5, Cave.chamberStart(cfg) - 2, 7 do
		local top = Cave.sandTop(cfg, 0, z)
		for y = top - 1, base + 1, -3 do
			assert(solid(0, y, z), ("void at z %.1f y %.1f"):format(z, y))
		end
		assert(not solid(0, top + 1, z))
	end
	assert(not solid(cfg.X + 2, -50, 100), "sides of the shallows stay open")
end)

test("chamber 3: shelf-2 slab over open water, floor at depth 307, rock walls, crevice open through the slab", function()
	local cr = cfg.Crevices[1]
	local zc, zm = (cr.z0 + cr.z1) / 2, Cave.chamberStart(cfg) + 20
	assert(solid(0, cfg.Top[3] - 3, zm) and solid(0, cfg.Top[3] - cfg.Slab + 1, zm), "slab")
	assert(not solid(0, (cfg.Top[3] - cfg.Slab + cfg.Top[4]) / 2, zm), "open chamber below the slab")
	assert(solid(0, cfg.Top[4] - 1, zm) and not solid(0, cfg.Top[4] + 1, zm), "floor top is the level-3 depth")
	assert(solid(cfg.X + 5, -200, zm), "rock wall")
	for y = cfg.Top[3] - cfg.Slab + 1, cfg.Top[3] - 1 do
		assert(not solid(0, y, zc), "crevice blocked at y " .. y)
	end
	assert(solid(cr.half + 5, cfg.Top[3] - 3, zc), "rock beside the crevice")
end)

test("dunes: bounded by Amp, deterministic, vary along x, zero on the dry beach and where the drop ends", function()
	local amp = L.Dune.Amp + L.Dune.Amp2
	local lo, hi = math.huge, -math.huge
	for x = -120, 120, 6 do
		for z = cfg.ZNorth, L.Plateau1End, 6 do
			local d = Cave.sandTop(cfg, x, z) - Cave.surfaceTop(cfg, z)
			assert(math.abs(d) <= amp + 1e-9, "dune too tall")
			assert(d == Cave.sandTop(cfg, x, z) - Cave.surfaceTop(cfg, z), "not deterministic")
			lo, hi = math.min(lo, d), math.max(hi, d)
		end
	end
	assert(hi - lo > amp, "dunes are flat")
	assert(Cave.sandTop(cfg, 40, cfg.ZNorth - 5) == cfg.Top[1], "dry beach level")
	assert(Cave.sandTop(cfg, 40, Cave.chamberStart(cfg)) == cfg.Top[3], "shelf 2 starts exactly")
end)

test("occupancy: fraction of the voxel covered, material of the largest share", function()
	local iv = { { y0 = -100, y1 = -18, material = "Sand" } }
	assert(Cave.occupancy(iv, -20, 4) == 0.5 and select(2, Cave.occupancy(iv, -20, 4)) == "Sand")
	assert(Cave.occupancy(iv, -60, 4) == 1 and Cave.occupancy(iv, -10, 4) == 0)
end)

return true
