-- Бросок мешка: сила от времени зажатия, дальность, время полёта и дуга. Без Roblox API.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Throw")
local Throw = require("../src/shared/Throw")

local test = harness.test

test("throw: power grows with the hold time from 0 to 1 and is clamped", function()
	assert(Throw.power(cfg, -1) == 0 and Throw.power(cfg, 0) == 0)
	assert(math.abs(Throw.power(cfg, cfg.ChargeTime / 2) - 0.5) < 1e-9)
	assert(Throw.power(cfg, cfg.ChargeTime) == 1 and Throw.power(cfg, 99) == 1)
end)

test("throw: distance goes from the min to the max with power, never beyond them", function()
	assert(Throw.distance(cfg, 0) == cfg.MinDist and Throw.distance(cfg, 1) == cfg.MaxDist)
	assert(Throw.distance(cfg, -5) == cfg.MinDist and Throw.distance(cfg, 7) == cfg.MaxDist)
	assert(Throw.distance(cfg, 0.25) < Throw.distance(cfg, 0.75))
	assert(cfg.MaxDist >= 3 * cfg.MinDist, "a strong throw must be clearly longer than a light one")
end)

test("throw: a longer throw flies longer, but never less than the minimum flight time", function()
	assert(Throw.flightTime(cfg, cfg.MinDist) >= cfg.MinFlight)
	assert(Throw.flightTime(cfg, cfg.MaxDist) > Throw.flightTime(cfg, cfg.MinDist))
	assert(Throw.flightTime(cfg, cfg.MaxDist) <= 2, "flight over 2 seconds feels sluggish")
end)

test("throw: the arc starts and ends exactly at its points and is highest in the middle", function()
	local a, b = { 0, 5, 0 }, { 30, 1, 40 }
	local s, e, m = Throw.point(a, b, 6, 0), Throw.point(a, b, 6, 1), Throw.point(a, b, 6, 0.5)
	for k = 1, 3 do
		assert(math.abs(s[k] - a[k]) < 1e-9 and math.abs(e[k] - b[k]) < 1e-9)
	end
	assert(math.abs(m[2] - ((a[2] + b[2]) / 2 + 6)) < 1e-9, "the peak is Peak above the middle of the chord")
	assert(Throw.point(a, b, 6, 0.3)[2] < m[2] and Throw.point(a, b, 6, 0.7)[2] < m[2])
	assert(Throw.point(a, b, 6, -1)[1] == a[1] and Throw.point(a, b, 6, 2)[1] == b[1], "f is clamped to 0..1")
end)

test("throw: the peak height grows with the distance but is capped", function()
	assert(Throw.peak(cfg, cfg.MinDist) < Throw.peak(cfg, cfg.MaxDist))
	assert(Throw.peak(cfg, 1000) <= cfg.MaxPeak)
end)

test("throw: the thrown bag is smaller than the one in the hands, but still visible", function()
	assert(cfg.BagScale > 0.3 and cfg.BagScale < 1)
end)

return true
