-- Точка входа клиента для новых модулей (по подпапкам: recycler/, showcase/, ui/). Старые скрипты *.client.luau переезжают сюда по одному.
local MachineView = require(script.Parent.recycler.MachineView)
local CrateRoll = require(script.Parent.recycler.CrateRoll)
local ShelfView = require(script.Parent.showcase.ShelfView)
local Toast = require(script.Parent.showcase.Toast)
local ButtonPress = require(script.Parent.showcase.ButtonPress)

pcall(function()
	game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false) -- список игроков Roblox справа сверху не нужен
end)
MachineView.start()
CrateRoll.start()
ShelfView.start()
Toast.start()
ButtonPress.start()
