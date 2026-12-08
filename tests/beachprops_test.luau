-- Камни и ракушки пляжа (Config/BeachProps): 46 камней и 40 ракушек, только 8 моделей, разумные размеры, не на местах появления. Без Roblox API.
local harness = require("./harness")
local cfg = require("../src/shared/Config/BeachProps")
local island = require("../src/shared/Config/Island")
local Layout = require("../src/shared/Layout")

local test = harness.test
local layout = Layout.new(island)

local function longest(s)
	return math.max(s.sx, s.sy, s.sz)
end

test("beach props: 46 rocks from rock_1..4 and 40 shells from seashell_1..4", function()
	assert(#cfg.Rocks.Spots == 46, "rocks " .. #cfg.Rocks.Spots)
	assert(#cfg.Shells.Spots == 40, "shells " .. #cfg.Shells.Spots)
	for i, s in cfg.Rocks.Spots do
		assert(string.find(s.m, "^rock_[1-4]$"), "rock " .. i .. " model " .. tostring(s.m))
	end
	for i, s in cfg.Shells.Spots do
		assert(string.find(s.m, "^seashell_[1-4]$"), "shell " .. i .. " model " .. tostring(s.m))
	end
end)

test("beach props: rocks 1..11 studs, only big ones solid; shells small and never solid", function()
	for i, s in cfg.Rocks.Spots do
		local L = longest(s)
		assert(L >= 1 and L <= 11, "rock " .. i .. " size " .. L)
		assert((L >= 2.5) == (s.solid == true), "rock " .. i .. " solid flag does not match its size " .. L)
	end
	for i, s in cfg.Shells.Spots do
		local L = longest(s)
		assert(L >= 0.5 and L <= 1.2, "shell " .. i .. " size " .. L)
		assert(not s.solid, "shell " .. i .. " is solid")
	end
	assert(cfg.Shells.Shadow == false, "shells must not cast shadows")
end)

test("beach props: shells keep 7 studs apart and stay off the spawn spots", function()
	local spots = cfg.Shells.Spots
	for i, s in spots do
		for j = i + 1, #spots do
			local o = spots[j]
			assert((s.x - o.x) ^ 2 + (s.z - o.z) ^ 2 >= 7 ^ 2, ("shells %d and %d too close"):format(i, j))
		end
		for b = 1, island.MaxPlayers do
			local p = layout:spawnPosition(b)
			assert(math.abs(s.x - p.x) >= 8 or math.abs(s.z - p.z) >= 8, ("shell %d on spawn %d"):format(i, b))
		end
	end
end)

return true
