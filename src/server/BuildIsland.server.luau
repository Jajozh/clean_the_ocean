-- Ниже -500 игрок иначе умирает: глубина моря до 640 студов.
workspace.FallenPartsDestroyHeight = -2000

-- Если остров уже построен в edit-режиме и сохранён в месте, не пересобираем.
if workspace:FindFirstChild("Island") then
	return
end
require(game:GetService("ReplicatedStorage").Shared.IslandBuilder).build()
