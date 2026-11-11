-- Серверная часть личного мусора: список из seed, проверка сбора, мешок в руках.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Loot = require(Shared.Loot)
local Layout = require(Shared.Layout)
local lootCfg = require(Shared.Config.Loot)
local islandCfg = require(Shared.Config.Island)

local swim = Layout.new(islandCfg):swim()

local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage
local function remote(name: string): RemoteEvent
	local r = remotes:FindFirstChild(name) or Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
	return r
end
local collectRemote = remote("Collect")
local bagUpdate = remote("BagUpdate")

local lists = {} -- [Player] = список мусора
local states = {} -- [Player] = {bag, collected}

local function sendBag(player: Player, collectedId: number?)
	bagUpdate:FireClient(player, states[player].bag, lootCfg.BagSize, collectedId)
end

local function onPlayer(player: Player)
	lists[player] = Loot.generate(lootCfg, swim, Loot.seedFor(player.UserId, 1))
	states[player] = { bag = 0, collected = {} }
	player.CharacterAdded:Connect(function()
		sendBag(player, nil)
	end)
end

Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do
	onPlayer(p)
end
Players.PlayerRemoving:Connect(function(p)
	lists[p], states[p] = nil, nil
end)

collectRemote.OnServerEvent:Connect(function(player: Player, id)
	local list, st = lists[player], states[player]
	if not list or type(id) ~= "number" then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local p = root.Position
	local ok = Loot.pickup(lootCfg, list, st, id, { x = p.X, y = p.Y, z = p.Z })
	if ok then
		st.bag += 1
		st.collected[id] = true
		sendBag(player, id)
	else
		sendBag(player, nil) -- клиент вернёт предсказанно скрытую деталь
	end
end)

-- PROTOTYPE: переработка не готова; мешок опустошается рядом с Recycler базы 1.
local RECYCLE_RADIUS = 14
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.5 then
		return
	end
	acc = 0
	local island = workspace:FindFirstChild("Island")
	local base = island and island:FindFirstChild("Bases") and island.Bases:FindFirstChild("Base1")
	local rec = base and (base:FindFirstChild("Recycler_1") or base:FindFirstChild("Recycler"))
	if not rec then
		return
	end
	for player, st in states do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if st.bag > 0 and root and (root.Position - rec.Position).Magnitude <= RECYCLE_RADIUS then
			st.bag = 0
			sendBag(player, nil)
		end
	end
end)
