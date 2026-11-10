-- Контракт формы острова v7 (из Config/IslandMap): песок под базами, трава, Swim южнее суши, прямой пляж, стена z = Decor.WallZ. Клетка (cx, cz) покрывает x из [cx * Cell, (cx + 1) * Cell), z аналогично.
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
local BEACH0 = cfg.Swim.NorthZ - cfg.Beach.Length -- начало пляжа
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

test("shape: deterministic, land is exactly the map (minus anything at or south of Swim)", function()
	local again = IslandShape.new(cfg, layout)
	local n = 0
	for cz = map.originZ // C - 2, map.originZ // C + #map.rows + 2 do
		for cx = map.originX // C - 2, map.originX // C + #map.rows[1] + 2 do
			assert(shape:isLand(cx, cz) == again:isLand(cx, cz), "not deterministic")
			assert(shape:isLand(cx, cz) == (mapChar(cx, cz) ~= "~"), ("land differs from the map at %d,%d"):format(cx, cz))
			n += if shape:isLand(cx, cz) then 1 else 0
		end
	end
	assert(n == landCount() and n > 4000, "land cells " .. n)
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
	assert(nSand > 1500 and nGrass > 3000, nSand .. " sand, " .. nGrass .. " grass")
end)

test("shape: sand beach is >= 380 wide and >= 80 deep ending at Swim, sandRect and WallZ agree, lowland north of the sand is grass", function()
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	eachCell(function(cx, cz)
		if shape:kind(cx, cz) == "sand" then
			x0, x1 = math.min(x0, cx * C), math.max(x1, (cx + 1) * C)
			z0, z1 = math.min(z0, cz * C), math.max(z1, (cz + 1) * C)
		end
	end)
	assert(x1 - x0 >= 380, "sand width " .. (x1 - x0))
	assert(z1 - z0 >= 80 and z1 == cfg.Swim.NorthZ, "sand depth " .. (z1 - z0))
	assert(cfg.Sand.MinZ == WALL_Z)
	for cz = cellOf(WALL_Z) - 3, cellOf(WALL_Z) - 1 do
		assert(shape:kind(0, cz) == "grass", "row north of the sand " .. cz)
	end
end)

test("shape: swim zone is south of the land, no overlap, adjoins the beach", function()
	local w = layout:swim()
	eachCell(function(cx, cz)
		if shape:isLand(cx, cz) then
			assert(center(cz) < w.minZ, ("land in or south of the swim zone at %d,%d"):format(cx, cz))
		end
	end)
	assert(shape:bounds().maxZ == w.minZ, "island south edge is not the swim north edge")
	for x = w.minX + C / 2, w.maxX - C / 2, C do
		assert(landAt(x, w.minZ - C / 2), "gap between the beach and swim at x=" .. x)
		assert(not landAt(x, w.minZ + C / 2))
	end
end)

test("shape: island is 480..620 wide and 240..340 deep, centred on x = 0", function()
	local b = shape:bounds()
	assert(b.maxX - b.minX >= 480 and b.maxX - b.minX <= 620, "width " .. (b.maxX - b.minX))
	assert(b.maxZ - b.minZ >= 240 and b.maxZ - b.minZ <= 340, "depth " .. (b.maxZ - b.minZ))
	assert(math.abs(b.minX + b.maxX) <= 120, "off centre")
end)

test("groundY: 2 on flat land, beach strip slopes smoothly below the water", function()
	assert(cfg.Beach.Length == 32 and cfg.Beach.Drop >= 6)
	for cz = cellOf(BEACH0) - 3, cellOf(BEACH0) - 1 do
		assert(shape:groundY(0, cz) == 2, "not flat before the beach")
	end
	assert(shape:groundY(0, cellOf(shape:bounds().minZ)) == 2)
	local prev = 2
	for cz = cellOf(BEACH0), cellOf(cfg.Swim.NorthZ) - 1 do
		local y = shape:groundY(0, cz)
		assert(y <= prev, "beach goes up at row " .. cz)
		assert(prev - y <= 1.5 + 1e-9, "step too big at row " .. cz)
		prev = y
	end
	assert(prev < WATER_Y, "beach does not end below the water: " .. prev)
	assert(prev >= 2 - cfg.Beach.Drop - 1e-9)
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

test("shape: walking forward from a spawn stays on land until the swim zone", function()
	for i = 1, cfg.MaxPlayers do
		local s, f = layout:spawnPosition(i), layout:baseFront(i)
		local d = 0
		while not inSwim(s.x + f.x * d, s.z + f.z * d) do
			assert(landAt(s.x + f.x * d, s.z + f.z * d), ("base %d: water that is not the swim zone, %d studs ahead"):format(i, d))
			d += 1
			assert(d < 200)
		end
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

test("runs: merged, so far fewer parts than cells", function()
	assert(#shape:runs() * 10 < landCount())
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
			assert(dx * dx + dz * dz > 30 * 30, "barrier next to spawn " .. i)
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
						local key = nx .. "," .. nz
						if not wall[key] and not seen[key] then
							seen[key] = true
							table.insert(queue, { nx, nz })
						end
					else
						assert(inSwim(center(nx), center(nz)), ("playable land borders foreign water at %d,%d"):format(cx, cz))
					end
				end
			end
		end
	end
	for i = 1, cfg.MaxPlayers do
		local s = layout:spawnPosition(i)
		assert(seen[cellOf(s.x) .. "," .. cellOf(s.z)], "spawn " .. i .. " is not reachable from the hub")
	end
	local w = layout:swim()
	assert(seen[cellOf(0) .. "," .. (cellOf(w.minZ) - 1)], "beach centre is not reachable")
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
