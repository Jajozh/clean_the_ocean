-- Покупка улучшений и костюма: действие "buy" (id вещи). Цену и уровень проверяет чистый Shared/Upgrades, здесь только кошелёк игрока и уведомление.
-- Уровни живут в профиле (Profile); после покупки Events.StatsChanged: вместимость мешка, кислород, скорость и подбор пересчитываются на лету.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local econ = require(Shared.Economy.Config)
local Logic = require(Shared.Upgrades)
local Fmt = require(Shared.Fmt)
local Actions = require(script.Parent.Parent.Actions)
local Events = require(script.Parent.Parent.Events)
local Profile = require(script.Parent.Profile)

local M = {}

local noteRemote: RemoteEvent

local function buy(player: Player, id: string)
	local p = Profile.get(player)
	if not p then
		return
	end
	local ok, result = Logic.buy(econ, p, id)
	if ok then
		local level = if id == "suit" then p.suit else p.up[id]
		noteRemote:FireClient(player, ("%s: уровень %d"):format(Logic.NAMES[id], level))
		Profile.publish(player)
		Events.StatsChanged:Fire(player)
	elseif result == "coins" then
		noteRemote:FireClient(player, ("Не хватает монет: нужно %s"):format(Fmt.commas(Logic.nextCost(econ, p, id))))
	elseif result == "max" then
		noteRemote:FireClient(player, "Это улучшение уже на максимуме")
	end
end

function M.Init(remotes: Folder)
	noteRemote = remotes.Note
	Actions.on("buy", buy, { "string" })
end

return M
