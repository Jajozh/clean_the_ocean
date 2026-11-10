-- Контракт массива обрывов v5: ступени кратны Step в полосе севернее Decor.WallZ, колонки, водопады, пальмы.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Island")
local Layout = require("../src/shared/Layout")
local IslandShape = require("../src/shared/IslandShape")
local Cliff = require("../src/shared/Cliff")

local test = harness.test
local layout = Layout.new(cfg)
local shape = IslandShape.new(cfg, layout)
local cliff = Cliff.new(cfg, shape)
local C, WALL_Z, STEP = cfg.Cell, cfg.Decor.WallZ, cfg.Cliff.Step
local B = shape:bounds()

local function cellOf(v: number)
	return math.floor(v / C)
end

local function eachCell(fn)
	for cz = cellOf(B.minZ), cellOf(B.maxZ - 0.001) do
		for cx = cellOf(B.minX), cellOf(B.maxX - 0.001) do
			fn(cx, cz)
		end
	end
end

-- Расстояние от точки до прямоугольников хаба и баз (0 внутри).
local function bodyDist(x: number, z: number)
	local best = math.huge
	for _, b in layout:hubBuildings() do
		local dx, dz = math.max(math.abs(x - b.x) - b.sizeX / 2, 0), math.max(math.abs(z - b.z) - b.sizeZ / 2, 0)
		best = math.min(best, math.sqrt(dx * dx + dz * dz))
	end
	for i = 1, 4 do
		local p, f = layout:basePosition(i), layout:baseFront(i)
		local rx, rz = f.z, -f.x
		local u, v = (x - p.x) * rx + (z - p.z) * rz, (x - p.x) * f.x + (z - p.z) * f.z
		local dx, dz = math.max(math.abs(u) - cfg.Base.Width / 2, 0), math.max(math.abs(v) - cfg.Base.Depth / 2, 0)
		best = math.min(best, math.sqrt(dx * dx + dz * dz))
	end
	return best
end

local function topY(x: number, z: number)
	return 2 + cliff:height(cellOf(x), cellOf(z))
end

test("cliff: height is a multiple of Step, 0 south of the wall or off land, in 8..MaxHeight on the band", function()
	local max = 0
	eachCell(function(cx, cz)
		local h = cliff:height(cx, cz)
		assert(h % STEP == 0, "not a multiple of Step")
		if cz * C >= WALL_Z or not shape:isLand(cx, cz) then
			assert(h == 0, ("height %d off the band at %d,%d"):format(h, cx, cz))
		else
			assert(h >= STEP and h <= cfg.Cliff.MaxHeight, ("bad height %d at %d,%d"):format(h, cx, cz))
		end
		max = math.max(max, h)
	end)
	assert(max >= 64 and max <= cfg.Cliff.MaxHeight, "max " .. max)
end)

test("cliff: higher in the middle third than in the outer 15%", function()
	local mid, edge = 0, 0
	local w = B.maxX - B.minX
	eachCell(function(cx, cz)
		local x = (cx + 0.5) * C
		local h = cliff:height(cx, cz)
		if math.abs(x) < w / 6 then
			mid = math.max(mid, h)
		elseif math.abs(x) > w * 0.35 then
			edge = math.max(edge, h)
		end
	end)
	assert(mid > edge, ("mid %d edge %d"):format(mid, edge))
end)

test("cliff: south edge of the band starts low", function()
	local lo = math.huge
	eachCell(function(cx, cz)
		if cz == cellOf(WALL_Z) - 1 and shape:isLand(cx, cz) then
			lo = math.min(lo, cliff:height(cx, cz))
		end
	end)
	assert(lo == STEP, "south row min " .. lo)
end)

test("cliff: columns cover exactly the cells with h > 0, no overlap, no gaps, h >= Step, <= 450", function()
	local cols = cliff:columns()
	assert(#cols <= 450, "columns " .. #cols)
	local seen = {}
	for _, c in cols do
		assert(c.h >= STEP and c.cx0 <= c.cx1)
		for cx = c.cx0, c.cx1 do
			local k = cx .. "," .. c.cz
			assert(not seen[k], "overlap at " .. k)
			seen[k] = true
			assert(cliff:height(cx, c.cz) == c.h, "column h differs from height at " .. k)
		end
	end
	local n = 0
	eachCell(function(cx, cz)
		if cliff:height(cx, cz) > 0 then
			n += 1
			assert(seen[cx .. "," .. cz], "gap at " .. cx .. "," .. cz)
		end
	end)
	local covered = 0
	for _ in seen do
		covered += 1
	end
	assert(covered == n)
end)

test("cliff: cells never touch the hub, bases or Swim", function()
	local sw = layout:swim()
	for _, c in cliff:columns() do
		for cx = c.cx0, c.cx1 do
			local x, z = (cx + 0.5) * C, (c.cz + 0.5) * C
			assert(bodyDist(x, z) > 0, "cell inside a body")
			assert(not (x >= sw.minX and x <= sw.maxX and z >= sw.minZ and z <= sw.maxZ), "cell in swim")
		end
	end
end)

test("waterfalls: Waterfalls of them, on a south-facing drop in the band, away from bodies", function()
	local list = cliff:waterfalls()
	assert(#list == cfg.Cliff.Waterfalls, "count " .. #list)
	for _, w in list do
		assert(w.z < WALL_Z and shape:isLand(cellOf(w.x), cellOf(w.z)))
		assert(w.width >= 6 and w.width <= 10, "width " .. w.width)
		assert(w.bottomY == 2)
		local cx, cz = cellOf(w.x), cellOf(w.z)
		local h = cliff:height(cx, cz)
		assert(w.topY <= 2 + h and w.topY == 2 + h, "topY")
		assert(cliff:height(cx, cz + 1) < h, "no drop to the south")
		assert(bodyDist(w.x, w.z) >= 24, "too close to bodies " .. bodyDist(w.x, w.z))
	end
	for i = 1, #list do
		for j = i + 1, #list do
			local a, b = list[i], list[j]
			assert(math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) >= 40, "waterfalls too close")
		end
	end
end)

test("palms: >= 30, on a top face or the ground, sizes, spacing, clear of bodies, on land", function()
	local list = cliff:palms()
	assert(#list >= 30, "count " .. #list)
	for i, p in list do
		local cx, cz = cellOf(p.x), cellOf(p.z)
		assert(shape:isLand(cx, cz), "palm off land")
		local h = cliff:height(cx, cz)
		assert(math.abs(p.y - (if h > 0 then 2 + h else 2)) < 1e-9, "palm y " .. p.y)
		assert(p.height >= 14 and p.height <= 26, "height " .. p.height)
		assert(p.lean >= 0 and p.lean <= 0.35, "lean " .. p.lean)
		assert(bodyDist(p.x, p.z) >= 4, "palm in a body")
		for j = i + 1, #list do
			local q = list[j]
			assert((p.x - q.x) ^ 2 + (p.z - q.z) ^ 2 >= 64, "palms too close")
		end
	end
end)

test("cliff: deterministic, seed changes it", function()
	local again = Cliff.new(cfg, shape)
	local other = table.clone(cfg)
	other.Seed = cfg.Seed + 1
	local third = Cliff.new(other, IslandShape.new(other, layout))
	local diff = 0
	eachCell(function(cx, cz)
		assert(cliff:height(cx, cz) == again:height(cx, cz), "not deterministic")
		if cliff:height(cx, cz) ~= third:height(cx, cz) then
			diff += 1
		end
	end)
	assert(diff > 0, "seed does not change heights")
	local a, b = cliff:palms(), again:palms()
	assert(#a == #b and a[1].x == b[1].x and a[#a].z == b[#b].z)
	assert(cliff:waterfalls()[1].x == again:waterfalls()[1].x)
end)

return true
