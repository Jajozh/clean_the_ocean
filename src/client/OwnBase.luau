-- Номер базы игрока: его выдаёт сервер (services/Bases) атрибутом BaseIndex. Ждём его до WAIT секунд, без него берём базу 1.
local WAIT = 30

return function(player: Player): number
	local deadline = os.clock() + WAIT
	while player:GetAttribute("BaseIndex") == nil and os.clock() < deadline do
		task.wait(0.2)
	end
	return player:GetAttribute("BaseIndex") or 1
end
