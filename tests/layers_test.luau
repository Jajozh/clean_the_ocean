-- Контракт слоёв погружения: границы, имена, палитры. Чистый Luau.
local harness = require("./harness")
local Layers = require("../src/shared/Config/Layers")
local cfg = require("../src/shared/Config/Island")

local test = harness.test
local L = Layers.layers

test("three layers with exact bounds, no gaps or overlaps", function()
	assert(#L == 3)
	local bounds = { 0, 70, 210, 525 }
	for i, l in L do
		assert(l.id == i and l.from == bounds[i] and l.to == bounds[i + 1], "bounds of layer " .. i)
		if i > 1 then
			assert(l.from == L[i - 1].to, "gap or overlap")
		end
	end
	for i, d in cfg.Zones.Depths do
		assert(L[i].to == d)
	end
end)

test("names and palettes", function()
	for _, l in L do
		assert(type(l.name) == "string" and #l.name > 0)
		for _, key in { "sand", "coral", "crystal", "water" } do
			local c = l.palette[key]
			assert(c and #c == 3, l.name .. "." .. key)
			for _, v in c do
				assert(v >= 0 and v <= 255)
			end
		end
	end
end)

test("meters per stud", function()
	assert(Layers.metersPerStud == 1 / 3.5)
end)

return true
