-- Чистая интерполяция света по глубине (без Roblox API).
local keys = require("./Config/DepthLight").keys

local DepthLight = {}

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function lerp3(a, b, t)
	return { lerp(a[1], b[1], t), lerp(a[2], b[2], t), lerp(a[3], b[3], t) }
end

function DepthLight.at(depth: number)
	local a, b = keys[1], keys[#keys]
	if depth <= a.depth then
		b = a
	elseif depth >= b.depth then
		a = b
	else
		for i = 1, #keys - 1 do
			if depth <= keys[i + 1].depth then
				a, b = keys[i], keys[i + 1]
				break
			end
		end
	end
	local t = if b.depth == a.depth then 0 else (depth - a.depth) / (b.depth - a.depth)
	return {
		brightness = lerp(a.brightness, b.brightness, t),
		ambient = lerp3(a.ambient, b.ambient, t),
		fogEnd = lerp(a.fogEnd, b.fogEnd, t),
		fogColor = lerp3(a.fogColor, b.fogColor, t),
		atmosphereDensity = lerp(a.atmosphereDensity, b.atmosphereDensity, t),
		tint = lerp3(a.tint, b.tint, t),
		waterColor = lerp3(a.waterColor, b.waterColor, t),
		envScale = lerp(a.envScale, b.envScale, t),
	}
end

-- Яркость ColorCorrection: на уровне 3 (>= 295) без фонаря полностью чёрное.
function DepthLight.tintBrightness(brightness: number, depth: number, flashOn: boolean): number
	if depth >= keys[#keys - 1].depth and not flashOn then
		return -1
	end
	return (brightness - 1) * 0.1
end

-- Туман не должен съедать конус фонаря.
function DepthLight.fogEndFor(fogEnd: number, range: number, flashOn: boolean): number
	return if flashOn then math.max(fogEnd, range * 1.15) else fogEnd
end

-- Геометрия видимого луча: длина = Range, ширина конца по углу конуса.
function DepthLight.beamSize(range: number, angleDeg: number)
	return { length = range, endWidth = 2 * range * math.tan(math.rad(angleDeg / 2)) * 0.6 }
end

return DepthLight
