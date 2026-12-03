-- Точка входа клиента для новых модулей (по подпапкам: showcase/, recycler/). Старые скрипты *.client.luau переезжают сюда по одному.
local MachineView = require(script.Parent.recycler.MachineView)
local ShowcaseMenu = require(script.Parent.showcase.ShowcaseMenu)
local ShowcaseView = require(script.Parent.showcase.ShowcaseView)
local Toast = require(script.Parent.showcase.Toast)

MachineView.start()
ShowcaseView.start()
ShowcaseMenu.start()
Toast.start()
