-- Ступени износа редкой находки (Q1 идеал .. Q5 ломаный): выбор по броску и «лучшая из найденных». Без Roblox API.
local harness = require("./harness")
local Quality = require("../src/shared/Quality")

local test = harness.test
local W = { 1, 2, 3, 3, 3 }

test("quality: pick returns 1..5 and walks the tiers in order as the roll grows", function()
	local prev = 1
	for i = 0, 999 do
		local q = Quality.pick(W, i / 1000)
		assert(q >= prev and q <= 5, "roll " .. i / 1000)
		prev = q
	end
	assert(Quality.pick(W, 0) == 1 and Quality.pick(W, 0.9999) == 5)
end)

test("quality: distribution follows the weights (every tier appears)", function()
	local n = {}
	for i = 0, 11999 do
		local q = Quality.pick(W, i / 12000)
		n[q] = (n[q] or 0) + 1
	end
	for q = 1, 5 do
		assert(n[q] and math.abs(n[q] / 12000 - W[q] / 12) < 0.001, ("tier %d share %.3f"):format(q, (n[q] or 0) / 12000))
	end
end)

test("quality: better = smaller tier number; best() keeps the better of two (nil-safe)", function()
	assert(Quality.better(1, 3) and not Quality.better(3, 1) and not Quality.better(2, 2))
	assert(Quality.best(nil, 4) == 4 and Quality.best(2, 4) == 2 and Quality.best(5, 3) == 3 and Quality.best(nil, nil) == nil)
end)

test("quality: ShowcaseItem attribute round-trips", function()
	assert(Quality.encode("compass", 3) == "compass:3")
	local name, q = Quality.decode("compass:3")
	assert(name == "compass" and q == 3)
	assert(Quality.decode("") == nil and Quality.decode("junk") == nil and Quality.decode("compass:9") == nil)
end)

return true
