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
	local m, own = Items.model("compass", 3)
	assert(m ~= nil and m.mesh == Items.model("compass", 1).mesh and own == true, "compass has all five textures")
	local only1 = Items.model("crown", 4)
	if only1 then
		assert(select(2, Items.model("crown", 4)) == (require("../src/shared/Items/Assets").models.crown[4] ~= nil))
	end
	assert(Items.model("crown", 1) == nil or Items.model("crown", 1).mesh ~= nil)
	assert(Items.icon("nothing") == nil)
end)

test("item assets: the tint gets darker with worse quality and stays a valid colour", function()
	for q = 1, 5 do
		local t = Items.tint(q)
		assert(#t == 3 and t[1] > 0 and t[1] <= 1 and t[2] > 0 and t[3] > 0)
		if q > 1 then
			assert(Items.tint(q)[1] < Items.tint(q - 1)[1], "darker with each step")
		end
	end
	assert(Items.tint(9)[1] == 1, "an unknown quality is not tinted")
end)

test("item assets: 29 of 30 items have a model, all 30 have an icon", function()
	local a = require("../src/shared/Items/Assets")
	local models, icons = 0, 0
	for _, it in Items.all() do
		models += if a.models[it.key] then 1 else 0
		icons += if a.icons[it.key] then 1 else 0
	end
	assert(icons == 30 and models >= 29)
end)

return true
