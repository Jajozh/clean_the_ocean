-- Базы игроков: каждому при входе достаётся своя свободная база (атрибут игрока BaseIndex), он всегда появляется у её спавна (RespawnLocation),
-- над базой висит табличка с аватаром и ником. Когда игрок уходит, база освобождается. Машины и подиумы берут базу по BaseIndex.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local BaseAssign = require(Shared.BaseAssign)
local Layout = require(Shared.Layout)
local islandCfg = require(Shared.Config.Island)

local M = {}

local layout = Layout.new(islandCfg)
local owner: { [number]: Player } = {} -- [номер базы] = игрок
local signs: { [number]: Part } = {}

local function island(): Instance?
	return workspace:FindFirstChild("Island")
end

local function makeSign(i: number, player: Player)
	local base = island() and island().Bases:FindFirstChild("Base" .. i)
	local deck = base and base:FindFirstChild("Platform")
	if not deck then
		return
	end
	local pos = layout:signPosition(i)
	local anchor = Instance.new("Part")
	anchor.Name = "OwnerSign"
	anchor.Size = Vector3.one
	anchor.Transparency = 1
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
	anchor.Position = Vector3.new(pos.x, deck.Position.Y - deck.Size.Y / 2 + pos.y, pos.z)

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(180, 64)
	gui.MaxDistance = 350
	gui.AlwaysOnTop = false
	gui.Adornee = anchor
	local face = Instance.new("ImageLabel")
	face.Size = UDim2.fromOffset(56, 56)
	face.Position = UDim2.fromOffset(0, 4)
	face.BackgroundColor3 = Color3.fromRGB(20, 25, 40)
	face.Image = ("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"):format(player.UserId)
	face.Parent = gui
	Instance.new("UICorner", face).CornerRadius = UDim.new(0.5, 0)
	local name = Instance.new("TextLabel")
	name.Position = UDim2.fromOffset(62, 0)
	name.Size = UDim2.new(1, -62, 1, 0)
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.GothamBold
	name.TextScaled = true
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextColor3 = Color3.new(1, 1, 1)
	name.TextStrokeTransparency = 0.3
	name.Text = player.DisplayName
	name.Parent = gui
	gui.Parent = anchor
	anchor.Parent = base
	signs[i] = anchor
end

local function assign(player: Player)
	local taken = {}
	for i in owner do
		taken[i] = true
	end
	local i = BaseAssign.pick(taken, islandCfg.MaxPlayers)
	if not i then
		return -- все базы заняты: игрок появится в общей точке
	end
	owner[i] = player
	player:SetAttribute("BaseIndex", i) -- реплицируется: клиент по нему находит свою базу
	local spawn = island() and island().Spawns:FindFirstChild("Spawn" .. i)
	if spawn then
		player.RespawnLocation = spawn
		if player.Character then -- персонаж мог появиться раньше назначения базы (случайный спавн): переносим на свою
			player.Character:PivotTo(spawn.CFrame + Vector3.new(0, 4, 0))
		end
	end
	makeSign(i, player)
end

local function release(player: Player)
	for i, p in owner do
		if p == player then
			owner[i] = nil
			if signs[i] then
				signs[i]:Destroy()
				signs[i] = nil
			end
		end
	end
end

function M.Start()
	Players.PlayerAdded:Connect(assign)
	for _, p in Players:GetPlayers() do
		assign(p)
	end
	Players.PlayerRemoving:Connect(release)
end

return M
