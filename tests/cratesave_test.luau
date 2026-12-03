-- Сохранение коробок: формат и разбор мусора из DataStore. Без Roblox API.
local harness = require("./harness")
local CrateSave = require("../src/shared/CrateSave")

local test = harness.test

test("crate save: what was encoded decodes to the same list, in order", function()
	local out = CrateSave.decode(CrateSave.encode({ 25, 3, 10, 25 }))
	assert(#out == 4 and out[1] == 25 and out[2] == 3 and out[3] == 10 and out[4] == 25)
	assert(#CrateSave.decode(CrateSave.encode({})) == 0)
end)

test("crate save: junk in the stored data never crashes and never invents boxes", function()
	for _, bad in { "x", 5, true, {}, { v = 2, boxes = { 1 } }, { v = 1 }, { v = 1, boxes = "a" } } do
		assert(#CrateSave.decode(bad) == 0, "decoded junk: " .. tostring(bad))
	end
	assert(#CrateSave.decode(nil) == 0)
	local out = CrateSave.decode({ v = 1, boxes = { 5, "x", 0 / 0, true, 7.9, -4 } })
	assert(#out == 3 and out[1] == 5 and out[2] == 7 and out[3] == 1, "kept only numbers, floored, at least 1")
end)

test("crate save: sizes and the number of boxes are capped", function()
	assert(CrateSave.decode({ v = 1, boxes = { 10 ^ 9 } })[1] == 1000)
	local many = {}
	for i = 1, 800 do
		many[i] = 10
	end
	assert(#CrateSave.encode(many).boxes == 500)
end)

return true
