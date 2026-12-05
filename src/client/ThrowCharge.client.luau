-- Бросок мешка: G зажать, полоска силы растёт до полной за Config/Throw.ChargeTime, отпустить: мешок летит (сервер "drop" с силой 0..1).
-- Бросить можно только полный мешок (сервер при неполном скажет об этом): зажимать начинаем лишь с полным; если мешок пропал во время зажатия, бросок отменяется.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Throw = require(Shared.Throw)
local cfg = require(Shared.Config.Throw)
local Loot = require(Shared.Loot)
local lootCfg = require(Shared.Config.Loot)
local act = require(Shared.Remotes).get():WaitForChild("Act")
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "ThrowCharge"
gui.ResetOnSpawn = false
gui.Enabled = false
local back = Instance.new("Frame")
back.AnchorPoint = Vector2.new(0.5, 1)
back.Position = UDim2.new(0.5, 0, 1, -140)
back.Size = UDim2.fromOffset(240, 18)
back.BackgroundColor3 = Color3.fromRGB(20, 25, 40)
back.BackgroundTransparency = 0.3
back.BorderSizePixel = 0
back.Parent = gui
Instance.new("UICorner", back).CornerRadius = UDim.new(0, 9)
local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(0, 1)
fill.BorderSizePixel = 0
fill.Parent = back
Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 9)
gui.Parent = player:WaitForChild("PlayerGui")

local startedAt: number? = nil
local conn: RBXScriptConnection? = nil

local function stop()
	startedAt = nil
	gui.Enabled = false
	if conn then
		conn:Disconnect()
		conn = nil
	end
end

local function begin()
	if startedAt or not Loot.canThrow(player:GetAttribute("BagCount") or 0, player:GetAttribute("BagSize") or lootCfg.BagSize) then
		return
	end
	startedAt = os.clock()
	gui.Enabled = true
	conn = RunService.RenderStepped:Connect(function()
		if (player:GetAttribute("BagCount") or 0) <= 0 then
			stop()
			return
		end
		local power = Throw.power(cfg, os.clock() - (startedAt :: number))
		fill.Size = UDim2.fromScale(power, 1)
		fill.BackgroundColor3 = Color3.fromRGB(80, 200, 120):Lerp(Color3.fromRGB(240, 90, 60), power)
	end)
end

local function release()
	if not startedAt then
		return
	end
	local power = Throw.power(cfg, os.clock() - startedAt)
	stop()
	act:FireServer("drop", power)
end

ContextActionService:BindAction("ThrowBag", function(_, state)
	if state == Enum.UserInputState.Begin then
		begin()
	elseif state == Enum.UserInputState.End then
		release()
	end
	return Enum.ContextActionResult.Pass
end, true, Enum.KeyCode.G) -- true: на телефоне рисуется кнопка, удержание заряжает бросок
ContextActionService:SetTitle("ThrowBag", "БРОСОК")
ContextActionService:SetPosition("ThrowBag", UDim2.new(1, -190, 1, -250))
