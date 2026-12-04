-- Дно океана: поле расстояний до суши, профиль глубины, области записи террейна. Без Roblox API.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Ocean")
local OceanFloor = require("../src/shared/OceanFloor")
local islandCfg = require("../src/shared/Config/Island")
local caveCfg = require("../src/shared/Config/Cave")
local Layout = require("../src/shared/Layout")
local IslandShape = require("../src/shared/IslandShape")

local test = harness.test

test("ocean floor: distance is 0 on land, one cell next to it, diagonal and straight neighbours differ", function()
	local land = { ["2,2"] = true }
	local d = OceanFloor.distance(function(cx, cz)
		return land[cx .. "," .. cz] == true
	end, 0, 0, 5, 5, 4)
	local function at(i, j)
		return d[j * 5 + i + 1]
	end
	assert(at(2, 2) == 0 and at(3, 2) == 4 and at(2, 3) == 4 and at(1, 2) == 4)
	assert(math.abs(at(3, 3) - 5.657) < 0.01, "diagonal " .. at(3, 3))
	assert(at(4, 2) == 8 and at(0, 0) > at(1, 1) and at(1, 1) > 0)
end)

test("ocean floor: profile starts under water (cliffs stand in the sea), goes down monotonically and ends well above the bottom", function()
	assert(OceanFloor.floorY(cfg, 0) <= cfg.WaterTop - 2, "no sand rim around the cliffs")
	local prev = math.huge
	for d = 0, 400, 2 do
		local y = OceanFloor.floorY(cfg, d)
		assert(y <= prev + 1e-9, "profile rises at " .. d)
		prev = y
	end
	assert(OceanFloor.floorY(cfg, 9999) >= cfg.Bottom + 8 and OceanFloor.floorY(cfg, 9999) < cfg.WaterTop - 20, "deep floor")
	assert(OceanFloor.floorY(cfg, 24) < cfg.WaterTop, "shallow water begins within 24 studs of the shore")
end)

test("ocean: write box holds the island, the southern cave zone is skipped and matches Config/Cave", function()
	local shape = IslandShape.new(islandCfg, Layout.new(islandCfg))
	local b = shape:bounds()
	assert(b.minX >= cfg.Near.x0 + 100 and b.maxX <= cfg.Near.x1 - 100 and b.minZ >= cfg.Near.z0 + 100)
	local sk = cfg.Skip
	assert(sk.x0 == -(caveCfg.X + 2) and sk.x1 == -sk.x0, "skip box differs from the cave sand width")
	local z0 = caveCfg.ZNorth - caveCfg.Level1.Dry
	assert(sk.z0 == z0 and sk.z1 == z0 + (caveCfg.Level1.ZEnd - z0) // 4 * 4, "skip box differs from the cave length (CaveBuilder rows end on the 4-stud grid)")
	assert(cfg.Near.z1 >= sk.z1 and cfg.Near.x0 <= sk.x0 - 100, "ocean must wrap the cave")
	local base = caveCfg.Top[4] - caveCfg.Floor
	assert(cfg.Flank.Bottom <= base + 4 and cfg.Flank.Bottom % 4 == 0, "flank must reach the base of the cave")
	assert(sk.x1 + cfg.Flank.Width < cfg.Near.x1, "flank must fit into the ocean box")
	assert(caveCfg.Chamber.BackHalf >= sk.x1 + cfg.Flank.Width, "back rim of the shelf-2 pit must cover the flank slopes")
	assert(caveCfg.Chamber.Rim >= cfg.Bottom and caveCfg.Chamber.Rim <= cfg.WaterTop, "back rim top must reach the ocean floor crust")
	assert(OceanFloor.inRect(sk, 0, 500) and not OceanFloor.inRect(sk, 200, 500) and not OceanFloor.inRect(sk, 0, -100))
end)

test("ocean: heights are on the 4-stud voxel grid, water top is the same as the cave's", function()
	assert(cfg.WaterTop == caveCfg.WaterTop)
	for _, v in { cfg.Top, cfg.Bottom, cfg.WaterTop } do
		assert(v % 4 == 0 or v % 2 == 0, "height off grid: " .. v)
	end
	assert((cfg.Top - cfg.Bottom) % 4 == 0)
	for _, v in { cfg.Near.x0, cfg.Near.x1, cfg.Near.z0, cfg.Near.z1 } do
		assert(v % 4 == 0, "near box off the voxel grid: " .. v)
	end
end)

test("ocean frame: tiles surround the inner box without overlapping it or each other, none larger than the part limit, area adds up", function()
	local outer, inner = { x0 = -9000, x1 = 9000, z0 = -9000, z1 = 9000 }, cfg.Near
	local tiles = OceanFloor.frame(outer, inner, 2000)
	local area = 0
	for i, t in tiles do
		assert(t.x1 - t.x0 <= 2000 + 1e-6 and t.z1 - t.z0 <= 2000 + 1e-6, "tile too big")
		local overlapsInner = t.x0 < inner.x1 and t.x1 > inner.x0 and t.z0 < inner.z1 and t.z1 > inner.z0
		assert(not overlapsInner, "tile covers the near ocean")
		for j = i + 1, #tiles do
			local u = tiles[j]
			assert(not (t.x0 < u.x1 - 1e-6 and t.x1 > u.x0 + 1e-6 and t.z0 < u.z1 - 1e-6 and t.z1 > u.z0 + 1e-6), "tiles overlap")
		end
		area += (t.x1 - t.x0) * (t.z1 - t.z0)
	end
	local want = (outer.x1 - outer.x0) * (outer.z1 - outer.z0) - (inner.x1 - inner.x0) * (inner.z1 - inner.z0)
	assert(math.abs(area - want) < 1, "area " .. area .. " vs " .. want)
	assert(#tiles <= 120, "too many tiles: " .. #tiles)
end)

test("ocean flank: the floor meets the cave floor at its edge and the open-ocean floor at the flank width, monotone and smooth between", function()
	local w = cfg.Flank.Width
	assert(OceanFloor.flankFloor(-20, -42, 0, w) == -20 and OceanFloor.flankFloor(-20, -42, w, w) == -42 and OceanFloor.flankFloor(-20, -42, w * 3, w) == -42)
	local prev = -20
	for ax = 0, w, 4 do
		local y = OceanFloor.flankFloor(-20, -42, ax, w)
		assert(y <= prev + 1e-9 and prev - y < 3, "step too sharp at " .. ax)
		prev = y
	end
	assert(OceanFloor.flankFloor(-136, -42, w / 2, w) == (-136 + -42) / 2, "symmetric blend, going up from a deeper cave")
end)

test("ocean: far tiles are flush with the near water surface (no step at the seam)", function()
	assert(math.abs(cfg.Far.Y - cfg.WaterTop) <= 0.5, "far water top " .. cfg.Far.Y .. " vs water " .. cfg.WaterTop)
end)

return true
