-- Покупка улучшений и костюма: цена следующего уровня, кошелёк, предел уровней, итоговые значения для игры.
local harness = require("./harness")
local econ = require("../src/shared/Economy/Config")
local Profile = require("../src/shared/Profile")
local Upgrades = require("../src/shared/Upgrades")

local test = harness.test

test("upgrades: six things to buy, each with a Russian name", function()
	assert(#Upgrades.IDS == 5 and Upgrades.IDS[1] == "fins")
	for _, id in Upgrades.IDS do
		assert(Upgrades.NAMES[id] and econ.Upgrades[id])
	end
	assert(Upgrades.NAMES.suit == "Костюм")
	assert(#econ.Suit.Text == #econ.Suit.Cost, "every suit level has a description")
end)

test("upgrades: the next price is the price of level+1 and stops at the last level", function()
	local p = Profile.default(econ)
	assert(Upgrades.nextCost(econ, p, "tank") == 200 and Upgrades.nextCost(econ, p, "suit") == 1500)
	p.up.tank = 10
	assert(Upgrades.nextCost(econ, p, "tank") == nil, "level 10 is the last")
	p.suit = 8
	assert(Upgrades.nextCost(econ, p, "suit") == nil)
end)

test("upgrades: buying takes the coins and raises the level, not enough coins changes nothing", function()
	local p = Profile.default(econ)
	p.coins = 199
	local ok, why = Upgrades.buy(econ, p, "tank")
	assert(not ok and why == "coins" and p.coins == 199 and p.up.tank == 0)
	p.coins = 250
	ok = Upgrades.buy(econ, p, "tank")
	assert(ok and p.coins == 50 and p.up.tank == 1)
	p.coins = 1e9
	for _ = 1, 20 do
		Upgrades.buy(econ, p, "bag")
	end
	assert(p.up.bag == 10, "no level above ten")
	local ok2, why2 = Upgrades.buy(econ, p, "bag")
	assert(not ok2 and why2 == "max")
	assert(not Upgrades.buy(econ, p, "wings"), "an unknown thing cannot be bought")
end)

test("upgrades: the suit is bought for its own price list", function()
	local p = Profile.default(econ)
	p.coins = 1500
	assert(Upgrades.buy(econ, p, "suit") and p.suit == 1 and p.coins == 0)
	p.coins = 3999
	assert(not Upgrades.buy(econ, p, "suit") and p.suit == 1)
end)

test("upgrades: stats collect what the game applies (speed, air, bag, gloves, light)", function()
	local p = Profile.default(econ)
	local s = Upgrades.stats(econ, p)
	assert(s.speed == 12 and s.oxygen == 30 and s.capacity == 25 and s.pickCount == 1 and s.pickTime == 1 and s.light == 10)
	p.up.fins, p.up.tank, p.up.bag, p.up.gloves, p.up.flashlight = 10, 10, 10, 10, 10
	s = Upgrades.stats(econ, p)
	assert(s.speed == 32 and s.oxygen == 160 and s.capacity == 150 and s.pickCount == 3 and s.pickTime == 0.3 and s.light == 60)
end)

test("upgrades: the shop row shows the level, the current and the next value", function()
	local p = Profile.default(econ)
	p.up.tank = 2
	local row = Upgrades.row(econ, p, "tank")
	assert(row.level == 2 and row.max == 10 and row.cur == 46 and row.nextValue == 55 and row.cost == 3100)
	p.up.tank = 10
	local last = Upgrades.row(econ, p, "tank")
	assert(last.cost == nil and last.nextValue == nil and last.cur == 160)
	p.suit = 3
	local suit = Upgrades.row(econ, p, "suit")
	assert(suit.level == 3 and suit.cost == 60000 and suit.text == econ.Suit.Text[4], "the suit row shows what the next level gives")
end)

return true
