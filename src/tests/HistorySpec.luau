--!strict
-- T04: undo and redo restore exact ids, links and occupancy.

local Bench = require(script.Parent.Bench)
local Harness = require(script.Parent.Harness)

return function(t: Harness.Harness)
	t:test("T04 deleting a middle brick can be undone and redone exactly", function()
		local session = Bench.session()
		Bench.onBench(session, "brick_2x4", 10, 10)
		Bench.onPart(session, "brick_2x4", "bottom_0_0", "p1", "top_0_0")
		Bench.onPart(session, "brick_2x4", "bottom_0_0", "p2", "top_0_0")
		local whole = Bench.canonical(session)
		t:equal(session.build.linkCount, 2, "links before")

		t:equal(Bench.code(Bench.edit(session, "Remove", { parts = { "p2" } })), "OK", "remove")
		local gap = Bench.canonical(session)
		t:equal(session.build.linkCount, 0, "links after removal")
		t:equal(next(session.build.occupied.p1), nil, "sockets are free again")

		Bench.edit(session, "Undo", {})
		t:equal(Bench.canonical(session), whole, "after undo")
		t:equal(session.build.occupied.p1.top_1_3, "l1", "every seat is occupied again")
		Bench.edit(session, "Redo", {})
		t:equal(Bench.canonical(session), gap, "after redo")
		t:equal(session.build.revision, 6, "every step advanced the revision once")
	end)

	t:test("T04 a new edit clears redo", function()
		local session = Bench.session()
		Bench.onBench(session, "brick_1x1", 1, 1)
		Bench.edit(session, "Undo", {})
		t:truthy(session:canRedo(), "redo available")
		Bench.onBench(session, "brick_1x1", 3, 3)
		t:truthy(not session:canRedo(), "redo cleared")
		t:equal(Bench.code(Bench.edit(session, "Redo", {})), "NOTHING_TO_REDO", "redo")
	end)

	t:test("T04 ids are never reused after an undo", function()
		local session = Bench.session()
		Bench.onBench(session, "brick_1x1", 1, 1)
		Bench.edit(session, "Undo", {})
		t:equal(Bench.onBench(session, "brick_1x1", 1, 1).createdPart, "p2", "next id")
	end)

	t:test("T04 a whole bridge unwinds to nothing and rebuilds identically", function()
		local session = Bench.session()
		Bench.bridge(session)
		local whole = Bench.canonical(session)
		for _ = 1, 20 do
			t:equal(Bench.code(Bench.edit(session, "Undo", {})), "OK", "undo")
		end
		t:equal(session.build.partCount + session.build.linkCount, 0, "left over")
		t:equal(Bench.code(Bench.edit(session, "Undo", {})), "NOTHING_TO_UNDO", "extra undo")
		for _ = 1, 20 do
			Bench.edit(session, "Redo", {})
		end
		t:equal(Bench.canonical(session), whole, "rebuilt")
	end)
end
