-- Заполняет Terrain подводными уровнями из Cave (вода во всём объёме, поверх твёрдые коробки). Запускать в Edit или на сервере.
local Cave = require("./Cave")
local cfg = require("./Config/Cave")

local MATERIAL = { Sand = Enum.Material.Sand, Rock = Enum.Material.Slate, Basalt = Enum.Material.Basalt }

local function fill(terrain: Terrain, x0, x1, y0, y1, z0, z1, material: Enum.Material)
	terrain:FillBlock(CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), Vector3.new(x1 - x0, y1 - y0, z1 - z0), material)
end

local function terrainFill(terrain: Terrain)
	local boxes = Cave.boxes(cfg)
	fill(terrain, -cfg.X, cfg.X, cfg.Top[4], cfg.WaterTop, cfg.ZNorth, cfg.ZSouth, Enum.Material.Water)
	for _, b in boxes do
		fill(terrain, b.x0, b.x1, b.y0, b.y1, b.z0, b.z1, MATERIAL[b.material])
		task.wait()
	end
	return #boxes
end

-- Пляж и первый уровень (water ~= false: вода над песком до WaterTop): карта высот Cave.beachTop записывается в воксели (4 студа) с дробной заполненностью,
-- поэтому склон гладкий (без ступенек), а под поверхностью сплошной песок до основания.
local CELL = 4
local function level1(terrain: Terrain, water: boolean?)
	local L = cfg.Level1
	local x0, y0, z0 = -cfg.X - 2, cfg.Top[2] - L.Thickness - 2, cfg.ZNorth - L.Dry -- кратно 4
	local nx, ny, nz = (2 * cfg.X + 4) // CELL, (4 - y0) // CELL, (L.ZEnd - z0) // CELL
	local materials, occupancy = {}, {}
	for xi = 1, nx do
		materials[xi], occupancy[xi] = {}, {}
		for yi = 1, ny do
			materials[xi][yi], occupancy[xi][yi] = {}, {}
		end
	end
	for zi = 1, nz do
		local top = Cave.beachTop(cfg, z0 + (zi - 0.5) * CELL)
		for yi = 1, ny do
			local occ = Cave.occupancy(top, y0 + (yi - 1) * CELL, CELL)
			local cellY = y0 + (yi - 1) * CELL
			local wet = if water ~= false and occ == 0 then math.clamp((cfg.WaterTop - cellY) / CELL, 0, 1) else 0 -- вода над песком до WaterTop
			local material = if occ > 0 then Enum.Material.Sand elseif wet > 0 then Enum.Material.Water else Enum.Material.Air
			for xi = 1, nx do
				materials[xi][yi][zi] = material
				occupancy[xi][yi][zi] = if occ > 0 then occ else wet
			end
		end
	end
	terrain:WriteVoxels(Region3.new(Vector3.new(x0, y0, z0), Vector3.new(x0 + nx * CELL, y0 + ny * CELL, z0 + nz * CELL)), CELL, materials, occupancy)
	return nx * ny * nz
end

-- Луч: 4 невидимые стенки вокруг расщелины, на каждой SurfaceGui с градиентом прозрачности (светлее у поверхности).
-- Папка Workspace.SunBeam пересоздаётся.
local function beam()
	local old = workspace:FindFirstChild("SunBeam")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "SunBeam"
	local b, col = Cave.beam(cfg), cfg.Beam.Color
	local h, cx, cy, cz = b.y1 - b.y0, (b.x0 + b.x1) / 2, (b.y0 + b.y1) / 2, (b.z0 + b.z1) / 2
	local planes = { -- { size x, z, позиция, поворот }
		{ b.x1 - b.x0, Vector3.new(cx, cy, b.z0), 0 },
		{ b.x1 - b.x0, Vector3.new(cx, cy, b.z1), 0 },
		{ b.z1 - b.z0, Vector3.new(b.x0, cy, cz), 90 },
		{ b.z1 - b.z0, Vector3.new(b.x1, cy, cz), 90 },
	}
	for i, pl in planes do
		local p = Instance.new("Part")
		p.Name = "Wall" .. i
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Transparency = 1
		p.Size = Vector3.new(pl[1], h, 0.2)
		p.CFrame = CFrame.new(pl[2]) * CFrame.Angles(0, math.rad(pl[3]), 0)
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local gui = Instance.new("SurfaceGui")
			gui.Face, gui.LightInfluence, gui.Brightness = face, 0, 3
			gui.SizingMode, gui.CanvasSize = Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(64, 256) -- без огромной текстуры: градиент одномерный
			gui.Parent = p
			local fr = Instance.new("Frame")
			fr.Size = UDim2.fromScale(1, 1)
			fr.BorderSizePixel = 0
			fr.BackgroundColor3 = Color3.fromRGB(col[1], col[2], col[3])
			fr.Parent = gui
			local g = Instance.new("UIGradient")
			g.Rotation = 90
			g.Transparency = NumberSequence.new(b.from, b.to)
			g.Parent = fr
		end
		p.Parent = folder
	end
	folder.Parent = workspace
	return #folder:GetChildren()
end

return { terrain = terrainFill, beam = beam, level1 = level1 }
