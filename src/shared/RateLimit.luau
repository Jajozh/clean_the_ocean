-- Ограничитель частоты запросов от одного игрока (ведро с токенами): rate в секунду, всплеск до burst. Без Roblox API.
local RateLimit = {}
RateLimit.__index = RateLimit

function RateLimit.new(rate: number, burst: number)
	return setmetatable({ rate = rate, burst = burst, buckets = setmetatable({}, { __mode = "k" }) }, RateLimit)
end

-- true — запрос можно обработать; key — игрок, now — секунды (os.clock)
function RateLimit:take(key: any, now: number): boolean
	local b = self.buckets[key]
	if not b then
		b = { tokens = self.burst, at = now }
		self.buckets[key] = b
	end
	b.tokens = math.min(self.burst, b.tokens + (now - b.at) * self.rate)
	b.at = now
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

return RateLimit
