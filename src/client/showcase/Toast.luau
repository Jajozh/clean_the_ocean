-- Короткое уведомление сверху по центру (текст приходит с сервера по remote Note): появляется и гаснет через пару секунд.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared").Remotes)

local M = {}

local SHOW_TIME = 2.5

function M.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Toast"
	gui.ResetOnSpawn = false
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 0, 70)
	label.Size = UDim2.fromOffset(320, 44)
	label.BackgroundColor3 = Color3.new(0, 0, 0)
	label.BackgroundTransparency = 1
	label.TextTransparency = 1
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 20
	label.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local shown = 0
	Remotes.get():WaitForChild("Note").OnClientEvent:Connect(function(text: string)
		shown += 1
		local mine = shown
		label.Text = text
		label.BackgroundTransparency, label.TextTransparency = 0.3, 0
		task.delay(SHOW_TIME, function()
			if shown == mine then -- не гасим, если за это время пришло новое уведомление
				TweenService:Create(label, TweenInfo.new(0.4), { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
			end
		end)
	end)
end

return M
