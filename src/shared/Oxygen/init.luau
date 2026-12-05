-- Кислород заплыва без Roblox API: запас в секундах, шаг по времени, потеря мусора при автовсплытии.
local Oxygen = {}

-- Предел запаса; bonus = доля прироста от апгрейда баллона (0 на старте).
function Oxygen.max(cfg, bonus: number?): number
	return cfg.Max * (1 + (bonus or 0))
end

-- Новое значение через dt секунд: под водой убывает (в drainMult раз быстрее на холодной глубине), над водой растёт, всегда в 0..предел.
function Oxygen.step(cfg, value: number, dt: number, underwater: boolean, bonus: number?, drainMult: number?): number
	local d = if underwater then -cfg.Drain * (drainMult or 1) else cfg.Refill
	return math.clamp(value + d * dt, 0, Oxygen.max(cfg, bonus))
end

function Oxygen.depleted(value: number): boolean
	return value <= 0
end

-- Под водой, если голова ниже поверхности (ровно на поверхности ещё нет).
function Oxygen.isUnderwater(surfaceY: number, headY: number): boolean
	return headY < surfaceY
end

-- Сколько штук мусора теряется из мешка с bag предметами (целые, не больше, чем в мешке).
function Oxygen.lost(cfg, bag: number): number
	return math.floor(math.clamp(bag, 0, math.huge) * cfg.LoseFraction)
end

-- Цвет кольца 0..1: красный на доле Low и ниже, жёлтый на Warn и ниже, иначе зелёный.
function Oxygen.color(cfg, fraction: number): { number }
	if fraction <= cfg.Low then
		return { 0.95, 0.2, 0.2 }
	elseif fraction <= cfg.Warn then
		return { 0.95, 0.8, 0.2 }
	end
	return { 0.3, 0.85, 0.4 }
end

return Oxygen
