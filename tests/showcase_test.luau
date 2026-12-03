-- Подиум и редкая находка: размеры вещи и подиума, посадка вещи на подиум, согласованность с лутом. Без Roblox API.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Showcase")
local Showcase = require("../src/shared/Showcase")
local lootCfg = require("../src/shared/Config/Loot")
local models = require("../src/shared/Config/TrashModels")
local island = require("../src/shared/Config/Island")

local test = harness.test

test("showcase: five distinct wear textures and weights, one per tier", function()
	assert(#cfg.Compass.Textures == 5 and #cfg.Weights == 5)
	local seen = {}
	for _, t in cfg.Compass.Textures do
		assert(not seen[t], "duplicate texture " .. t)
		seen[t] = true
	end
end)

test("showcase: podium fits its 5x5 slot and keeps proportions", function()
	local w, h, d = table.unpack(Showcase.podiumSize(cfg))
	assert(w <= 5 and d <= 5 and math.abs(w - d) < 1e-9 and math.abs(w - cfg.PodiumWidth) < 1e-9)
	assert(math.abs(h / w - cfg.Podium.size[2] / cfg.Podium.size[1]) < 1e-9)
end)

test("showcase: the item stands above the podium top with the configured gap, centred over it", function()
	local _, ph = table.unpack(Showcase.podiumSize(cfg))
	local _, ih = table.unpack(Showcase.itemSize(cfg))
	assert(math.abs(ih - cfg.Compass.Height) < 1e-9)
	assert(math.abs(Showcase.itemOffsetY(cfg) - (ph / 2 + cfg.Gap + ih / 2)) < 1e-9)
end)

test("showcase: compass is no longer lying in the loot (it comes from recycling)", function()
	for _, t in lootCfg.Types do
		assert(t.id ~= "compass")
	end
	assert(models.Compass == nil)
end)

-- подставной источник случайных: отдаёт значения по очереди
local function seq(...)
	local v, i = { ... }, 0
	return function()
		i += 1
		return v[i]
	end
end

test("showcase: recycling a full bag finds nothing when the chance roll misses, and the item when it hits", function()
	assert(Showcase.rollFind(cfg, 25, 25, seq(cfg.FindChance + 0.01, 0, 0)) == nil)
	local name, q = Showcase.rollFind(cfg, 25, 25, seq(0, 0, 0))
	assert(name == "compass" and q == 1)
	local _, worst = Showcase.rollFind(cfg, 25, 25, seq(0, 0, 0.9999))
	assert(worst == 5)
end)

test("showcase: a half-full bag halves the chance, an empty one finds nothing", function()
	local roll = cfg.FindChance * 0.5 - 0.001
	assert(Showcase.rollFind(cfg, 12.5, 25, seq(roll, 0, 0)) ~= nil)
	assert(Showcase.rollFind(cfg, 12.5, 25, seq(roll + 0.002, 0, 0)) == nil)
	assert(Showcase.rollFind(cfg, 0, 25, seq(0, 0, 0)) == nil)
	assert(Showcase.rollFind(cfg, 99, 25, seq(cfg.FindChance - 0.001, 0, 0)) ~= nil, "over capacity must not raise the chance past FindChance")
end)

test("showcase: item label names the thing and its wear tier", function()
	assert(Showcase.label(cfg, { name = "compass", q = 3 }) == "Компас · износ 3")
end)

test("showcase: first showcase slot exists on every base", function()
	local n = 0
	for _, s in island.Slots do
		if s.slotType == "Showcase" then
			n += 1
		end
	end
	assert(n >= 1)
end)

return true
