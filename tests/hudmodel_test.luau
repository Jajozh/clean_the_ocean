-- Модель HUD (метры, шкала глубины, кислород только как вид) без Roblox API.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Hud")
local Layers = require("../src/shared/Config/Layers")
local HudModel = require("../src/shared/HudModel")

local test = harness.test

test("hud: meters = studs * metersPerStud (1 m = 4 studs)", function()
	assert(HudModel.meters(100) == 25)
	assert(HudModel.meters(0) == 0)
	assert(HudModel.meters(-5) == 0, "above water is 0 m")
end)

test("hud: gauge 0..80 m, marker position is clamped to 0..1", function()
	assert(cfg.GaugeMax == 80 and cfg.TickEvery == 10)
	assert(HudModel.gaugePosition(0) == 0 and HudModel.gaugePosition(40) == 0.5 and HudModel.gaugePosition(80) == 1)
	assert(HudModel.gaugePosition(200) == 1 and HudModel.gaugePosition(-3) == 0)
end)

test("hud: level floors sit on the gauge (level 2 ~34 m, level 3 ~76 m)", function()
	local m2, m3 = HudModel.meters(136), HudModel.meters(307)
	assert(math.abs(m2 - 34) < 1 and math.abs(m3 - 76.75) < 1)
	assert(m3 < cfg.GaugeMax)
end)

test("hud: gradient from blue at 0 to violet at the bottom, channels 0..1", function()
	local top, bottom = HudModel.gradientAt(0), HudModel.gradientAt(1)
	assert(top[3] > top[1] and top[3] > top[2], "top is not blue")
	assert(bottom[3] > bottom[2] and bottom[1] > bottom[2], "bottom is not violet")
	for i = 0, 10 do
		for _, c in HudModel.gradientAt(i / 10) do
			assert(c >= 0 and c <= 1)
		end
	end
end)

test("hud: O2 is only a visual: drains under water, refills above, clamped, never errors at 0", function()
	assert(cfg.O2Max == 60)
	local v = cfg.O2Max
	v = HudModel.o2Step(v, 10, true)
	assert(v == cfg.O2Max - 10 * cfg.O2Drain)
	assert(HudModel.o2Step(5, 100, true) == 0, "clamped at 0")
	assert(HudModel.o2Step(5, 100, false) == cfg.O2Max, "clamped at max when refilling")
	assert(HudModel.o2Step(30, 1, false) == 30 + cfg.O2Refill)
end)

test("hud: ring colour green when full, red when low (<= 20%), fraction of max", function()
	local g, r = HudModel.o2Color(1), HudModel.o2Color(0.1)
	assert(g[2] > g[1] and g[2] > g[3], "full is not green")
	assert(r[1] > r[2] and r[1] > r[3], "low is not red")
	assert(HudModel.o2Fraction(30) == 0.5)
end)

test("hud: Layers.metersPerStud agrees with the model", function()
	assert(Layers.metersPerStud == 1 / 4)
end)

return true
