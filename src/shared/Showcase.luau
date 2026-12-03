-- Подиум и вещь на нём: размеры и посадка в студах. Без Roblox API.
local Quality = require("./Quality")

local Showcase = {}

-- Подиум: исходный меш, масштабированный до PodiumWidth по ширине.
function Showcase.podiumSize(cfg): { number }
	local s = cfg.Podium.size
	local k = cfg.PodiumWidth / s[1]
	return { s[1] * k, s[2] * k, s[3] * k }
end

-- Вещь (компас): исходный меш, масштабированный до Compass.Height по высоте.
function Showcase.itemSize(cfg): { number }
	local s = cfg.Compass.size
	local k = cfg.Compass.Height / s[2]
	return { s[1] * k, s[2] * k, s[3] * k }
end

-- Высота центра вещи над центром подиума: верх подиума + зазор + половина вещи.
function Showcase.itemOffsetY(cfg): number
	return Showcase.podiumSize(cfg)[2] / 2 + cfg.Gap + Showcase.itemSize(cfg)[2] / 2
end

-- Находка при переработке мешка: count из size предметов. Шанс растёт с наполнением; вещь по весам cfg.Finds, ступень износа по cfg.Weights.
-- r() — источник случайных [0,1) (в игре Random:NextNumber, в тестах подставной). Возвращает имя вещи и ступень или nil.
function Showcase.rollFind(cfg, count: number, size: number, r: () -> number): (string?, number?)
	if r() >= cfg.FindChance * math.min(1, count / size) then
		return nil, nil
	end
	local total = 0
	for _, f in cfg.Finds do
		total += f.weight
	end
	local roll = r() * total
	local name = cfg.Finds[#cfg.Finds].id
	for _, f in cfg.Finds do
		roll -= f.weight
		if roll < 0 then
			name = f.id
			break
		end
	end
	return name, Quality.pick(cfg.Weights, r())
end

-- Подпись вещи в меню: «Компас · износ 3».
function Showcase.label(cfg, item): string
	return ("%s · износ %d"):format(cfg.Names[item.name] or item.name, item.q)
end

return Showcase
