-- Строит бутафорию (Config/Scenery, расклад Scenery.luau) блоками в стиле вокселей: скалы, островки с пальмами, корабли, маяк, буи, пальмы и кусты на горах острова.
-- Запускать в Edit (требует Roblox API); складывает всё в Workspace.Scenery (старое заменяет). Детали Anchored, без коллизий, запросов и касаний.
local cfg = require("./Config/Scenery")
local ocean = require("./Config/Ocean")
local islandCfg = require("./Config/Island")
local IslandShape = require("./IslandShape")
local Layout = require("./Layout")
local OceanFloor = require("./OceanFloor")
local Scenery = require("./Scenery")

local WATER = ocean.WaterTop
local TRUNK, LEAF, LEAF2 = Color3.fromRGB(214, 104, 24), Color3.fromRGB(205, 222, 28), Color3.fromRGB(170, 200, 20)
local BUSH = { Color3.fromRGB(128, 172, 12), Color3.fromRGB(150, 190, 20), Color3.fromRGB(106, 150, 10) }
local SAND, GRASS = Color3.fromRGB(232, 190, 110), Color3.fromRGB(110, 170, 50)
local ROCKS = { Color3.fromRGB(150, 152, 158), Color3.fromRGB(168, 160, 148), Color3.fromRGB(128, 134, 144) }

local M = {}

local count = 0

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, size.Magnitude > 6
	if shape then
		p.Shape = shape
	end
	p.Size, p.CFrame, p.Color = size, cf, color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	count += 1
	return p
end

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Вертикальный цилиндр: ось Part-цилиндра идёт по X, поворачиваем на 90° вокруг Z.
local function cylinder(parent: Instance, name: string, radius: number, height: number, center: Vector3, color: Color3, material: Enum.Material?): Part
	return part(parent, name, Vector3.new(height, radius * 2, radius * 2), CFrame.new(center) * CFrame.Angles(0, 0, math.pi / 2), color, material, Enum.PartType.Cylinder)
end

-- Пальма как на референсе: изогнутый ствол из ступенчатых блоков и крона из шести двухколенных листьев (вверх, потом вниз).
local function palm(parent: Instance, x: number, y: number, z: number, h: number, lean: number, rot: number)
	local base = CFrame.new(x, y, z) * CFrame.Angles(0, rot, 0)
	local k = h / 18
	local segments = 5
	local seg = h / segments
	for i = 0, segments - 1 do
		local off = lean * h * ((i + 0.5) / segments) ^ 1.6
		local w = (3 - i * 0.25) * k
		part(parent, "Trunk", Vector3.new(w, seg + 0.2, w), base * CFrame.new(off, seg * (i + 0.5), 0), TRUNK, Enum.Material.Plastic)
	end
	local top = base * CFrame.new(lean * h, h, 0)
	part(parent, "Crown", Vector3.new(3.6, 2.4, 3.6) * k, top, LEAF2, Enum.Material.Plastic)
	for n = 0, 5 do
		local arm = top * CFrame.Angles(0, n * math.pi / 3, 0)
		part(parent, "Frond", Vector3.new(6.5, 1.1, 3) * k, arm * CFrame.new(3.8 * k, 1.1 * k, 0) * CFrame.Angles(0, 0, 0.3), LEAF, Enum.Material.Plastic)
		part(parent, "FrondTip", Vector3.new(5.5, 0.9, 2) * k, arm * CFrame.new(9 * k, 0.5 * k, 0) * CFrame.Angles(0, 0, -0.55), if n % 2 == 0 then LEAF else LEAF2, Enum.Material.Plastic)
	end
end

-- Куст на уступе: куб и пара кубиков поменьше.
local function bush(parent: Instance, x: number, y: number, z: number, s: number, rot: number)
	local base = CFrame.new(x, y, z)
	local pick = math.floor(rot * 10) % #BUSH + 1
	part(parent, "Bush", Vector3.new(s, s * 0.7, s), base * CFrame.new(0, s * 0.35, 0), BUSH[pick], Enum.Material.Grass)
	part(parent, "Bush", Vector3.new(s, s, s) * 0.6, base * CFrame.new(math.cos(rot) * s * 0.6, s * 0.3, math.sin(rot) * s * 0.6), BUSH[pick % #BUSH + 1], Enum.Material.Grass)
end

local function rock(parent: Instance, it, r: Random)
	local s = it.size
	local n = if s > 14 then 3 else if s > 8 then 2 else 1
	for i = 1, n do
		local k = if i == 1 then 1 else 0.55 + r:NextNumber() * 0.25
		local ox, oz = (r:NextNumber() - 0.5) * s * 0.8 * (i - 1), (r:NextNumber() - 0.5) * s * 0.8 * (i - 1)
		local size = Vector3.new(s * k, s * k * (0.7 + r:NextNumber() * 0.4), s * k * (0.9 + r:NextNumber() * 0.3))
		part(parent, "Rock", size, CFrame.new(it.x + ox, WATER + size.Y * 0.32, it.z + oz) * CFrame.Angles((r:NextNumber() - 0.5) * 0.3, it.rot + i, (r:NextNumber() - 0.5) * 0.3), ROCKS[r:NextInteger(1, #ROCKS)], Enum.Material.Slate)
	end
end

local function islet(parent: Instance, it)
	local base = Vector3.new(it.x, WATER + 0.5, it.z)
	cylinder(parent, "Sand", it.size, 7, base, SAND, Enum.Material.Sand)
	cylinder(parent, "Grass", it.size * 0.78, 1.2, base + Vector3.new(0, 3.8, 0), GRASS, Enum.Material.Grass)
	for _, p in it.palms do
		palm(parent, it.x + p.dx, WATER + 4.4, it.z + p.dz, p.h, p.lean, it.rot + p.dx)
	end
end

local function ship(parent: Instance, it)
	local len = it.size
	local tilt = if it.sunk then CFrame.Angles(0.1, 0, 0.22) else CFrame.Angles(0, 0, 0)
	local root = CFrame.new(it.x, WATER + (if it.sunk then 0.5 else 2), it.z) * CFrame.Angles(0, it.rot, 0) * tilt
	part(parent, "Hull", Vector3.new(len, 6, 12), root, Color3.fromRGB(120, 78, 44), Enum.Material.Wood)
	part(parent, "Bow", Vector3.new(10, 6, 12), root * CFrame.new(len / 2 + 4, 0, 0), Color3.fromRGB(120, 78, 44), Enum.Material.Wood).Shape = Enum.PartType.Block
	part(parent, "Deck", Vector3.new(len - 2, 0.8, 10), root * CFrame.new(0, 3.2, 0), Color3.fromRGB(190, 150, 96), Enum.Material.WoodPlanks)
	part(parent, "Cabin", Vector3.new(10, 6, 9), root * CFrame.new(-len / 2 + 7, 6.5, 0), Color3.fromRGB(170, 60, 50))
	part(parent, "Mast", Vector3.new(1.2, 26, 1.2), root * CFrame.new(len * 0.1, 16, 0), Color3.fromRGB(90, 60, 36), Enum.Material.Wood)
	if not it.sunk then
		part(parent, "Sail", Vector3.new(0.6, 18, 13), root * CFrame.new(len * 0.1, 18, 0), Color3.fromRGB(240, 236, 226), Enum.Material.Fabric)
	end
end

local function lighthouse(parent: Instance, it)
	local R, y0 = it.size, WATER
	cylinder(parent, "Base", R, 10, Vector3.new(it.x, y0 + 3, it.z), Color3.fromRGB(110, 112, 118), Enum.Material.Slate)
	cylinder(parent, "Cap", R * 0.8, 1.5, Vector3.new(it.x, y0 + 8.5, it.z), SAND, Enum.Material.Sand)
	local y = y0 + 9.5
	local seg = 13
	for i = 0, 3 do
		local r = 8.5 - i * 1.1
		cylinder(parent, "Tower", r, seg, Vector3.new(it.x, y + seg / 2, it.z), if i % 2 == 0 then Color3.fromRGB(205, 52, 48) else Color3.fromRGB(238, 236, 230))
		y += seg
	end
	cylinder(parent, "Gallery", 6.6, 1.5, Vector3.new(it.x, y + 0.75, it.z), Color3.fromRGB(50, 50, 56))
	local lamp = cylinder(parent, "Lamp", 3.6, 6, Vector3.new(it.x, y + 4.5, it.z), Color3.fromRGB(255, 226, 120), Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color = 60, 2, Color3.fromRGB(255, 226, 150)
	light.Parent = lamp
	cylinder(parent, "Roof", 4.6, 1.6, Vector3.new(it.x, y + 8.3, it.z), Color3.fromRGB(50, 50, 56))
	part(parent, "Top", Vector3.new(2.4, 2.4, 2.4), CFrame.new(it.x, y + 9.8, it.z), Color3.fromRGB(205, 52, 48), nil, Enum.PartType.Ball)
end

local function buoy(parent: Instance, it)
	local p = Vector3.new(it.x, WATER + 0.8, it.z)
	cylinder(parent, "Body", 1.6, 3, p, Color3.fromRGB(215, 55, 50))
	cylinder(parent, "Band", 1.65, 0.8, p + Vector3.new(0, 0.2, 0), Color3.fromRGB(240, 238, 230))
	part(parent, "Top", Vector3.new(1.2, 1.2, 1.2), CFrame.new(p + Vector3.new(0, 2.2, 0)), Color3.fromRGB(255, 226, 120), Enum.Material.Neon, Enum.PartType.Ball)
end

-- Строит всё. Возвращает число деталей.
function M.build(): number
	local old = workspace:FindFirstChild("Scenery")
	if old then
		old:Destroy()
	end
	count = 0
	local root = Instance.new("Folder")
	root.Name = "Scenery"
	local shape = IslandShape.new(islandCfg, Layout.new(islandCfg))
	local C, N = islandCfg.Cell, ocean.Near
	local cx0, cz0, nx, nz = N.x0 // C, N.z0 // C, (N.x1 - N.x0) // C, (N.z1 - N.z0) // C
	local field = OceanFloor.distance(function(cx, cz)
		return shape:isLand(cx, cz)
	end, cx0, cz0, nx, nz, C)
	local function dist(x: number, z: number): number
		local i, j = math.floor(x / C) - cx0, math.floor(z / C) - cz0
		if i < 0 or j < 0 or i >= nx or j >= nz then
			return 1e9
		end
		return field[j * nx + i + 1]
	end

	local r = Random.new(cfg.Seed)
	local f = { Rocks = folder(root, "Rocks"), Islets = folder(root, "Islets"), Ships = folder(root, "Ships"), Lighthouse = folder(root, "Lighthouse"), Buoys = folder(root, "Buoys"), Palms = folder(root, "Palms"), Bushes = folder(root, "Bushes") }
	for _, it in Scenery.ocean(cfg, dist) do
		if it.kind == "rock" then
			rock(f.Rocks, it, r)
		elseif it.kind == "islet" then
			islet(folder(f.Islets, "Islet"), it)
		elseif it.kind == "ship" then
			ship(folder(f.Ships, "Ship"), it)
		elseif it.kind == "lighthouse" then
			lighthouse(f.Lighthouse, it)
		elseif it.kind == "buoy" then
			buoy(folder(f.Buoys, "Buoy"), it)
		end
	end

	local cells = {} -- клетки уступов гор
	for _, run in shape:runs() do
		if run.y > 2 then
			for cx = run.cx0, run.cx1 do
				table.insert(cells, { (cx + 0.5) * C, (run.cz + 0.5) * C, run.y })
			end
		end
	end
	for _, p in Scenery.onTiers(cfg.Seed + cfg.Palms.salt, cfg.Palms, cells) do
		palm(folder(f.Palms, "Palm"), p.x, p.y, p.z, p.h, p.lean, p.rot)
	end
	for _, p in Scenery.onTiers(cfg.Seed + cfg.Bushes.salt, cfg.Bushes, cells) do
		bush(f.Bushes, p.x, p.y, p.z, p.h, p.rot)
	end
	root.Parent = workspace
	return count
end

return M
