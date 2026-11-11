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

-- Видимый конус света в воде: диски вдоль оси лампы. ConeLength = доля дальности, ConeStart = отступ от глаз в студах.
DepthLight.coneLength = 0.8
DepthLight.coneStart = 3
DepthLight.shaftAngle = 10 -- видимый луч уже самого конуса света: тонкий шлейф вперёд, а не круг перед глазами

function DepthLight.coneDiscs(range: number, angleDeg: number, n: number)
	local from, to = DepthLight.coneStart, range * DepthLight.coneLength
	local step, k = (to - from) / (n - 1), math.tan(math.rad(math.min(angleDeg, DepthLight.shaftAngle) / 2))
	local list = {}
	for i = 1, n do
		local dist = from + step * (i - 1)
		local along = (i - 1) / (n - 1)
		-- яркость падает квадратично к концу: у лампы заметно, на конце 0 (мягкий край, не диск)
		list[i] = { dist = dist, radius = dist * k, thickness = step, transparency = 1 - 0.06 * (1 - along) ^ 2 }
	end
	return list
end

return DepthLight
