-- Южная граница плавания (Config/Reef): острые скалы-шпили перед задним бортом ямы и невидимая стена вдоль линии буйков.
-- Строит сервер при запуске (в плейсе этого нет: у коллеги после пулла появится само). Буйки и сеть рисует клиент (ReefNet).
local Workspace = game:GetService("Workspace")

local cfg = require("./Config/Reef")

local M = {}

local function groundY(x: number, z: number): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true
	local hit = Workspace:Raycast(Vector3.new(x, 20, z), Vector3.new(0, -400, 0), params)
	return hit and hit.Position.Y
end

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.CastShadow = false
	p.Parent = parent
	return p
end

-- Острая четырёхгранная пирамида: основание w×w с центром в cf (низ), высота h. Из четырёх CornerWedgePart: у него вершина
-- над углом (+X, -Z), поэтому каждый ставится в свою четверть так, чтобы этот угол пришёлся на ось пирамиды.
local function pyramid(parent: Instance, cf: CFrame, w: number, h: number, color: Color3, material: Enum.Material)
	local a = w / 2
	for k = 0, 3 do
		local p = Instance.new("CornerWedgePart")
		p.Anchored = true
		p.Size = Vector3.new(a, h, a)
		p.CFrame = cf * CFrame.Angles(0, k * math.pi / 2, 0) * CFrame.new(-a / 2, h / 2, a / 2)
		p.Color = color
		p.Material = material
		p.CastShadow = false
		p.Parent = parent
	end
end

-- Один шпиль: квадратные сегменты, каждый уже и повёрнут, с лёгким наклоном всего шпиля; наверху высокая острая пирамида.
-- Иногда сбоку — острый осколок пониже.
local function spire(parent: Instance, rng: Random, x: number, z: number, bottom: number, height: number)
	local s = cfg.Spires
	local model = Instance.new("Model")
	model.Name = "Spire"
	local c = s.Colors[rng:NextInteger(1, #s.Colors)]
	local color = Color3.fromRGB(c[1], c[2], c[3])
	local n = rng:NextInteger(s.Segments[1], s.Segments[2])
	local lean = CFrame.Angles(math.rad(rng:NextNumber(-s.Lean, s.Lean)), 0, math.rad(rng:NextNumber(-s.Lean, s.Lean)))
	local base = CFrame.new(x, bottom, z) * lean
	local w = rng:NextNumber(s.BaseMin, s.BaseMax)
	local tipShare = rng:NextNumber(0.28, 0.4) -- доля высоты на острую верхушку
	-- доли высоты сегментов: нижние выше
	local weights, total = {}, 0
	for i = 1, n do
		weights[i] = 1 + (n - i) * 0.4 + rng:NextNumber() * 0.4
		total += weights[i]
	end
	local y, yaw = 0, rng:NextNumber(0, math.pi / 2)
	for i = 1, n do
		local h = height * (1 - tipShare) * weights[i] / total
		yaw += rng:NextNumber(-0.35, 0.35)
		part(model, Vector3.new(w, h + 0.6, w), base * CFrame.new(0, y + h / 2, 0) * CFrame.Angles(0, yaw, 0), color, s.Material)
		-- уступ: на верх сегмента ложится срезанный край следующего (как сколы на фото)
		if i < n and rng:NextNumber() < 0.4 then
			local side = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
			local sw = w * rng:NextNumber(0.3, 0.45)
			local sh = h * rng:NextNumber(0.5, 0.9)
			pyramid(model, base * CFrame.new(0, y + h * 0.15, 0) * side * CFrame.new(w * 0.42, 0, 0), sw, sh, color, s.Material)
		end
		y += h
		w *= rng:NextNumber(s.Taper[1], s.Taper[2])
	end
	pyramid(model, base * CFrame.new(0, y - 0.3, 0) * CFrame.Angles(0, yaw, 0), w * 1.02, height * tipShare, color, s.Material)
	model.Parent = parent
end

function M.build(): Folder
	local old = Workspace:FindFirstChild("Reef")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Reef"
	local rng = Random.new(cfg.Seed)
	local s = cfg.Spires
	for r, row in s.Rows do
		local step = row.step or s.Step
		local x = -s.Half + (if r % 2 == 0 then step / 2 else 0)
		while x <= s.Half do
			local px = x + rng:NextNumber(-s.Jitter, s.Jitter)
			local pz = rng:NextNumber(row.z0, row.z1)
			-- дно: самая низкая точка под основанием (центр, углы и края на половину самой широкой базы) и на 16 студов к яме,
			-- чтобы шпиль на краю борта доставал до дна, а не висел над обрывом
			local r = s.BaseMax / 2
			local g
			for _, d in { { 0, 0 }, { r, 0 }, { -r, 0 }, { 0, r }, { 0, -r }, { r, r }, { -r, r }, { r, -r }, { -r, -r }, { 0, -16 } } do
				local gy = groundY(px + d[1], pz + d[2])
				if gy then
					g = math.min(g or gy, gy)
				end
			end
			if g then
				local bottom = g - s.Sink
				local height = math.min(rng:NextNumber(s.MinHeight, s.MaxHeight), s.TopY - bottom)
				if height > 20 then
					spire(folder, rng, px, pz, bottom, height)
				end
			end
			x += step
		end
	end
	-- невидимая стена по линии буйков: от дна до WallTop
	local L = cfg.Line
	local wall = Instance.new("Part")
	wall.Name = "ReefWall"
	wall.Anchored = true
	wall.Transparency = 1
	wall.CanQuery, wall.CanTouch, wall.CastShadow = false, false, false
	wall.Size = Vector3.new(L.X1 - L.X0, L.WallTop - L.Bottom, L.WallThickness)
	wall.CFrame = CFrame.new((L.X0 + L.X1) / 2, (L.WallTop + L.Bottom) / 2, L.Z)
	wall.Parent = folder
	folder.Parent = Workspace
	return folder
end

return M
