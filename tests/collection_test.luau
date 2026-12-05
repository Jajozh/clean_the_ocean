-- Индекс вещей: что найдено, прогресс по редкостям, бонус к доходу за полностью собранную редкость.
local harness = require("./harness")
local econ = require("../src/shared/Economy/Config")
local Items = require("../src/shared/Items")
local Collection = require("../src/shared/Collection")

local test = harness.test

local function rarityKeys(r: number)
	local keys = {}
	for _, it in Items.all() do
		if it.rarity == r then
			table.insert(keys, it.key)
		end
	end
	return keys
end

test("collection: an empty book has nothing found and no bonus", function()
	local p = Collection.progress({})
	assert(p.have == 0 and p.total == 30 and #p.perRarity == 6)
	for _, r in p.perRarity do
		assert(r.have == 0 and r.total == 5 and not r.complete)
	end
	assert(Collection.bonus(econ, {}) == 0)
end)

test("collection: found items count per rarity and the best quality is shown in the entries", function()
	local dex = { duck = 3, compass = 1, crown = 5 }
	local p = Collection.progress(dex)
	assert(p.have == 3 and p.perRarity[2].have == 2 and p.perRarity[5].have == 1 and p.perRarity[1].have == 0)
	local found = {}
	for _, e in Collection.entries(dex) do
		found[e.key] = e.best
	end
	assert(found.duck == 3 and found.crown == 5 and found.egg == nil)
end)

test("collection: a whole rarity gives +5% to the income, each full rarity adds another", function()
	local dex = {}
	for _, key in rarityKeys(3) do
		dex[key] = 4
	end
	assert(Collection.progress(dex).perRarity[3].complete)
	assert(math.abs(Collection.bonus(econ, dex) - 0.05) < 1e-9)
	for _, key in rarityKeys(6) do
		dex[key] = 1
	end
	assert(math.abs(Collection.bonus(econ, dex) - 0.10) < 1e-9)
	dex.anchor = nil
	assert(math.abs(Collection.bonus(econ, dex) - 0.05) < 1e-9, "four of five is not a full rarity")
end)

test("collection: the attribute string decodes into the book, junk is ignored", function()
	local dex = Collection.decode("duck:3,crown:5,nothing:2,egg:9,compass:1,duck:1")
	assert(dex.duck == 1 or dex.duck == 3, "a repeated key keeps one value")
	assert(dex.crown == 5 and dex.compass == 1 and dex.nothing == nil and dex.egg == nil)
	assert(next(Collection.decode("")) == nil and next(Collection.decode(nil :: any)) == nil)
end)

return true
