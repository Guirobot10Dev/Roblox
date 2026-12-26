--!strict
-- Token bucket: a burst allowance that refills steadily.

local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type RateLimiter = typeof(setmetatable(
	{} :: { capacity: number, perSecond: number, tokens: number, updated: number },
	RateLimiter
))

function RateLimiter.new(capacity: number, perSecond: number, now: number): RateLimiter
	return setmetatable({ capacity = capacity, perSecond = perSecond, tokens = capacity, updated = now }, RateLimiter)
end

function RateLimiter.take(self: RateLimiter, now: number): boolean
	local elapsed = math.max(0, now - self.updated)
	self.tokens = math.min(self.capacity, self.tokens + elapsed * self.perSecond)
	self.updated = now
	if self.tokens < 1 then
		return false
	end
	self.tokens -= 1
	return true
end

return RateLimiter
