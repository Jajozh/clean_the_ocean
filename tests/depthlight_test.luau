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
	for _, d in { 136, 150, 165 } do
		local v = DepthLight.at(d)
		assert(v.brightness >= 0.002 and v.brightness <= 0.06, ("brightness %.2f at %d"):format(v.brightness, d))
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

test("depthlight: world lighting does NOT depend on the flashlight (no sphere of visibility around the player)", function()
	assert((DepthLight :: any).fogEndFor == nil, "fog must not widen when the flashlight is on")
	assert(math.abs(DepthLight.tintBrightness(0.1) - -0.09) < 1e-9)
	assert(DepthLight.tintBrightness(1) == 0)
	assert(DepthLight.tintBrightness(0) > -0.2, "no forced blackout: darkness comes from zero light")
end)

test("depthlight: fog never cuts the flashlight cone (fogEnd >= 1.15 * longest flashlight range at any depth)", function()
	local longest = 0
	for _, l in cfg.Flashlight.Levels do
		longest = math.max(longest, l.Range)
	end
	eachDepth(function(d)
		assert(DepthLight.at(d).fogEnd >= longest * 1.15 - 1e-9 or d < 60, "fog too short at " .. d)
	end)
end)

test("depthlight: no jumps (<= 0.2 brightness per 5 studs)", function()
	for d = 0, BOTTOM - 5 do
		assert(math.abs(DepthLight.at(d).brightness - DepthLight.at(d + 5).brightness) <= 0.2, "jump at " .. d)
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

test("depthlight: flashlight is a narrow cone in front of the player (not a wide flood)", function()
	for _, l in cfg.Flashlight.Levels do
		assert(l.Angle <= 45 and l.Angle >= 20, "angle " .. l.Angle)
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

test("depthlight: flashlight is a plain light cone: no beam helper left", function()
	assert((DepthLight :: any).beamSize == nil)
end)

-- Закон Бера-Ламберта: на каждый метр воды после StartM теряется одна и та же доля света.
local MPS = require("../src/shared/Config/Layers").metersPerStud

test("light: no attenuation above StartM, then the same fraction is lost per metre (exponential)", function()
	local L = cfg.Light
	assert(L.StartM == 3 and L.K[1] > L.K[2] and L.K[2] > L.K[3], "red must fade faster than green and blue")
	assert(DepthLight.at(L.StartM / MPS).brightness == 1, "light is lost before StartM")
	local expected = math.exp(-L.K[2] * L.SunPower)
	for _, m in { 6, 12, 20, 30, 45 } do
		local a, b = DepthLight.at(m / MPS).brightness, DepthLight.at((m + 1) / MPS).brightness
		assert(math.abs(b / a - expected) < 1e-6, ("ratio per metre at %d m: %.5f vs %.5f"):format(m, b / a, expected))
	end
end)

test("light: red is absorbed faster than blue (water turns blue with depth)", function()
	local top, deep = DepthLight.at(0).ambient, DepthLight.at(20 / MPS).ambient
	assert(deep[1] / top[1] < deep[3] / top[3], "red did not fade faster than blue")
end)

test("light: formula reproduces the level feel: level 2 floor ~1% sun (ambient ~10%), level 3 floor black, no leftover key table", function()
	assert(math.abs(DepthLight.at(136).brightness - 0.013) < 0.01)
	assert(DepthLight.at(307).brightness == 0)
	assert((cfg :: any).keys == nil, "the keyframe table must be gone")
end)

-- Видимый конус света в воде: стопка тонких полупрозрачных дисков вдоль оси, радиус растёт линейно (диск i шириной ровно в шаг, без зазоров).
test("cone: discs along the axis, straight cone from ConeStart to range * ConeLength, no gaps", function()
	local n = 24
	local discs = DepthLight.coneDiscs(95, 34, n)
	assert(#discs == n)
	local k = math.tan(math.rad(math.min(34, DepthLight.shaftAngle) / 2))
	assert(DepthLight.shaftAngle <= 12, "the visible shaft must be a narrow beam, not a wide disc")
	assert(discs[1].dist >= 3, "the cone must start away from the eyes (no near-plane clipping)")
	assert(math.abs(discs[n].dist - 95 * DepthLight.coneLength) < 1e-6)
	for i = 1, n do
		assert(math.abs(discs[i].radius / discs[i].dist - k) < 1e-6, "not a straight cone")
		if i > 1 then
			assert(discs[i].dist > discs[i - 1].dist)
			assert(math.abs(discs[i].thickness - (discs[i].dist - discs[i - 1].dist)) < 1e-6, "gap between discs")
		end
	end
	assert(DepthLight.coneDiscs(95, 6, n)[n].radius < discs[n].radius, "narrower than the shaft angle -> narrower shaft")
	-- свет рассеивается и затухает вдоль луча: у источника ярче, к концу исчезает (без жёсткого круга при взгляде сзади)
	assert(discs[1].transparency <= 0.96 and discs[n].transparency >= 0.999, "beam must fade out along the axis")
	for i = 2, n do
		assert(discs[i].transparency >= discs[i - 1].transparency, "beam gets brighter along the axis")
	end
end)

return true
