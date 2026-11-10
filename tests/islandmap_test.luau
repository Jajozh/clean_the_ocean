-- Контракт карты острова v7 (Config/IslandMap, трассировка картинки) и палитры IslandStyle.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Island")
local map = require("../src/shared/Config/IslandMap")
local style = require("../src/shared/Config/IslandStyle")

local test = harness.test
local C = map.cell
local rows = map.rows
local H, W = #rows, #rows[1]
local HEIGHTS = "123456789abc"

local function at(i: number, j: number) -- колонка i, строка j, с единицы
	if i < 1 or i > W or j < 1 or j > H then
		return "~"
	end
	return string.sub(rows[j], i, i)
end

local function isLand(ch: string)
	return ch ~= "~"
end

test("map: rows are equal length with allowed characters only", function()
	assert(map.cell == cfg.Cell and C == 4)
	for j, r in rows do
		assert(#r == W, "row " .. j .. " length " .. #r)
		assert(string.find(r, "^[~Sg1-9abc]+$"), "bad character in row " .. j)
	end
end)

test("map: cell count matches studs, origin on the grid, island inside the ocean square with margin 100", function()
	assert(map.originX % C == 0 and map.originZ % C == 0)
	assert(map.originZ + H * C == cfg.Swim.NorthZ, "map must end at the Swim north edge")
	local o, cz = cfg.Ocean.Half, cfg.Island.CenterZ
	assert(map.originX >= -o + 100 and map.originX + W * C <= o - 100, "x range")
	assert(map.originZ >= cz - o + 100 and map.originZ + H * C <= cz + o - 100, "z range")
end)

test("map: land share 45..70%, sand is centred on x = 0", function()
	local land, sx0, sx1 = 0, math.huge, -math.huge
	for j = 1, H do
		for i = 1, W do
			local ch = at(i, j)
			if isLand(ch) then
				land += 1
			end
			if ch == "S" then
				sx0, sx1 = math.min(sx0, map.originX + (i - 1) * C), math.max(sx1, map.originX + i * C)
			end
		end
	end
	local share = land / (W * H)
	assert(share >= 0.45 and share <= 0.70, "land share " .. share)
	assert(math.abs(sx0 + sx1) <= 2 * C, "sand centre " .. (sx0 + sx1) / 2)
end)

test("map: sand is one connected area >= 380 wide and >= 80 deep ending at the Swim, sandRect is all sand", function()
	local seen, best = {}, nil
	for j0 = 1, H do
		for i0 = 1, W do
			if at(i0, j0) == "S" and not seen[j0 * 1000 + i0] then
				local q, head = { { i0, j0 } }, 1
				seen[j0 * 1000 + i0] = true
				local b = { x0 = i0, x1 = i0, z0 = j0, z1 = j0, n = 0 }
				while head <= #q do
					local i, j = q[head][1], q[head][2]
					head += 1
					b.n += 1
					b.x0, b.x1, b.z0, b.z1 = math.min(b.x0, i), math.max(b.x1, i), math.min(b.z0, j), math.max(b.z1, j)
					for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
						local ni, nj = i + d[1], j + d[2]
						if at(ni, nj) == "S" and not seen[nj * 1000 + ni] then
							seen[nj * 1000 + ni] = true
							table.insert(q, { ni, nj })
						end
					end
				end
				if not best or b.n > best.n then
					best = b
				end
			end
		end
	end
	assert(best, "no sand")
	assert((best.x1 - best.x0 + 1) * C >= 380, "sand width " .. (best.x1 - best.x0 + 1) * C)
	assert((best.z1 - best.z0 + 1) * C >= 80, "sand depth " .. (best.z1 - best.z0 + 1) * C)
	assert(best.z1 == H, "sand does not reach the Swim")
	local r = map.sandRect
	assert(r.z1 == cfg.Swim.NorthZ and r.z1 - r.z0 >= 80 and r.x1 - r.x0 >= 280)
	for z = r.z0, r.z1 - 1, C do
		for x = r.x0, r.x1 - 1, C do
			assert(at((x - map.originX) // C + 1, (z - map.originZ) // C + 1) == "S", ("sandRect not sand at %d,%d"):format(x, z))
		end
	end
	assert(cfg.Sand.MinZ == r.z0 and cfg.Sand.MinX == r.x0 and cfg.Sand.MaxX == r.x1 and cfg.Decor.WallZ == r.z0, "cfg.Sand differs from sandRect")
end)

test("map: heights do not fall to the north on average, max 8..12 steps", function()
	local sum, n, max = { 0, 0, 0 }, { 0, 0, 0 }, 0
	for j = 1, H do
		for i = 1, W do
			local v = string.find(HEIGHTS, at(i, j), 1, true)
			if v then
				local part = math.min(3, 1 + (j - 1) * 3 // H)
				sum[part], n[part] = sum[part] + v, n[part] + 1
				max = math.max(max, v)
			end
		end
	end
	assert(max >= 8 and max <= 12, "max steps " .. max)
	assert(n[1] > 0 and n[2] > 0 and n[3] > 0, "tiers missing")
	-- part 1 is the north third, part 3 the south one
	assert(sum[1] / n[1] >= sum[2] / n[2] and sum[2] / n[2] >= sum[3] / n[3], "heights fall to the north")
end)

test("map: 10..14 palms, all on land (not sand), height 18..30, count equals Decor.Palms", function()
	local p = map.palms
	assert(#p >= 10 and #p <= 14 and #p == cfg.Decor.Palms, "palms " .. #p)
	for _, q in p do
		local ch = at((q.x - map.originX) // C + 1, (q.z - map.originZ) // C + 1)
		assert(ch ~= "~" and ch ~= "S", "palm off land/on sand at " .. q.x .. "," .. q.z)
		assert(q.height >= 18 and q.height <= 30, "palm height " .. q.height)
	end
end)

test("style: colors are 0..255 triples, textures table exists", function()
	for _, name in { "sand", "sandDark", "grass", "grassDark", "dirt", "dirtDark", "trunk", "leaf", "leafDark", "water" } do
		local c = style.colors[name]
		assert(c, "missing color " .. name)
		for _, v in { c.r, c.g, c.b } do
			assert(v >= 0 and v <= 255 and v % 1 == 0, name .. " out of range")
		end
	end
	assert(type(style.textures) == "table")
end)

return true
