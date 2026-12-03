-- Сохранение данных игрока в DataStore: чтение и запись с повторами, ошибка не роняет сервер (в Studio без доступа к API вернёт false).
local DataStoreService = game:GetService("DataStoreService")

local M = {}

local TRIES = 3
local PAUSE = 1.5 -- секунд между попытками

local function retry(fn: () -> any): (boolean, any)
	local ok, result
	for i = 1, TRIES do
		ok, result = pcall(fn)
		if ok then
			return true, result
		end
		if i < TRIES then
			task.wait(PAUSE)
		end
	end
	warn("[persist] " .. tostring(result))
	return false, nil
end

-- name — имя хранилища, userId — игрок. Возвращает (удалось, данные или nil, если записи ещё нет).
function M.load(name: string, userId: number): (boolean, any)
	local store = DataStoreService:GetDataStore(name)
	return retry(function()
		return store:GetAsync("u" .. userId)
	end)
end

function M.save(name: string, userId: number, data: any): boolean
	local store = DataStoreService:GetDataStore(name)
	local ok = retry(function()
		store:SetAsync("u" .. userId, data)
		return true
	end)
	return ok
end

return M
