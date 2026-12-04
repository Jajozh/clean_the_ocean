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
	for z = cfg.ZNorth - L.Dry + 1.5, Cave.chamberStart(cfg) + cfg.Chamber.NorthPad - cfg.Chamber.Reach - 2, 7 do
		local top = Cave.sandTop(cfg, 0, z)
		for y = top - 1, base + 1, -3 do
			assert(solid(0, y, z), ("void at z %.1f y %.1f"):format(z, y))
		end
		assert(not solid(0, top + 1, z))
	end
	assert(not solid(cfg.X + 2, -50, 100), "sides of the shallows stay open")
end)

test("chamber 3: rocky cave under the shelf-2 roof, open in the middle, closed on every side, ragged entrance through the roof", function()
	local ch, zS, zEnd = cfg.Chamber, Cave.chamberStart(cfg), L.ZEnd
	local zc = Cave.entrance(cfg)
	local zm, mid = (zS + zEnd) / 2, (cfg.Top[3] - cfg.Slab + cfg.Top[4]) / 2
	assert(not solid(0, mid, zm), "open cave in the middle")
	assert(solid(0, cfg.Top[3] - 1, zS + 30) and solid(0, cfg.Top[3] - ch.Roof + 1, zS + 30), "roof away from the entrance")
	for y = cfg.Top[3] - cfg.Slab - ch.CeilDrop, cfg.Top[3] - 1, 2 do
		assert(not solid(0, y, zc), "entrance blocked at y " .. y)
	end
	-- Закрыта со всех сторон: у краёв записи по x (под склонами океана), на юге под задним бортом и у дна всегда скала.
	local base, deepTop = cfg.Top[4] - cfg.Floor, cfg.Top[3] - ch.Deep
	for y = base + 1, deepTop - ch.Roof, 6 do
		for z = zS, zEnd - 1, 10 do
			assert(solid(ch.BackHalf - 2, y, z) and solid(-(ch.BackHalf - 2), y, z), ("side open at y %.0f z %.0f"):format(y, z))
		end
		for x = -cfg.X, cfg.X, 10 do
			assert(solid(x, y, zEnd + ch.Back - 2), ("south end open at x %.0f y %.0f"):format(x, y))
		end
	end
	-- В 1.5 раза больше прежней (228 x 210 студов): пещера уходит под склоны по бокам и под склон перед полкой.
	assert(not solid(150, mid, zm) and not solid(-150, mid, zm), "cave does not reach under the side slopes")
	assert(not solid(0, mid, zS + ch.NorthPad + 30), "cave does not reach under the drop")
	-- Неровно: высота дна и положение стены заметно гуляют (ниши и выступы), а не плоская коробка.
	local lo, hi = math.huge, -math.huge
	for x = -80, 80, 8 do
		for z = zS + 40, zEnd - 50, 8 do
			local f = Cave.chamberFloorY(cfg, x, z)
			if f then
				lo, hi = math.min(lo, f), math.max(hi, f)
			end
		end
	end
	assert(hi - lo > 8, ("cave floor too flat: %.1f"):format(hi - lo))
	local wlo, whi = math.huge, -math.huge
	for z = zS + 40, zEnd - 50, 6 do
		local x = 0
		while x < ch.BackHalf and not solid(x, mid, z) do
			x += 1
		end
		wlo, whi = math.min(wlo, x), math.max(whi, x)
	end
	assert(whi - wlo > 8, ("side wall too straight: %.1f"):format(whi - wlo))
	assert(Cave.waterAt(cfg, cfg.X + 6, mid, zm) and not Cave.waterAt(cfg, cfg.X + 6, -50, 100), "water fills wall niches only in the cave")
	-- Задний борт ямы: скала от основания до уровня дна океана на всю ширину боковых склонов (под коркой океана нет дыры).
	for y = cfg.Top[3], ch.Rim - 8, 8 do
		for x = -(ch.BackHalf - 4), ch.BackHalf - 4, 16 do
			assert(solid(x, y, zEnd + ch.Back - 2), ("back rim open at x %.0f y %.0f"):format(x, y))
		end
	end
	assert(not solid(0, cfg.Top[3] + 4, zEnd - 40), "shelf 2 itself stays open water")
	-- Под склонами океана по бокам Cave пишет только ниже Top[3] - Deep (продолжение пещеры), выше склоны океана не трогает.
	for _, p in { { cfg.X + 6, zS - 10 }, { cfg.X + cfg.Wall + 10, zm } } do
		for _, iv in Cave.column(cfg, p[1], p[2]) do
			assert(iv.y1 <= deepTop + 1e-9, "cave writes over the ocean slope")
		end
		assert(not Cave.waterAt(cfg, p[1], deepTop + 1, p[2]), "cave writes water over the ocean slope")
	end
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
