-- События между серверными сервисами: Trash сообщает, что случилось, а Showcase и другие подписываются сами.
-- BagRecycled(player, count) — мешок с count предметами упал в лоток машины переработки (мешок уже пуст).
-- ProfileLoaded(player, profile) — профиль игрока прочитан из DataStore (или создан чистым): можно подставлять сохранённые значения.
-- OutOfAir(player) — кислород кончился: игрока вынесло на берег, мусор в мешке частично потерян (теряет Trash).
-- FindMade(player, name, q) — из коробки выпала вещь name со ступенью износа q.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Shared.Signal)

return {
	BagRecycled = Signal.new(),
	ProfileLoaded = Signal.new(),
	OutOfAir = Signal.new(),
	FindMade = Signal.new(),
}
