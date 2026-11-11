-- Затемнение с глубиной: плавность, монотонность, пределы.
local harness = require("./harness")
local cfg = require("../src/shared/Config/DepthLight")
local DepthLight = require("../src/shared/DepthLight")

local test = harness.test
local BOTTOM = 400

local function eachDepth(fn: (number) -> ())
	for d = 0, BOTTOM do
		fn(d)
	end
end

test("depthlight: full brightness at the surface", function()
	assert(DepthLight.at(0).brightness == 1)
end)

test("depthlight: brightness and fog never grow with depth", function()
	local prev = DepthLight.at(0)
	eachDepth(function(d)
		local v = DepthLight.at(d)
		assert(v.brightness <= prev.brightness + 1e-9, "brightness at " .. d)
		assert(v.fogEnd <= prev.fogEnd + 1e-9, "fog at " .. d)
		prev = v
	end)
end)

test("depthlight: level 3 (depth >= 300) is pitch black without a flashlight", function()
	for _, d in { 300, 307, 350, 400 } do
		local v = DepthLight.at(d)
		assert(v.brightness == 0, "brightness at " .. d)
		assert(v.ambient[1] == 0 and v.ambient[2] == 0 and v.ambient[3] == 0, "ambient at " .. d)
	end
end)

test("depthlight: level 2 (around 136) is dark but still visible", function()
	for _, d in { 136, 180, 200 } do
		local v = DepthLight.at(d)
		assert(v.brightness >= 0.04 and v.brightness <= 0.13, ("brightness %.2f at %d"):format(v.brightness, d))
		assert(v.ambient[3] >= 0.04, "ambient too dark at " .. d)
	end
end)

test("depthlight: level 1 is bright", function()
	assert(DepthLight.at(5).brightness >= 0.9)
end)

test("depthlight: flashlight levels grow in range, brightness and angle", function()
	local L = cfg.Flashlight.Levels
	assert(#L == 3)
	assert(L[1].Range == 60 and L[2].Range == 95 and L[3].Range == 140)
	for i = 2, #L do
		assert(L[i].Range > L[i - 1].Range and L[i].Brightness > L[i - 1].Brightness and L[i].Angle > L[i - 1].Angle)
	end
end)

test("depthlight: tintBrightness is -1 (black) on level 3 without flashlight, normal otherwise", function()
	for _, d in { 295, 300, 400 } do
		assert(DepthLight.tintBrightness(0, d, false) == -1)
		assert(math.abs(DepthLight.tintBrightness(0, d, true) - -0.1) < 1e-9)
	end
	assert(math.abs(DepthLight.tintBrightness(0.1, 136, false) - -0.09) < 1e-9)
	assert(DepthLight.tintBrightness(1, 0, false) == 0)
end)

test("depthlight: fogEndFor widens fog to the flashlight range only when on", function()
	assert(DepthLight.fogEndFor(70, 140, true) == 161)
	assert(DepthLight.fogEndFor(500, 60, true) == 500)
	assert(DepthLight.fogEndFor(70, 140, false) == 70)
end)

test("depthlight: no jumps (<= 0.1 brightness per 5 studs)", function()
	for d = 0, BOTTOM - 5 do
		assert(math.abs(DepthLight.at(d).brightness - DepthLight.at(d + 5).brightness) <= 0.1, "jump at " .. d)
	end
end)

test("depthlight: colors within 0..1", function()
	local function ok(c)
		for i = 1, 3 do
			assert(c[i] >= 0 and c[i] <= 1)
		end
	end
	eachDepth(function(d)
		local v = DepthLight.at(d)
		ok(v.ambient)
		ok(v.fogColor)
		ok(v.tint)
		ok(v.waterColor)
	end)
	for _, k in cfg.keys do
		ok(k.waterColor)
		ok(k.ambient)
		ok(k.fogColor)
		ok(k.tint)
	end
end)

test("depthlight: clamps outside the range", function()
	local top, bot = DepthLight.at(0), DepthLight.at(BOTTOM)
	local a, b = DepthLight.at(-50), DepthLight.at(BOTTOM + 500)
	assert(a.brightness == top.brightness and a.fogEnd == top.fogEnd)
	assert(b.brightness == bot.brightness and b.fogEnd == bot.fogEnd)
end)

test("depthlight: flashlight config", function()
	assert(cfg.Flashlight.Levels[1].Range >= 60 and type(cfg.Flashlight.Key) == "string")
end)

test("depthlight: water colour goes from light blue (level 1) to nearly black (level 3), like the reference", function()
	local top, deep = DepthLight.at(0).waterColor, DepthLight.at(300).waterColor
	assert(top[3] >= 0.5, "surface water is not blue")
	assert(deep[1] + deep[2] + deep[3] <= 0.08, "deep water is not dark")
end)

test("depthlight: flashlight is a narrower, bright cone", function()
	for _, l in cfg.Flashlight.Levels do
		assert(l.Angle <= 70 and l.Angle >= 30)
	end
end)

test("depthlight: sky light (EnvironmentDiffuse/Specular scale) is full at the surface and exactly 0 on level 3", function()
	assert(DepthLight.at(0).envScale == 1)
	assert(DepthLight.at(136).envScale <= 0.12 and DepthLight.at(136).envScale > 0)
	for _, d in { 295, 300, 400 } do
		assert(DepthLight.at(d).envScale == 0, "envScale at " .. d)
		local w = DepthLight.at(d).waterColor
		assert(w[1] == 0 and w[2] == 0 and w[3] <= 0.01, "water at " .. d)
	end
end)

test("depthlight: beamSize is range long and widens with the cone angle", function()
	local b = DepthLight.beamSize(100, 60)
	assert(b.length == 100)
	assert(math.abs(b.endWidth - 2 * 100 * math.tan(math.rad(30)) * 0.6) < 1e-6)
	assert(DepthLight.beamSize(100, 40).endWidth < b.endWidth)
end)

return true
