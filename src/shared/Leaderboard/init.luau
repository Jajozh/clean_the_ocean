-- Топ игроков сервера без Roblox API: список { name, coins } → первые n по убыванию монет (при равных по имени).
local Leaderboard = {}

function Leaderboard.top(players: { { name: string, coins: any } }, n: number)
	local rows = {}
	for _, p in players do
		table.insert(rows, { name = p.name, coins = if typeof(p.coins) == "number" and p.coins == p.coins then p.coins else 0 })
	end
	table.sort(rows, function(a, b)
		if a.coins ~= b.coins then
			return a.coins > b.coins
		end
		return a.name < b.name
	end)
	local out = {}
	for i = 1, math.min(n, #rows) do
		out[i] = rows[i]
	end
	return out
end

return Leaderboard
