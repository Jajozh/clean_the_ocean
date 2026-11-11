-- Свет по глубине (без Roblox API): поглощение воды по закону Бера-Ламберта, см. Config/DepthLight.Light.
local cfg = require("./Config/DepthLight")
local mps = require("./Config/Layers").metersPerStud
local L = cfg.Light

local DepthLight = {}

local function scale3(c, t)
	return { c[1] * t[1], c[2] * t[2], c[3] * t[3] }
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Свет, ещё не поглощённый водой, по каналам r, g, b и общий множитель чёрного дна (1 -> 0 на последних FadeLen студов).
function DepthLight.at(depth: number)
	local m = math.max(0, depth * mps - L.StartM)
	local t = { math.exp(-L.K[1] * m), math.exp(-L.K[2] * m), math.exp(-L.K[3] * m) }
	local fade = math.clamp((L.BlackFrom - depth) / L.FadeLen, 0, 1)
	local f3 = { t[1] * fade, t[2] * fade, t[3] * fade }
	local s, dim = L.Surface, 1 - t[2] -- dim: доля потерянного света (0 на поверхности)
	return {
		brightness = (t[2] ^ L.SunPower) * fade,
		ambient = scale3(s.ambient, f3),
		fogEnd = math.max(L.FogMin, s.fogEnd * math.exp(-L.FogK * m)),
		fogColor = scale3(s.fogColor, f3),
		atmosphereDensity = lerp(s.density, L.Deep.density, dim),
		tint = { lerp(s.tint[1], L.Deep.tint[1], dim), lerp(s.tint[2], L.Deep.tint[2], dim), lerp(s.tint[3], L.Deep.tint[3], dim) },
		waterColor = scale3(s.waterColor, f3),
		envScale = t[2] * fade,
	}
end

-- Яркость ColorCorrection зависит только от глубины: темнота получается из нулевого света, а не из принудительного чёрного.
-- Включённый фонарь НЕ меняет освещение мира: светит только его SpotLight.
function DepthLight.tintBrightness(brightness: number): number
	return (brightness - 1) * 0.1
end

-- Видимый луч в воде: Beam с мягкой текстурой (Flashlight.BeamTexture). Длина 0.8 дальности, ширина по углу не шире shaftAngle.
DepthLight.shaftAngle = 12

function DepthLight.beamLength(range: number): number
	return range * 0.8
end

-- Слои луча: гало (широкое, слабое) и ядро (узкое, ярче). transparency у лампы, к концу луч растворяется.
function DepthLight.beamLayers(range: number, angleDeg: number)
	local length = DepthLight.beamLength(range)
	local full = 2 * length * math.tan(math.rad(math.min(angleDeg, DepthLight.shaftAngle) / 2))
	return {
		{ width0 = 0.8, width1 = full, transparency = 0.86 },
		{ width0 = 0.3, width1 = full * 0.3, transparency = 0.62 },
	}
end

return DepthLight
