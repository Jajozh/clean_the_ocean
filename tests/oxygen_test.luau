-- Кислород заплыва: расход под водой, пополнение на суше, предел с бонусом апгрейда, потеря мусора при автовсплытии.
local harness = require("./harness")
local cfg = require("../src/shared/Oxygen/Config")
local Oxygen = require("../src/shared/Oxygen")
local econ = require("../src/shared/Economy/Config")
local lootCfg = require("../src/shared/Config/Loot")

local test = harness.test

test("oxygen: start supply is the tank of level 0 from the economy document (30 s)", function()
	assert(cfg.Max == econ.Upgrades.tank.value[1] and cfg.Max == 30)
	assert(cfg.Max / cfg.Drain == 30)
end)

test("oxygen: drains under water, refills above, clamped to 0..max", function()
	assert(Oxygen.step(cfg, cfg.Max, 10, true) == cfg.Max - 10 * cfg.Drain)
	assert(Oxygen.step(cfg, 5, 100, true) == 0, "clamped at 0")
	assert(Oxygen.step(cfg, 5, 100, false) == cfg.Max, "clamped at max")
	assert(Oxygen.step(cfg, 10, 1, false) == 10 + cfg.Refill)
end)

test("oxygen: the cold depth drains 1.5 times faster", function()
	assert(Oxygen.step(cfg, 30, 10, true, 0, 1.5) == 30 - 10 * 1.5)
	assert(Oxygen.step(cfg, 30, 10, false, 0, 1.5) == 30, "above water the multiplier is not used")
end)

test("oxygen: upgrade bonus raises the cap and a larger tank lasts longer", function()
	assert(Oxygen.max(cfg, 0) == cfg.Max)
	assert(Oxygen.max(cfg, 0.5) == cfg.Max * 1.5)
	assert(Oxygen.step(cfg, 1000, 0, false, 0.5) == Oxygen.max(cfg, 0.5), "value above the cap is clamped")
end)

test("oxygen: depleted only at zero, and it refills out of zero", function()
	assert(Oxygen.depleted(0) and not Oxygen.depleted(0.1))
	local v = Oxygen.step(cfg, 0, 1, true)
	assert(v == 0 and Oxygen.depleted(v), "stays at zero under water")
	assert(not Oxygen.depleted(Oxygen.step(cfg, 0, 1, false)))
end)

test("oxygen: underwater means the head is below the surface", function()
	assert(Oxygen.isUnderwater(lootCfg.SurfaceY, lootCfg.SurfaceY - 0.1))
	assert(not Oxygen.isUnderwater(lootCfg.SurfaceY, lootCfg.SurfaceY + 0.1))
	assert(not Oxygen.isUnderwater(lootCfg.SurfaceY, lootCfg.SurfaceY), "exactly at the surface is not under water")
end)

test("oxygen: running out loses about half of the bag, whole items, never more than it holds", function()
	assert(Oxygen.lost(cfg, 0) == 0)
	assert(Oxygen.lost(cfg, 25) == 12, "half of a full bag rounded down")
	assert(Oxygen.lost(cfg, 1) == 0)
	for bag = 0, 60 do
		local l = Oxygen.lost(cfg, bag)
		assert(l >= 0 and l <= bag and l == math.floor(l))
	end
end)

test("oxygen: ring is green when fine, yellow at 25%, red at 10%", function()
	local ok, warn, low = Oxygen.color(cfg, 1), Oxygen.color(cfg, cfg.Warn), Oxygen.color(cfg, cfg.Low)
	assert(ok[2] > ok[1] and ok[2] > ok[3], "green when fine")
	assert(warn[1] > 0.9 and warn[2] > 0.7 and warn[3] < 0.3, "yellow at the warn level")
	assert(low[1] > low[2] and low[1] > low[3] and low[2] < 0.3, "red at the low level")
	assert(cfg.Low < cfg.Warn)
end)

return true
