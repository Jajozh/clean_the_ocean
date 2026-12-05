-- Профиль игрока: значения по умолчанию, защита от мусора в DataStore, версия, время офлайна. Без Roblox API.
local harness = require("./harness")
local econ = require("../src/shared/Economy/Config")
local cfg = require("../src/shared/Profile/Config")
local Profile = require("../src/shared/Profile")

local test = harness.test

test("profile: a new player starts with no coins, level 0 everywhere and an empty bag", function()
	local p = Profile.default(econ)
	assert(p.v == cfg.Version and p.coins == 0 and p.suit == 0 and p.bag == 0 and p.seen == 0)
	for id in econ.Upgrades do
		assert(p.up[id] == 0, "upgrade " .. id)
	end
end)

test("profile: what was saved loads back unchanged", function()
	local p = Profile.default(econ)
	p.coins, p.suit, p.bag, p.seen = 12345, 3, 17, 1700000000
	p.up.tank, p.up.bag = 4, 2
	local back, writable = Profile.sanitize(econ, p)
	assert(writable and back.coins == 12345 and back.suit == 3 and back.bag == 17 and back.seen == 1700000000)
	assert(back.up.tank == 4 and back.up.bag == 2 and back.up.fins == 0)
end)

test("profile: no record yet means a fresh default and saving is allowed", function()
	local p, writable = Profile.sanitize(econ, nil)
	assert(writable and p.coins == 0 and p.v == cfg.Version)
end)

test("profile: junk in the stored data never crashes and never invents money", function()
	local junk = {
		{ coins = "много", suit = {}, bag = true, seen = "вчера", up = "x" },
		{ coins = -50, suit = -3, bag = -1, up = { tank = -2, bag = -9 } },
		{ coins = 0 / 0, suit = math.huge, bag = math.huge, up = { tank = math.huge } },
		{ coins = 12.9, suit = 2.7, bag = 3.9, up = { tank = 1.5 } },
		"строка",
		42,
		{},
	}
	for i, raw in junk do
		local p, writable = Profile.sanitize(econ, raw)
		assert(typeof(p) == "table" and writable, "case " .. i)
		assert(p.coins >= 0 and p.coins == math.floor(p.coins) and p.coins <= cfg.MaxCoins, "coins in case " .. i)
		assert(p.suit >= 0 and p.suit <= #econ.Suit.Cost and p.suit == math.floor(p.suit), "suit in case " .. i)
		assert(p.bag >= 0 and p.bag == math.floor(p.bag), "bag in case " .. i)
		for id, u in econ.Upgrades do
			assert(p.up[id] >= 0 and p.up[id] <= #u.cost and p.up[id] == math.floor(p.up[id]), "upgrade " .. id .. " in case " .. i)
		end
	end
	assert(Profile.sanitize(econ, { coins = 0 / 0 }).coins == 0, "NaN is not money")
	assert(Profile.sanitize(econ, { coins = 12.9 }).coins == 12, "fractions are cut")
end)

test("profile: levels and the bag are capped by what the game allows", function()
	local p = Profile.sanitize(econ, { suit = 99, up = { tank = 99, bag = 99, fins = 99 }, bag = 99999 })
	assert(p.suit == #econ.Suit.Cost and p.up.tank == #econ.Upgrades.tank.cost and p.up.fins == #econ.Upgrades.fins.cost)
	local maxBag = econ.Bag.Capacity[p.up.bag + 1]
	assert(p.bag == maxBag, "the bag cannot hold more than its capacity at its level")
	local low = Profile.sanitize(econ, { bag = 40, up = { bag = 0 } })
	assert(low.bag == econ.Bag.Capacity[1], "a bag of level 0 holds 25")
end)

test("profile: coins are capped so they stay exact numbers", function()
	assert(Profile.sanitize(econ, { coins = 1e30 }).coins == cfg.MaxCoins)
	assert(cfg.MaxCoins < 2 ^ 53)
end)

test("profile: unknown keys are dropped", function()
	local p = Profile.sanitize(econ, { coins = 5, hacked = 1e9, up = { tank = 1, wings = 5 } })
	assert(p.hacked == nil and p.up.wings == nil and p.coins == 5)
end)

test("profile: a record from a newer game version is not overwritten", function()
	local p, writable = Profile.sanitize(econ, { v = cfg.Version + 1, coins = 99 })
	assert(not writable, "must not be saved over")
	assert(p.coins == 0, "and the session starts with a safe default")
	assert(select(2, Profile.sanitize(econ, { v = cfg.Version, coins = 1 })), "the same version is fine")
	assert(select(2, Profile.sanitize(econ, { coins = 1 })), "a record without a version is an old one, fine")
end)

test("profile: minutes away are counted from the saved time, never negative", function()
	assert(Profile.minutesAway({ seen = 1000 }, 1000 + 600) == 10)
	assert(Profile.minutesAway({ seen = 0 }, 5000) == 0, "never seen: nothing is counted")
	assert(Profile.minutesAway({ seen = 5000 }, 1000) == 0, "clock went back")
end)

return true
