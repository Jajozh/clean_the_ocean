-- Полировка вещи из рюкзака у машины своей базы (действие "polish", номер вещи). Шанс, цену и правила считает чистый Shared/Polish.
-- Результат применяется сразу (выход посреди полировки ничего не теряет), а клиент 3 секунды крутит анимацию машины и только потом показывает итог (уведомление Note).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local econ = require(Shared.Economy.Config)
local Fmt = require(Shared.Fmt)
local Geo = require(Shared.Geo)
local Polish = require(Shared.Polish)
local Monetize = require(Shared.Monetize)
local Actions = require(script.Parent.Parent.Actions)
local Events = require(script.Parent.Parent.Events)
local PolisherBuilder = require(script.Parent.Parent.builders.PolisherBuilder)
local Profile = require(script.Parent.Profile)
local Money = require(script.Parent.Money)

local M = {}

local RADIUS = 18 -- студы до своей машины
local SECONDS = 3 -- длительность анимации
local rng = Random.new()
local noteRemote: RemoteEvent
local busyUntil: { [Player]: number } = {}

local function near(player: Player): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local machine = PolisherBuilder.machineFor(player)
	if not (root and machine) then
		return false
	end
	local a, b = root.Position, machine.Position
	return Geo.within({ a.X, a.Y, a.Z }, { b.X, b.Y, b.Z }, RADIUS)
end

local function polish(player: Player, index: number, sure: boolean?)
	local p = Profile.get(player)
	local item = p and p.inv[index]
	if not item or os.clock() < (busyUntil[player] or 0) then
		return
	end
	if not near(player) then
		noteRemote:FireClient(player, "Подойди к своей полировочной машине")
		return
	end
	local view = Polish.preview(econ, item)
	local kind = Monetize.sureKind(item.r)
	if sure and p.tokens[kind] <= 0 then
		noteRemote:FireClient(player, "Нет жетонов верной полировки для этой вещи")
		return
	end
	if not view.can then
		noteRemote:FireClient(player, "Эту вещь больше не полировать")
		return
	end
	if not Money.spend(player, view.cost) then
		noteRemote:FireClient(player, ("Не хватает монет: нужно %s"):format(Fmt.commas(view.cost)))
		return
	end
	busyUntil[player] = os.clock() + SECONDS
	if sure then
		p.tokens[kind] -= 1
		player:SetAttribute("Tokens", ("%d,%d,%d"):format(p.tokens.sure1, p.tokens.sure2, p.tokens.sure3))
	end
	local after = Polish.apply(econ, item, if sure then 0 else rng:NextNumber()) -- верная полировка: бросок 0 всегда меньше шанса
	p.inv[index] = { k = item.k, r = item.r, q = after.q, tries = after.tries, ups = after.ups, streak = after.streak }
	player:SetAttribute("PolishDone", workspace:GetServerTimeNow() + SECONDS) -- окно ждёт этого момента, потом показывает итог
	Events.StatsChanged:Fire(player) -- Shelf обновит рюкзак и доход
	task.delay(SECONDS, function()
		if player.Parent then
			noteRemote:FireClient(player, if after.q < item.q then ("Получилось! Теперь: %s"):format(econ.Quality.Names[after.q]) else "Не получилось… +5% к следующей попытке")
		end
	end)
end

function M.Init(remotes: Folder)
	noteRemote = remotes.Note
	Actions.on("polish", polish, { "integer:1", "boolean?" })
end

function M.Start()
	Players.PlayerRemoving:Connect(function(p)
		busyUntil[p] = nil
	end)
end

return M
