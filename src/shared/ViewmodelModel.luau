-- Вьюмодель первого лица: руки в синих рукавах и сетка-мешок. Координаты камеры (-Z вперёд). Без Roblox API.
local M = {}

M.MaxSway = 0.25

function M.parts()
	return {
		{ name = "Net", size = { 1.6, 0.5, 1.6 }, color = { 0.05, 0.05, 0.05 }, offset = { x = 0, y = -1.3, z = -2.6 } },
		{ name = "NetRim", size = { 1.9, 0.12, 1.9 }, color = { 0.1, 0.1, 0.1 }, offset = { x = 0, y = -1.05, z = -2.6 } },
		{ name = "ArmLeft", size = { 0.5, 0.5, 2 }, color = { 0.15, 0.3, 0.85 }, offset = { x = -1.1, y = -1.4, z = -2 } },
		{ name = "ArmRight", size = { 0.5, 0.5, 2 }, color = { 0.15, 0.3, 0.85 }, offset = { x = 1.1, y = -1.4, z = -2 } },
	}
end

function M.sway(speed, t)
	local amp = math.min(0.03 + speed * 0.004, M.MaxSway)
	return { x = math.sin(t * 1.7) * amp, y = math.sin(t * 2.3) * amp }
end

return M
