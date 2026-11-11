-- Руки с сеткой перед камерой показываются только в первом лице (камера у головы) и под водой. Вид переключает CameraToggle.client.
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

local FIRST_PERSON_DIST = 2 -- камера ближе к голове = первое лицо

RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not cam or not head then
		folder.Parent = nil
		return
	end
	local underwater = SURFACE_Y - cam.CFrame.Position.Y > 0
	local firstPerson = (cam.CFrame.Position - head.Position).Magnitude < FIRST_PERSON_DIST
	if not (underwater and firstPerson) then
		folder.Parent = nil
		return
	end
	folder.Parent = cam
	local root = player.Character:FindFirstChild("HumanoidRootPart")
	local speed = root and root.AssemblyLinearVelocity.Magnitude or 0
	local s = VM.sway(speed, os.clock())
	local sway = Vector3.new(s.x, s.y, 0)
	for _, b in built do
		b.part.CFrame = cam.CFrame * CFrame.new(b.offset + sway)
	end
end)
