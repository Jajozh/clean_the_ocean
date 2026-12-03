-- Контракт раскладки v9: ряд баз строго в линию лицом к югу, Swim южнее суши. Layout не использует Roblox API.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Island")
local Layout = require("../src/shared/Layout")

local test = harness.test
local layout = Layout.new(cfg)
local EPS = 1e-6

-- Прямоугольник по центру, переду (fx, fz) и размерам: вправо = (fz, -fx).
local function rect(cx, cz, fx, fz, width, depth)
	return { cx = cx, cz = cz, axes = { { fz, -fx }, { fx, fz } }, half = { width / 2, depth / 2 } }
end

-- Пересечение по осям разделения (SAT). Касание краями не считается пересечением.
local function overlap(a, b)
	for _, set in { a.axes, b.axes } do
		for _, ax in set do
			local function reach(r)
				return r.half[1] * math.abs(ax[1] * r.axes[1][1] + ax[2] * r.axes[1][2])
					+ r.half[2] * math.abs(ax[1] * r.axes[2][1] + ax[2] * r.axes[2][2])
			end
			local dist = math.abs((b.cx - a.cx) * ax[1] + (b.cz - a.cz) * ax[2])
			if dist >= reach(a) + reach(b) then
				return false
			end
		end
	end
	return true
end

local function baseRect(i)
	local p, f = layout:basePosition(i), layout:baseFront(i)
	return rect(p.x, p.z, f.x, f.z, cfg.Base.Width, cfg.Base.Depth)
end

local function hubRect(b)
	local h = cfg.Hub
	return rect(h.x + b.x, h.z + b.z, 0, 1, b.sizeX, b.sizeZ)
end

local function slotsByName()
	local map = {}
	for _, s in layout:baseSlots() do
		assert(map[s.name] == nil, "duplicate slot name " .. s.name)
		map[s.name] = s
	end
	return map
end

local function count(slotType: string)
	local n = 0
	for _, s in layout:baseSlots() do
		if s.slotType == slotType then
			n += 1
		end
	end
	return n
end

local function inSwim(x: number, z: number)
	local w = layout:swim()
	return x >= w.minX and x <= w.maxX and z >= w.minZ and z <= w.maxZ
end

test("bases: one straight row, x from Row.X, ascending", function()
	assert(#cfg.Row.X == cfg.MaxPlayers)
	for i = 1, cfg.MaxPlayers do
		local p = layout:basePosition(i)
		assert(p.x == cfg.Row.X[i] and p.z == cfg.Row.Z and p.y == 0, "base " .. i)
		if i > 1 then
			assert(p.x > layout:basePosition(i - 1).x, "bases are not ordered left to right")
		end
	end
	assert(cfg.Row.X[1] == -100 and cfg.Row.X[2] == -44 and cfg.Row.X[3] == 59 and cfg.Row.X[4] == 115)
end)

test("bases: index out of range is rejected", function()
	assert(not pcall(layout.basePosition, layout, 0))
	assert(not pcall(layout.basePosition, layout, cfg.MaxPlayers + 1))
end)

test("bases: yaw 0, front = +Z (south)", function()
	for i = 1, cfg.MaxPlayers do
		local fr = layout:baseFront(i)
		assert(layout:baseYaw(i) == 0 and fr.x == 0 and fr.z == 1)
	end
end)

test("bases: footprints do not overlap each other or hub buildings", function()
	for i = 1, cfg.MaxPlayers do
		for j = i + 1, cfg.MaxPlayers do
			assert(not overlap(baseRect(i), baseRect(j)), ("base %d overlaps base %d"):format(i, j))
		end
		for _, b in cfg.HubBuildings do
			assert(not overlap(baseRect(i), hubRect(b)), ("base %d overlaps %s"):format(i, b.id))
		end
	end
end)

test("hub: Shop and Upgrades stand in the middle of the row, centred between the front and back edges of the platforms", function()
	local list = layout:hubBuildings()
	assert(#list == 2)
	local byId = {}
	for _, b in list do
		byId[b.id] = b
	end
	assert(byId.Shop and byId.Upgrades)
	assert(byId.Shop.x == cfg.Hub.x + cfg.HubBuildings[1].x and byId.Shop.z == cfg.Hub.z + cfg.HubBuildings[1].z)
	assert(not overlap(hubRect(cfg.HubBuildings[1]), hubRect(cfg.HubBuildings[2])))
	local mid = cfg.MaxPlayers // 2
	local left, right = layout:platform(mid).maxX, layout:wing(mid + 1).minX
	local deck = layout:platform(mid)
	local x0, x1 = math.huge, -math.huge
	for _, b in list do
		local half = b.sizeX / 2 + 1 -- крыша шире здания на стад с каждой стороны
		x0, x1 = math.min(x0, b.x - half), math.max(x1, b.x + half)
		assert(b.sizeX >= 12, b.id .. " is too small")
		assert(math.abs(b.z - (deck.minZ + deck.maxZ) / 2) < 0.05, b.id .. " is not centred in depth: " .. b.z)
	end
	local before, after = x0 - left, right - x1
	assert(before >= 10 and after >= 10, ("not enough room around the hub: %.1f and %.1f"):format(before, after))
	assert(math.abs(before - after) < 0.05, ("not in the middle: %.1f vs %.1f"):format(before, after))
	assert(math.abs(cfg.Hub.x) < 0.05, "the opening is the middle of the island")
end)

test("swim: rectangle from the config, multiples of Cell, wider than the base row", function()
	local w = layout:swim()
	assert(w.minX == -cfg.Swim.HalfWidth and w.maxX == cfg.Swim.HalfWidth)
	assert(w.minZ == cfg.Swim.NorthZ and w.maxZ == cfg.Swim.NorthZ + cfg.Swim.Length)
	for _, v in { w.minX, w.maxX, w.minZ, w.maxZ } do
		assert(v % cfg.Cell == 0, "swim edge is not a multiple of Cell")
	end
	assert(w.maxZ - w.minZ >= 140 and w.maxZ - w.minZ <= 280)
	local r1, r4 = layout:basePosition(1), layout:basePosition(cfg.MaxPlayers)
	assert(w.minX < r1.x - cfg.Base.Width / 2 and w.maxX > r4.x + cfg.Base.Width / 2, "swim is not wider than the row")
end)

test("swim: south of every base and spawn", function()
	local w = layout:swim()
	for i = 1, cfg.MaxPlayers do
		local s = layout:spawnPosition(i)
		assert(s.z < w.minZ, "spawn " .. i .. " is not north of the swim zone")
	end
end)

test("row: length ~216 studs", function()
	local len = layout:basePosition(cfg.MaxPlayers).x - layout:basePosition(1).x + cfg.Base.Width
	assert(len >= 200 and len <= 290, "row length " .. len)
end)

test("swim: no base corner, spawn or hub building is in the water", function()
	for i = 1, cfg.MaxPlayers do
		local r = baseRect(i)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local x = r.cx + r.axes[1][1] * r.half[1] * sx + r.axes[2][1] * r.half[2] * sz
				local z = r.cz + r.axes[1][2] * r.half[1] * sx + r.axes[2][2] * r.half[2] * sz
				assert(not inSwim(x, z), "base " .. i .. " touches the water")
			end
		end
		local s = layout:spawnPosition(i)
		assert(not inSwim(s.x, s.z), "spawn " .. i .. " is in the water")
	end
	for _, b in layout:hubBuildings() do
		assert(not inSwim(b.x, b.z))
	end
end)

test("swim: from every spawn, walking forward reaches the water in 3..MaxWalkToWater studs", function()
	for i = 1, cfg.MaxPlayers do
		local s, fr = layout:spawnPosition(i), layout:baseFront(i)
		local d = 0
		while not inSwim(s.x + fr.x * d, s.z + fr.z * d) do
			d += 1
			assert(d <= cfg.MaxWalkToWater, ("base %d: no water within %d studs"):format(i, cfg.MaxWalkToWater))
		end
		assert(d >= 3, ("base %d: spawn is at the water edge (%d)"):format(i, d))
	end
end)

test("slots: required counts, no Shop on the base anymore", function()
	assert(count("Showcase") == 8)
	assert(count("ShowcaseButton") == 8)
	assert(count("Aquarium") == 0, "aquariums are removed")
	assert(count("Recycler") == 1)
	assert(count("Polisher") == 1)
	assert(count("Shop") == 0)
	slotsByName()
end)

test("slots: every footprint is inside the base and footprints do not overlap", function()
	local list = layout:baseSlots()
	for _, s in list do
		assert((s.slotType == "Recycler" or s.slotType == "Polisher") or math.abs(s.x) + s.sizeX / 2 <= cfg.Base.Width / 2, s.name .. " out of X")
		assert(math.abs(s.z) + s.sizeZ / 2 <= cfg.Base.Depth / 2, s.name .. " out of Z")
	end
	for i = 1, #list do
		for j = i + 1, #list do
			local a, b = list[i], list[j]
			local overlapX = math.abs(a.x - b.x) < (a.sizeX + b.sizeX) / 2
			local overlapZ = math.abs(a.z - b.z) < (a.sizeZ + b.sizeZ) / 2
			assert(not (overlapX and overlapZ), a.name .. " overlaps " .. b.name)
		end
	end
end)

test("slots: buttons stand in front of their showcase, towards the centre", function()
	local map = slotsByName()
	for k = 1, 8 do
		local showcase, button = map["Showcase" .. k], map["Button" .. k]
		assert(showcase and button)
		assert(showcase.x * button.x > 0 and math.abs(button.x) < math.abs(showcase.x) and button.z == showcase.z)
	end
end)

test("slots: recycler front-left of the showcases, base is narrow (<= 36) and every slot fits its width", function()
	local map = slotsByName()
	local minZ, maxZ = math.huge, -math.huge
	for _, s in layout:baseSlots() do
		if s.slotType == "Showcase" then
			minZ, maxZ = math.min(minZ, s.z), math.max(maxZ, s.z)
		end
	end
	assert(map.Recycler.x < 0 and map.Recycler.z > maxZ)
	assert(cfg.Base.Width <= 36, "base width " .. cfg.Base.Width)
	for _, sl in layout:baseSlots() do
		assert((sl.slotType == "Recycler" or sl.slotType == "Polisher") or math.abs(sl.x) + sl.sizeX / 2 <= cfg.Base.Width / 2, sl.name .. " sticks out of the base width")
	end
end)

test("slotWorldPosition: base centre + local offset (no rotation)", function()
	local map = slotsByName()
	for i = 1, cfg.MaxPlayers do
		local p = layout:basePosition(i)
		for _, name in { "Recycler", "Showcase1", "Button8" } do
			local s, w = map[name], layout:slotWorldPosition(i, map[name])
			assert(w.x == p.x + s.x and w.z == p.z + s.z and w.y == 0, name .. ", base " .. i)
		end
	end
end)

test("spawn: centred in front of the base, SpawnOffset past its front edge", function()
	for i = 1, cfg.MaxPlayers do
		local p, s = layout:basePosition(i), layout:spawnPosition(i)
		assert(s.x == p.x and s.z == p.z + cfg.Base.Depth / 2 + cfg.SpawnOffset and s.y == 0)
	end
end)

test("ocean: deep enough and wide enough", function()
	assert(cfg.Ocean.Depth > 0 and cfg.Ocean.Half >= 400)
end)

-- Настил базы: основной прямоугольник и крыло слева под машиной.
local function decks(i)
	return { layout:platform(i), layout:wing(i) }
end

-- Прямоугольник машины в мире по конфигу (слот + сдвиг, размер с учётом поворота на 90°).
local function machineRect(i, slotName, offset, yaw, size)
	local w = layout:slotWorldPosition(i, slotsByName()[slotName])
	local x, z = w.x + offset[1], w.z + offset[3]
	local sx, sz = size[1], size[3]
	if math.abs(math.sin(yaw)) > 0.5 then
		sx, sz = sz, sx
	end
	return { minX = x - sx / 2, maxX = x + sx / 2, minZ = z - sz / 2, maxZ = z + sz / 2 }
end

local recyclerCfg = require("../src/shared/Config/Recycler")
local polisherCfg = require("../src/shared/Config/Polisher")
local function recyclerRect(i)
	return machineRect(i, "Recycler", recyclerCfg.Offset, recyclerCfg.Yaw, require("../src/shared/Recycler").size(recyclerCfg))
end
local function polisherRect(i)
	return machineRect(i, "Polisher", polisherCfg.Offset, polisherCfg.Yaw, polisherCfg.Size)
end

local function covered(rects, x: number, z: number)
	for _, r in rects do
		if x >= r.minX - EPS and x <= r.maxX + EPS and z >= r.minZ - EPS and z <= r.maxZ + EPS then
			return true
		end
	end
	return false
end

local function fits(rects, a)
	for x = a.minX, a.maxX + EPS, (a.maxX - a.minX) / 40 do
		for z = a.minZ, a.maxZ + EPS, (a.maxZ - a.minZ) / 40 do
			if not covered(rects, x, z) then
				return false
			end
		end
	end
	return true
end

test("platform: recycler and polisher (a row along z, face into the base) are fully on the deck and do not overlap", function()
	for i = 1, cfg.MaxPlayers do
		local m, q, p = recyclerRect(i), polisherRect(i), layout:basePosition(i)
		assert(m.maxZ - m.minZ > m.maxX - m.minX, "recycler must lie along z")
		assert(math.abs(recyclerCfg.Yaw + math.pi / 2) < 1e-9, "recycler face must look into the base (+x)")
		assert(m.maxX < q.minX or q.maxX < m.minX or m.maxZ < q.minZ or q.maxZ < m.minZ, "polisher overlaps recycler")
		assert(q.maxZ < m.minZ and m.minZ - q.maxZ < 4 and q.minX < m.minX and q.minX - layout:wing(i).minX < 1, "polisher must stand right behind the recycler, close to the outer edge of the deck")
		assert(math.abs(polisherCfg.Yaw - (recyclerCfg.Yaw + math.pi)) < 1e-9, "polisher faces the opposite way to the recycler (outwards)")
		assert(fits(decks(i), m), "recycler of base " .. i .. " hangs over the platform")
		assert(fits(decks(i), q), "polisher of base " .. i .. " hangs over the platform")
		assert(m.minX < layout:platform(i).minX and p.x > m.maxX, "recycler stands on the left wing")
		for _, slot in layout:baseSlots() do
			local w = layout:slotWorldPosition(i, slot)
			assert(fits(decks(i), { minX = w.x - slot.sizeX / 2, maxX = w.x + slot.sizeX / 2, minZ = w.z - slot.sizeZ / 2, maxZ = w.z + slot.sizeZ / 2 }), slot.name .. " off the platform")
		end
		local main, wing = layout:platform(i), layout:wing(i)
		assert(wing.maxX == main.minX and wing.maxZ == main.maxZ and wing.height == main.height, "the wing must continue the main deck")
		assert(wing.minZ == main.minZ, "no notch in the corner: the wing is as deep as the main deck")
	end
end)

test("platform: neighbouring bases keep a gap of at least 4 studs, wings included", function()
	for i = 1, cfg.MaxPlayers - 1 do
		local right = math.max(layout:platform(i).maxX, layout:wing(i).maxX)
		local left = math.min(layout:platform(i + 1).minX, layout:wing(i + 1).minX)
		assert(left - right >= 4, ("bases %d and %d are %d studs apart"):format(i, i + 1, left - right))
	end
end)

test("fence: surrounds the deck from outside, leaves a centred gate in front, no overlaps, on sand", function()
	local C, fc = cfg.Cell, cfg.Fence
	local shape = require("../src/shared/IslandShape").new(cfg, layout)
	for i = 1, cfg.MaxPlayers do
		local d, w = layout:platform(i), layout:wing(i)
		local segs = layout:fence(i)
		assert(#segs == 5)
		for a = 1, #segs do
			local s = segs[a]
			assert(s.maxX > s.minX and s.maxZ > s.minZ)
			for _, r in { d, w } do
				assert(s.maxX <= r.minX + 1e-9 or s.minX >= r.maxX - 1e-9 or s.maxZ <= r.minZ + 1e-9 or s.minZ >= r.maxZ - 1e-9, "fence stands on the deck")
			end
			for b = a + 1, #segs do
				local o = segs[b]
				assert(s.maxX <= o.minX + 1e-9 or o.maxX <= s.minX + 1e-9 or s.maxZ <= o.minZ + 1e-9 or o.maxZ <= s.minZ + 1e-9, "fence segments overlap")
			end
			for _, x in { s.minX, s.maxX - 0.01 } do
				for _, z in { s.minZ, s.maxZ - 0.01 } do
					assert(shape:kind(math.floor(x / C), math.floor(z / C)) == "sand", "fence off the sand")
				end
			end
		end
		local fl, fr = segs[4], segs[5]
		assert(math.abs(fr.minX - fl.maxX - fc.Gate) < 1e-9 and math.abs((fr.minX + fl.maxX) / 2 - (w.minX + d.maxX) / 2) < 1e-9, "gate is not centred on the fence")
		assert(fl.minZ == d.maxZ and fr.minZ == d.maxZ, "the gate is in the front")
		assert(fc.Gate >= 16 and fc.Height > 0, "the gate must let a player pass")
		if i < cfg.MaxPlayers then
			local nw = layout:fence(i + 1)[2]
			assert(nw.minX - segs[3].maxX >= 2, "fences of neighbouring bases are too close")
		end
	end
end)

test("platform: low, on sand near the water, spawn in front of it", function()
	local shape = require("../src/shared/IslandShape").new(cfg, layout)
	local C = cfg.Cell
	for i = 1, cfg.MaxPlayers do
		for _, r in decks(i) do
			assert(r.height > 0 and r.height <= 1.5, "must be low enough to walk onto")
			for _, x in { r.minX, r.maxX - 0.01 } do
				for _, z in { r.minZ, r.maxZ - 0.01 } do
					assert(shape:kind(math.floor(x / C), math.floor(z / C)) == "sand", ("platform %d off the sand at %d,%d"):format(i, x, z))
				end
			end
			assert(r.maxZ >= 28, "bases must be close to the water, front edge " .. r.maxZ)
		end
		local spawn = layout:spawnPosition(i)
		assert(spawn.z - 3 >= layout:platform(i).maxZ, "spawn overlaps the platform")
		assert(shape:kind(math.floor(spawn.x / C), math.floor((spawn.z + 3) / C)) == "sand", "spawn off the sand")
	end
end)

return true
