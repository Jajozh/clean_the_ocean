-- Масштаб интерфейса под экран без Roblox API: окно w×h целиком помещается в экран vx×vy (с полями), но не растёт выше 1.
local UiScale = {}

UiScale.MARGIN = 0.94 -- доля экрана, которую занимает окно, если масштабируется
UiScale.MIN = 0.2 -- ниже не уменьшаем: нечитаемо

function UiScale.fit(vx: number, vy: number, w: number, h: number): number
	local s = math.min(1, vx * UiScale.MARGIN / w, vy * UiScale.MARGIN / h)
	return math.max(UiScale.MIN, s)
end

return UiScale
