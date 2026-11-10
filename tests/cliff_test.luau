-- Контракт обрывов v6: три яруса блоков севернее Lowland.MinZ, колонки, водопады, пальмы, пучки, лесенка.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Island")
local Layout = require("../src/shared/Layout")
local IslandShape = require("../src/shared/IslandShape")
local Cliff = require("../src/shared/Cliff")

local test = harness.test
local layout = Layout.new(cfg)
local shape = IslandShape.new(cfg, layout)
local cliff = Cliff.new(cfg, shape)
local C, STEP, TIERS = cfg.Cell, cfg.Cliff.Step, cfg.Cliff.Tiers
local LOW = cfg.Lowland.MinZ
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


local function tierOf(z: number)
	for i, t in TIERS do
		if z >= t.minZ and z < t.maxZ then
			return i
		end
	end
	return if z < TIERS[#TIERS].minZ then #TIERS else nil -- land north of the last tier (noise) belongs to it
end

test("cliff: h = 0 off the tiers (sand, lowland, water); on tiers a multiple of Step in the tier range", function()
	local max = 0
	eachCell(function(cx, cz)
		local h, z = cliff:height(cx, cz), (cz + 0.5) * C
		local t = tierOf(z)
		if not shape:isLand(cx, cz) or not t then
			assert(h == 0, ("height %d off the tiers at %d,%d"):format(h, cx, cz))
		else
			assert(h % STEP == 0 and h >= TIERS[t].minH and h <= TIERS[t].maxH, ("h %d tier %d at %d,%d"):format(h, t, cx, cz))
			assert(shape:kind(cx, cz) == "grass")
		end
		max = math.max(max, h)
	end)
	assert(max >= 80 and max <= cfg.Cliff.MaxHeight, "max " .. max)
end)

test("cliff: mean height grows to the north tier by tier, every tier has land", function()
	local sum, n = {}, {}
	eachCell(function(cx, cz)
		local t = tierOf((cz + 0.5) * C)
		if t and shape:isLand(cx, cz) then
			sum[t], n[t] = (sum[t] or 0) + cliff:height(cx, cz), (n[t] or 0) + 1
		end
	end)
	assert(n[1] and n[2] and n[3] and n[1] > 100 and n[3] > 100)
	assert(sum[1] / n[1] < sum[2] / n[2] and sum[2] / n[2] < sum[3] / n[3])
end)

test("cliff: uneven blocks, >= 60% of neighbouring cell pairs across a block edge differ by >= 8", function()
	local blocks = cliff:blocks()
	assert(#blocks >= 40, "blocks " .. #blocks)
	local id = {}
	for i, b in blocks do
		local w, d = (b.cx1 - b.cx0 + 1) * C, (b.cz1 - b.cz0 + 1) * C
		assert(w <= 32 and d <= 24, "block too big " .. w .. "x" .. d)
		assert(b.h % STEP == 0)
		for cz = b.cz0, b.cz1 do
			for cx = b.cx0, b.cx1 do
				if shape:isLand(cx, cz) then
					assert(cliff:height(cx, cz) == b.h, "block h differs from height")
					id[cx .. "," .. cz] = i
				end
			end
		end
	end
	local pairs_, big = 0, 0
	for k, i in id do
		local cx, cz = string.match(k, "(-?%d+),(-?%d+)")
		cx, cz = tonumber(cx) :: number, tonumber(cz) :: number
		for _, d in { { 1, 0 }, { 0, 1 } } do
			local j = id[(cx + d[1]) .. "," .. (cz + d[2])]
			if j and j ~= i then
				pairs_ += 1
				if math.abs(blocks[i].h - blocks[j].h) >= STEP then
					big += 1
				end
			end
		end
	end
	assert(pairs_ > 100 and big >= pairs_ * 0.6, ("%d of %d"):format(big, pairs_))
end)

test("cliff: niches and outcrops, the front row of tier 1 is not flat", function()
	-- height of the southernmost row of tier 1 varies along x
	local seen, n = {}, 0
	for cx = cellOf(B.minX), cellOf(B.maxX) do
		local h = cliff:height(cx, cellOf(LOW) - 1)
		if h > 0 and not seen[h] then
			seen[h] = true
			n += 1
		end
	end
	assert(n >= 2, "front row is flat")
end)

test("cliff: columns cover exactly the cells with h > 0, no overlap, no gaps, <= 600", function()
	local cols = cliff:columns()
	assert(#cols <= 600, "columns " .. #cols)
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
		tiers[tierOf((cz + 0.5) * C) or 0] = true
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

test("palms: 11..12, tier split 2-3 / 3-4 / 1-2 plus 2-3 in the lowland, y = top, sizes, gap, clear of bodies, not on sand", function()
	local list = cliff:palms()
	assert(#list >= 11 and #list <= 12 and #list == cfg.Decor.Palms, "count " .. #list)
	local per = { [0] = 0, 0, 0, 0 }
	for i, p in list do
		local cx, cz = cellOf(p.x), cellOf(p.z)
		assert(shape:kind(cx, cz) == "grass", "palm not on grass")
		local h = cliff:height(cx, cz)
		assert(math.abs(p.y - (2 + h)) < 1e-9, "palm y " .. p.y)
		local t = tierOf(p.z) or 0
		assert(p.tier == t, "tier field " .. tostring(p.tier))
		if t == 0 then
			assert(h == 0 and p.z >= LOW and p.z < cfg.Sand.MinZ, "lowland palm outside the lowland")
		end
		per[t] += 1
		assert(p.height >= 14 and p.height <= 26, "height " .. p.height)
		assert(p.lean >= 0 and p.lean <= 0.35, "lean " .. p.lean)
		assert(bodyDist(p.x, p.z) >= 8, "palm near a body")
		for j = i + 1, #list do
			local q = list[j]
			assert((p.x - q.x) ^ 2 + (p.z - q.z) ^ 2 >= 81, "palms too close")
		end
	end
	assert(per[1] >= 2 and per[1] <= 3 and per[2] >= 3 and per[2] <= 4 and per[3] >= 1 and per[3] <= 2 and per[0] >= 2 and per[0] <= 3, ("split %d/%d/%d/%d"):format(per[1], per[2], per[3], per[0]))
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
	assert(list[1].z >= cfg.Sand.MinZ - 12 and list[1].z <= cfg.Sand.MinZ + 12 and list[4].z > cfg.Lowland.MinZ)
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
	assert(cliff:tufts()[1].x == again:tufts()[1].x)
end)

return true
