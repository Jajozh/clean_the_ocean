-- Контракт формы острова v6: облако 500x270, песок под базами, трава, Swim южнее суши, стена z = Decor.WallZ. Клетка (cx, cz) покрывает x из [cx * Cell, (cx + 1) * Cell), z аналогично.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Island")
local Layout = require("../src/shared/Layout")
local IslandShape = require("../src/shared/IslandShape")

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

local function ellipseHas(cx: number, cz: number)
	local i = cfg.Island
	return ((center(cx)) / i.SemiX) ^ 2 + ((center(cz) - i.CenterZ) / i.SemiZ) ^ 2 <= 1
end

test("shape: deterministic for one seed, different for another", function()
	local again = IslandShape.new(cfg, layout)
	local other = table.clone(cfg)
	other.Seed = cfg.Seed + 1
	local third = IslandShape.new(other, layout)
	local diff = 0
	eachCell(function(cx, cz)
		assert(shape:isLand(cx, cz) == again:isLand(cx, cz), "not deterministic")
		if shape:isLand(cx, cz) ~= third:isLand(cx, cz) then
			diff += 1
		end
	end)
	assert(diff > 0, "seed does not change the outline")
end)

test("shape: ragged edge, but still an ellipse (north half; the south is the flat beach side)", function()
	local diff, ell = 0, 0
	eachCell(function(cx, cz)
		if center(cz) >= cfg.Island.CenterZ then
			return
		end
		local land, inEllipse = shape:isLand(cx, cz), ellipseHas(cx, cz)
		if inEllipse then
			ell += 1
		end
		if land ~= inEllipse then
			diff += 1
		end
	end)
	assert(diff >= 40, "edge is too smooth: " .. diff)
	assert(diff <= ell * 0.15, "edge is too wild: " .. diff)
end)

test("shape: kind is sand inside the Sand rectangle, grass on other land, nil on water", function()
	local sand = cfg.Sand
	local nSand, nGrass = 0, 0
	eachCell(function(cx, cz)
		local k = shape:kind(cx, cz)
		if not shape:isLand(cx, cz) then
			assert(k == nil)
		else
			local x, z = center(cx), center(cz)
			local inSand = z >= sand.MinZ and x >= sand.MinX and x <= sand.MaxX
			assert(k == (if inSand then "sand" else "grass"), ("kind %s at %d,%d"):format(tostring(k), cx, cz))
			if inSand then
				nSand += 1
			else
				nGrass += 1
			end
		end
	end)
	assert(nSand > 500 and nGrass > 2000, nSand .. " sand, " .. nGrass .. " grass")
end)

test("shape: sand beach is >= 380 wide and >= 80 deep (WallZ to Swim), Lowland is grass at ground level", function()
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	eachCell(function(cx, cz)
		if shape:kind(cx, cz) == "sand" then
			x0, x1 = math.min(x0, cx * C), math.max(x1, (cx + 1) * C)
			z0, z1 = math.min(z0, cz * C), math.max(z1, (cz + 1) * C)
		end
	end)
	assert(x1 - x0 >= 380, "sand width " .. (x1 - x0))
	assert(z1 - z0 >= 80 and z1 == cfg.Swim.NorthZ, "sand depth " .. (z1 - z0))
	assert(cfg.Sand.MinZ == WALL_Z and cfg.Lowland.MinZ < cfg.Sand.MinZ)
	for cz = cellOf(cfg.Lowland.MinZ), cellOf(cfg.Sand.MinZ) - 1 do
		assert(shape:kind(0, cz) == "grass" and shape:groundY(0, cz) == 2, "lowland row " .. cz)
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

test("shape: about 500x270 studs", function()
	local b = shape:bounds()
	assert(b.maxX - b.minX >= 480 and b.maxX - b.minX <= 540, "width " .. (b.maxX - b.minX))
	assert(b.maxZ - b.minZ >= 240 and b.maxZ - b.minZ <= 300, "depth " .. (b.maxZ - b.minZ))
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
