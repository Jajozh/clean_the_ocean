-- Подиум: размеры в студах. Без Roblox API. Вещи на подиуме показывает server/builders/ShelfVisuals, данные вещей в Items.
local Showcase = {}

-- Подиум: исходный меш, масштабированный до PodiumWidth по ширине.
function Showcase.podiumSize(cfg): { number }
	local s = cfg.Podium.size
	local k = cfg.PodiumWidth / s[1]
	return { s[1] * k, s[2] * k, s[3] * k }
end

return Showcase
