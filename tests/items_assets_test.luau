-- Ассеты вещей: ссылки только на существующие вещи и качества, без дыр в таблицах.
local harness = require("./harness")
local Items = require("../src/shared/Items")
local assets = require("../src/shared/Items/Assets")

local test = harness.test

test("item assets: every entry belongs to a catalog item and has a mesh, a texture and a size", function()
	for key, byQuality in assets.models do
		assert(Items.get(key), "model for an unknown item " .. key)
		for q, m in byQuality do
			assert(q >= 1 and q <= 5 and typeof(m.mesh) == "string" and typeof(m.color) == "string" and #m.size == 3, key .. " " .. tostring(q))
			assert(string.sub(m.mesh, 1, 13) == "rbxassetid://", "mesh id of " .. key)
		end
	end
	for key, id in assets.icons do
		assert(Items.get(key) and string.sub(id, 1, 13) == "rbxassetid://", "icon of " .. key)
	end
end)

test("item assets: a missing quality falls back to the first one, a missing item has no model", function()
	assert(Items.model("compass", 3) ~= nil and Items.model("compass", 3).mesh == Items.model("compass", 1).mesh)
	assert(Items.model("crown", 1) == nil or Items.model("crown", 1).mesh ~= nil)
	assert(Items.icon("nothing") == nil)
end)

return true
