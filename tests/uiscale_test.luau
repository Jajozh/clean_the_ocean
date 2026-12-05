-- Масштаб окон под экран: на телефоне окно уменьшается, на большом экране остаётся как есть.
local harness = require("./harness")
local UiScale = require("../src/shared/UiScale")

local test = harness.test

test("uiscale: a window that fits is not scaled, one that does not is shrunk to fit with a margin", function()
	assert(UiScale.fit(1920, 1080, 900, 600) == 1)
	local s = UiScale.fit(640, 360, 900, 600)
	assert(s < 1 and 900 * s <= 640 and 600 * s <= 360)
	assert(math.abs(UiScale.fit(800, 2000, 900, 600) - 800 * UiScale.MARGIN / 900) < 1e-9, "the width is the limit")
end)

test("uiscale: never zero or negative, even for a tiny or empty viewport", function()
	assert(UiScale.fit(0, 0, 900, 600) >= UiScale.MIN)
	assert(UiScale.fit(100, 50, 900, 600) >= UiScale.MIN)
end)

test("uiscale: a window larger than the screen never gets scaled up", function()
	assert(UiScale.fit(5000, 5000, 100, 100) == 1)
end)

return true
