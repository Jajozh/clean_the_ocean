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

-- Глубина для расчёта света: ниже плиты (top) в солнечном столбе (доля f) вода поглощает слабее (в 1/slow раз при f = 1).
function DepthLight.shaftDepth(depth: number, f: number, top: number, slow: number): number
	if depth <= top then
		return depth
	end
	return top + (depth - top) * (1 - f * (1 - slow))
end

-- Яркость ColorCorrection зависит только от глубины: темнота получается из нулевого света, а не из принудительного чёрного.
-- Включённый фонарь НЕ меняет освещение мира: светит только его SpotLight.
function DepthLight.tintBrightness(brightness: number): number
	return (brightness - 1) * 0.1
end

-- Взвесь в воде: крошечные Part-ы вокруг игрока. SpotLight освещает детали (частицы ParticleEmitter он не освещает),
-- поэтому в конусе они блестят, а вне конуса чёрные: луч виден как россыпь бликов.
function DepthLight.dustParams(range: number)
	return { count = 350, box = range * 1.6, size = 0.45 }
end

-- Детерминированные смещения мотыльков в коробке box x (0.6 box по y) x box вокруг игрока (xorshift).
function DepthLight.moteOffsets(count: number, box: number)
	local s, list = 2463534242, {}
	local function r()
		s = bit32.bxor(s, bit32.lshift(s, 13))
		s = bit32.bxor(s, bit32.rshift(s, 17))
		s = bit32.bxor(s, bit32.lshift(s, 5))
		return s / 4294967296
	end
	for i = 1, count do
		list[i] = { x = (r() - 0.5) * box, y = (r() - 0.5) * box * 0.6, z = (r() - 0.5) * box }
	end
	return list
end

-- Смещение по оси, обёрнутое в [-box/2, box/2): мотылёк, отставший от игрока, появляется с другой стороны.
function DepthLight.wrap(offset: number, box: number): number
	return (offset + box / 2) % box - box / 2
end

-- Шаг плавного подхода cur -> target (доля rate за шаг); ближе snap прыгает точно в цель, иначе остаток никогда не обнулится.
function DepthLight.approach(cur: number, target: number, rate: number, snap: number): number
	if math.abs(target - cur) <= snap then
		return target
	end
	return cur + (target - cur) * rate
end

return DepthLight
