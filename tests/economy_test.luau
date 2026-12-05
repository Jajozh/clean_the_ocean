-- Экономика по документу Vadim (2026-12-03): числа сверяются с таблицами документа.
-- Таблицы документа округлены вручную (например 215 вместо 216), поэтому допуск 2%.
local harness = require("./harness")
local cfg = require("../src/shared/Economy/Config")
local Economy = require("../src/shared/Economy")

local test = harness.test

local function near(actual: number, expected: number, tol: number?)
	local t = tol or 0.02
	assert(math.abs(actual - expected) <= expected * t, ("%s is not within %.0f%% of %s"):format(actual, t * 100, expected))
end

test("economy: six rarities, five qualities, quality chances sum to 100%", function()
	assert(#cfg.Rarities == 6 and cfg.Rarities[1] == "common" and cfg.Rarities[6] == "mythic")
	assert(#cfg.Quality.K == 5 and #cfg.Quality.Chance == 5)
	local sum = 0
	for _, c in cfg.Quality.Chance do
		sum += c
	end
	near(sum, 1, 1e-9)
end)

test("economy: showcase income = rarity base x quality (table of the document)", function()
	local doc = {
		{ 30, 24, 18, 14, 10 },
		{ 90, 72, 54, 40, 30 },
		{ 270, 215, 160, 120, 89 },
		{ 800, 640, 480, 360, 265 },
		{ 2400, 1920, 1440, 1080, 790 },
		{ 7200, 5760, 4320, 3240, 2380 },
	}
	for r = 1, 6 do
		for q = 1, 5 do
			near(Economy.itemIncome(cfg, r, q), doc[r][q], 0.05)
		end
	end
	assert(Economy.itemIncome(cfg, 2, 5) >= Economy.itemIncome(cfg, 1, 1) * 0.98, "worst of a rarity is not below the best of the one under it")
end)

test("economy: selling = 10 minutes of the item income", function()
	assert(Economy.sellPrice(cfg, 1, 1) == 300)
	assert(Economy.sellPrice(cfg, 3, 1) == 2700)
	assert(Economy.sellPrice(cfg, 6, 1) == 72000)
	near(Economy.sellPrice(cfg, 3, 3), 1620)
	near(Economy.sellPrice(cfg, 4, 5), 2640, 0.03)
end)

test("economy: bag levels give capacity x trash price coins (table of the document)", function()
	local coins = { 250, 390, 576, 860, 1300, 1922, 2850, 4140, 6048, 8840, 12300 }
	for level = 0, 10 do
		assert(Economy.bagCoins(cfg, level) == coins[level + 1], "bag coins at level " .. level)
	end
	assert(Economy.bagCapacity(cfg, 0) == 25 and Economy.bagCapacity(cfg, 10) == 150)
	assert(Economy.trashPrice(cfg, 0) == 10 and Economy.trashPrice(cfg, 10) == 82)
end)

test("economy: items per bag, the fractional part is a chance of one more", function()
	assert(Economy.bagItems(cfg, 0) == 1 and Economy.bagItems(cfg, 10) == 2.5)
	assert(Economy.itemsForBag(cfg, 0, 0.99) == 1, "first bag always gives exactly one")
	assert(Economy.itemsForBag(cfg, 1, 0.05) == 2 and Economy.itemsForBag(cfg, 1, 0.5) == 1, "1.1 = one plus a 10% second")
	assert(Economy.itemsForBag(cfg, 10, 0.3) == 3 and Economy.itemsForBag(cfg, 10, 0.7) == 2, "2.5 = two plus a 50% third")
end)

test("economy: upgrade values and prices (tables of the document)", function()
	assert(Economy.upgradeValue(cfg, "tank", 0) == 30 and Economy.upgradeValue(cfg, "tank", 10) == 160)
	assert(Economy.upgradeValue(cfg, "fins", 0) == 12 and Economy.upgradeValue(cfg, "fins", 10) == 32)
	assert(Economy.upgradeValue(cfg, "gloves", 4) == 2 and Economy.upgradeValue(cfg, "gloves", 8) == 3, "gloves take 2 then 3 pieces at levels 4 and 8")
	assert(Economy.upgradeValue(cfg, "flashlight", 10) == 60)
	assert(Economy.upgradeCost(cfg, "tank", 1) == 200 and Economy.upgradeCost(cfg, "bag", 1) == 250, "first level is about one bag")
	assert(Economy.upgradeCost(cfg, "bag", 10) == 930000)
	assert(Economy.upgradeCost(cfg, "tank", 11) == nil and Economy.upgradeCost(cfg, "tank", 0) == nil, "no price outside levels 1..10")
end)

test("economy: from level 2 an upgrade costs B x 2.2^(n-2)", function()
	local base = { fins = 1200, tank = 1400, bag = 1700, gloves = 1400, flashlight = 2500 }
	for id, b in base do
		for n = 2, 10 do
			near(Economy.upgradeCost(cfg, id, n), b * 2.2 ^ (n - 2), 0.06)
		end
	end
end)

test("economy: suit prices and what depth each level opens", function()
	local price = { 1500, 4000, 20000, 60000, 150000, 500000, 1300000, 3500000 }
	for level = 1, 8 do
		assert(Economy.suitCost(cfg, level) == price[level])
	end
	assert(Economy.suitCost(cfg, 9) == nil)
	assert(Economy.drainMult(cfg, 0, 1) == 1, "zone 1 needs no suit")
	assert(Economy.drainMult(cfg, 1, 2) == nil, "suit 1 stops at the cold wall of zone 2")
	assert(Economy.drainMult(cfg, 2, 2) == 1.5 and Economy.drainMult(cfg, 3, 2) == 1.5, "oxygen drains 1.5x between the min and the comfortable level")
	assert(Economy.drainMult(cfg, 4, 2) == 1, "suit 4 makes zone 2 comfortable")
	assert(Economy.drainMult(cfg, 4, 3) == nil and Economy.drainMult(cfg, 5, 3) == 1.5 and Economy.drainMult(cfg, 7, 3) == 1)
end)

test("economy: suit oxygen bonuses are 5% at levels 1, 3, 6 for their zone and 15% everywhere at level 8", function()
	assert(Economy.suitOxygenBonus(cfg, 0, 1) == 0)
	near(Economy.suitOxygenBonus(cfg, 1, 1), 0.05)
	assert(Economy.suitOxygenBonus(cfg, 1, 2) == 0 and Economy.suitOxygenBonus(cfg, 3, 1) == 0.05)
	near(Economy.suitOxygenBonus(cfg, 3, 2), 0.05)
	near(Economy.suitOxygenBonus(cfg, 6, 3), 0.05)
	near(Economy.suitOxygenBonus(cfg, 8, 1), 0.2)
end)

test("economy: showcases 1-3 free, 4-8 cost 15k..10M", function()
	for k = 1, 3 do
		assert(Economy.showcasePrice(cfg, k) == 0)
	end
	local price = { 15000, 100000, 500000, 2500000, 10000000 }
	for k = 4, 8 do
		assert(Economy.showcasePrice(cfg, k) == price[k - 3])
	end
	assert(Economy.showcasePrice(cfg, 9) == 30000000, "the next floor continues the series (x3)")
	assert(Economy.showcasePrice(cfg, 24) and Economy.showcasePrice(cfg, 24) < 1e15, "the last showcase stays an exact number of coins")
	assert(Economy.showcasePrice(cfg, 25) == nil and Economy.showcasePrice(cfg, 0) == nil, "no more showcases than the floors give")
end)

test("economy: the till holds 2 hours, offline pays 50% into the same till", function()
	assert(Economy.cashCap(cfg, 100) == 12000)
	assert(Economy.offlineCash(cfg, 0, 100, 60) == 3000, "an hour away = half of an hour of income")
	assert(Economy.offlineCash(cfg, 0, 100, 240) == 12000, "four hours fill the till")
	assert(Economy.offlineCash(cfg, 0, 100, 10000) == 12000, "never over the limit")
	assert(Economy.offlineCash(cfg, 11000, 100, 60) == 12000)
	assert(Economy.offlineCash(cfg, 500, 0, 60) == 500)
end)

test("economy: drop tables sum to 100% and unlock legendary from zone 2, mythic from zone 3", function()
	for zone = 1, 3 do
		local sum = 0
		for _, c in cfg.Drop[zone] do
			sum += c
		end
		near(sum, 1, 1e-9)
	end
	assert(cfg.Drop[1][5] == 0 and cfg.Drop[1][6] == 0 and cfg.Drop[2][6] == 0)
	assert(cfg.Drop[2][5] > 0 and cfg.Drop[3][6] > 0)
	assert(Economy.rarityRoll(cfg, 1, 0.0) == 1 and Economy.rarityRoll(cfg, 1, 0.999999) == 4, "zone 1 tops at epic")
	assert(Economy.rarityRoll(cfg, 3, 0.9999) == 6, "the very end of the zone-3 roll is mythic")
	assert(Economy.rarityRoll(cfg, 3, 0.0) == 1)
end)

test("economy: a mixed bag rolls by the zone of a random piece of trash", function()
	local counts = { 10, 0, 30 }
	assert(Economy.zoneOfBag(counts, 0.0) == 1 and Economy.zoneOfBag(counts, 0.24) == 1)
	assert(Economy.zoneOfBag(counts, 0.26) == 3 and Economy.zoneOfBag(counts, 0.999) == 3)
	assert(Economy.zoneOfBag({ 0, 0, 0 }, 0.5) == 1, "an empty bag does not crash")
end)

test("economy: quality is a hump, the five items of a rarity are equally likely", function()
	assert(Economy.qualityRoll(cfg, 0.0) == 1 and Economy.qualityRoll(cfg, 0.04) == 1, "5% brand new")
	assert(Economy.qualityRoll(cfg, 0.06) == 2 and Economy.qualityRoll(cfg, 0.30) == 3)
	assert(Economy.qualityRoll(cfg, 0.60) == 4 and Economy.qualityRoll(cfg, 0.95) == 5 and Economy.qualityRoll(cfg, 0.9999) == 5)
	assert(Economy.itemRoll(0.0) == 1 and Economy.itemRoll(0.19) == 1 and Economy.itemRoll(0.21) == 2 and Economy.itemRoll(0.9999) == 5)
end)

return true
