-- Вьюмодель первого лица: руки в синих рукавах и мешок между ними (мешок рисует Viewmodel.client из BagView). Координаты камеры (-Z вперёд). Без Roblox API.
local M = {}

M.MaxSway = 0.25
M.BagOffset = { x = 0, y = -1.7, z = -3.6 } -- центр мешка в координатах камеры: между руками, ниже линии глаз

function M.parts()
	return {
		{ name = "ArmLeft", size = { 0.5, 0.5, 2 }, color = { 0.15, 0.3, 0.85 }, offset = { x = -1.4, y = -1.6, z = -2.9 } },
		{ name = "ArmRight", size = { 0.5, 0.5, 2 }, color = { 0.15, 0.3, 0.85 }, offset = { x = 1.4, y = -1.6, z = -2.9 } },
	}
end

function M.sway(speed, t)
	local amp = math.min(0.03 + speed * 0.004, M.MaxSway)
	return { x = math.sin(t * 1.7) * amp, y = math.sin(t * 2.3) * amp }
end

return M
