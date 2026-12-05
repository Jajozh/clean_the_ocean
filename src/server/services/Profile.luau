-- Профиль игрока на сервере: загрузка при входе, автосохранение раз в AutosaveSeconds, сохранение при выходе и закрытии сервера.
-- Другие сервисы читают и меняют профиль через M.get (и зовут M.publish, если меняли монеты, уровни или костюм), а поля, чьи живые значения хранят они сами
-- (сейчас мешок), отдают через M.provide: значение снимается перед каждым сохранением. Загрузилось: Events.ProfileLoaded(player, profile).
-- Не удалось прочитать запись, или она от более новой игры: сессия идёт с чистым профилем, но сохранение выключено, чтобы не затереть прогресс.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Profile = require(Shared.Profile)
local cfg = require(Shared.Profile.Config)
local econ = require(Shared.Economy.Config)
local Persist = require(script.Parent.Parent.Persist)
local Events = require(script.Parent.Parent.Events)

local M = {}

local profiles: { [Player]: any } = {}
local writable: { [Player]: boolean } = {} -- сохранение разрешено
local lastSaved: { [Player]: string } = {} -- подпись последней записанной версии
local providers: { [string]: (Player) -> any } = {}
local noteRemote: RemoteEvent

-- Подпись содержимого: равные подписи = нечего сохранять. Ключи таблиц идут в порядке сортировки.
local function signature(p): string
	local e = Profile.encode(p)
	local parts = { e.coins, e.suit, e.own, e.inv, table.concat(e.bagz, ","), table.concat(e.shelf, ","), tostring(e.starter), e.luckUntil, table.concat(e.receipts, ",") }
	for _, tbl in { e.up, e.dex, e.tokens } do
		local keys = {}
		for k in tbl do
			table.insert(keys, k)
		end
		table.sort(keys)
		for _, k in keys do
			table.insert(parts, k .. tbl[k])
		end
	end
	return table.concat(parts, "|")
end

function M.get(player: Player)
	return profiles[player]
end

-- Поле профиля name, живое значение которого держит другой сервис.
function M.provide(name: string, fn: (Player) -> any)
	providers[name] = fn
end

-- Клиенты видят атрибуты игрока: Coins, SuitLevel и Up_<улучшение>.
function M.publish(player: Player)
	local p = profiles[player]
	if not p then
		return
	end
	player:SetAttribute("Coins", p.coins)
	player:SetAttribute("SuitLevel", p.suit)
	for id, level in p.up do
		player:SetAttribute("Up_" .. id, level)
	end
end

-- Записать профиль сейчас (force: даже если ничего не менялось). Возвращает, лежит ли актуальная запись в хранилище.
local function save(player: Player, force: boolean?): boolean
	local p = profiles[player]
	if not (p and writable[player]) then
		return false
	end
	for name, fn in providers do
		local ok, value = pcall(fn, player)
		if ok and value ~= nil then
			p[name] = value
		end
	end
	local total = 0
	for _, n in p.bagz do
		total += n
	end
	p.bag = total
	local sig = signature(p)
	if sig == lastSaved[player] and not force then
		return true
	end
	p.seen = os.time()
	if Persist.save(cfg.Store, player.UserId, Profile.encode(p)) then
		lastSaved[player] = sig
		return true
	end
	return false
end

M.saveNow = function(player: Player): boolean
	return save(player, true)
end

local function load(player: Player)
	local ok, raw = Persist.load(cfg.Store, player.UserId)
	if not player.Parent then
		return
	end
	local p, canWrite
	if ok then
		p, canWrite = Profile.sanitize(econ, raw)
	else
		p, canWrite = Profile.default(econ), false
	end
	if not canWrite then
		warn(("[profile] %s: прогресс не загружен, сохранение выключено"):format(player.Name))
		if not RunService:IsStudio() then
			noteRemote:FireClient(player, "Не удалось загрузить прогресс: в этой сессии он не сохранится")
		end
	end
	profiles[player], writable[player] = p, canWrite
	M.publish(player)
	Events.ProfileLoaded:Fire(player, p)
end

function M.Init(remotes: Folder)
	noteRemote = remotes.Note
end

function M.Start()
	local function onPlayer(player: Player)
		task.spawn(load, player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		save(player, true)
		profiles[player], writable[player], lastSaved[player] = nil, nil, nil
	end)
	task.spawn(function()
		while true do
			task.wait(cfg.AutosaveSeconds)
			for _, player in Players:GetPlayers() do
				task.spawn(save, player)
			end
		end
	end)
	game:BindToClose(function()
		local pending = 0
		for player in profiles do
			pending += 1
			task.spawn(function()
				save(player, true)
				pending -= 1
			end)
		end
		local t = os.clock()
		while pending > 0 and os.clock() - t < 25 do
			task.wait(0.2)
		end
	end)
end

return M
