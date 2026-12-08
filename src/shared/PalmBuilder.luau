-- Пальмы острова (Config/Palms): на каждое место ставит модель пальмы из ServerStorage, а пока её нет — заглушку
-- (полупрозрачный столбик высотой с пальму, атрибуты Height и Yaw). Строит Workspace.Scenery.Palms заново при каждом запуске
-- сервера и убирает старые пальмы гор из SceneryBuilder. Требует Roblox API. Детали Anchored, без коллизий, запросов и касаний.
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local cfg = require("./Config/Palms")

local M = {}

local function quiet(p: BasePart)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
end

-- Модель пальмы как Model с точкой опоры в основании ствола (MeshPart оборачивается в Model с той же точкой опоры).
local function template(): Model?
	local src = ServerStorage:FindFirstChild(cfg.Model)
	if not src then
		return nil
	end
	if src:IsA("Model") then
		return src
	end
	if src:IsA("BasePart") then
		local m = Instance.new("Model")
		m.Name = cfg.Model
		local part = src:Clone()
		part.Parent = m
		m.WorldPivot = src:GetPivot()
		return m
	end
	return nil
end

local function modelPalm(tpl: Model, s): Model
	local m = tpl:Clone()
	local _, size = m:GetBoundingBox()
	if size.Y > 0 then
		m:ScaleTo(m:GetScale() * s.h / size.Y)
	end
	m:PivotTo(CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, math.rad(s.yaw), 0))
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			quiet(d)
		end
	end
	return m
end

local function placeholder(s): Part
	local ph = cfg.Placeholder
	local c = ph.color
	local p = Instance.new("Part")
	quiet(p)
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = Color3.fromRGB(c[1], c[2], c[3])
	p.Transparency = ph.transparency
	p.Size = Vector3.new(ph.width, s.h, ph.width)
	p.CFrame = CFrame.new(s.x, s.y + s.h / 2, s.z) * CFrame.Angles(0, math.rad(s.yaw), 0)
	return p
end

function M.build(): Folder
	local scenery = Workspace:FindFirstChild("Scenery")
	if not scenery then
		scenery = Instance.new("Folder")
		scenery.Name = "Scenery"
		scenery.Parent = Workspace
	end
	for _, name in { "Palms", "BeachPalms" } do
		local old = scenery:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "Palms"
	local tpl = template()
	for i, s in cfg.Spots do
		local inst: Instance = if tpl then modelPalm(tpl, s) else placeholder(s)
		inst.Name = ("Palm_%02d"):format(i)
		inst:SetAttribute("Height", s.h)
		inst:SetAttribute("Yaw", s.yaw)
		inst:SetAttribute("At", s.at)
		inst.Parent = folder
	end
	folder:SetAttribute("Placeholders", tpl == nil)
	folder.Parent = scenery
	return folder
end

return M
