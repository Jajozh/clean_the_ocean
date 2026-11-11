-- Чистая раскладка острова и баз: без Roblox API, конфиг приходит параметром.
local Layout = {}
Layout.__index = Layout

function Layout.new(cfg)
	return setmetatable({ cfg = cfg }, Layout)
end

function Layout:swim()
	local s = self.cfg.Swim
	return { minX = -s.HalfWidth, maxX = s.HalfWidth, minZ = s.NorthZ, maxZ = s.NorthZ + s.Length }
end

local function check(self, i: number)
	assert(i >= 1 and i <= self.cfg.MaxPlayers and i % 1 == 0, "base index out of range")
end

-- Базы строго в ряд, лицом к югу (+Z): без поворота, локальные оси = мировые.
function Layout:baseYaw(i: number)
	check(self, i)
	return 0
end

function Layout:baseFront(i: number)
	check(self, i)
	return { x = 0, z = 1 }
end

function Layout:basePosition(i: number)
	check(self, i)
	return { x = self.cfg.Row.X[i], y = 0, z = self.cfg.Row.Z }
end

function Layout:baseSlots()
	return self.cfg.Slots
end

function Layout:slotWorldPosition(i: number, slot)
	local p = self:basePosition(i)
	return { x = p.x + slot.x, y = 0, z = p.z + slot.z }
end

-- Спавн по центру ширины базы, SpawnOffset перед передним краем.
function Layout:spawnPosition(i: number)
	local p = self:basePosition(i)
	return { x = p.x, y = 0, z = p.z + self.cfg.Base.Depth / 2 + self.cfg.SpawnOffset }
end

function Layout:hubBuildings()
	local cfg, list = self.cfg, {}
	for _, b in cfg.HubBuildings do
		table.insert(list, { id = b.id, x = cfg.Hub.x + b.x, z = cfg.Hub.z + b.z, sizeX = b.sizeX, sizeZ = b.sizeZ })
	end
	return list
end

return Layout
