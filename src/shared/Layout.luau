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

-- Платформа базы в мировых координатах (на песке, верх на height выше).
function Layout:platform(i: number)
	local p, pc = self:basePosition(i), self.cfg.Platform
	local half = self.cfg.Base.Width / 2
	return { minX = p.x - half, maxX = p.x + half, minZ = p.z - pc.Back, maxZ = p.z + pc.Front, height = pc.Height }
end

-- Крыло платформы слева под машиной переработки: продолжает основной настил.
function Layout:wing(i: number)
	local p, deck, wc = self:basePosition(i), self:platform(i), self.cfg.Wing
	return { minX = deck.minX - wc.Width, maxX = deck.minX, minZ = p.z + wc.MinZ, maxZ = deck.maxZ, height = deck.height }
end

-- Звенья забора вокруг настила (прямоугольники на песке снаружи, без пересечений): сзади, слева, справа и спереди по обе стороны от прохода.
function Layout:fence(i: number)
	local d, w, fc = self:platform(i), self:wing(i), self.cfg.Fence
	local x0, x1, z0, z1, t, g = w.minX, d.maxX, d.minZ, d.maxZ, fc.Thick, fc.Gate / 2
	local mid = (x0 + x1) / 2
	return {
		{ minX = x0 - t, maxX = x1 + t, minZ = z0 - t, maxZ = z0 },
		{ minX = x0 - t, maxX = x0, minZ = z0, maxZ = z1 },
		{ minX = x1, maxX = x1 + t, minZ = z0, maxZ = z1 },
		{ minX = x0 - t, maxX = mid - g, minZ = z1, maxZ = z1 + t },
		{ minX = mid + g, maxX = x1 + t, minZ = z1, maxZ = z1 + t },
	}
end

-- Где висит табличка игрока: над серединой настила базы (с крылом), по глубине посередине, на Sign.Height над настилом.
function Layout:signPosition(i: number)
	local d, w = self:platform(i), self:wing(i)
	return { x = (w.minX + d.maxX) / 2, y = d.height + self.cfg.Sign.Height, z = (d.minZ + d.maxZ) / 2 }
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
