-- Полировка по документу Vadim: 3 попытки на всю жизнь, максимум +2 ступени, шанс и цена из таблиц, +5 п.п. после неудачи.
local harness = require("./harness")
local cfg = require("../src/shared/Economy/Config")
local Polish = require("../src/shared/Polish")

local test = harness.test

local function near(actual: number, expected: number, tol: number?)
	assert(math.abs(actual - expected) <= (tol or 0.005), ("%s is not near %s"):format(actual, expected))
end

test("polish: success chance table (rarity x target quality)", function()
	-- строки: Common..Mythic; столбцы: -> Сильная ржавчина (q4), -> Средний износ (q3), -> Слегка грязный (q2), -> Новый (q1)
	local doc = {
		{ 0.80, 0.65, 0.45, 0.25 },
		{ 0.72, 0.58, 0.40, 0.22 },
		{ 0.64, 0.52, 0.36, 0.20 },
		{ 0.52, 0.42, 0.29, 0.16 },
		{ 0.40, 0.32, 0.22, 0.12 },
		{ 0.32, 0.26, 0.18, 0.10 },
	}
	for r = 1, 6 do
		for col, target in { 4, 3, 2, 1 } do
			near(Polish.chance(cfg, r, target, 0), doc[r][col], 0.012)
		end
	end
end)

test("polish: attempt price is 10 minutes of the new item x1, x2, x4 (table of the document)", function()
	local doc = {
		{ 300, 600, 1200 },
		{ 900, 1800, 3600 },
		{ 2700, 5400, 10800 },
		{ 8000, 16000, 32000 },
		{ 24000, 48000, 96000 },
		{ 72000, 144000, 288000 },
	}
	for r = 1, 6 do
		for a = 1, 3 do
			assert(Polish.cost(cfg, r, a) == doc[r][a], ("price of rarity %d attempt %d"):format(r, a))
		end
	end
	assert(Polish.cost(cfg, 1, 4) == nil, "no fourth attempt without the donate")
end)

test("polish: each failure adds 5 points to the next attempt, a success resets it, the chance never exceeds 100%", function()
	near(Polish.chance(cfg, 3, 2, 0), 0.36, 0.001)
	near(Polish.chance(cfg, 3, 2, 1), 0.41, 0.001)
	near(Polish.chance(cfg, 3, 2, 2), 0.46, 0.001)
	assert(Polish.chance(cfg, 1, 4, 50) == 1)
end)

test("polish: the example of the document (rare, medium wear 160/min -> slightly dirty -> new)", function()
	local item = Polish.new(3, 3) -- Rare, Средний износ
	assert(Polish.canPolish(cfg, item))
	local fail = Polish.apply(cfg, item, 0.99) -- 36%: не получилось
	assert(fail.q == 3 and fail.tries == 1 and fail.streak == 1 and fail.ups == 0, "a failure breaks nothing")
	near(Polish.chance(cfg, 3, 2, fail.streak), 0.41, 0.001)
	local ok = Polish.apply(cfg, fail, 0.40) -- 41%: получилось
	assert(ok.q == 2 and ok.tries == 2 and ok.streak == 0 and ok.ups == 1, "success: one step up, bonus reset")
	near(Polish.chance(cfg, 3, 1, ok.streak), 0.20, 0.001)
	local last = Polish.apply(cfg, ok, 0.10) -- последний шанс стать «Новым»
	assert(last.q == 1 and last.ups == 2 and last.tries == 3)
	assert(not Polish.canPolish(cfg, last), "new item and two steps: polishing is closed")
end)

test("polish: at most two steps, so a rotten item only gets to medium wear", function()
	local item = Polish.new(2, 5)
	item = Polish.apply(cfg, item, 0)
	item = Polish.apply(cfg, item, 0)
	assert(item.q == 3 and item.ups == 2 and item.tries == 2)
	assert(not Polish.canPolish(cfg, item), "two steps made, one attempt is left but polishing is closed")
end)

test("polish: only three attempts for the lifetime of an item, an attempt is spent either way", function()
	local item = Polish.new(6, 5)
	for _ = 1, 3 do
		assert(Polish.canPolish(cfg, item))
		item = Polish.apply(cfg, item, 0.999)
	end
	assert(item.tries == 3 and item.q == 5 and not Polish.canPolish(cfg, item))
	assert(Polish.apply(cfg, item, 0) == item, "a closed item does not change")
end)

test("polish: a new item cannot be polished and the target of the next step is one tier up", function()
	assert(not Polish.canPolish(cfg, Polish.new(1, 1)))
	assert(Polish.target(Polish.new(1, 4)) == 3 and Polish.target(Polish.new(1, 2)) == 1)
end)

test("polish: the preview shows the target, chance, price, attempt and the income before and after", function()
	local item = Polish.new(3, 4) -- Rare, Сильная ржавчина
	local v = Polish.preview(cfg, item)
	assert(v.can and v.target == 3 and v.attempt == 1 and v.cost == 2700 and v.left == 3)
	near(v.chance, 0.52, 0.001)
	assert(v.incomeBefore == 270 * 0.45 and v.incomeAfter == 270 * 0.6)
	local failed = Polish.apply(cfg, item, 0.99)
	local v2 = Polish.preview(cfg, failed)
	assert(v2.attempt == 2 and v2.cost == 5400 and v2.left == 2)
	near(v2.chance, 0.57, 0.001)
	assert(not Polish.preview(cfg, Polish.new(1, 1)).can, "a new item has nothing to polish")
	assert(Polish.preview(cfg, Polish.new(1, 1)).cost == nil)
end)

return true
