-- Витрины: доход вещей, касса с лимитом, постановка и снятие, продажа, покупка витрины, офлайн-доход.
local harness = require("./harness")
local econ = require("../src/shared/Economy/Config")
local Profile = require("../src/shared/Profile")
local Items = require("../src/shared/Items")
local Shelf = require("../src/shared/Shelf")

local test = harness.test

local function fresh()
	local p = Profile.default(econ)
	p.inv = { Items.new("duck", 1), Items.new("egg", 1), Items.new("spoon", 5) }
	return p
end

test("shelf: an item on a showcase earns its income per minute into the till", function()
	local p = fresh()
	assert(Shelf.place(p, 1, 1)) -- Uncommon, Новый: 90/мин
	Shelf.tick(econ, p.shelf, 60, 1)
	assert(math.abs(p.shelf[1].cash - 90) < 1e-6)
	assert(p.shelf[2].cash == 0 and p.shelf[3].cash == 0, "empty showcases earn nothing")
	Shelf.tick(econ, p.shelf, 30, 2)
	assert(math.abs(p.shelf[1].cash - 180) < 1e-6, "x2 coins pass doubles the income")
end)

test("shelf: the till stops at two hours of income and a longer till holds more", function()
	local p = fresh()
	Shelf.place(p, 1, 1)
	Shelf.tick(econ, p.shelf, 10 * 3600, 1)
	assert(p.shelf[1].cash == 90 * 120, "two hours of 90 per minute")
	Shelf.tick(econ, p.shelf, 10 * 3600, 1, 3)
	assert(p.shelf[1].cash == 90 * 360, "night shift: six hours")
end)

test("shelf: collecting pays the till out and empties it", function()
	local p = fresh()
	Shelf.place(p, 1, 1)
	Shelf.tick(econ, p.shelf, 120, 1)
	local got = Shelf.collect(p, 1)
	assert(got == 180 and p.coins == 180 and p.shelf[1].cash == 0)
	assert(Shelf.collect(p, 1) == 0 and p.coins == 180)
	assert(Shelf.collect(p, 99) == 0, "a showcase that does not exist pays nothing")
	Shelf.place(p, 2, 1)
	Shelf.tick(econ, p.shelf, 60, 1)
	Shelf.tick(econ, p.shelf, 60, 1)
	assert(Shelf.collectAll(p) == 180 + 14400 and p.coins == 180 + 180 + 14400, "both tills paid out")
end)

test("shelf: placing moves an item out of the bag, swapping returns the old one and pays its till", function()
	local p = fresh()
	assert(Shelf.place(p, 1, 2) and p.shelf[1].item.k == "egg" and #p.inv == 2)
	Shelf.tick(econ, p.shelf, 60, 1)
	assert(Shelf.place(p, 1, 1), "swap with the duck")
	assert(p.shelf[1].item.k == "duck" and p.shelf[1].cash == 0)
	assert(p.coins == 7200, "the egg's minute of income was paid out on the swap")
	local keys = {}
	for _, it in p.inv do
		keys[it.k] = true
	end
	assert(keys.egg and keys.spoon and not keys.duck, "the egg came back to the bag")
	assert(not Shelf.place(p, 99, 1) and not Shelf.place(p, 1, 99), "bad indexes change nothing")
end)

test("shelf: taking an item off returns it to the bag with the till paid out", function()
	local p = fresh()
	Shelf.place(p, 1, 2)
	Shelf.tick(econ, p.shelf, 30, 1)
	assert(Shelf.take(p, 1))
	assert(p.shelf[1].item == nil and p.coins == 3600 and #p.inv == 3)
	assert(not Shelf.take(p, 1), "nothing to take")
end)

test("shelf: selling gives ten minutes of the item income", function()
	local p = fresh()
	assert(Shelf.sell(econ, p, 3) == Items.sell(econ, Items.new("spoon", 5)) and #p.inv == 2)
	assert(Shelf.sell(econ, p, 1) == 900 and p.coins == Items.sell(econ, Items.new("spoon", 5)) + 900)
	assert(Shelf.sell(econ, p, 99) == nil)
end)

test("shelf: buying a showcase costs the next price and adds an empty one", function()
	local p = fresh()
	p.coins = 14999
	assert(not Shelf.buy(econ, p) and p.own == 3 and #p.shelf == 3)
	p.coins = 15000
	local ok, price = Shelf.buy(econ, p)
	assert(ok and price == 15000 and p.coins == 0 and p.own == 4 and #p.shelf == 4 and p.shelf[4].item == nil)
	p.own, p.coins = 24, 1e15
	assert(not Shelf.buy(econ, p), "no showcase after the last floor")
end)

test("shelf: the floor of a showcase and the total income", function()
	assert(Shelf.floorOf(econ, 1) == 1 and Shelf.floorOf(econ, 8) == 1 and Shelf.floorOf(econ, 9) == 2 and Shelf.floorOf(econ, 17) == 3)
	local p = fresh()
	Shelf.place(p, 1, 1)
	Shelf.place(p, 2, 1)
	assert(Shelf.totalIncome(econ, p.shelf, 1) == 90 + 7200 and Shelf.totalIncome(econ, p.shelf, 2) == 2 * (90 + 7200))
end)

test("shelf: offline income fills the till at half speed up to the limit", function()
	local p = fresh()
	Shelf.place(p, 1, 1)
	Shelf.offline(econ, p.shelf, 60, 1)
	assert(p.shelf[1].cash == 90 * 30, "an hour away = half an hour of income")
	Shelf.offline(econ, p.shelf, 100000, 1)
	assert(p.shelf[1].cash == 90 * 120)
end)

return true
