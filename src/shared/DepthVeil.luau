-- Завеса глубины (без Roblox API): горизонтальные полупрозрачные чёрные плиты через cfg.Veil.Step студов под водой.
-- Свет на глубине d = произведение пропусканий плит выше = DepthLight.at(d).brightness, поэтому сверху вниз дно следующего уровня темнеет.
local DepthLight = require("./DepthLight")
local step, bottom = require("./Config/DepthLight").Veil.Step, require("./Config/DepthLight").Veil.Bottom

local DepthVeil = {}

-- { { depth, transparency } } сверху вниз. transparency = доля света, пропускаемая плитой (0 = чёрная непрозрачная).
function DepthVeil.layers()
	local list, prev, d = {}, DepthLight.at(0).brightness, step
	while d <= bottom do
		local b = DepthLight.at(d).brightness
		table.insert(list, { depth = d, transparency = if prev <= 1e-9 then 0 else math.clamp(b / prev, 0, 1) })
		prev, d = b, d + step
	end
	return list
end

-- При включённом фонаре плиты в пределах range по глубине от камеры становятся прозрачными (свет конуса проходит).
function DepthVeil.visibleLayers(layers, camDepth: number, range: number, flashOn: boolean)
	local out = {}
	for i, l in layers do
		local open = flashOn and math.abs(l.depth - camDepth) <= range
		out[i] = { depth = l.depth, transparency = if open then 1 else l.transparency }
	end
	return out
end

return DepthVeil
