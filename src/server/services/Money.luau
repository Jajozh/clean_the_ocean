-- Монеты игрока: начислить, потратить, множитель «×2 монеты» (геймпасс). Профиль и его атрибуты ведёт services/Profile.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local cfg = require(ReplicatedStorage.Shared.Profile.Config)
local Profile = require(script.Parent.Profile)

local M = {}

-- Начислить n монет (целых, больше нуля), не выше потолка профиля.
function M.add(player: Player, n: number): boolean
	local p = Profile.get(player)
	n = math.floor(n)
	if not p or n <= 0 then
		return false
	end
	p.coins = math.min(cfg.MaxCoins, p.coins + n)
	Profile.publish(player)
	return true
end

-- Потратить n монет: false, если не хватает (ничего не меняется).
function M.spend(player: Player, n: number): boolean
	local p = Profile.get(player)
	if not p or n < 0 or p.coins < n then
		return false
	end
	p.coins -= n
	Profile.publish(player)
	return true
end

-- Множитель монет за мешки и витрины: геймпасс «×2 монеты» ставит игроку атрибут Pass_double.
function M.mult(player: Player): number
	return if player:GetAttribute("Pass_double") then 2 else 1
end

return M
