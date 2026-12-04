-- Подводный мир: детерминизм, бюджет, зоны глубины, лежат на дне, не в расщелине.
local harness = require("./harness")
local cave = require("../src/shared/Config/Cave")
local cfg = require("../src/shared/Config/Seafloor")
local Cave = require("../src/shared/Cave")
local Seafloor = require("../src/shared/Seafloor")

local test = harness.test
local items = Seafloor.generate(cave, cfg)

test("seafloor: deterministic, every kind placed up to its count", function()
	local again = Seafloor.generate(cave, cfg)
	assert(#again == #items)
	for i, it in items do
		assert(again[i].x == it.x and again[i].z == it.z and again[i].kind == it.kind)
	end
	local by = {}
	for _, it in items do
		by[it.kind] = (by[it.kind] or 0) + 1
	end
	for name, k in cfg.Kinds do
		assert((by[name] or 0) >= k.count * 0.9, ("%s: %d of %d"):format(name, by[name] or 0, k.count))
	end
end)

test("seafloor: part budget stays under 3000", function()
	local parts = 0
	for _, it in items do
		parts += if it.kind == "seagrass" then cfg.Kinds.seagrass.blades elseif it.kind == "coral" then 3 else 1
	end
	assert(parts < 3000, "parts " .. parts)
end)

test("seafloor: items sit on the floor (rocks slightly sunk) in their depth zone", function()
	for _, it in items do
		local k = cfg.Kinds[it.kind]
		if it.cave then
			local floor = Cave.chamberFloorY(cave, it.x, it.z)
			assert(floor and it.y == floor, "cave plant off the cave floor")
		elseif k.region == "chamber" then
			local floor = Cave.chamberFloorY(cave, it.x, it.z)
			assert(floor and it.y <= floor + 1e-9 and it.y >= floor - it.size * 0.3 and it.z >= Cave.chamberStart(cave), "deep rock off the cave floor")
		else
			local floor = Cave.floorY(cave, it.x, it.z)
			assert(it.y <= floor + 1e-9 and it.y >= floor - it.size * 0.3, it.kind .. " floats or is buried")
			local depth = cave.WaterTop - floor
			assert(depth >= k.depth[1] and depth <= k.depth[2], ("%s at depth %.1f"):format(it.kind, depth))
		end
		assert(it.cave or math.abs(it.x) <= cave.X - cfg.Margin + 1e-9) -- пещера шире песчаной зоны
		local range = if it.cave and it.kind == "kelp" then cfg.CavePlants.KelpSize else k.size
		assert(it.size >= range[1] - 1e-9 and it.size <= range[2] + 1e-9)
	end
end)

test("seafloor: nothing in or next to the crevice, seagrass only in the shallows, kelp deeper than seagrass starts", function()
	local cr = cave.Crevices[1]
	for _, it in items do
		if it.cave then
			continue -- растения пещеры лежат на её дне под входом, в пятне света
		end
		local inside = math.abs(it.x) < cr.half + cfg.CreviceGap and it.z > cr.z0 - cfg.CreviceGap and it.z < cr.z1 + cfg.CreviceGap
		assert(not inside, it.kind .. " in the crevice")
		if it.kind == "seagrass" then
			assert(it.z < Cave.chamberStart(cave), "seagrass past the drop")
		end
	end
end)

test("seafloor: the cave has only a few plants: a group in the light spot under the entrance, rare ones further out", function()
	local cp = cfg.CavePlants
	local lx, lz = Seafloor.lightSpot(cave)
	local inner, outer = 0, {}
	for _, it in items do
		if it.cave then
			local d = math.sqrt((it.x - lx) ^ 2 + (it.z - lz) ^ 2)
			assert(d <= cp.Outer.Radius + 1e-9, "cave plant too far from the light")
			if d <= cp.Radius then
				inner += 1
			else
				table.insert(outer, it)
			end
		end
	end
	assert(inner > 0 and inner <= cp.kelp + cp.seagrass, "plants in the light " .. inner)
	assert(#outer > 0 and #outer <= cp.Outer.kelp + cp.Outer.seagrass, "rare plants " .. #outer)
	for i, a in outer do
		for j = i + 1, #outer do
			local b = outer[j]
			assert((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2 >= cp.Outer.Gap ^ 2, "rare plants too close")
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
