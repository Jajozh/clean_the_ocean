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
	assert(a.totalMinutes == b.totalMinutes and a.stuckMinutes == b.stuckMinutes)
	for _, m in cfg.Milestones do
		assert(a.milestones[m.id] == b.milestones[m.id], "milestone differs: " .. m.id)
	end
end)

local r = Economy.simulate(cfg)

test("economy: trash is finite, a zone never yields more than Zone.TrashCount", function()
	assert(cfg.Zone.TrashCount == 1500)
	for z = 1, cfg.Zone.Count do
		assert(r.collected[z] <= cfg.Zone.TrashCount + 1e-9, "zone " .. z .. " collected " .. r.collected[z])
		assert(r.collected[z] > 0, "zone " .. z .. " never visited")
	end
	assert(r.milestones.zone1_cleared and r.milestones.zone2_cleared, "zones are not cleared")
end)

test("economy: player never gets stuck waiting for suit 2", function()
	assert(r.stuckMinutes == 0, ("stuck %d min: zone 1 cleared before suit 2 was affordable"):format(r.stuckMinutes))
	assert(r.milestones.suit_2 <= r.milestones.zone1_cleared, "suit 2 bought after zone 1 was cleared")
end)

test("economy: no money for trash, only showcases and selling spare items", function()
	assert(r.income.trash == 0)
	assert(r.income.showcase > 0 and r.income.sell > 0)
	assert(math.abs(r.income.showcase + r.income.sell - r.income.total) < 1e-6, "unknown income source")
end)

test("economy: first bag gives a rare item even in zone 1", function()
	assert(r.firstItemRarity >= 2, "first item rarity " .. tostring(r.firstItemRarity))
end)

test("economy: sell price is SellMinutes of item income", function()
	assert(cfg.Player.SellMinutes >= 3 and cfg.Player.SellMinutes <= 10)
	assert(Economy.sellPrice(cfg, 2, 3) == cfg.Player.SellMinutes * Economy.itemIncome(cfg, 2, 3))
end)

test("economy: every milestone is reached inside its window, in order", function()
	local last = 0
	for _, m in cfg.Milestones do
		local t = r.milestones[m.id]
		assert(t ~= nil, "milestone never reached: " .. m.id)
		assert(t >= m.min and t <= m.max, ("%s at %.1f min, window %d..%d"):format(m.id, t, m.min, m.max))
	end
	local m = r.milestones
	assert(m.first_showcase <= m.bag_40 + 1e-9 and m.floor_2 <= m.floor_3, "milestones out of order")
	assert(m.zone1_cleared <= m.zone2_cleared and m.suit_2 <= m.zone2_cleared, "zones out of order")
	assert(m.floor_2 <= m.all_showcases_filled and m.floor_3 <= m.all_showcases_filled, "floors after full showcases")
end)

return true
