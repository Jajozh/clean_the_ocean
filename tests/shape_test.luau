-- Контракт формы острова (из Config/IslandMap): песок под базами, трава и ярусы скал на севере, рваная кромка, Swim южнее суши, бухты, стена z = Decor.WallZ. Клетка (cx, cz) покрывает x из [cx * Cell, (cx + 1) * Cell), z аналогично.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Island")
local Layout = require("../src/shared/Layout")
local IslandShape = require("../src/shared/IslandShape")
local map = require("../src/shared/Config/IslandMap")

local test = harness.test
local layout = Layout.new(cfg)
local shape = IslandShape.new(cfg, layout)
local C = cfg.Cell
local WALL_Z = cfg.Decor.WallZ
local WATER_Y = -2

local function cellOf(v: number)
	return math.floor(v / C)
end

local function center(c: number)
	return (c + 0.5) * C
end

local function inSwim(x: number, z: number)
	local w = layout:swim()
	return x >= w.minX and x <= w.maxX and z >= w.minZ and z <= w.maxZ
end

local function landAt(x: number, z: number)
	return shape:isLand(cellOf(x), cellOf(z))
end

local function baseCorners(i: number)
	local p, f = layout:basePosition(i), layout:baseFront(i)
	local rx, rz = f.z, -f.x
	local w, d = cfg.Base.Width / 2, cfg.Base.Depth / 2
	local pts = { { p.x, p.z } }
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			table.insert(pts, { p.x + rx * w * sx + f.x * d * sz, p.z + rz * w * sx + f.z * d * sz })
		end
	end
	return pts
end

local function eachCell(fn)
	local b = shape:bounds()
	for cz = cellOf(b.minZ), cellOf(b.maxZ - 0.001) do
		for cx = cellOf(b.minX), cellOf(b.maxX - 0.001) do
			fn(cx, cz)
		end
	end
end

local function landCount()
	local n = 0
	eachCell(function(cx, cz)
		if shape:isLand(cx, cz) then
			n += 1
		end
	end)
	return n
end

local function mapChar(cx: number, cz: number)
	local i, j = cx - map.originX // C + 1, cz - map.originZ // C + 1
	if j < 1 or j > #map.rows or i < 1 or i > #map.rows[1] then
		return "~"
	end
	return string.sub(map.rows[j], i, i)
end

test("shape: deterministic, land is exactly the map", function()
	local again = IslandShape.new(cfg, layout)
	local n = 0
	for cz = map.originZ // C - 2, map.originZ // C + #map.rows + 2 do
		for cx = map.originX // C - 2, map.originX // C + #map.rows[1] + 2 do
			assert(shape:isLand(cx, cz) == again:isLand(cx, cz), "not deterministic")
			assert(shape:isLand(cx, cz) == (mapChar(cx, cz) ~= "~"), ("land differs from the map at %d,%d"):format(cx, cz))
			n += if shape:isLand(cx, cz) then 1 else 0
		end
	end
	assert(n == landCount() and n > 2000, "land cells " .. n)
end)

test("shape: kind is sand where the map says S (incl. the whole sandRect), grass on other land, nil on water", function()
	local nSand, nGrass = 0, 0
	eachCell(function(cx, cz)
		local k, ch = shape:kind(cx, cz), mapChar(cx, cz)
		if ch == "~" then
			assert(k == nil)
		else
			assert(k == (if ch == "S" then "sand" else "grass"), ("kind %s at %d,%d"):format(tostring(k), cx, cz))
			if k == "sand" then
				nSand += 1
			else
				nGrass += 1
			end
		end
	end)
	assert(nSand > 1200 and nGrass > 500, nSand .. " sand, " .. nGrass .. " grass")
end)

test("shape: sand beach is >= 240 wide and >= 80 deep, sandRect and WallZ agree, lowland north of the sand is grass", function()
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	eachCell(function(cx, cz)
		if shape:kind(cx, cz) == "sand" then
			x0, x1 = math.min(x0, cx * C), math.max(x1, (cx + 1) * C)
			z0, z1 = math.min(z0, cz * C), math.max(z1, (cz + 1) * C)
		end
	end)
	assert(x1 - x0 >= 240, "sand width " .. (x1 - x0))
	assert(z1 - z0 >= 80, "sand depth " .. (z1 - z0))
	assert(cfg.Sand.MinZ == WALL_Z)
	for cz = cellOf(WALL_Z) - 3, cellOf(WALL_Z) - 1 do
		assert(shape:kind(0, cz) == "grass", "row north of the sand " .. cz)
	end
end)

test("shape: no land in the swim zone, bay water inside the swim width is swim water", function()
	local w = layout:swim()
	local bays = 0
	eachCell(function(cx, cz)
		if shape:isLand(cx, cz) then
			assert(not (center(cx) >= w.minX and center(cx) <= w.maxX and center(cz) >= w.minZ), ("land in the swim zone at %d,%d"):format(cx, cz))
			assert(not shape:isSwimWater(cx, cz))
		elseif math.abs(center(cx)) <= cfg.Swim.HalfWidth and center(cz) > WALL_Z then
			assert(shape:isSwimWater(cx, cz), ("water is not swim water at %d,%d"):format(cx, cz))
			bays += 1
		end
	end)
	assert(bays > 0)
end)

test("shape: island is 240..400 wide and 100..300 deep, centred on x = 0", function()
	local b = shape:bounds()
	assert(b.maxX - b.minX >= 240 and b.maxX - b.minX <= 400, "width " .. (b.maxX - b.minX))
	assert(b.maxZ - b.minZ >= 100 and b.maxZ - b.minZ <= 300, "depth " .. (b.maxZ - b.minZ))
	assert(math.abs(b.minX + b.maxX) <= 120, "off centre")
end)

test("groundY: sand and low grass are flat at y = 2, mountain level n rises to 2 + 7n and stays out of the front bay", function()
	local n, high = 0, 0
	eachCell(function(cx, cz)
		if shape:isLand(cx, cz) then
			local ch = mapChar(cx, cz)
			assert(shape:groundY(cx, cz) == 2 + 7 * (tonumber(ch) or 0), ("cell %d,%d (%s) has y %s"):format(cx, cz, ch, tostring(shape:groundY(cx, cz))))
			if shape:groundY(cx, cz) > 2 then
				assert(center(cz) < WALL_Z or math.abs(center(cx)) > 124, "a mountain cell in the front bay")
				high += 1
			end
			n += 1
		end
	end)
	assert(n > 1000 and high > 800, ("%d land cells, %d on tiers"):format(n, high))
	assert(shape:groundY(-9999, -9999) == 2, "outside the map falls back to ground level")
end)

local function sandAt(x: number, z: number)
	return shape:kind(cellOf(x), cellOf(z)) == "sand"
end

test("shape: hub, base corners, spawns and hub buildings are on sand", function()
	assert(sandAt(cfg.Hub.x, cfg.Hub.z))
	for i = 1, cfg.MaxPlayers do
		for _, pt in baseCorners(i) do
			assert(sandAt(pt[1], pt[2]), ("base %d is off the island"):format(i))
		end
		local s = layout:spawnPosition(i)
		assert(sandAt(s.x, s.z), ("spawn %d is off the island"):format(i))
	end
	for _, b in layout:hubBuildings() do
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				assert(sandAt(b.x + sx * b.sizeX / 2, b.z + sz * b.sizeZ / 2), b.id .. " is off the island")
			end
		end
	end
end)

test("shape: walking forward from a spawn reaches swim water over land", function()
	for i = 1, cfg.MaxPlayers do
		local s, f = layout:spawnPosition(i), layout:baseFront(i)
		local d = 0
		while landAt(s.x + f.x * d, s.z + f.z * d) do
			d += 1
			assert(d < 200)
		end
		assert(shape:isSwimWater(cellOf(s.x + f.x * d), cellOf(s.z + f.z * d)), ("base %d: water ahead is not swim water"):format(i))
		assert(d <= cfg.MaxWalkToWater, ("base %d: water %d studs ahead"):format(i, d))
	end
end)

test("runs: row runs cover exactly the land", function()
	local seen = {}
	for _, r in shape:runs() do
		assert(r.cx1 >= r.cx0)
		for cx = r.cx0, r.cx1 do
			local key = cx .. "," .. r.cz
			assert(seen[key] == nil, "cell covered twice " .. key)
			seen[key] = true
			assert(shape:isLand(cx, r.cz), "run over water " .. key)
		end
	end
	local covered = 0
	for _ in seen do
		covered += 1
	end
	eachCell(function(cx, cz)
		if shape:isLand(cx, cz) then
			assert(seen[cx .. "," .. cz], "land cell not covered " .. cx .. "," .. cz)
		end
	end)
	assert(covered == landCount())
end)

test("runs: carry y equal to groundY, runs never mix heights", function()
	for _, r in shape:runs() do
		assert(type(r.y) == "number")
		for cx = r.cx0, r.cx1 do
			assert(shape:groundY(cx, r.cz) == r.y, "run y differs from groundY")
		end
	end
end)

test("runs: carry kind equal to shape:kind, runs never mix kinds", function()
	for _, r in shape:runs() do
		assert(r.kind == "sand" or r.kind == "grass")
		for cx = r.cx0, r.cx1 do
			assert(shape:kind(cx, r.cz) == r.kind, "run kind differs")
		end
	end
end)

test("runs: flat runs (terrain beach) and mountain runs (parts) split the land without loss", function()
	local flat, rock = shape:flatRuns(), shape:cliffRuns()
	assert(#flat > 0 and #rock > 0 and #flat + #rock == #shape:runs())
	for _, r in flat do
		assert(r.y == 2, "a mountain run in the beach")
	end
	for _, r in rock do
		assert(r.y > 2, "a flat run among the mountains")
	end
end)

test("runs: merged, so far fewer parts than cells", function()
	assert(#shape:runs() * 4 < landCount())
end)

test("barrier: cells are land, away from spawns, none on the beach front", function()
	local cells = shape:barrierCells()
	assert(#cells >= 30, "too few barrier cells: " .. #cells)
	for _, c in cells do
		assert(shape:isLand(c.cx, c.cz), "barrier off land")
	end
	for i = 1, cfg.MaxPlayers do
		local s = layout:spawnPosition(i)
		for _, c in cells do
			local dx, dz = center(c.cx) - s.x, center(c.cz) - s.z
			assert(dx * dx + dz * dz > 18 * 18, "barrier next to spawn " .. i) -- крайняя база стоит у бокового отрога, стена идёт по его подножию
		end
	end
end)

test("barrier: playable land is sealed (8-neighbour flood from the hub), north line and foreign water", function()
	local wall = {}
	for _, c in shape:barrierCells() do
		wall[c.cx .. "," .. c.cz] = true
	end
	local start = { cellOf(cfg.Hub.x), cellOf(cfg.Hub.z) }
	assert(shape:isLand(start[1], start[2]) and not wall[start[1] .. "," .. start[2]])
	local seen, queue, n = { [start[1] .. "," .. start[2]] = true }, { start }, 0
	local head = 1
	while head <= #queue do
		local cx, cz = queue[head][1], queue[head][2]
		head += 1
		n += 1
		assert(center(cz) > WALL_Z, "flood escaped north of the wall line")
		for dx = -1, 1 do
			for dz = -1, 1 do
				local nx, nz = cx + dx, cz + dz
				if not (dx == 0 and dz == 0) then
					if shape:isLand(nx, nz) then
						assert(wall[nx .. "," .. nz] or shape:groundY(nx, nz) == 2, ("mountain reachable at %d,%d"):format(nx, nz))
						local key = nx .. "," .. nz
						if not wall[key] and not seen[key] then
							seen[key] = true
							table.insert(queue, { nx, nz })
						end
					else
						assert(shape:isSwimWater(nx, nz), ("playable land borders foreign water at %d,%d"):format(cx, cz))
					end
				end
			end
		end
	end
	for i = 1, cfg.MaxPlayers do
		local s = layout:spawnPosition(i)
		assert(seen[cellOf(s.x) .. "," .. cellOf(s.z)], "spawn " .. i .. " is not reachable from the hub")
	end
	assert(n > 1000, "playable area is tiny: " .. n)
end)

test("island and swim zone fit into the ocean square with a margin", function()
	local b, o = shape:bounds(), cfg.Ocean.Half
	local cz = cfg.Island.CenterZ
	assert(b.minX >= -o + 100 and b.maxX <= o - 100)
	assert(b.minZ >= cz - o + 100 and b.maxZ <= cz + o - 100)
	local w = layout:swim()
	assert(w.minX >= -o + 100 and w.maxX <= o - 100 and w.minZ >= cz - o + 100 and w.maxZ <= cz + o - 100)
end)

return true
