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

-- Луч: полупрозрачные неоновые коробки без коллизий в папке Workspace.SunBeam (пересоздаётся).
local function beam()
	local old = workspace:FindFirstChild("SunBeam")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "SunBeam"
	local col = cfg.Beam.Color
	for i, s in Cave.beam(cfg) do
		local p = Instance.new("Part")
		p.Name = "Seg" .. i
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromRGB(col[1], col[2], col[3])
		p.Transparency = s.transparency
		p.Size = Vector3.new(s.x1 - s.x0, s.y1 - s.y0, s.z1 - s.z0)
		p.CFrame = CFrame.new((s.x0 + s.x1) / 2, (s.y0 + s.y1) / 2, (s.z0 + s.z1) / 2)
		p.Parent = folder
	end
	folder.Parent = workspace
	return #folder:GetChildren()
end

return { terrain = terrainFill, beam = beam }
