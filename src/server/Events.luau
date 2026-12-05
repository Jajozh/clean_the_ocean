-- События между серверными сервисами: Trash сообщает, что случилось, а Showcase и другие подписываются сами.
-- BagRecycled(player, count, levels) — мешок с count штук мусора (levels = штук по уровням глубины 1..3) упал в лоток машины переработки (мешок уже пуст).
-- StatsChanged(player) — у игрока изменились уровни улучшений или костюм: сервисы пересчитывают вместимость, кислород и скорость.
-- ProfileLoaded(player, profile) — профиль игрока прочитан из DataStore (или создан чистым): можно подставлять сохранённые значения.
-- OutOfAir(player) — кислород кончился: игрока вынесло на берег, мусор в мешке частично потерян (теряет Trash).
-- FindMade(player, rec) — из коробки выпала вещь (запись Items: ключ, редкость, качество).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Shared.Signal)

return {
	BagRecycled = Signal.new(),
	ProfileLoaded = Signal.new(),
	StatsChanged = Signal.new(),
	OutOfAir = Signal.new(),
	FindMade = Signal.new(),
}
