-- Единственный обработчик remote Act: сервисы регистрируют свои действия (on / debug), здесь только разбор по kind.
-- Клиенту не доверяем: неизвестный kind игнорируется, числа проверяет сам сервис через Actions.num.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RateLimit = require(ReplicatedStorage.Shared.RateLimit)
local Schema = require(ReplicatedStorage.Shared.Schema)

local Actions = {}

local handlers: { [string]: (Player, any, any, any, any) -> () } = {}

-- shapes — схемы аргументов a, b, c, d (см. shared/Schema); неподходящее сообщение отбрасывается до обработчика, раз в минуту — запись в лог
local warnedKind: { [string]: number } = {}
function Actions.on(kind: string, fn: (Player, any, any, any, any) -> (), shapes: { string }?)
	assert(not handlers[kind], "action уже занято: " .. kind)
	if shapes then
		local inner = fn
		fn = function(player, a, b, c, d)
			if not Schema.args({ a, b, c, d }, shapes) then
				if os.clock() - (warnedKind[kind] or -60) > 60 then
					warnedKind[kind] = os.clock()
					warn(("[actions] bad arguments for %s from %s"):format(kind, player.Name))
				end
				return
			end
			inner(player, a, b, c, d)
		end
	end
	handlers[kind] = fn
end

-- отладочное действие: работает только в Studio
function Actions.debug(kind: string, fn: (Player, any, any, any, any) -> ())
	Actions.on(kind, function(...)
		if RunService:IsStudio() then
			fn(...)
		end
	end)
end

-- только конечные числа в разумных пределах
function Actions.num(v: any): number?
	if typeof(v) == "number" and v == v and math.abs(v) < 1e6 then
		return v
	end
	return nil
end

-- обычная игра шлёт десятки сообщений в секунду (перетаскивание, прицел); поток в разы больше — флуд, лишнее отбрасываем
local limiter = RateLimit.new(100, 200)
local warnedAt: { [Player]: number } = setmetatable({}, { __mode = "k" })

function Actions.bind(remote: RemoteEvent)
	remote.OnServerEvent:Connect(function(player, kind, a, b, c, d)
		if not limiter:take(player, os.clock()) then
			if os.clock() - (warnedAt[player] or -60) > 60 then
				warnedAt[player] = os.clock()
				warn(("[actions] flood from %s (%d): requests dropped"):format(player.Name, player.UserId))
			end
			return
		end
		local fn = typeof(kind) == "string" and handlers[kind] or nil
		if fn then
			fn(player, a, b, c, d)
		end
	end)
end

return Actions
