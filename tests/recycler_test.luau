-- Перерабатывающая машина: размеры, точки, движения дверцы и тюка во времени, хронометраж. Без Roblox API.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Recycler")
local anim = require("../src/shared/Config/RecyclerAnim")
local Recycler = require("../src/shared/Recycler")
local Geo = require("../src/shared/Geo")
local island = require("../src/shared/Config/Island")
local lootCfg = require("../src/shared/Config/Loot")

local test = harness.test

test("recycler: machine is scaled to the configured width and keeps proportions", function()
	local w, h = table.unpack(Recycler.size(cfg))
	assert(math.abs(w - cfg.Width) < 1e-9)
	assert(math.abs(h / w - cfg.Parts.Body.size[2] / cfg.Parts.Body.size[1]) < 1e-9)
end)

test("recycler: the intake is wide enough for a bag, the bag fits inside", function()
	local door = Recycler.partSize(cfg, "Door")
	assert(door[1] >= 2.4 and door[3] >= 2.4, "intake lid narrower than the bag: " .. door[1] .. " x " .. door[3])
end)

test("recycler: intake, output and exit lie within the machine footprint, output is away from intake", function()
	local w, _, d = table.unpack(Recycler.size(cfg))
	local i, o, e = Recycler.intake(cfg), Recycler.output(cfg), Recycler.exit(cfg)
	for _, p in { i, o, e } do
		assert(math.abs(p[1]) <= w / 2 + 1e-9 and math.abs(p[3]) <= d / 2 + 1e-9)
	end
	assert(math.abs(i[1] - o[1]) > w / 4, "output must be on the other end of the machine")
end)

test("geo: within is inclusive at the radius and false beyond it", function()
	assert(Geo.within({ 0, 0, 0 }, { 3, 0, 4 }, 5))
	assert(not Geo.within({ 0, 0, 0 }, { 3, 0, 4.1 }, 5))
	assert(Geo.within({ 1, 2, 3 }, { 1, 2, 3 }, 0.1))
end)

test("recycler: the door starts closed, opens, and is closed again by the end of its animation", function()
	local k = Recycler.scale(cfg) * 100
	local function len(v)
		return math.sqrt(v[1] ^ 2 + v[2] ^ 2 + v[3] ^ 2)
	end
	assert(len(Recycler.doorOffset(cfg, anim, 0)) < 1e-9)
	local mid = len(Recycler.doorOffset(cfg, anim, 1.5))
	assert(mid > 0.5 * k * 0.8, "door barely moves: " .. mid)
	assert(len(Recycler.doorOffset(cfg, anim, 3.0)) < 0.05 * k, "door did not close")
	assert(len(Recycler.doorOffset(cfg, anim, 99)) < 0.05 * k, "door must stay closed after the animation")
end)

test("recycler: the left container is cut off and the bale that rode into it is gone", function()
	assert(cfg.Parts.Bale == nil and (anim :: any).bale == nil)
	assert(Recycler.size(cfg)[1] <= 26, "still too wide: " .. Recycler.size(cfg)[1])
end)

test("recycler: the bag is aimed at the tray: the intake point lies under the lid", function()
	local i = Recycler.intake(cfg) -- локальные оси корпуса, как у partOffset
	local o, size = Recycler.partOffset(cfg, "Door"), Recycler.partSize(cfg, "Door")
	assert(math.abs(i[1] - o[1]) <= size[1] / 2, "intake beside the tray: " .. i[1] .. " vs lid " .. o[1])
	local open = o[3] + Recycler.doorOffset(cfg, anim, 1.5)[3] -- дверца выдвигается вперёд, как ящик
	assert(math.abs(i[3] - open) <= size[3] / 2, "intake far from the open tray: " .. i[3] .. " vs " .. open)
end)

test("recycler: a throw roughly at the machine or the tray is assisted, a throw well beside it is not", function()
	local o, size = Recycler.partOffset(cfg, "Door"), Recycler.partSize(cfg, "Door")
	local coverZ = o[3] + Recycler.doorOffset(cfg, anim, Recycler.CLOSED_AT)[3]
	local body = Recycler.size(cfg)
	assert(Recycler.aimsAt(cfg, anim, { o[1], 0, coverZ }), "the open tray centre")
	assert(Recycler.aimsAt(cfg, anim, Recycler.intake(cfg)), "the intake point")
	assert(Recycler.aimsAt(cfg, anim, { 0, 0, 0 }), "the machine body")
	assert(Recycler.aimsAt(cfg, anim, { o[1] + size[1] / 2 + cfg.AimAssist - 0.01, 0, coverZ }), "within the assist of the tray")
	assert(not Recycler.aimsAt(cfg, anim, { body[1] / 2 + cfg.AimAssist + 2, 0, coverZ }), "far to the side")
	assert(not Recycler.aimsAt(cfg, anim, { o[1], 0, coverZ + body[3] / 2 + cfg.AimAssist + 2 }), "far in front")
	assert(cfg.AimAssist >= 1 and cfg.AimAssist <= 5, "assist must help, not suck bags in from afar")
end)

test("recycler: a throw lands inside the tray, on its floor, not on the rim", function()
	local o, size = Recycler.partOffset(cfg, "Door"), Recycler.partSize(cfg, "Door")
	local coverZ = o[3] + Recycler.doorOffset(cfg, anim, Recycler.CLOSED_AT)[3]
	local far = Recycler.trayLanding(cfg, anim, { o[1] + 99, 0, coverZ - 99 })
	assert(math.abs(far[1] - (o[1] + size[1] / 2 - cfg.LandInset)) < 1e-9 and math.abs(far[3] - (coverZ - size[3] / 2 + cfg.LandInset)) < 1e-9, "pulled in from the rim")
	local mid = Recycler.trayLanding(cfg, anim, { o[1], 0, coverZ })
	assert(math.abs(mid[1] - o[1]) < 1e-9 and math.abs(mid[3] - coverZ) < 1e-9, "a throw inside stays where it is")
	assert(mid[2] < o[2], "the floor is lower than the lid")
	assert(cfg.LandInset >= 1.2, "the bag is 2.4 wide: closer to the rim than 1.2 it sticks out through the side")
	assert(size[3] > 2 * cfg.LandInset and size[1] > 2 * cfg.LandInset, "the tray must be wider than the inset on both sides")
end)

test("recycler: the bag in the tray is whole at first, then squashes under the lid to a size that fits under it", function()
	local q = cfg.BagSquash
	assert(Recycler.bagScale(cfg, 0) == 1 and Recycler.bagScale(cfg, q.From) == 1)
	assert(math.abs(Recycler.bagScale(cfg, Recycler.CLOSED_AT) - q.Scale) < 1e-9 and Recycler.bagScale(cfg, 99) == q.Scale)
	assert(Recycler.bagScale(cfg, (q.From + Recycler.CLOSED_AT) / 2) < 1 and Recycler.bagScale(cfg, (q.From + Recycler.CLOSED_AT) / 2) > q.Scale)
	assert(q.From < Recycler.CLOSED_AT and q.Scale > 0 and q.Scale < 1)
	assert(2.4 * q.Scale <= 1.0, "the bag under the closed lid must be lower than the gap (about 1 stud)")
end)

test("recycler: the lid covers the tray exactly when the bag has been taken in", function()
	local done = Recycler.duration(cfg)
	assert(Recycler.CLOSED_AT > 0 and Recycler.CLOSED_AT < done, "the lid closes before the box rolls out")
	local peak = 0
	for t = 0, 3, 0.05 do
		peak = math.max(peak, math.abs(Recycler.doorOffset(cfg, anim, t)[3]))
	end
	assert(math.abs(math.abs(Recycler.doorOffset(cfg, anim, Recycler.CLOSED_AT)[3]) - peak) < 0.2, "at CLOSED_AT the lid is at the end of its travel")
end)

test("recycler: the box rolls out after the door has finished its movement", function()
	local done = Recycler.duration(cfg)
	local doorEnd = (#anim.door.keys - 1) * anim.door.step / anim.fps
	assert(done >= doorEnd and done < 10, "duration " .. done .. " door ends " .. doorEnd)
	assert(cfg.Timing.FlyTime == nil and cfg.Timing.SinkTime == nil, "the bag no longer flies inside the machine")
end)

return true
