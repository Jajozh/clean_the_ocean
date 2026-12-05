-- Топ игроков сервера по монетам: порядок, ничьи, пустые значения.
local harness = require("./harness")
local Leaderboard = require("../src/shared/Leaderboard")

local test = harness.test

test("leaderboard: the richest first, at most n rows", function()
	local top = Leaderboard.top({ { name = "a", coins = 5 }, { name = "b", coins = 500 }, { name = "c", coins = 50 }, { name = "d", coins = 7 } }, 3)
	assert(#top == 3 and top[1].name == "b" and top[2].name == "c" and top[3].name == "d")
end)

test("leaderboard: a tie keeps the name order, so the list does not jump around", function()
	local top = Leaderboard.top({ { name = "z", coins = 10 }, { name = "a", coins = 10 }, { name = "m", coins = 10 } }, 5)
	assert(top[1].name == "a" and top[2].name == "m" and top[3].name == "z")
end)

test("leaderboard: missing or junk coins count as zero and the input is not changed", function()
	local input = { { name = "a" }, { name = "b", coins = "много" }, { name = "c", coins = 3 } }
	local top = Leaderboard.top(input, 5)
	assert(top[1].name == "c" and top[2].coins == 0 and top[3].coins == 0)
	assert(input[1].name == "a" and input[3].name == "c")
	assert(#Leaderboard.top({}, 5) == 0)
end)

return true
