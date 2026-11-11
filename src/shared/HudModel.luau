-- Модель HUD без Roblox API.
local cfg = require("./Config/Hud")
local Layers = require("./Config/Layers")

local M = {}

function M.meters(depthStuds: number): number
	return math.max(0, depthStuds) * Layers.metersPerStud
end

function M.gaugePosition(meters: number): number
	return math.clamp(meters / cfg.GaugeMax, 0, 1)
end

function M.gradientAt(t: number): { number }
	t = math.clamp(t, 0, 1)
	local g = cfg.Gradient
	for i = 2, #g do
		local a, b = g[i - 1], g[i]
		if t <= b.t then
			local k = (t - a.t) / (b.t - a.t)
			return { a.c[1] + (b.c[1] - a.c[1]) * k, a.c[2] + (b.c[2] - a.c[2]) * k, a.c[3] + (b.c[3] - a.c[3]) * k }
		end
	end
	return { table.unpack(g[#g].c) }
end

function M.o2Step(value: number, dt: number, underwater: boolean): number
	local d = if underwater then -cfg.O2Drain else cfg.O2Refill
	return math.clamp(value + d * dt, 0, cfg.O2Max)
end

function M.o2Fraction(value: number): number
	return value / cfg.O2Max
end

function M.o2Color(fraction: number): { number }
	if fraction <= cfg.O2Low then
		return { 0.95, 0.2, 0.2 }
	end
	return { 0.3, 0.85, 0.4 }
end

return M
