-- Бросок мешка: сила от времени зажатия, дальность, время полёта и точка дуги. Без Roblox API.
local Throw = {}

function Throw.power(cfg, held: number): number
	return math.clamp(held / cfg.ChargeTime, 0, 1)
end

function Throw.distance(cfg, power: number): number
	return cfg.MinDist + (cfg.MaxDist - cfg.MinDist) * math.clamp(power, 0, 1)
end

function Throw.flightTime(cfg, dist: number): number
	return math.max(cfg.MinFlight, dist / cfg.Speed)
end

function Throw.peak(cfg, dist: number): number
	return math.min(cfg.Arc * dist, cfg.MaxPeak)
end

-- Точка дуги на доле пути f (0..1) от a до b: прямая плюс парабола высотой peak посередине.
function Throw.point(a: { number }, b: { number }, peak: number, f: number): { number }
	f = math.clamp(f, 0, 1)
	return {
		a[1] + (b[1] - a[1]) * f,
		a[2] + (b[2] - a[2]) * f + 4 * peak * f * (1 - f),
		a[3] + (b[3] - a[3]) * f,
	}
end

return Throw
