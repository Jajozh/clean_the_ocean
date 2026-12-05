-- Сохранение коробок: формат (список коробок с вещами) и разбор мусора из DataStore. Без Roblox API.
local harness = require("./harness")
local Items = require("../src/shared/Items")
local CrateSave = require("../src/shared/CrateSave")

local test = harness.test

local function box(...)
	local list = {}
	for _, key in { ... } do
		table.insert(list, Items.new(key, 2))
	end
	return list
end

test("crate save: what was encoded decodes to the same boxes, in order", function()
	local out = CrateSave.decode(CrateSave.encode({ box("crown", "duck"), box("egg"), box("spoon") }))
	assert(#out == 3 and #out[1] == 2 and out[1][1].k == "crown" and out[1][2].k == "duck" and out[2][1].k == "egg" and out[3][1].k == "spoon")
	assert(out[1][1].q == 2)
	assert(#CrateSave.decode(CrateSave.encode({})) == 0)
end)

test("crate save: junk in the stored data never crashes and never invents boxes", function()
	for _, bad in { "x", 5, true, {}, { v = 2, boxes = { 1 } }, { v = 1, boxes = { 5, 7 } }, { v = 2 }, { v = 2, boxes = "a" } } do
		assert(#CrateSave.decode(bad) == 0, "decoded junk: " .. tostring(bad))
	end
	assert(#CrateSave.decode(nil) == 0)
	local out = CrateSave.decode({ v = 2, boxes = { "мусор", "", "nothing:1", "crown:1:0:0:0", 7 } })
	assert(#out == 1 and out[1][1].k == "crown", "only the valid box survives")
end)

test("crate save: the number of boxes and items per box are capped", function()
	local many = {}
	for _ = 1, 500 do
		table.insert(many, box("duck"))
	end
	assert(#CrateSave.encode(many).boxes == 200)
	assert(#CrateSave.decode(CrateSave.encode({ box("duck", "duck", "duck", "duck", "duck", "duck", "duck", "duck") }))[1] == 6)
end)

return true
