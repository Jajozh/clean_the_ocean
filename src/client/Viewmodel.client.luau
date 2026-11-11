-- Под водой: первое лицо + руки с сеткой перед камерой. Гистерезис ±1 стад вокруг поверхности.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VM = require(Shared.ViewmodelModel)
local SURFACE_Y = require(Shared.Config.Loot).SurfaceY
local player = Players.LocalPlayer

local folder = Instance.new("Folder")
folder.Name = "Viewmodel"
local built = {}
for _, p in VM.parts() do
	local part = Instance.new("Part")
	part.Name = p.name
	part.Size = Vector3.new(table.unpack(p.size))
	part.Color = Color3.new(table.unpack(p.color))
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Parent = folder
	table.insert(built, { part = part, offset = Vector3.new(p.offset.x, p.offset.y, p.offset.z) })
end

local under = false
RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local depth = SURFACE_Y - cam.CFrame.Position.Y
	local now = under
	if depth > 1 then
		now = true
	elseif depth < -1 then
		now = false
	end
	if now ~= under then
		under = now
		player.CameraMode = under and Enum.CameraMode.LockFirstPerson or Enum.CameraMode.Classic
		folder.Parent = under and cam or nil
	end
	if not under then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local speed = root and root.AssemblyLinearVelocity.Magnitude or 0
	local s = VM.sway(speed, os.clock())
	local sway = Vector3.new(s.x, s.y, 0)
	for _, b in built do
		b.part.CFrame = cam.CFrame * CFrame.new(b.offset + sway)
	end
end)
