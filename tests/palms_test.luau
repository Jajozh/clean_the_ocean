-- Места пальм (Config/Palms): 20 на горах и 13 на пляже, разумная высота и поворот, не стоят друг в друге. Без Roblox API.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Palms")

local test = harness.test

test("palms: 20 on the hills and 13 on the beach", function()
	local n = { hill = 0, beach = 0 }
	for _, s in cfg.Spots do
		assert(n[s.at] ~= nil, "unknown place " .. tostring(s.at))
		n[s.at] += 1
	end
	assert(n.hill == 20 and n.beach == 13, ("hill %d beach %d"):format(n.hill, n.beach))
end)

test("palms: sensible height and yaw, no two in one spot", function()
	for i, s in cfg.Spots do
		assert(s.h >= 15 and s.h <= 30, "palm " .. i .. " height " .. s.h)
		assert(s.yaw >= 0 and s.yaw < 360, "palm " .. i .. " yaw " .. s.yaw)
		for j = i + 1, #cfg.Spots do
			local o = cfg.Spots[j]
			assert((s.x - o.x) ^ 2 + (s.z - o.z) ^ 2 >= 8 ^ 2 or math.abs(s.y - o.y) > 4, ("palms %d and %d overlap"):format(i, j))
		end
	end
end)

return true
