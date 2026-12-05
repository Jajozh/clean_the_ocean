-- Подиум: размеры подиума и согласованность с лутом. Без Roblox API.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Showcase")
local Showcase = require("../src/shared/Showcase")
local lootCfg = require("../src/shared/Config/Loot")
local models = require("../src/shared/Config/TrashModels")

local test = harness.test

test("showcase: podium fits its 5x5 slot and keeps proportions", function()
	local w, h, d = table.unpack(Showcase.podiumSize(cfg))
	assert(w <= 5 and d <= 5 and math.abs(w - d) < 1e-9 and math.abs(w - cfg.PodiumWidth) < 1e-9)
	assert(math.abs(h / w - cfg.Podium.size[2] / cfg.Podium.size[1]) < 1e-9)
end)

test("showcase: compass is no longer lying in the loot (it comes from recycling)", function()
	for _, t in lootCfg.Types do
		assert(t.id ~= "compass")
	end
	assert(models.Compass == nil)
end)

return true
