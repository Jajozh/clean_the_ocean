-- Фауна: косяки рыб и медузы как чистая функция времени. Чистый Luau.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Island")
local Layout = require("../src/shared/Layout")
local Seabed = require("../src/shared/Seabed")
local Fauna = require("../src/shared/Fauna")

local test = harness.test
local layout = Layout.new(cfg)
local sb = Seabed.new(cfg, layout)
local swim = layout:swim()
local Floors = cfg.Sea.Floors
local WATER_Y = -2
local schools = Fauna.schools(cfg, sb)

local function bounds(level: number)
	return if level == 1 then 0 else Floors[level - 1], Floors[level]
end

local function eachPos(fn: (any, number, number, any) -> ())
	for _, s in schools do
		for i = 1, s.count do
			for step = 0, 240 do
				local t = step * 0.5
				fn(s, i, t, Fauna.positionAt(s, i, t))
			end
		end
	end
end

test("fauna: deterministic, seed changes it", function()
	local a, b = Fauna.schools(cfg, sb), Fauna.schools(cfg, sb)
	assert(#a == #b)
	for k, s in a do
		for f, v in s do
			assert(b[k][f] == v, "field " .. f)
		end
	end
	local other = table.clone(cfg)
	other.Seed = cfg.Seed + 1
	local c = Fauna.schools(other, sb)
	local same = #c == #a
	for k, s in a do
		if c[k] and (c[k].cx ~= s.cx or c[k].cz ~= s.cz) then
			same = false
		end
	end
	assert(not same, "seed ignored")
end)

test("fauna: school fields and counts", function()
	local fish, jellyGroups, jellies = 0, 0, 0
	for _, s in schools do
		for _, f in { "id", "level", "kind", "count", "cx", "cy", "cz", "radius", "speed", "phase" } do
			assert(s[f] ~= nil, "missing " .. f)
		end
		if s.kind == "fish" then
			assert(s.level <= 2 and s.count >= 6 and s.count <= 12)
			fish += 1
		else
			assert(s.kind == "jelly" and s.level == 3 and s.count >= 1 and s.count <= 2)
			jellyGroups += 1
			jellies += s.count
		end
	end
	assert(fish >= 6, "fish schools " .. fish)
	assert(jellyGroups >= 5 and jellies >= 5 and jellies <= 8, "jellies " .. jellies)
end)

test("fauna: inside swim and own layer", function()
	eachPos(function(s, _, t, p)
		assert(p.x >= swim.minX + 6 and p.x <= swim.maxX - 6 and p.z >= swim.minZ + 6 and p.z <= swim.maxZ - 6, "swim " .. s.id .. " t=" .. t)
		local from, to = bounds(s.level)
		local depth = WATER_Y - p.y
		assert(depth >= from + 4 and depth <= to - 4, "depth " .. depth .. " school " .. s.id)
	end)
end)

test("fauna: nobody inside pillars", function()
	eachPos(function(s, _, t, p)
		for _, q in sb:pillars() do
			if math.abs(p.x - q.x) < q.sizeX / 2 and math.abs(p.z - q.z) < q.sizeZ / 2 then
				assert(p.y > q.top, "inside pillar, school " .. s.id)
			end
		end
	end)
end)

test("fauna: continuous in time", function()
	for _, s in schools do
		for i = 1, s.count do
			for step = 0, 1200 do
				local t = step * 0.1
				local a, b = Fauna.positionAt(s, i, t), Fauna.positionAt(s, i, t + 0.1)
				local d = math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2)
				assert(d <= s.speed * 0.1 * 2, "jump school " .. s.id)
			end
		end
	end
end)

return true
