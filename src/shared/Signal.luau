-- Простейшее событие: подписчики вызываются по порядку подключения. Ошибка в одном не мешает остальным. Без Roblox API.
local Signal = {}
Signal.__index = Signal

function Signal.new()
	return setmetatable({ handlers = {} }, Signal)
end

-- возвращает функцию отписки
function Signal:Connect(fn: (...any) -> ()): () -> ()
	table.insert(self.handlers, fn)
	return function()
		local i = table.find(self.handlers, fn)
		if i then
			table.remove(self.handlers, i)
		end
	end
end

function Signal:Fire(...: any)
	for _, fn in table.clone(self.handlers) do -- копия: подписчик может отписаться во время вызова
		local ok, err = pcall(fn, ...)
		if not ok then
			(warn or print)("[signal] " .. tostring(err))
		end
	end
end

return Signal
