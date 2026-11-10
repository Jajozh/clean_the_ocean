-- Контракт экономики: рост цен, убывающая удача, офлайн-потолок, детерминизм симуляции, окна контрольных точек.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Economy")
local Economy = require("../src/shared/Economy")

local test = harness.test

test("economy: upgrade cost grows 1.3-1.5x per level for endless upgrades", function()
	for id, u in cfg.Upgrades do
		for n = 0, 29 do
			local a, b = Economy.upgradeCost(cfg, id, n), Economy.upgradeCost(cfg, id, n + 1)
			assert(b > a, id .. " cost does not grow at level " .. n)
			local r = b / a
			assert(r >= 1.3 and r <= 1.5, ("%s growth %.3f at level %d"):format(id, r, n))
		end
		assert(Economy.upgradeCost(cfg, id, 0) == u.base)
	end
end)

test("economy: luck is diminishing and below 1", function()
	local prev, prevGain = 0, math.huge
	for raw = 10, 1000, 10 do
		local l = Economy.luck(cfg, raw)
		assert(l > prev and l < 1, "luck not increasing or >= 1 at " .. raw)
		local gain = l - prev
		assert(gain < prevGain + 1e-12, "luck gain is not diminishing at " .. raw)
		prev, prevGain = l, gain
	end
	assert(Economy.luck(cfg, 0) == 0)
end)

test("economy: offline income is capped", function()
	local rate = 100
	local cap = rate * cfg.Player.OfflineCapHours * 60
	assert(Economy.offlineIncome(cfg, rate, 60) == rate * 60)
	assert(Economy.offlineIncome(cfg, rate, cfg.Player.OfflineCapHours * 60) == cap)
	assert(Economy.offlineIncome(cfg, rate, 100000) == cap)
	assert(Economy.offlineIncome(cfg, rate, 0) == 0)
end)

test("economy: item income grows with rarity and quality", function()
	for r = 1, #cfg.Rarity do
		for q = 1, #cfg.Quality.mult - 1 do
			assert(Economy.itemIncome(cfg, r, q + 1) > Economy.itemIncome(cfg, r, q))
		end
		if r > 1 then
			assert(Economy.itemIncome(cfg, r, 1) > Economy.itemIncome(cfg, r - 1, 1))
		end
	end
	assert(Economy.itemIncome(cfg, 3, 5) > Economy.itemIncome(cfg, 3, 1))
end)

test("economy: expected polish cost rises with level", function()
	local prev = 0
	for lvl = 2, #cfg.Quality.mult do
		local c = Economy.polishExpectedCost(cfg, lvl)
		assert(c > prev, "expected cost does not rise at level " .. lvl)
		prev = c
	end
	assert(Economy.polishExpectedCost(cfg, 1) == 0)
end)

test("economy: simulation is deterministic", function()
	local a, b = Economy.simulate(cfg), Economy.simulate(cfg)
	assert(a.totalMinutes == b.totalMinutes)
	for _, m in cfg.Milestones do
		assert(a.milestones[m.id] == b.milestones[m.id], "milestone differs: " .. m.id)
	end
end)

test("economy: every milestone is reached inside its window, in order", function()
	local r = Economy.simulate(cfg)
	local last = 0
	for _, m in cfg.Milestones do
		local t = r.milestones[m.id]
		assert(t ~= nil, "milestone never reached: " .. m.id)
		assert(t >= m.min and t <= m.max, ("%s at %.1f min, window %d..%d"):format(m.id, t, m.min, m.max))
		assert(t >= last - 1e-9 or m.id == "floor_2" or m.id == "suit_2", "milestones out of order at " .. m.id)
		last = math.max(last, t)
	end
	assert(r.totalMinutes >= 600 and r.totalMinutes <= 1200, "first rebirth after " .. r.totalMinutes .. " min")
end)

return true
