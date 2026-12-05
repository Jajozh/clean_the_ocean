-- Все RemoteEvent игры в одном месте: сервер создаёт их в create(), клиент берёт папку через get().
-- Act — действия клиента (kind, аргументы), Bag — состояние мешка, Note — короткое уведомление игроку (текст), Open — сервер просит открыть окно (shop, passes, polish).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = {}

local FOLDER = "Remotes"
local NAMES = { "Act", "Bag", "Note", "Open" }

function Remotes.create(): Folder
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	for _, name in NAMES do
		local r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = folder
	end
	folder.Parent = ReplicatedStorage
	return folder
end

function Remotes.get(): Folder
	return ReplicatedStorage:WaitForChild(FOLDER) :: Folder
end

return Remotes
