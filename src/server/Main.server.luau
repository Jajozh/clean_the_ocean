-- Запуск в два этапа: Init (remote и регистрация действий) → Start (подключение к миру, циклы).
-- Одна точка входа; вся логика в сервисах, действия игроков разбирает Actions.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Actions = require(script.Parent.Actions)

local remotes = Remotes.create()

-- остров строится заранее в Edit-режиме и лежит в плейсе; если его нет, строим при запуске
if not workspace:FindFirstChild("Island") then
	require(ReplicatedStorage.Shared.IslandBuilder).build()
end
if not workspace:FindFirstChild("Seafloor") then
	require(ReplicatedStorage.Shared.SeafloorBuilder).build()
end
-- рельеф и декор в плейсе старее кода (например, у коллеги после пулла) — пересобрать
require(script.Parent.WorldUpgrade)()
-- южная граница: скалы-шпили перед бортом ямы и невидимая стена у линии буйков (буйки и сеть рисует клиент, ReefNet)
require(ReplicatedStorage.Shared.ReefBuilder).build()
-- декор дна (заглушки под модели Decor): бочки, ящики, крушение у сетки, руины и субмарина в пещере
require(ReplicatedStorage.Shared.DecorBuilder).build()

-- Bases выдаёт игрокам базы (первым: остальные берут базу по BaseIndex), Profile грузит и сохраняет прогресс игрока (Trash отдаёт ему мешок), Trash создаёт состояние игроков, Oxygen считает кислород и выносит на берег (Trash отнимает за это мусор) и объявляет брошенные в машину мешки, Crate делает из них коробки, Shelf хранит находки и витрины
local services = {
	require(script.Parent.services.Bases),
	require(script.Parent.services.Profile),
	require(script.Parent.services.Trash),
	require(script.Parent.services.Oxygen),
	require(script.Parent.services.Crate),
	require(script.Parent.services.Money),
	require(script.Parent.services.Passes),
	require(script.Parent.services.Upgrades),
	require(script.Parent.services.Polish),
	require(script.Parent.services.Shelf),
}
for _, s in services do
	if s.Init then
		s.Init(remotes)
	end
end
Actions.bind(remotes.Act)
for _, s in services do
	if s.Start then
		s.Start()
	end
end
