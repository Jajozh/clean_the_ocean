-- Камни и ракушки пляжа (Config/BeachProps): на каждое место ставит модель из ServerStorage с именем m (rock_1..rock_4,
-- seashell_1..seashell_4), подгоняя размер и поворот меша под место; пока модели нет — полупрозрачную заглушку того же размера.
-- Строит Workspace.BeachRocks и Workspace.BeachShells заново при каждом запуске сервера. Требует Roblox API.
-- Камни: Anchored, твёрдые только крупные (solid), с тенью. Ракушки: без коллизий, касаний, запросов и теней.
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local cfg = require("./Config/BeachProps")

local M = {}

-- Модель из ServerStorage как Model (MeshPart оборачивается в Model); nil, если её ещё нет.
local function template(name: string): Model?
	local src = ServerStorage:FindFirstChild(name)
	if not src then
		return nil
	end
	if src:IsA("Model") and src:FindFirstChildWhichIsA("BasePart", true) then
		return src
	end
	if src:IsA("BasePart") then
		local m = Instance.new("Model")
		m.Name = name
		src:Clone().Parent = m
		m.WorldPivot = src:GetPivot()
		return m
	end
	return nil
end

local function spotCFrame(s): CFrame
	return CFrame.new(s.x, s.y, s.z) * CFrame.fromOrientation(math.rad(s.rx), math.rad(s.ry), math.rad(s.rz))
end

local function setup(p: BasePart, solid: boolean, shadow: boolean)
	p.Anchored = true
	p.CanCollide = solid
	p.CanQuery = solid
	p.CanTouch = false
	p.CastShadow = shadow
end

-- Меш модели встаёт ровно в заглушку: размер — по среднему отношению сторон, поворот и центр — как у места.
local function modelProp(tpl: Model, s, shadow: boolean): Model
	local m = tpl:Clone()
	local part = m:FindFirstChildWhichIsA("BasePart", true) :: BasePart
	local k = (s.sx / part.Size.X + s.sy / part.Size.Y + s.sz / part.Size.Z) / 3
	m:ScaleTo(m:GetScale() * k)
	m:PivotTo(spotCFrame(s) * part.CFrame:ToObjectSpace(m:GetPivot()))
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			setup(d, s.solid == true, shadow)
			if d:IsA("MeshPart") then
				d.RenderFidelity = Enum.RenderFidelity.Automatic
				d.CollisionFidelity = Enum.CollisionFidelity.Box
			end
		end
	end
	return m
end

local function placeholder(s, ph): Part
	local p = Instance.new("Part")
	setup(p, s.solid == true, false)
	p.Material = Enum.Material.SmoothPlastic
	p.Color = Color3.fromRGB(ph.color[1], ph.color[2], ph.color[3])
	p.Transparency = ph.transparency
	p.Size = Vector3.new(s.sx, s.sy, s.sz)
	p.CFrame = spotCFrame(s)
	return p
end

local function buildGroup(group): Folder
	local old = Workspace:FindFirstChild(group.Folder)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = group.Folder
	local templates, missing = {}, 0
	for i, s in group.Spots do
		if templates[s.m] == nil then
			templates[s.m] = template(s.m) or false
		end
		local tpl = templates[s.m]
		local inst: Instance
		if tpl then
			inst = modelProp(tpl, s, group.Shadow)
		else
			inst = placeholder(s, group.Placeholder)
			missing += 1
		end
		inst.Name = ("%s_%02d"):format(s.m, i)
		inst:SetAttribute("Model", s.m)
		inst.Parent = folder
	end
	folder:SetAttribute("Placeholders", missing)
	folder.Parent = Workspace
	return folder
end

function M.build(): (Folder, Folder)
	return buildGroup(cfg.Rocks), buildGroup(cfg.Shells)
end

return M
