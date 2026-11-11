-- Локальная завеса глубины: плиты из DepthVeil.layers(). Смотришь вниз сквозь плиты, поэтому глубже = темнее.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DepthVeil = require(Shared.DepthVeil)
local cfg = require(Shared.Config.DepthLight).Veil
local SURFACE_Y = require(Shared.Config.Loot).SurfaceY

local folder = workspace:FindFirstChild("DepthVeil") or Instance.new("Folder")
folder.Name = "DepthVeil"
folder:ClearAllChildren()
local layers = DepthVeil.layers()
local parts = {}
for i, l in layers do
	local p = Instance.new("Part")
	p.Name = "Veil" .. l.depth
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = Color3.new(0, 0, 0)
	p.Transparency = l.transparency
	p.Size = Vector3.new(cfg.Size, 0.05, cfg.Size)
	p.Position = Vector3.new(cfg.CenterX, SURFACE_Y - l.depth, cfg.CenterZ)
	p.Parent = folder
	parts[i] = p
end
folder.Parent = workspace
