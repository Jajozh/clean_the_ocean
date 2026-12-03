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
	p.Size = Vector3.new(cfg.X1 - cfg.X0, 0.05, cfg.Z1 - cfg.Z0)
	p.Position = Vector3.new((cfg.X0 + cfg.X1) / 2, SURFACE_Y - l.depth, (cfg.Z0 + cfg.Z1) / 2)
	p.Parent = folder
	parts[i] = p
end
folder.Parent = workspace
