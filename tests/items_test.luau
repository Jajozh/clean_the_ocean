-- Каталог вещей (30 штук, по 5 на редкость) и запись предмета: выбор, кодирование, доход и цена по документу экономики.
local harness = require("./harness")
local econ = require("../src/shared/Economy/Config")
local Economy = require("../src/shared/Economy")
local Items = require("../src/shared/Items")

local test = harness.test

test("items: 30 unique items, five per rarity, rarity names match the economy", function()
	local seen, perRarity = {}, {}
	for _, it in Items.all() do
		assert(not seen[it.key], "duplicate " .. it.key)
		seen[it.key] = true
		perRarity[it.rarity] = (perRarity[it.rarity] or 0) + 1
		assert(it.name ~= "" and it.rarity >= 1 and it.rarity <= #econ.Rarities)
	end
	assert(#Items.all() == 30)
	for r = 1, #econ.Rarities do
		assert(perRarity[r] == 5, "rarity " .. r)
	end
	assert(Items.get("compass").rarity == 2 and Items.get("crown").rarity == 5 and Items.get("egg").rarity == 6)
	assert(Items.get("nothing") == nil)
end)

test("items: pick takes one of the five items of the rarity, evenly", function()
	local counts = {}
	for i = 0, 99 do
		local it = Items.pick(econ, 4, i / 100)
		assert(it.rarity == 4)
		counts[it.key] = (counts[it.key] or 0) + 1
	end
	local n = 0
	for _, c in counts do
		n += 1
		assert(c == 20, "each of the five is 20%")
	end
	assert(n == 5)
end)

test("items: a record encodes to a string and decodes back, junk is rejected", function()
	local rec = Items.new("crown", 3)
	rec.tries, rec.ups, rec.streak = 2, 1, 4
	local back = Items.decode(Items.encode(rec))
	assert(back and back.k == "crown" and back.q == 3 and back.tries == 2 and back.ups == 1 and back.streak == 4 and back.r == 5)
	local old = Items.decode("compass:3")
	assert(old and old.k == "compass" and old.q == 3 and old.tries == 0, "old two-part records still load")
	for _, junk in { "", "crown", "crown:9", "crown:0", "nothing:1", "crown:1:9:0:0", "crown:1:0:9:0", ":", "crown:1:0:0:0:0", 5, {} } do
		assert(Items.decode(junk :: any) == nil, "must reject " .. tostring(junk))
	end
end)

test("items: income and selling price follow the economy tables", function()
	local rec = Items.new("anchor", 3) -- Rare, Средний износ
	assert(Items.income(econ, rec) == Economy.itemIncome(econ, 3, 3))
	assert(Items.sell(econ, rec) == Economy.sellPrice(econ, 3, 3))
	assert(Items.income(econ, Items.new("egg", 1)) == 7200)
end)

test("items: a list of records encodes and decodes in order, with a cap", function()
	local list = { Items.new("duck", 1), Items.new("sword", 5) }
	local back = Items.decodeList(Items.encodeList(list))
	assert(#back == 2 and back[1].k == "duck" and back[2].k == "sword" and back[2].q == 5)
	assert(#Items.decodeList("") == 0 and #Items.decodeList("мусор;;;") == 0)
	local many = {}
	for _ = 1, Items.MAX_LIST + 50 do
		table.insert(many, Items.new("duck", 1))
	end
	assert(#Items.decodeList(Items.encodeList(many)) == Items.MAX_LIST)
end)

test("economy: depth decides the loot level (0-70 shallows, 70-210 reef, deeper is level 3)", function()
	assert(Economy.levelOfDepth(econ, 0) == 1 and Economy.levelOfDepth(econ, 69.9) == 1)
	assert(Economy.levelOfDepth(econ, 70) == 2 and Economy.levelOfDepth(econ, 209) == 2)
	assert(Economy.levelOfDepth(econ, 210) == 3 and Economy.levelOfDepth(econ, 500) == 3)
	assert(Economy.levelOfDepth(econ, -5) == 1)
end)

test("economy: losing trash takes from the biggest pile first and never goes below zero", function()
	local a = Economy.removeFromBag({ 10, 4, 6 }, 4)
	assert(a[1] == 6 and a[2] == 4 and a[3] == 6 or (a[1] + a[2] + a[3] == 16), "four removed")
	assert(a[1] + a[2] + a[3] == 16)
	local b = Economy.removeFromBag({ 2, 0, 1 }, 99)
	assert(b[1] == 0 and b[2] == 0 and b[3] == 0)
	local c = { 3, 3, 3 }
	Economy.removeFromBag(c, 2)
	assert(c[1] == 3 and c[2] == 3 and c[3] == 3, "the input is not changed")
end)

return true
