-- Профиль игрока: значения по умолчанию, защита от мусора в DataStore, версия, время офлайна. Без Roblox API.
local harness = require("./harness")
local econ = require("../src/shared/Economy/Config")
local cfg = require("../src/shared/Profile/Config")
local Profile = require("../src/shared/Profile")

local test = harness.test

test("profile: a new player starts with no coins, level 0 everywhere and an empty bag", function()
	local p = Profile.default(econ)
	assert(p.v == cfg.Version and p.coins == 0 and p.suit == 0 and p.bag == 0 and p.seen == 0)
	assert(#p.inv == 0 and #p.shelf == econ.Showcases.Free and p.own == econ.Showcases.Free and next(p.dex) == nil and p.bagz[1] == 0 and #p.bagz == 3)
	for id in econ.Upgrades do
		assert(p.up[id] == 0, "upgrade " .. id)
	end
end)

test("profile: what was saved loads back unchanged", function()
	local p = Profile.default(econ)
	p.coins, p.suit, p.bagz, p.seen = 12345, 3, { 10, 5, 2 }, 1700000000
	p.up.tank, p.up.bag = 4, 2
	local back, writable = Profile.sanitize(econ, p)
	assert(writable and back.coins == 12345 and back.suit == 3 and back.bag == 17 and back.bagz[2] == 5 and back.seen == 1700000000)
	assert(back.up.tank == 4 and back.up.bag == 2 and back.up.fins == 0)
end)

test("profile: no record yet means a fresh default and saving is allowed", function()
	local p, writable = Profile.sanitize(econ, nil)
	assert(writable and p.coins == 0 and p.v == cfg.Version)
end)

test("profile: junk in the stored data never crashes and never invents money", function()
	local junk = {
		{ coins = "много", suit = {}, bagz = true, seen = "вчера", up = "x", inv = 5, shelf = "x", own = "x", dex = 7 },
		{ coins = -50, suit = -3, bagz = { -1, -2, -3 }, up = { tank = -2, bag = -9 }, own = -5 },
		{ coins = 0 / 0, suit = math.huge, bagz = { math.huge, 0 / 0, 1 }, up = { tank = math.huge }, own = math.huge },
		{ coins = 12.9, suit = 2.7, bagz = { 3.9, 1.1 }, up = { tank = 1.5 }, shelf = { 1, 2, 3 }, dex = { a = "b" } },
		"строка",
		42,
		{},
	}
	for i, raw in junk do
		local p, writable = Profile.sanitize(econ, raw)
		assert(typeof(p) == "table" and writable, "case " .. i)
		assert(p.coins >= 0 and p.coins == math.floor(p.coins) and p.coins <= cfg.MaxCoins, "coins in case " .. i)
		assert(p.suit >= 0 and p.suit <= #econ.Suit.Cost and p.suit == math.floor(p.suit), "suit in case " .. i)
		assert(p.bag >= 0 and p.bag == math.floor(p.bag) and #p.bagz == 3, "bag in case " .. i)
		assert(p.own >= econ.Showcases.Free and p.own <= econ.Showcases.Count * econ.Floors.Max, "own in case " .. i)
		assert(#p.shelf == p.own and typeof(p.inv) == "table" and typeof(p.dex) == "table", "lists in case " .. i)
		for id, u in econ.Upgrades do
			assert(p.up[id] >= 0 and p.up[id] <= #u.cost and p.up[id] == math.floor(p.up[id]), "upgrade " .. id .. " in case " .. i)
		end
	end
	assert(Profile.sanitize(econ, { coins = 0 / 0 }).coins == 0, "NaN is not money")
	assert(Profile.sanitize(econ, { coins = 12.9 }).coins == 12, "fractions are cut")
end)

test("profile: levels and the bag are capped by what the game allows", function()
	local p = Profile.sanitize(econ, { suit = 99, up = { tank = 99, bag = 99, fins = 99 }, bagz = { 99999, 5, 5 } })
	assert(p.suit == #econ.Suit.Cost and p.up.tank == #econ.Upgrades.tank.cost and p.up.fins == #econ.Upgrades.fins.cost)
	local maxBag = econ.Bag.Capacity[p.up.bag + 1]
	assert(p.bag == maxBag, "the bag cannot hold more than its capacity at its level")
	local low = Profile.sanitize(econ, { bagz = { 40, 0, 0 }, up = { bag = 0 } })
	assert(low.bag == econ.Bag.Capacity[1], "a bag of level 0 holds 25")
end)

test("profile: coins are capped so they stay exact numbers", function()
	assert(Profile.sanitize(econ, { coins = 1e30 }).coins == cfg.MaxCoins)
	assert(cfg.MaxCoins < 2 ^ 53)
end)

test("profile: items, showcases and the collection survive a save and load", function()
	local Items = require("../src/shared/Items")
	local p = Profile.default(econ)
	p.inv = { Items.new("crown", 2), Items.new("duck", 5) }
	p.own = 5
	p.shelf = { { item = Items.new("egg", 1), cash = 1200 }, { item = nil, cash = 0 }, { item = Items.new("anchor", 3), cash = 5.5 } }
	p.dex = { crown = 2, duck = 5 }
	local stored = Profile.encode(p)
	assert(typeof(stored.inv) == "string" and typeof(stored.shelf) == "table" and typeof(stored.shelf[1]) == "string", "stored as plain strings")
	local back = Profile.sanitize(econ, stored)
	assert(#back.inv == 2 and back.inv[1].k == "crown" and back.inv[1].q == 2 and back.inv[2].k == "duck")
	assert(back.own == 5 and #back.shelf == 5)
	assert(back.shelf[1].item.k == "egg" and back.shelf[1].cash == 1200 and back.shelf[2].item == nil and back.shelf[3].item.k == "anchor")
	assert(back.dex.crown == 2 and back.dex.duck == 5 and back.dex.nothing == nil)
end)

test("profile: junk items and a fake collection are dropped, cash is capped by the till", function()
	local back = Profile.sanitize(econ, {
		inv = "crown:1:0:0:0;мусор;nothing:3;duck:9;sword:2",
		own = 3,
		shelf = { "egg:1:0:0:0@9999999999", "мусор@5", "@-4" },
		dex = { crown = 9, duck = 0, sword = 3, fake = 1 },
	})
	assert(#back.inv == 2 and back.inv[1].k == "crown" and back.inv[2].k == "sword")
	assert(back.shelf[1].cash == require("../src/shared/Economy").cashCap(econ, 7200), "the till holds two hours of income")
	assert(back.shelf[2].item == nil and back.shelf[3].cash == 0)
	assert(back.dex.sword == 3 and back.dex.crown == nil and back.dex.duck == nil and back.dex.fake == nil)
end)

test("profile: showcases owned never fewer than the free ones and never more than all floors give", function()
	assert(Profile.sanitize(econ, { own = 1 }).own == econ.Showcases.Free)
	assert(Profile.sanitize(econ, { own = 99 }).own == econ.Showcases.Count * econ.Floors.Max)
end)

test("profile: purchases survive a save: receipts, starter pack, luck potion and polish tokens", function()
	local p = Profile.default(econ)
	assert(#p.receipts == 0 and p.starter == false and p.luckUntil == 0 and p.tokens.sure1 == 0 and p.tokens.sure2 == 0 and p.tokens.sure3 == 0)
	p.receipts, p.starter, p.luckUntil, p.tokens = { "r1", "r2" }, true, 1800000000, { sure1 = 2, sure2 = 0, sure3 = 1 }
	local back = Profile.sanitize(econ, Profile.encode(p))
	assert(#back.receipts == 2 and back.receipts[2] == "r2" and back.starter == true and back.luckUntil == 1800000000)
	assert(back.tokens.sure1 == 2 and back.tokens.sure3 == 1)
end)

test("profile: junk purchases are cleaned, tokens and receipts are capped", function()
	local back = Profile.sanitize(econ, { receipts = { "ok", 5, {}, string.rep("x", 200) }, starter = "yes", luckUntil = -5, tokens = { sure1 = -3, sure2 = 1e9, sure3 = "много", other = 5 } })
	assert(#back.receipts == 1 and back.receipts[1] == "ok" and back.starter == false and back.luckUntil == 0)
	assert(back.tokens.sure1 == 0 and back.tokens.sure2 == 99 and back.tokens.sure3 == 0 and back.tokens.other == nil)
	local many = {}
	for i = 1, 300 do
		many[i] = "r" .. i
	end
	assert(#Profile.sanitize(econ, { receipts = many }).receipts == require("../src/shared/Monetize/Config").MaxReceipts)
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
