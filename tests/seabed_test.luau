-- Контракт морского дна: скат от пляжа, столбы-плато на трёх этажах, корабль и водолаз. Чистый Luau.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Island")
local Layout = require("../src/shared/Layout")
local Seabed = require("../src/shared/Seabed")

local test = harness.test
local layout = Layout.new(cfg)
local sb = Seabed.new(cfg, layout)
local swim = layout:swim()
local Sea = cfg.Sea
local WATER_Y = -2
local BOTTOM = -(WATER_Y * -1 + Sea.Bottom)
local pillars, slabs = sb:pillars(), sb:slabs()

local function byLevel(l: number)
	local r = {}
	for _, p in pillars do
		if p.level == l then
			table.insert(r, p)
		end
	end
	return r
end

local function inside(p, x: number, z: number)
	return math.abs(x - p.x) <= p.sizeX / 2 and math.abs(z - p.z) <= p.sizeZ / 2
end

-- Зазор между прямоугольниками в плане (0 и меньше: пересекаются).
local function gap(a, b)
	local dx = math.abs(a.x - b.x) - (a.sizeX + b.sizeX) / 2
	local dz = math.abs(a.z - b.z) - (a.sizeZ + b.sizeZ) / 2
	return math.max(dx, dz)
end

local function slopeEnd()
	return slabs[#slabs].z1
end

test("sea config", function()
	assert(#Sea.Floors == 3 and Sea.Floors[1] == 70 and Sea.Floors[2] == 210 and Sea.Floors[3] == 525)
	assert(Sea.Bottom == 640 and Sea.Slope.Step == 4 and Sea.Slope.Length == 60)
	for i, d in Sea.Floors do
		assert(cfg.Zones.Depths[i] == d)
	end
end)

test("pillar counts per level", function()
	assert(#byLevel(1) >= 5 and #byLevel(2) >= 7 and #byLevel(3) >= 9)
	assert(#pillars == #byLevel(1) + #byLevel(2) + #byLevel(3))
end)

test("pillar tops exactly on floors, bottoms on seabed, flat", function()
	for _, p in pillars do
		assert(p.top == WATER_Y - Sea.Floors[p.level], "top of level " .. p.level)
		assert(p.bottom == BOTTOM)
		assert(p.sizeX >= 30 and p.sizeX <= 70 and p.sizeZ >= 30 and p.sizeZ <= 70)
	end
end)

test("pillars inside Swim with margin 8", function()
	for _, p in pillars do
		assert(p.x - p.sizeX / 2 >= swim.minX + 8 and p.x + p.sizeX / 2 <= swim.maxX - 8)
		assert(p.z - p.sizeZ / 2 >= swim.minZ + 8 and p.z + p.sizeZ / 2 <= swim.maxZ - 8)
	end
end)

test("pillars do not overlap, gap >= 12", function()
	for i = 1, #pillars do
		for j = i + 1, #pillars do
			assert(gap(pillars[i], pillars[j]) >= 12, ("pillars %d and %d too close"):format(i, j))
		end
	end
end)

test("slope: monotonic, step <= Step, not above beach, ends near first floor", function()
	assert(#slabs >= 10)
	local beachY = 2 - cfg.Beach.Drop
	assert(slabs[1].top <= beachY, "starts above beach")
	assert(slabs[1].z0 == swim.minZ)
	for i, s in slabs do
		assert(s.x0 == swim.minX and s.x1 == swim.maxX and s.z1 > s.z0 and s.bottom == BOTTOM and s.top > s.bottom)
		if i > 1 then
			local prev = slabs[i - 1]
			assert(s.z0 >= prev.z1 - 1e-6 and s.z0 <= prev.z1 + 1e-6, "slabs not contiguous in z")
			assert(s.top < prev.top, "not monotonic down")
			assert(prev.top - s.top <= Sea.Slope.Step, "step too tall")
		end
	end
	assert(math.abs(slabs[#slabs].top - (WATER_Y - Sea.Floors[1])) <= 4, "slope end not near -72")
	assert(math.abs(slopeEnd() - (swim.minZ + Sea.Slope.Length)) < 1e-6)
end)

test("no pillar in slope strip; nearest level-1 pillar touches slope end", function()
	local zEnd = slopeEnd()
	for _, p in pillars do
		assert(p.z - p.sizeZ / 2 >= zEnd, "pillar in slope strip")
	end
	local best = math.huge
	for _, p in byLevel(1) do
		best = math.min(best, p.z - p.sizeZ / 2 - zEnd)
	end
	assert(best <= 8, "gap to slope " .. best)
end)

test("wreck on a level-2 pillar, diver on a level-3 pillar", function()
	local w, d = sb:wreck(), sb:diver()
	assert(w.level == 2 and d.level == 3)
	local function onTop(prop, level)
		for _, p in byLevel(level) do
			if inside(p, prop.x, prop.z) and prop.y == p.top then
				return true
			end
		end
		return false
	end
	assert(onTop(w, 2), "wreck not on level-2 top")
	assert(onTop(d, 3), "diver not on level-3 top")
end)

test("open-water descent from every pillar to the next level", function()
	for l = 1, 2 do
		for _, a in byLevel(l) do
			local ok = false
			for _, b in byLevel(l + 1) do
				if gap(a, b) > 0 and math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) <= 120 then
					ok = true
				end
			end
			assert(ok, "no descent from level " .. l)
		end
	end
end)

test("deterministic, seed changes layout", function()
	local again = Seabed.new(cfg, layout):pillars()
	assert(#again == #pillars)
	for i, p in pillars do
		local q = again[i]
		assert(p.x == q.x and p.z == q.z and p.sizeX == q.sizeX and p.level == q.level)
	end
	local cfg2 = table.clone(cfg)
	cfg2.Seed = cfg.Seed + 1
	local other = Seabed.new(cfg2, Layout.new(cfg2)):pillars()
	local same = #other == #pillars
	if same then
		for i, p in pillars do
			if p.x ~= other[i].x or p.z ~= other[i].z then
				same = false
			end
		end
	end
	assert(not same, "seed has no effect")
end)

return true
