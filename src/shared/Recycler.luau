-- Машина переработки: размеры, точки приёма/выхода и положение подвижных частей во времени (студы). Без Roblox API.
local Recycler = {}

-- Студов на единицу исходного меша и на метр Blender (анимации в метрах).
function Recycler.scale(cfg): number
	return cfg.Width / cfg.Parts.Body.size[1]
end

local function mul(v: { number }, k: number): { number }
	return { v[1] * k, v[2] * k, v[3] * k }
end

function Recycler.size(cfg): { number }
	return mul(cfg.Parts.Body.size, Recycler.scale(cfg))
end

function Recycler.partSize(cfg, name: string): { number }
	return mul(cfg.Parts[name].size, Recycler.scale(cfg))
end

-- Центр части от центра корпуса.
function Recycler.partOffset(cfg, name: string): { number }
	return mul(cfg.Parts[name].offset, Recycler.scale(cfg))
end

local function point(cfg, frac: { number }): { number }
	local s = Recycler.size(cfg)
	return { s[1] * frac[1], s[2] * frac[2], s[3] * frac[3] }
end

function Recycler.intake(cfg): { number }
	return point(cfg, cfg.Intake)
end

function Recycler.output(cfg): { number }
	return point(cfg, cfg.Output)
end

function Recycler.exit(cfg): { number }
	return point(cfg, cfg.Exit)
end

-- Момент, когда дверца полностью накрыла лоток (мешок внутри переработан), секунды от попадания мешка. Раньше лоток открыт и мешок виден, потом дверца едет обратно.
Recycler.CLOSED_AT = 1.5

-- Размер мешка в лотке (доля 0..1) через t секунд после начала хода дверцы: сначала целый, потом сжимается, пока дверца накрывает лоток, к CLOSED_AT он на BagSquash.Scale.
function Recycler.bagScale(cfg, t: number): number
	local q = cfg.BagSquash
	if t <= q.From then
		return 1
	end
	return 1 + (q.Scale - 1) * math.clamp((t - q.From) / (Recycler.CLOSED_AT - q.From), 0, 1)
end

-- Лоток в осях корпуса: центр (x, z) там, где дверца накрывает его в конце хода, и половины сторон.
local function tray(cfg, anim)
	local o, size = Recycler.partOffset(cfg, "Door"), Recycler.partSize(cfg, "Door")
	return o[1], o[3] + Recycler.doorOffset(cfg, anim, Recycler.CLOSED_AT)[3], size[1] / 2, size[3] / 2
end

-- Бросок «примерно в машину или в лоток»: точка p (оси корпуса) внутри корпуса или не дальше AimAssist от лотка. Такой мешок летит прямо в лоток.
function Recycler.aimsAt(cfg, anim, p: { number }): boolean
	local cx, cz, hx, hz = tray(cfg, anim)
	local a = cfg.AimAssist
	if math.abs(p[1] - cx) <= hx + a and math.abs(p[3] - cz) <= hz + a then
		return true
	end
	local size = Recycler.size(cfg)
	return math.abs(p[1]) <= size[1] / 2 + 1 and math.abs(p[3]) <= size[3] / 2 + 1
end

-- Куда падает мешок: точка p (оси корпуса) притянута внутрь лотка (с отступом LandInset от бортов), на дно. {x, y, z}.
function Recycler.trayLanding(cfg, anim, p: { number }): { number }
	local cx, cz, hx, hz = tray(cfg, anim)
	local i = cfg.LandInset
	return { math.clamp(p[1], cx - hx + i, cx + hx - i), Recycler.intake(cfg)[2] + 1.5, math.clamp(p[3], cz - hz + i, cz + hz - i) }
end

-- Значение дорожки на моменте t секунд от её начала: ключи идут через step кадров (fps), между ключами линейно, за краями держится крайний.
local function sample(keys: { { number } }, step: number, fps: number, t: number): { number }
	local f = math.clamp(t * fps / step, 0, #keys - 1)
	local i = math.floor(f)
	local a, b, k = keys[i + 1], keys[math.min(i + 2, #keys)], f - i
	return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k }
end

-- Смещение дверцы (студы) через t секунд после броска мешка.
function Recycler.doorOffset(cfg, anim, t: number): { number }
	return mul(sample(anim.door.keys, anim.door.step, anim.fps, t), Recycler.scale(cfg) * 100)
end

-- Когда переработка кончается и из машины выкатывается коробка (секунды от броска).
function Recycler.duration(cfg): number
	return cfg.Timing.Done
end

return Recycler
