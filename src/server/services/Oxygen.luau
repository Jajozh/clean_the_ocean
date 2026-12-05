-- Кислород игрока: сервер считает (клиенту не верим), клиенты видят атрибуты игрока O2 (секунд) и O2Max.
-- Под водой запас тает, над водой пополняется; на нуле игрока выносит к его базе и Events.OutOfAir сообщает Trash, чтобы отнять часть мусора.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Oxygen = require(Shared.Oxygen)
local cfg = require(Shared.Oxygen.Config)
local Economy = require(Shared.Economy)
local econ = require(Shared.Economy.Config)
local Upgrades = require(Shared.Upgrades)
local ProfileData = require(Shared.Profile)
local SURFACE_Y = require(Shared.Config.Loot).SurfaceY
local Actions = require(script.Parent.Parent.Actions)
local Events = require(script.Parent.Parent.Events)
local Profile = require(script.Parent.Profile)

local M = {}

local WALK_SPEED = 16 -- скорость на суше; в воде её заменяют ласты
local COLD_NOTE_EVERY = 3 -- секунд между напоминаниями «слишком холодно»

local noteRemote: RemoteEvent
local values: { [Player]: number } = {}
local lastCold: { [Player]: number } = {}
local defaults = Upgrades.stats(econ, ProfileData.default(econ)) -- до загрузки профиля: всё на нулевом уровне

local function publish(player: Player, bonus: number?)
	player:SetAttribute("O2", math.floor(values[player] * 10 + 0.5) / 10)
	player:SetAttribute("O2Max", Oxygen.max(cfg, bonus))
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

-- «Холодная стена»: костюм слабее, чем нужно на этой глубине, дальше не пускает.
local function coldWall(player: Player, root: BasePart, zone: number)
	local boundary = SURFACE_Y - econ.ZoneDepth[zone - 1]
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.new(root.Position.X, boundary + 4, root.Position.Z)
	if os.clock() - (lastCold[player] or -COLD_NOTE_EVERY) >= COLD_NOTE_EVERY then
		lastCold[player] = os.clock()
		noteRemote:FireClient(player, ("Слишком холодно! Нужен костюм ур. %d"):format(econ.Suit.Zones[zone].min))
	end
end

local function step(dt: number)
	for player, value in values do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 then
			local profile = Profile.get(player)
			local stats = if profile then Upgrades.stats(econ, profile) else defaults
			local suit = if profile then profile.suit else 0
			local depth = SURFACE_Y - root.Position.Y
			local zone = Economy.levelOfDepth(econ, depth)
			local under = Oxygen.isUnderwater(SURFACE_Y, root.Position.Y + cfg.HeadOffset)
			local mult = Economy.drainMult(econ, suit, zone)
			if under and not mult then
				coldWall(player, root, zone)
				mult = 1
			end
			-- запас: баллон × (1 + бонус костюма на этой глубине), в долях от стартового запаса cfg.Max
			local bonus = stats.oxygen / cfg.Max * (1 + Economy.suitOxygenBonus(econ, suit, zone)) - 1
			values[player] = Oxygen.step(cfg, value, dt, under, bonus, mult)
			humanoid.WalkSpeed = if under or humanoid:GetState() == Enum.HumanoidStateType.Swimming then stats.speed else WALK_SPEED
			if under and Oxygen.depleted(values[player]) then
				surface(player, root)
			end
			publish(player, bonus)
		end
	end
end

function M.Init(remotes: Folder)
	noteRemote = remotes.Note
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
		values[p], lastCold[p] = nil, nil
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
