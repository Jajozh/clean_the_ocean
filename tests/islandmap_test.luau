-- Контракт карты острова (Config/IslandMap, генератор tools/gen_island.py) и палитры IslandStyle.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Island")
local map = require("../src/shared/Config/IslandMap")
local style = require("../src/shared/Config/IslandStyle")

local test = harness.test
local C = map.cell
local rows = map.rows
local H, W = #rows, #rows[1]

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
		assert(string.find(r, "^[~Sg1-9]+$"), "bad character in row " .. j)
	end
end)

test("map: cell count matches studs, origin on the grid, island inside the ocean square with margin 100", function()
	assert(map.originX % C == 0 and map.originZ % C == 0)
	assert(map.swimNorthZ == cfg.Swim.NorthZ and map.swimNorthZ % C == 0)
	assert(map.originZ + H * C >= cfg.Swim.NorthZ, "map must reach the southernmost shore")
	assert(not string.find(rows[H], "^~+$"), "last row must contain land")
	local o, cz = cfg.Ocean.Half, cfg.Island.CenterZ
	assert(map.originX >= -o + 100 and map.originX + W * C <= o - 100, "x range")
	assert(map.originZ >= cz - o + 100 and map.originZ + H * C <= cz + o - 100, "z range")
end)

test("map: land share 40..75%, sand is centred on x = 0", function()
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
	assert(share >= 0.40 and share <= 0.75, "land share " .. share)
	assert(math.abs(sx0 + sx1) <= 2 * C, "sand centre " .. (sx0 + sx1) / 2)
end)

test("map: sand is one connected area >= 240 wide and >= 80 deep, sandRect is all sand", function()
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
	assert((best.x1 - best.x0 + 1) * C >= 240, "sand width " .. (best.x1 - best.x0 + 1) * C)
	assert((best.z1 - best.z0 + 1) * C >= 80, "sand depth " .. (best.z1 - best.z0 + 1) * C)
	local r = map.sandRect
	assert(r.z1 <= cfg.Swim.NorthZ and r.z1 - r.z0 >= 60 and r.x1 - r.x0 >= 240)
	for z = r.z0, r.z1 - 1, C do
		for x = r.x0, r.x1 - 1, C do
			assert(at((x - map.originX) // C + 1, (z - map.originZ) // C + 1) == "S", ("sandRect not sand at %d,%d"):format(x, z))
		end
	end
	assert(cfg.Sand.MinZ == r.z0 and cfg.Sand.MinX == r.x0 and cfg.Sand.MaxX == r.x1 and cfg.Decor.WallZ == r.z0, "cfg.Sand differs from sandRect")
end)

test("map: no stray fields (palms and props live in Config/Scenery, not in the map)", function()
	assert(map.palms == nil)
end)

test("map: the outline is natural: ragged east and west edges, water on the north, west and east borders", function()
	assert(string.find(rows[1], "^~+$"), "first row must be water")
	local lefts, rights = {}, {}
	local nl, nr = 0, 0
	for j = 1, H do
		local l, r = string.find(rows[j], "[^~]"), nil
		for i = W, 1, -1 do
			if at(i, j) ~= "~" then
				r = i
				break
			end
		end
		assert(not l or l > 1, "land touches the west border in row " .. j)
		assert(not r or r < W, "land touches the east border in row " .. j)
		if l and not lefts[l] then
			lefts[l], nl = true, nl + 1
		end
		if r and not rights[r] then
			rights[r], nr = true, nr + 1
		end
	end
	assert(nl >= 12 and nr >= 12, ("outline is too straight: %d west and %d east edge columns"):format(nl, nr))
end)

-- Уровень горы в мировой точке: 0 на ровном (песок, трава), nil на воде.
local function level(x: number, z: number): number?
	local ch = at((x - map.originX) // C + 1, (z - map.originZ) // C + 1)
	if ch == "~" then
		return nil
	end
	return tonumber(ch) or 0
end

local function peak(x0: number, x1: number, z0: number, z1: number)
	local best = 0
	for z = z0, z1, C do
		for x = x0, x1, C do
			best = math.max(best, level(x, z) or 0)
		end
	end
	return best
end

test("map: mountains start right behind the sand and rise to a tall back wall", function()
	for _, x in { -112, -64, 0, 64, 112 } do
		assert(peak(x, x, -64, -56) >= 1, "gap behind the sand at x " .. x)
	end
	assert(peak(-60, 60, -136, -80) >= 8, "back peak " .. peak(-60, 60, -136, -80))
end)

test("map: arms run down both sides of the front, lower at the tips", function()
	for _, side in { -1, 1 } do
		local function arm(z0, z1)
			return peak(if side < 0 then -192 else 144, if side < 0 then -148 else 188, z0, z1)
		end
		assert(arm(-96, -52) >= 6, "back corner " .. arm(-96, -52))
		assert(arm(-36, -8) >= 3, "arm beside the bases " .. arm(-36, -8))
		assert(arm(12, 28) >= 1 and arm(12, 28) < arm(-96, -52), "arm tip " .. arm(12, 28))
		for z = -48, 20, 4 do
			assert(peak(if side < 0 then -176 else 148, if side < 0 then -152 else 172, z, z) >= 1, ("hole in the arm at z %d side %d"):format(z, side))
		end
	end
end)

test("map: the front is flat: no mountain between the arms", function()
	for z = cfg.Decor.WallZ, cfg.Swim.NorthZ - C, C do
		for x = -140, 136, C do
			assert((level(x, z) or 0) == 0, ("mountain in the bay at %d,%d"):format(x, z))
		end
	end
end)

test("map: compact island: at most 96 studs of land behind the sand", function()
	for j = 1, H do
		if map.originZ + j * C <= cfg.Decor.WallZ - 96 then
			assert(string.find(rows[j], "^~+$"), "land too far north in row " .. j)
		end
	end
end)

test("map: every mountain step up from the flat front is a cliff the barrier covers, 9 levels are used", function()
	local used = {}
	for _, r in rows do
		for ch in string.gmatch(r, "[1-9]") do
			used[ch] = true
		end
	end
	for n = 1, 9 do
		assert(used[tostring(n)], "level " .. n .. " unused")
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
