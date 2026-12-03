-- Вьюмодель первого лица: руки в синих рукавах и сетка-мешок перед камерой, покачивание от скорости. Без Roblox API.
local harness = require("./harness")
local VM = require("../src/shared/ViewmodelModel")

local test = harness.test

test("viewmodel: parts are ArmLeft and ArmRight in front of and below the camera; the bag sits between them", function()
	local byName = {}
	for _, p in VM.parts() do
		byName[p.name] = p
		assert(p.offset.z < 0, p.name .. " is behind the camera (camera looks along -Z)")
		assert(p.offset.y < 0, p.name .. " is not below the eye line")
		assert(#p.size == 3 and #p.color == 3)
	end
	assert(byName.ArmLeft and byName.ArmRight and not byName.Net, "the bag comes from BagView, not a placeholder part")
	local b = VM.BagOffset
	assert(b.z < 0 and b.y < 0 and byName.ArmLeft.offset.x < b.x and b.x < byName.ArmRight.offset.x, "bag is not between the arms")
	assert(byName.ArmLeft.offset.x < 0 and byName.ArmRight.offset.x > 0, "arms are on the wrong sides")
	assert(byName.ArmLeft.color[3] > byName.ArmLeft.color[1], "sleeves are not blue")
end)

test("viewmodel: sway is deterministic, small, grows with speed but is capped", function()
	local a, b = VM.sway(0, 1.3), VM.sway(0, 1.3)
	assert(a.x == b.x and a.y == b.y)
	local still, fast, huge = VM.sway(0, 0.7), VM.sway(40, 0.7), VM.sway(4000, 0.7)
	local function mag(s)
		return math.sqrt(s.x * s.x + s.y * s.y)
	end
	assert(mag(still) <= 0.2, "idle sway too big")
	assert(math.abs(huge.x) <= VM.MaxSway and math.abs(huge.y) <= VM.MaxSway, "sway is not capped")
	local best = 0
	for i = 0, 20 do
		best = math.max(best, mag(VM.sway(40, i * 0.31)))
	end
	local bestStill = 0
	for i = 0, 20 do
		bestStill = math.max(bestStill, mag(VM.sway(0, i * 0.31)))
	end
	assert(best > bestStill, "faster swimming does not sway more")
end)

return true
