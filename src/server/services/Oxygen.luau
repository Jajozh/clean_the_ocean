-- Кислород игрока: сервер считает (клиенту не верим), клиенты видят атрибуты игрока O2 (секунд) и O2Max.
-- Под водой запас тает, над водой пополняется; на нуле игрока выносит к его базе и Events.OutOfAir сообщает Trash, чтобы отнять часть мусора.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Oxygen = require(Shared.Oxygen)
local cfg = require(Shared.Oxygen.Config)
local SURFACE_Y = require(Shared.Config.Loot).SurfaceY
local Actions = require(script.Parent.Parent.Actions)
local Events = require(script.Parent.Parent.Events)

local M = {}

local values: { [Player]: number } = {}

local function publish(player: Player)
	player:SetAttribute("O2", math.floor(values[player] * 10 + 0.5) / 10)
	player:SetAttribute("O2Max", Oxygen.max(cfg))
end

-- Куда выносит: спавн своей базы, а если баз не хватило, первый спавн острова.
local function shore(player: Player): BasePart?
	if player.RespawnLocation then
		return player.RespawnLocation
	end
	local island = workspace:FindFirstChild("Island")
	local spawns = island and island:FindFirstChild("Spawns")
	return spawns and spawns:FindFirstChildWhichIsA("BasePart") or nil
end

local function surface(player: Player, root: BasePart)
	local spawn = shore(player)
	if spawn then
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = spawn.CFrame + Vector3.new(0, 5, 0)
	end
	Events.OutOfAir:Fire(player)
end

local function step(dt: number)
	for player, value in values do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 then
			local under = Oxygen.isUnderwater(SURFACE_Y, root.Position.Y + cfg.HeadOffset)
			values[player] = Oxygen.step(cfg, value, dt, under)
			if under and Oxygen.depleted(values[player]) then
				surface(player, root)
			end
			publish(player)
		end
	end
end

function M.Init()
	Actions.debug("setO2", function(player: Player, n) -- только в Studio: задать запас кислорода (секунды) для проверки
		local v = Actions.num(n)
		if v and values[player] then
			values[player] = math.clamp(v, 0, Oxygen.max(cfg))
			publish(player)
		end
	end)
end

function M.Start()
	local function onPlayer(player: Player)
		values[player] = Oxygen.max(cfg)
		publish(player)
		player.CharacterAdded:Connect(function()
			values[player] = Oxygen.max(cfg)
			publish(player)
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		values[p] = nil
	end)
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(cfg.Tick)
			local now = os.clock()
			step(now - last)
			last = now
		end
	end)
end

return M
