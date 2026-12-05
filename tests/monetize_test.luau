-- Монетизация: геймпассы и покупки по документу. Паки растут вместе с игроком, удача берёт у Common, повторный чек не выдаёт дважды.
local harness = require("./harness")
local econ = require("../src/shared/Economy/Config")
local Economy = require("../src/shared/Economy")
local cfg = require("../src/shared/Monetize/Config")
local Monetize = require("../src/shared/Monetize")

local test = harness.test

local function near(a: number, b: number, tol: number?)
	assert(math.abs(a - b) <= (tol or 1e-9), ("%s is not near %s"):format(a, b))
end

test("monetize: five passes and the prices of the document", function()
	local price = { double = 499, luck = 299, bigbag = 199, night = 149, auto = 149 }
	for key, robux in price do
		assert(cfg.Passes[key] and cfg.Passes[key].robux == robux, key)
		assert(cfg.Passes[key].name ~= "" and cfg.Passes[key].desc ~= "")
	end
	assert(#cfg.PassOrder == 5)
end)

test("monetize: coin packs follow the income of the showcases, with a floor for beginners", function()
	local doc = { 29, 79, 199, 449, 999 }
	for i, robux in doc do
		assert(cfg.Packs[i].robux == robux)
	end
	assert(Monetize.packCoins(cfg.Packs[3], 0) == 8000, "a beginner gets the minimum")
	assert(Monetize.packCoins(cfg.Packs[3], 6240) == 1123200, "the chest of the document: 180 minutes at 6 240 per minute")
	assert(Monetize.packCoins(cfg.Packs[1], 1234.5) == math.floor(math.max(1000, 20 * 1234.5) / 100) * 100)
	assert(Monetize.packCoins(cfg.Packs[1], 100) % 100 == 0, "rounded down to hundreds")
end)

test("monetize: luck raises epic and above and takes the difference from common", function()
	for zone = 1, 3 do
		local base = econ.Drop[zone]
		local lucky = Economy.luckChances(econ, zone, 1.5)
		local sum = 0
		for _, p in lucky do
			sum += p
		end
		near(sum, 1)
		for i = 4, 6 do
			near(lucky[i], base[i] * 1.5)
		end
		near(lucky[2], base[2])
		near(lucky[3], base[3])
		assert(lucky[1] < base[1] and lucky[1] >= 0)
	end
	assert(Economy.luckChances(econ, 1, 1)[1] == econ.Drop[1][1], "x1 changes nothing")
	local x = Economy.luckChances(econ, 3, 1000)
	assert(x[1] >= 0 and math.abs((x[1] + x[2] + x[3] + x[4] + x[5] + x[6]) - 1) < 1e-9, "a huge multiplier never makes the table invalid")
end)

test("monetize: a lucky roll finds epic+ more often than the plain one", function()
	local hits, plain = 0, 0
	for i = 0, 999 do
		if Economy.rarityRoll(econ, 2, i / 1000, 2) >= 4 then
			hits += 1
		end
		if Economy.rarityRoll(econ, 2, i / 1000) >= 4 then
			plain += 1
		end
	end
	assert(hits > plain, "x2 luck finds more epic and above")
end)

test("monetize: luck multiplier combines the pass and the potion", function()
	assert(Monetize.luckMult(false, false) == 1)
	assert(Monetize.luckMult(true, false) == 1.5 and Monetize.luckMult(false, true) == 2 and Monetize.luckMult(true, true) == 3)
end)

test("monetize: the big bag pass adds a quarter to the capacity", function()
	assert(Monetize.bagCapacity(25, false) == 25 and Monetize.bagCapacity(25, true) == 31)
	assert(Monetize.bagCapacity(150, true) == 187)
end)

test("monetize: a guaranteed polish group depends on the rarity", function()
	assert(Monetize.sureKind(1) == "sure1" and Monetize.sureKind(3) == "sure1")
	assert(Monetize.sureKind(4) == "sure2" and Monetize.sureKind(5) == "sure2" and Monetize.sureKind(6) == "sure3")
end)

test("monetize: products are found by id, an id of zero (not created yet) never matches", function()
	assert(Monetize.byProductId(0) == nil and Monetize.byProductId(-5) == nil and Monetize.byProductId(12345) == nil)
	local saved = cfg.Packs[2].id
	cfg.Packs[2].id = 777
	local found = Monetize.byProductId(777)
	assert(found and found.kind == "pack" and found.pack == cfg.Packs[2])
	cfg.Packs[2].id = saved
	local savedPotion = cfg.Products.potion.id
	cfg.Products.potion.id = 888
	assert(Monetize.byProductId(888).kind == "potion")
	cfg.Products.potion.id = savedPotion
end)

test("monetize: a receipt is granted once, the list of seen receipts is capped", function()
	local list = {}
	assert(not Monetize.seen(list, "a1"))
	Monetize.remember(list, "a1")
	assert(Monetize.seen(list, "a1") and not Monetize.seen(list, "a2"))
	for i = 1, cfg.MaxReceipts + 20 do
		Monetize.remember(list, "r" .. i)
	end
	assert(#list == cfg.MaxReceipts and Monetize.seen(list, "r" .. (cfg.MaxReceipts + 20)) and not Monetize.seen(list, "a1"))
end)

return true
