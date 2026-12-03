-- Находки игрока: инвентарь (вещь + ступень износа) и вещь на подиуме базы. Вещь приходит из коробки (Events.FindMade), на подиум её ставит игрок
-- действием "place" (номер вещи в инвентаре). Клиенты видят атрибуты игрока: Inventory ("compass:3,compass:5") и ShowcaseItem ("compass:3" или "").
-- Подиумы строит ShowcaseBuilder; вращение и меню рисует клиент.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Geo = require(Shared.Geo)
local Inventory = require(Shared.Inventory)
local Quality = require(Shared.Quality)
local Actions = require(script.Parent.Parent.Actions)
local Events = require(script.Parent.Parent.Events)
local ShowcaseBuilder = require(script.Parent.Parent.builders.ShowcaseBuilder)
local RecyclerBuilder = require(script.Parent.Parent.builders.RecyclerBuilder)
local PolisherBuilder = require(script.Parent.Parent.builders.PolisherBuilder)

local M = {}

local PLACE_RADIUS = 14 -- студы: ставить вещь можно только рядом с подиумом
local inventory = {} -- [Player] = список вещей
local placed = {} -- [Player] = вещь на подиуме; пока без сохранения между сессиями

local function publish(player: Player)
	local it = placed[player]
	player:SetAttribute("Inventory", Inventory.encode(inventory[player]))
	player:SetAttribute("ShowcaseItem", if it then Quality.encode(it.name, it.q) else "")
end

local function onFind(player: Player, name: string, q: number)
	if inventory[player] then
		Inventory.add(inventory[player], name, q)
		publish(player)
	end
end

local function place(player: Player, i: number)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local podium = ShowcaseBuilder.podiumFor(player)
	if not (inventory[player] and root and podium) then
		return
	end
	local a, b = root.Position, podium.Position
	if Geo.within({ a.X, a.Y, a.Z }, { b.X, b.Y, b.Z }, PLACE_RADIUS) then
		placed[player] = Inventory.place(inventory[player], placed[player], i)
		publish(player)
	end
end

function M.Init()
	Actions.on("place", place, { "integer:1" })
end

function M.Start()
	task.spawn(function()
		ShowcaseBuilder.build()
		RecyclerBuilder.build()
		PolisherBuilder.build()
	end)
	Events.FindMade:Connect(onFind)
	local function onPlayer(p: Player)
		inventory[p] = {}
		publish(p)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		inventory[p], placed[p] = nil, nil
	end)
end

return M
