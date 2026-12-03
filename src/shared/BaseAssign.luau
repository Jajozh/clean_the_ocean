-- Выдача баз игрокам: у каждого игрока своя база, самая первая свободная. Без Roblox API.
local BaseAssign = {}

-- taken[i] = true, если база i занята; max — число баз. Возвращает номер свободной базы или nil, если все заняты.
function BaseAssign.pick(taken: { [number]: boolean }, max: number): number?
	for i = 1, max do
		if not taken[i] then
			return i
		end
	end
	return nil
end

return BaseAssign
