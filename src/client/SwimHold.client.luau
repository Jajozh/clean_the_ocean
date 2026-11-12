-- Выталкивание воды Roblox: стоящий в воде персонаж медленно всплывает. Без управления гасим вертикальную скорость.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer

RunService.Heartbeat:Connect(function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (hum and root) or hum:GetState() ~= Enum.HumanoidStateType.Swimming then
		return
	end
	if hum.MoveDirection.Magnitude < 0.01 and not UserInputService:IsKeyDown(Enum.KeyCode.Space) then
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(v.X, 0, v.Z)
	end
end)
