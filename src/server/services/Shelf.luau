-- Вещи и витрины игрока: рюкзак (профиль.inv), подиумы базы, кассы с лимитом, покупка витрин и этажей, продажа лишнего.
-- Клиенты видят атрибуты игрока: Inventory (строки Items через «;»), Shelf (вещи на витринах через «,»), Own (куплено витрин), Income (монет в минуту), Dex (коллекция «ключ:качество,…»).
-- Подсказки на подиуме и кнопке разбирает ProximityPromptService: покупка очередной витрины и «Забрать» здесь, окно рюкзака открывает клиент.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local econ = require(Shared.Economy.Config)
local Items = require(Shared.Items)
local Collection = require(Shared.Collection)
local Geo = require(Shared.Geo)
local ShelfLogic = require(Shared.Shelf)
local ProfileData = require(Shared.Profile)
local Actions = require(script.Parent.Parent.Actions)
local Events = require(script.Parent.Parent.Events)
local ShowcaseBuilder = require(script.Parent.Parent.builders.ShowcaseBuilder)
local FloorBuilder = require(script.Parent.Parent.builders.FloorBuilder)
local RecyclerBuilder = require(script.Parent.Parent.builders.RecyclerBuilder)
local PolisherBuilder = require(script.Parent.Parent.builders.PolisherBuilder)
local HubPrompts = require(script.Parent.Parent.builders.HubPrompts)
local ShelfVisuals = require(script.Parent.Parent.builders.ShelfVisuals)
local Profile = require(script.Parent.Profile)
local Money = require(script.Parent.Money)

local M = {}

local PLACE_RADIUS = 14 -- студы: вещь ставят и снимают только рядом с подиумом
local TICK = 1 -- секунд между шагами дохода
local PROTECTED_FROM = 4 -- «Продать всё» не трогает Epic и выше
local MAX_SLOTS = econ.Showcases.Count * econ.Floors.Max

local noteRemote: RemoteEvent
local openRemote: RemoteEvent
local shown: { [Player]: { [number]: string } } = {} -- что стоит на подиумах: строки записей, чтобы не пересоздавать модель без нужды

-- Множитель дохода витрин: геймпасс «×2 монеты» и прибавка за собранные редкости коллекции.
local function incomeMult(player: Player): number
	local p = Profile.get(player)
	return Money.mult(player) * (1 + (if p then Collection.bonus(econ, p.dex) else 0))
end

local function capMult(player: Player): number
	return if player:GetAttribute("Pass_night") then 3 else 1 -- «Ночная смена»: касса на 6 часов вместо 2
end

local function note(player: Player, text: string)
	noteRemote:FireClient(player, text)
end

local function publish(player: Player)
	local p = Profile.get(player)
	if not p then
		return
	end
	local dex = {}
	for key, q in p.dex do
		table.insert(dex, key .. ":" .. q)
	end
	local shelf = {}
	for i, slot in p.shelf do
		shelf[i] = if slot.item then Items.encode(slot.item) else ""
	end
	player:SetAttribute("Shelf", table.concat(shelf, ",")) -- вещи на витринах по порядку, пустое место = пустая строка
	player:SetAttribute("Inventory", Items.encodeList(p.inv))
	player:SetAttribute("Own", p.own)
	player:SetAttribute("Income", ShelfLogic.totalIncome(econ, p.shelf, incomeMult(player)))
	player:SetAttribute("Dex", table.concat(dex, ","))
	Profile.publish(player)
end

-- Состояние витрины k для надписей.
local function view(player: Player, p, k: number)
	if k <= p.own then
		local slot = p.shelf[k]
		local income = if slot.item then Items.income(econ, slot.item) else 0
		return {
			state = "owned",
			item = slot.item,
			income = income * incomeMult(player),
			cash = slot.cash,
			cap = Economy.cashCap(econ, income) * capMult(player),
		}
	elseif k == p.own + 1 then
		return { state = "buyable", price = Economy.showcasePrice(econ, k) }
	end
	return { state = "locked", price = Economy.showcasePrice(econ, k) }
end

local function refresh(player: Player, k: number)
	local p = Profile.get(player)
	if not p then
		return
	end
	local v = view(player, p, k)
	local podium, button = ShowcaseBuilder.podium(player, k), ShowcaseBuilder.button(player, k)
	if podium then
		ShelfVisuals.podium(podium, v)
		local code = if v.item then Items.encode(v.item) else ""
		shown[player] = shown[player] or {}
		if shown[player][k] ~= code then
			shown[player][k] = code
			ShelfVisuals.setItem(podium, v.item)
		end
	end
	if button then
		ShelfVisuals.button(button, v)
	end
end

local function refreshAll(player: Player)
	for k = 1, MAX_SLOTS do
		refresh(player, k)
	end
end

-- Этаж открывается, когда куплены все витрины предыдущего.
local function ensureFloors(player: Player)
	local p = Profile.get(player)
	for floor = 2, econ.Floors.Max do
		if p and p.own >= econ.Showcases.Count * (floor - 1) then
			FloorBuilder.ensure(player, floor)
		end
	end
end

local function near(player: Player, k: number): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local podium = ShowcaseBuilder.podium(player, k)
	if not (root and podium) then
		return false
	end
	local a, b = root.Position, podium.Position
	return Geo.within({ a.X, a.Y, a.Z }, { b.X, b.Y, b.Z }, PLACE_RADIUS)
end

local function changed(player: Player, k: number?)
	publish(player)
	if k then
		refresh(player, k)
	end
end

local function place(player: Player, k: number, i: number)
	local p = Profile.get(player)
	if p and k <= p.own and near(player, k) and ShelfLogic.place(p, k, i) then
		changed(player, k)
	end
end

local function take(player: Player, k: number)
	local p = Profile.get(player)
	if p and k <= p.own and near(player, k) and ShelfLogic.take(p, k) then
		changed(player, k)
	end
end

local function sell(player: Player, i: number)
	local p = Profile.get(player)
	local pay = p and ShelfLogic.sell(econ, p, i)
	if pay then
		note(player, ("Продано за %d монет"):format(pay))
		changed(player)
	end
end

-- «Продать всё»: всё из рюкзака редкостью ниже Epic.
local function sellAll(player: Player)
	local p = Profile.get(player)
	if not p then
		return
	end
	local total = 0
	for i = #p.inv, 1, -1 do
		if p.inv[i].r < PROTECTED_FROM then
			total += ShelfLogic.sell(econ, p, i) or 0
		end
	end
	if total > 0 then
		note(player, ("Продано за %d монет"):format(total))
		changed(player)
	end
end

local function buy(player: Player)
	local p = Profile.get(player)
	if not p then
		return
	end
	local ok, price = ShelfLogic.buy(econ, p)
	if ok then
		note(player, ("Витрина %d куплена за %d"):format(p.own, price))
		ensureFloors(player)
		changed(player)
		refreshAll(player)
	else
		note(player, if price then ("Не хватает монет: нужно %d"):format(price) else "Все витрины куплены")
	end
end

local function collect(player: Player, k: number)
	local p = Profile.get(player)
	if p and k <= p.own then
		local pay = ShelfLogic.collect(p, k)
		if pay > 0 then
			note(player, ("+%d монет с витрины"):format(pay))
			changed(player, k)
		end
	end
end

-- Подсказки на подиумах: покупка обрабатывается здесь, «Поставить» — окно клиента. Касса берётся наступанием на кнопку (ShowcaseBuilder.onStep).
local function onPrompt(prompt: ProximityPrompt, player: Player)
	local part = prompt.Parent
	local k = part and part:GetAttribute("Slot")
	if not (k and part:GetAttribute("BaseIndex") == player:GetAttribute("BaseIndex")) then
		return
	end
	local p = Profile.get(player)
	if not p then
		return
	end
	if k == p.own + 1 then
		buy(player)
	end
end

local function onFind(player: Player, rec)
	local p = Profile.get(player)
	if not p then
		return
	end
	if #p.inv < Items.MAX_LIST then
		table.insert(p.inv, rec)
	end
	p.dex[rec.k] = math.min(p.dex[rec.k] or 5, rec.q) -- лучшее качество, когда-либо выпавшее
	changed(player)
end

local function step(dt: number)
	for _, player in Players:GetPlayers() do
		local p = Profile.get(player)
		if p then
			ShelfLogic.tick(econ, p.shelf, dt, incomeMult(player), capMult(player))
			if player:GetAttribute("Pass_auto") then -- «Авто-касса»: монеты зачисляются сами
				ShelfLogic.collectAll(p)
				Profile.publish(player)
			end
			for k = 1, p.own do
				local button = ShowcaseBuilder.button(player, k)
				if button and p.shelf[k].item then
					ShelfVisuals.button(button, view(player, p, k))
				end
			end
		end
	end
end

local function onLoaded(player: Player, p)
	ShelfLogic.offline(econ, p.shelf, ProfileData.minutesAway(p, os.time()), 1)
	ensureFloors(player)
	publish(player)
	refreshAll(player)
end

function M.Init(remotes: Folder)
	noteRemote = remotes.Note
	openRemote = remotes.Open
	Actions.on("place", place, { "integer:1", "integer:1" })
	Actions.on("take", take, { "integer:1" })
	Actions.on("sell", sell, { "integer:1" })
	Actions.on("sellAll", sellAll)
	Actions.debug("giveItem", function(player: Player, key, q) -- только в Studio: выдать вещь для проверки
		local p = Profile.get(player)
		if p and typeof(key) == "string" and Items.get(key) and typeof(q) == "number" then
			onFind(player, Items.new(key, math.clamp(math.floor(q), 1, 5)))
		end
	end)
	Actions.debug("buyShowcase", buy) -- только в Studio: то же, что подсказка «Купить» у подиума
	Actions.debug("giveCoins", function(player: Player, n)
		local v = Actions.num(n)
		if v then
			Money.add(player, v)
		end
	end)
end

function M.Start()
	task.spawn(function()
		ShowcaseBuilder.build()
		RecyclerBuilder.build()
		PolisherBuilder.build()
		HubPrompts.build(openRemote)
	end)
	ProximityPromptService.PromptTriggered:Connect(onPrompt)
	ShowcaseBuilder.onStep = function(player: Player, k: number, baseIndex: number)
		if baseIndex == player:GetAttribute("BaseIndex") then
			collect(player, k)
		end
	end
	Events.FindMade:Connect(onFind)
	Events.ProfileLoaded:Connect(onLoaded)
	Events.StatsChanged:Connect(function(player)
		changed(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		shown[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(TICK)
			step(TICK)
		end
	end)
end

return M
