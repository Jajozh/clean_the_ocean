-- Выдача баз и табличка над базой. Без Roblox API.
local harness = require("./harness")
local BaseAssign = require("../src/shared/BaseAssign")
local cfg = require("../src/shared/Config/Island")
local Layout = require("../src/shared/Layout")

local test = harness.test
local layout = Layout.new(cfg)

test("base assign: the first free base is taken, a freed one is reused, nil when all are taken", function()
	assert(BaseAssign.pick({}, 4) == 1)
	assert(BaseAssign.pick({ [1] = true }, 4) == 2)
	assert(BaseAssign.pick({ [1] = true, [3] = true }, 4) == 2)
	assert(BaseAssign.pick({ [1] = true, [2] = true, [3] = true }, 4) == 4)
	assert(BaseAssign.pick({ [1] = true, [2] = true, [3] = true, [4] = true }, 4) == nil)
	assert(BaseAssign.pick({ [1] = false }, 4) == 1)
end)

test("base sign: stands over the middle of the base platform (deck and wing), above everything on it", function()
	for i = 1, cfg.MaxPlayers do
		local s, d, w = layout:signPosition(i), layout:platform(i), layout:wing(i)
		assert(math.abs(s.x - (w.minX + d.maxX) / 2) < 1e-9, "sign is not in the middle of the base " .. i)
		assert(s.z >= d.minZ and s.z <= d.maxZ, "sign is outside the base depth")
		assert(s.y >= 14, "the sign must be above the machines (about 13 studs)")
	end
	for i = 1, cfg.MaxPlayers - 1 do
		assert(layout:signPosition(i).x < layout:signPosition(i + 1).x, "signs go in the same order as the bases")
	end
end)

return true
