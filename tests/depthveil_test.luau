-- Завеса: горизонтальные полупрозрачные чёрные плиты по глубине; свет объекта на глубине d = произведение пропусканий плит над ним = DepthLight.at(d).brightness.
local harness = require("./harness")
local cfg = require("../src/shared/Config/DepthLight")
local DepthLight = require("../src/shared/DepthLight")
local DepthVeil = require("../src/shared/DepthVeil")

local test = harness.test
local layers = DepthVeil.layers()

test("veil: layers go down from the surface, step apart, transparency in 0..1", function()
	assert(#layers >= 10, "layers " .. #layers)
	local prev = 0
	for _, l in layers do
		assert(l.depth > prev and l.depth - prev <= cfg.Veil.Step + 1e-9, "depth step at " .. l.depth)
		assert(l.transparency >= 0 and l.transparency <= 1)
		prev = l.depth
	end
	assert(prev >= 295, "veil must reach level 3, last " .. prev)
end)

test("veil: light left at depth d (product of transparencies above) equals DepthLight brightness", function()
	local prod = 1
	for _, l in layers do
		prod *= l.transparency
		local want = DepthLight.at(l.depth).brightness
		assert(math.abs(prod - want) <= 0.02, ("depth %d: %.3f vs %.3f"):format(l.depth, prod, want))
	end
end)

test("veil: level 1 bright, level 2 floor barely visible from level 1, level 3 floor invisible", function()
	local function light(d) -- свет на глубине d
		local prod = 1
		for _, l in layers do
			if l.depth <= d then
				prod *= l.transparency
			end
		end
		return prod
	end
	assert(light(5) >= 0.8)
	assert(light(136) / math.max(light(5), 1e-9) <= 0.2, "level 2 floor seen from level 1 is too bright")
	assert(light(307) == 0, "level 3 floor must be invisible")
end)

test("veil: no look-down hack left in config", function()
	assert((cfg :: any).LookDown == nil)
	assert((DepthLight :: any).effectiveDepth == nil)
end)

test("veil: plates do not react to the flashlight (no brightened slab around the player)", function()
	assert((DepthVeil :: any).visibleLayers == nil)
end)

test("veil: plates cover only the southern collection zone, never the ocean around the island", function()
	local v, ocean = cfg.Veil, require("../src/shared/Config/Ocean").Skip
	assert(v.X0 >= ocean.x0 and v.X1 <= ocean.x1, "veil sticks out sideways: " .. v.X0 .. ".." .. v.X1)
	assert(v.Z0 >= ocean.z0 - 8 and v.Z1 <= ocean.z1, "veil sticks out along z: " .. v.Z0 .. ".." .. v.Z1)
	assert(v.X1 > v.X0 and v.Z1 > v.Z0)
end)

return true
