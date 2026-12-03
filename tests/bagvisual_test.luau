-- Мешок в руках: вид по наполнению и данные мусора внутри мешка. Без Roblox API.
local harness = require("./harness")
local BagVisual = require("../src/shared/BagVisual")
local bag = require("../src/shared/Config/BagModels")
local models = require("../src/shared/Config/TrashModels")
local lootCfg = require("../src/shared/Config/Loot")

local test = harness.test

test("bag visual: 0 is empty, 1..size-1 is full (open), size is tied", function()
	assert(BagVisual.stateFor(0, 25) == "empty")
	assert(BagVisual.stateFor(1, 25) == "full")
	assert(BagVisual.stateFor(24, 25) == "full")
	assert(BagVisual.stateFor(25, 25) == "tied")
	assert(BagVisual.stateFor(30, 25) == "tied", "over capacity (upgrades lowered?) must still be tied")
end)

test("bag visual: the bag fills one item at a time, from nothing to just under the full set", function()
	local total, size, prev = 60, 25, 0
	assert(BagVisual.shownItems(0, size, total) == 0)
	for c = 1, size - 1 do
		local n = BagVisual.shownItems(c, size, total)
		assert(n >= 1 and n >= prev and n <= total, "count " .. c .. " shows " .. n)
		prev = n
	end
	assert(BagVisual.shownItems(1, size, total) < BagVisual.shownItems(12, size, total))
	assert(BagVisual.shownItems(size, size, total) == total)
end)

test("bag models: three states, empty has no trash, full and tied are packed", function()
	assert(#bag.States.empty.items == 0)
	assert(#bag.States.full.items >= 30 and #bag.States.tied.items >= 30)
	assert(bag.States.tied.shell ~= bag.States.full.shell, "tied bag needs the pinched shell")
	assert(bag.States.empty.shell == bag.States.full.shell, "empty and full share the open shell")
	for _, s in bag.States do
		assert(bag.Shells[s.shell] and bag.Shells[s.shell].mesh:find("^rbxassetid://%d+$"))
	end
	assert(bag.Texture:find("^rbxassetid://%d+$"))
end)

test("bag models: every trash item is a game model with a known scale, rotation is a proper rotation", function()
	local scale = BagVisual.scaleByModel(lootCfg)
	for state, s in bag.States do
		for i, it in s.items do
			local name = it[1]
			assert(models[name] and scale[name], state .. " item " .. i .. " unknown model " .. tostring(name))
			assert(#it == 13, "item has 1 name, 3 position, 9 rotation numbers")
			local r = { table.unpack(it, 5, 13) }
			for row = 0, 2 do -- строки ортонормированы
				local a, b, c = r[row * 3 + 1], r[row * 3 + 2], r[row * 3 + 3]
				assert(math.abs(a * a + b * b + c * c - 1) < 1e-2, "rotation row not unit")
			end
			local det = r[1] * (r[5] * r[9] - r[6] * r[8]) - r[2] * (r[4] * r[9] - r[6] * r[7]) + r[3] * (r[4] * r[8] - r[5] * r[7])
			assert(math.abs(det - 1) < 1e-2, "rotation is mirrored")
		end
	end
end)

test("bag models: trash fits inside the bag (item size < bag size, centres inside the shell radius)", function()
	local scale = BagVisual.scaleByModel(lootCfg)
	local shell = bag.Shells.shellOpen
	local bagSize = math.max(shell.size[1], shell.size[2], shell.size[3]) * bag.Unit
	for _, s in bag.States do
		for _, it in s.items do
			local size = BagVisual.itemSize(bag, models, scale, it[1])
			assert(math.max(size[1], size[2], size[3]) < bagSize * 0.5, "item too big for the bag: " .. it[1])
			assert(math.sqrt(it[2] ^ 2 + it[4] ^ 2) < shell.size[1] / 2, "item centre outside the shell")
		end
	end
end)

return true
