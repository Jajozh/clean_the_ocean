-- Чистая интерполяция света по глубине (без Roblox API).
local cfg = require("./Config/DepthLight")
local keys = cfg.keys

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

-- Глубина для расчёта света: под водой взгляд вниз (lookY < 0) добавляет cfg.LookDown * -lookY, над водой без изменений.
function DepthLight.effectiveDepth(camDepth: number, lookY: number): number
	if camDepth <= 0 then
		return camDepth
	end
	return camDepth + math.max(0, -lookY) * cfg.LookDown
end

return DepthLight
