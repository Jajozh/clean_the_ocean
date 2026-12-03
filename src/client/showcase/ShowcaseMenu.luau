-- Меню подиума: по подсказке «Поставить» у подиума показывает вещи из инвентаря (атрибут игрока Inventory), выбранная ставится на подиум (Act "place").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local cfg = require(Shared.Config.Showcase)
local Inventory = require(Shared.Inventory)
local Remotes = require(Shared.Remotes)
local Showcase = require(Shared.Showcase)
local ownBase = require(script.Parent.Parent.OwnBase)

local M = {}

local function label(parent: Instance, text: string, size: UDim2, order: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Size = size
	l.LayoutOrder = order
	l.BackgroundTransparency = 1
	l.TextColor3 = Color3.new(1, 1, 1)
	l.Font = Enum.Font.GothamBold
	l.TextSize = 18
	l.Text = text
	l.Parent = parent
	return l
end

function M.start()
	local player = Players.LocalPlayer
	local act = Remotes.get():WaitForChild("Act")

	local gui = Instance.new("ScreenGui")
	gui.Name = "ShowcaseMenu"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromOffset(320, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.BackgroundColor3 = Color3.fromRGB(20, 30, 45)
	frame.Parent = gui
	Instance.new("UICorner").Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10), UDim.new(0, 10), UDim.new(0, 10)
	pad.Parent = frame
	gui.Parent = player:WaitForChild("PlayerGui")

	local function rebuild()
		for _, c in frame:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		label(frame, "Что поставить на подиум?", UDim2.new(1, 0, 0, 28), 0)
		local items = Inventory.decode(player:GetAttribute("Inventory") or "")
		if #items == 0 then
			label(frame, "Пока ничего нет. Бросьте мешок в машину переработки.", UDim2.new(1, 0, 0, 44), 1).TextWrapped = true
		end
		for i, it in items do
			local b = Instance.new("TextButton")
			b.LayoutOrder = i
			b.Size = UDim2.new(1, 0, 0, 36)
			b.BackgroundColor3 = Color3.fromRGB(45, 90, 140)
			b.TextColor3 = Color3.new(1, 1, 1)
			b.Font = Enum.Font.GothamBold
			b.TextSize = 18
			b.Text = Showcase.label(cfg, it)
			b.Parent = frame
			b.Activated:Connect(function()
				act:FireServer("place", i)
				gui.Enabled = false
			end)
		end
		local close = Instance.new("TextButton")
		close.LayoutOrder = 1000
		close.Size = UDim2.new(1, 0, 0, 32)
		close.BackgroundColor3 = Color3.fromRGB(90, 40, 40)
		close.TextColor3 = Color3.new(1, 1, 1)
		close.Font = Enum.Font.Gotham
		close.TextSize = 16
		close.Text = "Закрыть"
		close.Parent = frame
		close.Activated:Connect(function()
			gui.Enabled = false
		end)
	end
	player:GetAttributeChangedSignal("Inventory"):Connect(function()
		if gui.Enabled then
			rebuild()
		end
	end)

	-- подсказку «Поставить» добавляет сервер, когда построит подиум
	task.spawn(function()
		local slot = workspace:WaitForChild("Island"):WaitForChild("Bases"):WaitForChild("Base" .. ownBase(player)):WaitForChild("Showcase1")
		local prompt = slot:WaitForChild("Podium", 60) and slot.Podium:WaitForChild("ProximityPrompt", 60)
		if prompt then
			prompt.Triggered:Connect(function()
				rebuild()
				gui.Enabled = true
			end)
		end
	end)
end

return M
