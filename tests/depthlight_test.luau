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
	assert(L[1].Range == 140 and L[2].Range == 280 and L[3].Range == 420)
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
		longest = math.max(longest, math.min(l.Range, cfg.Light.FogMin / 1.15)) -- дальше FogMin вода гасит намеренно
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

-- Обычный фонарик: только SpotLight. Видимость луча в воде даёт взвесь: мелкие Part-ы (сферы), которые освещает конус (SpotLight освещает детали, частицы он не освещает).
test("dust: tiny motes fill a box around the player, wrap around when the player moves, deterministic", function()
	local d = DepthLight.dustParams(95)
	assert(d.count >= 200 and d.count <= 600, "mote count")
	assert(d.size >= 0.1 and d.size <= 0.5, "motes must be tiny")
	assert(d.box >= 95 * 1.5, "dust volume must cover the cone")
	assert(DepthLight.dustParams(140).box > d.box)
	local offs = DepthLight.moteOffsets(d.count, d.box)
	assert(#offs == d.count)
	for _, o in offs do
		assert(math.abs(o.x) <= d.box / 2 and math.abs(o.y) <= d.box * 0.3 + 1e-9 and math.abs(o.z) <= d.box / 2, "mote outside the box")
	end
	local again = DepthLight.moteOffsets(d.count, d.box)
	assert(again[7].x == offs[7].x and again[50].z == offs[50].z, "not deterministic")
	-- оборачивание: мотылёк, ушедший за границу коробки, появляется с другой стороны
	assert(DepthLight.wrap(0, 100) == 0)
	assert(DepthLight.wrap(60, 100) == -40)
	assert(DepthLight.wrap(-60, 100) == 40)
	assert(DepthLight.wrap(250, 100) == -50 or DepthLight.wrap(250, 100) == 50)
	for _, gone in { "beamLayers", "beamLength", "shaftAngle", "particleBeam", "coneDiscs" } do
		assert((DepthLight :: any)[gone] == nil, gone .. " must be gone")
	end
end)

-- Плавный подход к цели должен ДОХОДИТЬ до цели (иначе освещение зависает на остатке и глубина остаётся видимой).
test("approach: reaches the target exactly in finite steps, never overshoots, snaps when close", function()
	local v, steps = 1.0, 0
	while v ~= 0 and steps < 500 do
		local nv = DepthLight.approach(v, 0, 0.15, 0.002)
		assert(nv >= 0 and nv <= v, "overshoot or growth")
		v, steps = nv, steps + 1
	end
	assert(v == 0 and steps < 100, "never reached 0 (steps " .. steps .. ")")
	assert(DepthLight.approach(0.0015, 0, 0.15, 0.002) == 0, "must snap when closer than snap")
	assert(DepthLight.approach(5, 5, 0.15, 0.002) == 5)
	local up = DepthLight.approach(0, 1, 0.5, 0.002)
	assert(up > 0 and up < 1)
end)

return true
