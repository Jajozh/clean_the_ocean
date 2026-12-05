-- Экономика (чистая, без Roblox API): Items (предметы и выпадение) и Progress (улучшения, костюм, витрины, касса) в одном API.
-- Данные: Economy/Config. Все функции принимают cfg первым аргументом, броски получают roll в [0,1).
local Items = require("@self/Items")
local Progress = require("@self/Progress")

local Economy = {}
for k, v in Items do
	Economy[k] = v
end
for k, v in Progress do
	Economy[k] = v
end
return Economy
