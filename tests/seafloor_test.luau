-- Подводный мир: детерминизм, бюджет, зоны глубины, лежат на дне, не в расщелине; заглушки растений по уровням.
local harness = require("./harness")
local cave = require("../src/shared/Config/Cave")
local cfg = require("../src/shared/Config/Seafloor")
local Cave = require("../src/shared/Cave")
local Seafloor = require("../src/shared/Seafloor")

local test = harness.test
local items = Seafloor.generate(cave, cfg)
local P = cfg.Plants

test("seafloor: deterministic, every built kind placed up to its count, skipped kinds absent", function()
	local again = Seafloor.generate(cave, cfg)
	assert(#again == #items)
	for i, it in items do
		assert(again[i].x == it.x and again[i].z == it.z and again[i].kind == it.kind and again[i].species == it.species)
	end
	local by = {}
	for _, it in items do
		by[it.kind] = (by[it.kind] or 0) + 1
	end
	for name, k in cfg.Kinds do
		if k.skip then
			assert(by[name] == nil, name .. " should not be built")
		else
			assert((by[name] or 0) >= k.count * 0.9, ("%s: %d of %d"):format(name, by[name] or 0, k.count))
		end
	end
end)

test("seafloor: plant counts per level (many on level 1, fewer on 2, a handful in the cave)", function()
	local per = { 0, 0, 0 }
	for _, it in items do
		if it.kind == "plant" then
			per[it.level] += 1
		end
	end
	for level = 1, 3 do
		assert(per[level] == P.Levels[level].count, ("level %d: %d of %d"):format(level, per[level], P.Levels[level].count))
	end
	assert(per[1] > per[2] and per[2] > per[3])
end)

test("seafloor: part budget stays under 3000", function()
	assert(#items < 3000, "parts " .. #items)
end)

test("seafloor: items sit on the floor (rocks slightly sunk) in their depth zone", function()
	for _, it in items do
		if it.kind == "plant" then
			local floor = if it.cave then Cave.chamberFloorY(cave, it.x, it.z) else Cave.floorY(cave, it.x, it.z)
			assert(floor and it.y == floor, it.species .. " off the floor")
			local s = P.Species[it.species]
			local depth = cave.WaterTop - floor
			assert(depth >= s.depth[1] and depth <= s.depth[2], ("%s at depth %.1f"):format(it.species, depth))
			assert(s.weight[it.level] > 0, it.species .. " on level " .. it.level)
			assert(s.Variants[it.variant], it.species .. " variant " .. tostring(it.variant))
			if it.shape == "tall" then
				assert(it.h > it.w, it.species .. " tall placeholder is not tall")
			else
				assert(it.h == it.w, it.species .. " box placeholder is not a cube")
			end
			continue
		end
		local k = cfg.Kinds[it.kind]
		if k.region == "chamber" then
			local floor = Cave.chamberFloorY(cave, it.x, it.z)
			assert(floor and it.y <= floor + 1e-9 and it.y >= floor - it.size * 0.3 and it.z >= Cave.chamberStart(cave), "deep rock off the cave floor")
		else
			local floor = Cave.floorY(cave, it.x, it.z)
			assert(it.y <= floor + 1e-9 and it.y >= floor - it.size * 0.3, it.kind .. " floats or is buried")
			local depth = cave.WaterTop - floor
			assert(depth >= k.depth[1] and depth <= k.depth[2], ("%s at depth %.1f"):format(it.kind, depth))
		end
		assert(math.abs(it.x) <= cave.X - cfg.Margin + 1e-9)
		assert(it.size >= k.size[1] - 1e-9 and it.size <= k.size[2] + 1e-9)
	end
end)

test("seafloor: nothing in or next to the crevice; level 2 plants stay in front of the net", function()
	local cr = cave.Crevices[1]
	for _, it in items do
		if it.cave then
			continue -- растения пещеры лежат на её дне под входом
		end
		local inside = math.abs(it.x) < cr.half + cfg.CreviceGap and it.z > cr.z0 - cfg.CreviceGap and it.z < cr.z1 + cfg.CreviceGap
		assert(not inside, (it.species or it.kind) .. " in the crevice")
		if it.kind == "plant" and it.level == 2 then
			assert(it.z <= P.Levels[2].zTo, "level 2 plant behind the net")
		end
	end
end)

test("seafloor: the cave has a group in the light spot under the entrance and rare ones further out", function()
	local C = P.Levels[3]
	local lx, lz = Seafloor.lightSpot(cave)
	local inner, outer = 0, {}
	for _, it in items do
		if it.cave then
			local d = math.sqrt((it.x - lx) ^ 2 + (it.z - lz) ^ 2)
			assert(d <= C.Outer + 1e-9, "cave plant too far from the light")
			if d <= C.Radius then
				inner += 1
			else
				table.insert(outer, it)
			end
		end
	end
	assert(inner >= C.Inner, "plants in the light " .. inner)
	for i, a in outer do
		for j = i + 1, #outer do
			local b = outer[j]
			assert((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2 >= C.Gap ^ 2, "rare plants too close")
		end
	end
end)

test("seafloor: rock patches only in deep water, sand in the shallows", function()
	assert(Cave.patchMaterial(cave, 0, cave.ZNorth + 5) == "Sand")
	local rocks = 0
	for x = -120, 120, 8 do
		for z = 200, 440, 8 do
			if Cave.patchMaterial(cave, x, z) == "Rock" then
				rocks += 1
			end
		end
	end
	assert(rocks > 0 and rocks < 0.6 * (31 * 31), "rock patch share " .. rocks)
end)

return true
