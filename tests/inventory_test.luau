-- Инвентарь находок (вещь + ступень износа) и обмен с подиумом. Без Roblox API.
local harness = require("./harness")
local Inventory = require("../src/shared/Inventory")

local test = harness.test

test("inventory: add appends, take removes by index and returns the item", function()
	local inv = {}
	Inventory.add(inv, "compass", 3)
	Inventory.add(inv, "compass", 5)
	assert(#inv == 2 and inv[1].q == 3 and inv[2].q == 5)
	local it = Inventory.take(inv, 1)
	assert(it.name == "compass" and it.q == 3 and #inv == 1 and inv[1].q == 5)
	assert(Inventory.take(inv, 7) == nil and Inventory.take(inv, 0) == nil and #inv == 1)
end)

test("inventory: encode/decode round-trips and skips broken entries", function()
	local inv = { { name = "compass", q = 3 }, { name = "compass", q = 5 } }
	assert(Inventory.encode(inv) == "compass:3,compass:5")
	assert(Inventory.encode({}) == "")
	local back = Inventory.decode("compass:3,compass:5")
	assert(#back == 2 and back[1].name == "compass" and back[2].q == 5)
	assert(#Inventory.decode("") == 0)
	assert(#Inventory.decode("compass:3,junk,compass:9,compass:1") == 2, "broken entries must be skipped")
end)

test("inventory: place moves the chosen item to the podium and returns the old podium item to the inventory", function()
	local inv = { { name = "compass", q = 3 }, { name = "compass", q = 5 } }
	local placed = Inventory.place(inv, nil, 2)
	assert(placed.q == 5 and #inv == 1 and inv[1].q == 3)
	local placed2 = Inventory.place(inv, placed, 1)
	assert(placed2.q == 3 and #inv == 1 and inv[1].q == 5, "the old podium item must come back")
end)

test("inventory: place with a bad index changes nothing", function()
	local inv = { { name = "compass", q = 3 } }
	local old = { name = "compass", q = 1 }
	assert(Inventory.place(inv, old, 4) == old and #inv == 1)
	assert(Inventory.place(inv, nil, 4) == nil)
end)

return true
