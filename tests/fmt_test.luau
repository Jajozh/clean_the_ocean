local harness = require("./harness")
local Fmt = require("../src/shared/Fmt")

local test = harness.test

test("fmt: thousands are separated by commas", function()
	assert(Fmt.commas(0) == "0" and Fmt.commas(999) == "999" and Fmt.commas(1000) == "1,000")
	assert(Fmt.commas(1234567) == "1,234,567" and Fmt.commas(12300) == "12,300" and Fmt.commas(10000000) == "10,000,000")
	assert(Fmt.commas(1.6) == "2", "rounded to whole coins")
end)

test("fmt: short numbers use K, M, B", function()
	assert(Fmt.short(999) == "999" and Fmt.short(1000) == "1K" and Fmt.short(1500) == "1.5K")
	assert(Fmt.short(15000) == "15K" and Fmt.short(2500000) == "2.5M" and Fmt.short(10000000) == "10M" and Fmt.short(3.5e9) == "3.5B")
end)

return true
