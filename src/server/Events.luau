-- События между серверными сервисами: Trash сообщает, что случилось, а Showcase и другие подписываются сами.
-- BagRecycled(player, count) — мешок с count предметами упал в лоток машины переработки (мешок уже пуст).
-- FindMade(player, name, q) — из коробки выпала вещь name со ступенью износа q.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Shared.Signal)

return {
	BagRecycled = Signal.new(),
	FindMade = Signal.new(),
}
