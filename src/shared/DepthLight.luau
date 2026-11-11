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

-- Яркость ColorCorrection: с BlackFrom без фонаря полностью чёрное.
function DepthLight.tintBrightness(brightness: number, depth: number, flashOn: boolean): number
	if depth >= L.BlackFrom and not flashOn then
		return -1
	end
	return (brightness - 1) * 0.1
end

-- Туман не должен съедать конус фонаря.
function DepthLight.fogEndFor(fogEnd: number, range: number, flashOn: boolean): number
	return if flashOn then math.max(fogEnd, range * 1.15) else fogEnd
end

-- Слои видимого конуса: наружный широкий и слабый, к ядру уже и ярче (transparency меньше = ярче).
local LAYER_WIDTH = { 1, 0.7, 0.45, 0.22 }
local LAYER_TRANSPARENCY = { 0.94, 0.9, 0.84, 0.72 }

function DepthLight.beamLayers(range: number, angleDeg: number)
	local full = 2 * range * math.tan(math.rad(angleDeg / 2)) * 0.8
	local list = {}
	for i, w in LAYER_WIDTH do
		list[i] = { endWidth = full * w, transparency = LAYER_TRANSPARENCY[i] }
	end
	return list
end

return DepthLight
