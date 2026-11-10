-- Контракт обрывов v7: высоты и пальмы из Config/IslandMap, колонки, блоки, водопады, пальмы, пучки, лесенка.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Island")
local Layout = require("../src/shared/Layout")
local IslandShape = require("../src/shared/IslandShape")
local Cliff = require("../src/shared/Cliff")
local map = require("../src/shared/Config/IslandMap")

local test = harness.test
local layout = Layout.new(cfg)
local shape = IslandShape.new(cfg, layout)
local cliff = Cliff.new(cfg, shape)
local C, STEP, TIERS = cfg.Cell, cfg.Cliff.Step, cfg.Cliff.Tiers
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


local function tierOfH(h: number)
	for i, t in TIERS do
		if h <= t.maxH then
			return i
		end
	end
	return #TIERS
end

local function mapChar(cx: number, cz: number)
	local row = map.rows[cz - map.originZ // C + 1]
	return if row then string.sub(row, cx - map.originX // C + 1, cx - map.originX // C + 1) else "~"
end

test("cliff: h comes from the map digits, a multiple of Step <= MaxHeight; 0 on sand, lowland and water; max 8..12 steps", function()
	local max = 0
	eachCell(function(cx, cz)
		local h, ch = cliff:height(cx, cz), mapChar(cx, cz)
		if ch == "~" or ch == "S" or ch == "g" then
			assert(h == 0, ("height %d off the tiers at %d,%d"):format(h, cx, cz))
		else
			assert(h == string.find("123456789abc", ch, 1, true) * STEP and h <= cfg.Cliff.MaxHeight, ("h %d at %d,%d"):format(h, cx, cz))
			assert(shape:kind(cx, cz) == "grass")
		end
		max = math.max(max, h)
	end)
	assert(max >= 8 * STEP and max <= 12 * STEP, "max " .. max)
	assert(cliff:height(10000, 10000) == 0)
end)

test("cliff: mean height grows to the north (thirds of the island), all three tiers are present", function()
	local b = shape:bounds()
	local sum, n, tiers = { 0, 0, 0 }, { 0, 0, 0 }, {}
	eachCell(function(cx, cz)
		local h = cliff:height(cx, cz)
		if h > 0 then
			local part = math.min(3, 1 + math.floor((cz * C - b.minZ) / (b.maxZ - b.minZ) * 3))
			sum[part], n[part] = sum[part] + h, n[part] + 1
			tiers[tierOfH(h)] = true
		end
	end)
	assert(n[1] > 100 and n[2] > 100 and n[3] > 100)
	-- part 1 is the north third (z grows to the south)
	assert(sum[1] / n[1] >= sum[2] / n[2] and sum[2] / n[2] >= sum[3] / n[3], "heights do not grow to the north")
	assert(tiers[1] and tiers[2] and tiers[3], "a tier is missing")
end)

test("cliff: blocks tile exactly the cells with h > 0, terraced (many south edges, >= 4 heights)", function()
	local blocks = cliff:blocks()
	assert(#blocks >= 40, "blocks " .. #blocks)
	local id, count = {}, 0
	for i, b in blocks do
		assert(b.h % STEP == 0 and b.tier == tierOfH(b.h))
		for cz = b.cz0, b.cz1 do
			for cx = b.cx0, b.cx1 do
				assert(cliff:height(cx, cz) == b.h, "block h differs from height")
				assert(id[cx .. "," .. cz] == nil, "block overlap")
				id[cx .. "," .. cz] = i
				count += 1
			end
		end
	end
	local n = 0
	eachCell(function(cx, cz)
		n += if cliff:height(cx, cz) > 0 then 1 else 0
	end)
	assert(n == count, "blocks do not cover the cliff cells")
	local edges, heights = 0, {}
	for k, i in id do
		local cx, cz = string.match(k, "(-?%d+),(-?%d+)")
		cx, cz = tonumber(cx) :: number, tonumber(cz) :: number
		heights[blocks[i].h] = true
		local j = id[cx .. "," .. (cz + 1)]
		if j and blocks[j].h ~= blocks[i].h then
			edges += 1
		end
	end
	local distinct = 0
	for _ in heights do
		distinct += 1
	end
	assert(edges >= 150 and distinct >= 4, ("%d south edges, %d heights"):format(edges, distinct))
end)

test("cliff: columns cover exactly the cells with h > 0, no overlap, no gaps, <= 650", function()
	local cols = cliff:columns()
	assert(#cols <= 650, "columns " .. #cols)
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

test("waterfalls: 2, one on tier 2 and one on tier 3, south-facing drop, width 6..10, away from bodies and each other", function()
	local list = cliff:waterfalls()
	assert(#list == cfg.Cliff.Waterfalls and #list == 2, "count " .. #list)
	local tiers = {}
	for _, w in list do
		local cx, cz = cellOf(w.x), cellOf(w.z)
		assert(shape:isLand(cx, cz))
		tiers[tierOfH(cliff:height(cx, cz))] = true
		assert(w.width >= 6 and w.width <= 10, "width " .. w.width)
		assert(w.bottomY == 2)
		local h = cliff:height(cx, cz)
		assert(w.topY == 2 + h, "topY")
		assert(cliff:height(cx, cz + 1) < h, "no drop to the south")
		assert(bodyDist(w.x, w.z) >= 24, "too close to bodies " .. bodyDist(w.x, w.z))
	end
	assert(tiers[2] and tiers[3], "waterfalls must be on tiers 2 and 3")
	local a, b = list[1], list[2]
	assert(math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) >= 40, "waterfalls too close")
end)

test("palms: 10..14 from the map, count = Decor.Palms, y = top, sizes 18..30, gap, clear of bodies and stairs, on grass", function()
	local list = cliff:palms()
	assert(#list >= 10 and #list <= 14 and #list == cfg.Decor.Palms and #list == #map.palms, "count " .. #list)
	for i, p in list do
		local cx, cz = cellOf(p.x), cellOf(p.z)
		assert(p.x == map.palms[i].x and p.z == map.palms[i].z and p.height == map.palms[i].height, "differs from the map")
		assert(shape:kind(cx, cz) == "grass", "palm not on grass")
		local h = cliff:height(cx, cz)
		assert(math.abs(p.y - (2 + h)) < 1e-9, "palm y " .. p.y)
		assert(p.tier == (if h == 0 then 0 else tierOfH(h)), "tier field " .. tostring(p.tier))
		assert(p.height >= 18 and p.height <= 30, "height " .. p.height)
		assert(p.lean >= 0 and p.lean <= 0.35, "lean " .. p.lean)
		assert(bodyDist(p.x, p.z) >= 8, "palm near a body")
		for _, s in cliff:stairs() do
			assert((p.x - s.x) ^ 2 + (p.z - s.z) ^ 2 >= 64, "palm on the stairs")
		end
		for j = i + 1, #list do
			local q = list[j]
			assert((p.x - q.x) ^ 2 + (p.z - q.z) ^ 2 >= 81, "palms too close")
		end
	end
end)

test("tufts: <= Tufts, on top faces (y = top), distinct", function()
	local list = cliff:tufts()
	assert(#list >= 60 and #list <= cfg.Cliff.Tufts, "count " .. #list)
	local seen = {}
	for _, t in list do
		local h = cliff:height(cellOf(t.x), cellOf(t.z))
		assert(h > 0 and t.y == 2 + h, "tuft y")
		local k = t.x .. "," .. t.z
		assert(not seen[k], "duplicate tuft")
		seen[k] = true
	end
end)

test("stairs: 4 steps on the left, rising 1 stud from y = 2, on grass/sand, not on cliff cells", function()
	local list = cliff:stairs()
	assert(#list == 4)
	for i, s in list do
		assert(s.x < -100, "stairs not on the left")
		assert(s.y == 2 + i, "step y " .. s.y)
		assert(cliff:height(cellOf(s.x), cellOf(s.z)) == 0 and shape:isLand(cellOf(s.x), cellOf(s.z)))
		if i > 1 then
			assert(math.abs(s.z - list[i - 1].z) == 4, "steps not 4 apart in z")
			assert(s.z < list[i - 1].z, "stairs go north")
		end
	end
	assert(list[1].z >= cfg.Sand.MinZ - 12 and list[1].z <= cfg.Sand.MinZ + 12 and list[4].z < list[1].z)
end)

test("cliff: deterministic, seed changes only the decoration noise (lean, tufts, waterfall pick), not the terrain", function()
	local again = Cliff.new(cfg, shape)
	local other = table.clone(cfg)
	other.Seed = cfg.Seed + 1
	local third = Cliff.new(other, IslandShape.new(other, layout))
	eachCell(function(cx, cz)
		assert(cliff:height(cx, cz) == again:height(cx, cz) and cliff:height(cx, cz) == third:height(cx, cz), "height depends on the seed")
	end)
	local a, b = cliff:palms(), again:palms()
	assert(#a == #b and a[1].x == b[1].x and a[#a].lean == b[#b].lean)
	assert(cliff:waterfalls()[1].x == again:waterfalls()[1].x)
	assert(cliff:tufts()[1].x == again:tufts()[1].x)
	assert(cliff:tufts()[1].x ~= third:tufts()[1].x or cliff:tufts()[1].z ~= third:tufts()[1].z, "seed does not change tufts")
end)

return true
