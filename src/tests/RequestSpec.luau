--!strict
-- T05: retries, stale revisions, strangers and malformed traffic.

local Bench = require(script.Parent.Bench)
local Harness = require(script.Parent.Harness)
local RateLimiter = require(game:GetService("ServerScriptService"):WaitForChild("BrickWorks").RateLimiter)

local function place(x: number): any
	return { type = "brick_1x1", color = 1, rot = 0, mount = { kind = "bench", x = x, z = 5 } }
end

return function(t: Harness.Harness)
	t:test("T05 only the single legal edit commits", function()
		local session = Bench.session()
		local request = Bench.request(session, "Place", place(5))
		local first = session:submit(Bench.OWNER, request)
		t:equal(Bench.code(first), "OK", "first send")

		local again = session:submit(Bench.OWNER, table.clone(request))
		t:equal(again.createdPart, first.createdPart, "a retry gets the original answer")
		t:equal(session.build.partCount, 1, "pieces after the retry")

		local changed = table.clone(request)
		changed.args = place(9)
		t:equal(Bench.code(session:submit(Bench.OWNER, changed)), "REUSED_REQUEST", "same id, new content")

		local stale = Bench.request(session, "Place", place(7))
		stale.revision = 0
		t:equal(Bench.code(session:submit(Bench.OWNER, stale)), "STALE", "old revision")

		local stranger = Bench.request(session, "Place", place(11))
		t:equal(Bench.code(session:submit(Bench.STRANGER, stranger)), "NOT_YOUR_BUILD", "another player")
		local foreign = Bench.request(session, "Remove", { parts = { "p1" } })
		foreign.buildId = "someone_else"
		t:equal(Bench.code(session:submit(Bench.OWNER, foreign)), "NOT_YOUR_BUILD", "another build")

		t:equal(session.build.partCount, 1, "pieces")
		t:equal(session.build.revision, 1, "revision")
	end)

	t:test("T05 malformed requests are refused without side effects", function()
		local session = Bench.session()
		Bench.onBench(session, "brick_1x1", 1, 1)
		local deep: any = {}
		local cursor = deep
		for _ = 1, 50 do
			cursor.next = {}
			cursor = cursor.next
		end
		local loop: any = {}
		loop.self = loop
		local many = {}
		for index = 1, 5000 do
			many[index] = "p1"
		end
		local bad: { any } = {
			deep,
			loop,
			{ parts = many },
			{ parts = {} },
			{ parts = { "p1", "p1" } },
			{ parts = { [1] = "p1", [3] = "p1" } },
			{ parts = { 1 } },
			{ parts = { "p01" } },
			{ parts = "p1" },
			{ parts = { p1 = "p1" } },
			{ parts = { "p1" }, extra = true },
		}
		for index, args in bad do
			t:equal(Bench.code(Bench.edit(session, "Remove", args)), "MALFORMED", `remove case {index}`)
		end
		local nan, huge, settings, fraction = place(5), place(5), place(5), place(5)
		nan.mount.x = 0 / 0
		huge.mount.x = math.huge
		settings.settings = { torque = 1e9 }
		fraction.mount.x = 1.5
		for index, args in { nan, huge, settings, fraction, { type = "brick_1x1" } } :: { any } do
			t:equal(Bench.code(Bench.edit(session, "Place", args)), "MALFORMED", `place case {index}`)
		end
		t:equal(Bench.code(Bench.edit(session, "Explode", {})), "MALFORMED", "unknown verb")
		for _, junk in { 1, "x", {}, { requestId = 5 }, { requestId = string.rep("a", 500) } } :: { any } do
			t:equal(Bench.code(session:submit(Bench.OWNER, junk)), "MALFORMED", "junk")
		end
		t:equal(Bench.code(session:submit(Bench.OWNER, nil)), "MALFORMED", "nothing at all")
		t:equal(session.build.partCount, 1, "pieces")
		t:equal(session.build.revision, 1, "revision")
	end)

	t:test("T05 the rate limit allows a burst, then refills", function()
		local limiter = RateLimiter.new(3, 2, 0)
		for _ = 1, 3 do
			t:truthy(limiter:take(0), "burst")
		end
		t:truthy(not limiter:take(0), "fourth at once")
		t:truthy(limiter:take(0.5), "after refill")
		t:truthy(not limiter:take(0.5), "only one refilled")
	end)
end
