-- Контракт подводного декора: детерминизм, точное положение на верхних гранях, наборы по слоям, бюджет. Чистый Luau.
local harness = require("./harness")
local cfg = require("../src/shared/Config/Island")
local Layout = require("../src/shared/Layout")
local Seabed = require("../src/shared/Seabed")
local Decor = require("../src/shared/Decor")

local test = harness.test
local layout = Layout.new(cfg)
local sb = Seabed.new(cfg, layout)
local items = Decor.new(cfg, sb):items()

local allowed = {
	[1] = { seaweed = true, coral = true, rock = true },
	[2] = { coral = true, crystal = true, rock = true, seaweed = true, ruin = true },
	[3] = { crystal = true, rock = true, skeleton = true },
}

local function dist(a, b)
	return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

-- Верх плиты/столба, на котором лежит item (nil, если нет). Отступ 2, но не больше половины стороны (ступень ската 3.5 в глубину).
local function surfaceOf(it)
	local function ok(cx, cz, sx, sz, top)
		local ix, iz = math.min(2, sx / 2), math.min(2, sz / 2)
		return it.y == top and math.abs(it.x - cx) <= sx / 2 - ix + 1e-6 and math.abs(it.z - cz) <= sz / 2 - iz + 1e-6
	end
	for _, s in sb:slabs() do
		if ok((s.x0 + s.x1) / 2, (s.z0 + s.z1) / 2, s.x1 - s.x0, s.z1 - s.z0, s.top) then
			return "slab", 1
		end
	end
	for _, p in sb:pillars() do
		if ok(p.x, p.z, p.sizeX, p.sizeZ, p.top) then
			return "pillar", p.level
		end
	end
	return nil
end

local function ofKind(kind: string)
	local r = {}
	for _, it in items do
		if it.kind == kind then
			table.insert(r, it)
		end
	end
	return r
end

test("deterministic, seed changes result", function()
	local again = Decor.new(cfg, sb):items()
	assert(#again == #items)
	for i, it in items do
		local o = again[i]
		assert(it.kind == o.kind and it.x == o.x and it.z == o.z and it.rot == o.rot and it.size == o.size)
	end
	local cfg2 = table.clone(cfg)
	cfg2.Seed = cfg.Seed + 1
	local other = Decor.new(cfg2, Seabed.new(cfg2, Layout.new(cfg2))):items()
	local same = #other == #items
	if same then
		for i, it in items do
			if it.x ~= other[i].x or it.z ~= other[i].z then
				same = false
			end
		end
	end
	assert(not same, "seed has no effect")
end)

test("item fields and ranges", function()
	for i, it in items do
		assert(allowed[it.level] and allowed[it.level][it.kind], ("item %d: %s on level %s"):format(i, tostring(it.kind), tostring(it.level)))
		assert(type(it.x) == "number" and type(it.y) == "number" and type(it.z) == "number")
		assert(it.rot >= 0 and it.rot <= 2 * math.pi)
		assert(it.size >= 0.8 and it.size <= 1.6)
	end
end)

test("every item exactly on a slope step or pillar top, inset 2, matching level", function()
	for i, it in items do
		local _, level = surfaceOf(it)
		assert(level, ("item %d (%s) not on a top face"):format(i, it.kind))
		assert(level == it.level, ("item %d level %d vs surface %d"):format(i, it.level, level))
	end
end)

test("counts per level and budget", function()
	local n = { 0, 0, 0 }
	for _, it in items do
		n[it.level] += 1
	end
	assert(n[1] >= 60 and n[2] >= 50 and n[3] >= 10, ("%d/%d/%d"):format(n[1], n[2], n[3]))
	assert(#items <= 400, "budget " .. #items)
end)

test("exactly one ruin, on level-2 pillar within 40 of the wreck", function()
	local r = ofKind("ruin")
	assert(#r == 1)
	local kind, level = surfaceOf(r[1])
	assert(kind == "pillar" and level == 2 and r[1].level == 2)
	assert(dist(r[1], sb:wreck()) <= 40)
end)

test("exactly one skeleton, on level-3 pillar, >= 12 from the diver", function()
	local s = ofKind("skeleton")
	assert(#s == 1)
	local kind, level = surfaceOf(s[1])
	assert(kind == "pillar" and level == 3 and s[1].level == 3)
	assert(dist(s[1], sb:diver()) >= 12)
end)

test("nothing on the wreck or the diver (gap 8)", function()
	for _, it in items do
		assert(dist(it, sb:wreck()) >= 8 and dist(it, sb:diver()) >= 8, it.kind .. " too close to a prop")
	end
end)

test("same kind on one top keeps 3 studs between centers", function()
	for i = 1, #items do
		for j = i + 1, #items do
			local a, b = items[i], items[j]
			if a.kind == b.kind and a.y == b.y and dist(a, b) < 3 then
				-- та же высота: проверяем, что это разные плиты (столбы разнесены >= 12 по плану)
				local same = false
				for _, p in sb:pillars() do
					if p.top == a.y and math.abs(a.x - p.x) <= p.sizeX / 2 and math.abs(b.x - p.x) <= p.sizeX / 2
						and math.abs(a.z - p.z) <= p.sizeZ / 2 and math.abs(b.z - p.z) <= p.sizeZ / 2 then
						same = true
					end
				end
				for _, s in sb:slabs() do
					if s.top == a.y and a.z >= s.z0 and a.z <= s.z1 and b.z >= s.z0 and b.z <= s.z1 then
						same = true
					end
				end
				assert(not same, ("%s items %d and %d too close"):format(a.kind, i, j))
			end
		end
	end
end)

return true
