--!strict
-- T03: legal and refused placements, through the same session the server runs.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("BrickWorks"):WaitForChild("Shared")
local Bench = require(script.Parent.Bench)
local Catalog = require(Shared.Catalog)
local Codec = require(Shared.Codec)
local Harness = require(script.Parent.Harness)
local Orientation = require(Shared.Orientation)

local EXAMPLE = {
	schema = 1,
	catalog = 1,
	buildId = "demo_stack",
	revision = 2,
	parts = {
		{ id = "p1", type = "brick_1x1", pos = { 0, 0, 0 }, rot = 0, color = 3, settings = {} },
		{ id = "p2", type = "brick_1x1", pos = { 0, 12, 0 }, rot = 0, color = 6, settings = {} },
	},
	links = { { id = "l1", kind = "rigid", a = { "p1", "top_0_0" }, b = { "p2", "bottom_0_0" } } },
	fixtures = {},
	controls = {},
}

return function(t: Harness.Harness)
	t:test("T03 the two-brick example from the plan loads and can be built by hand", function()
		local build, problem = Codec.decode(EXAMPLE)
		t:equal(problem, nil, "decode problem")
		assert(build)
		local session = Bench.session()
		Bench.edit(session, "Place", {
			type = "brick_1x1",
			color = 3,
			rot = 0,
			mount = { kind = "bench", x = 0, z = 0 },
		})
		Bench.edit(session, "Place", {
			type = "brick_1x1",
			color = 6,
			rot = 0,
			mount = { kind = "socket", source = "bottom_0_0", target = "p1", socket = "top_0_0" },
		})
		t:equal(Bench.canonical(session), Codec.canonical(build), "hand-built stack")
	end)

	t:test("T03 a 20-piece bridge goes together and round-trips", function()
		local session = Bench.session()
		t:equal(table.concat(Bench.bridge(session), " "), "", "refused pieces")
		t:equal(session.build.partCount, 20, "pieces")
		local copy, problem = Codec.decode(session:snapshot())
		t:equal(problem, nil, "decode problem")
		assert(copy)
		t:equal(Codec.canonical(copy), Bench.canonical(session), "round trip")
	end)

	t:test("T03 shared faces are legal and make no link", function()
		local session = Bench.session()
		t:equal(Bench.code(Bench.onBench(session, "brick_2x4", 10, 10)), "OK", "first")
		t:equal(Bench.code(Bench.onBench(session, "brick_2x4", 12, 10)), "OK", "side by side")
		t:equal(session.build.linkCount, 0, "links")
	end)

	t:test("T03 bad placements are refused with a reason and change nothing", function()
		local session = Bench.session()
		Bench.onBench(session, "brick_2x4", 10, 10)
		Bench.onPart(session, "brick_1x1", "bottom_0_0", "p1", "top_0_0")
		local before, revision = Bench.canonical(session), session.build.revision
		local quarter = Orientation.turn(0, 3, 1)
		local flipped = Orientation.turn(quarter, 3, 1)
		local cases = {
			{ "OVERLAP", Bench.onBench(session, "brick_1x1", 11, 11) },
			{ "SOCKET_OCCUPIED", Bench.onPart(session, "brick_1x1", "bottom_0_0", "p1", "top_0_0") },
			{ "OVERLAP", Bench.onPart(session, "brick_2x4", "bottom_0_1", "p1", "top_0_1") },
			{ "OUT_OF_BOUNDS", Bench.onBench(session, "brick_2x4", 95, 0) },
			{ "OUT_OF_BOUNDS", Bench.onBench(session, "brick_1x1", -1, 0) },
			{ "WRONG_CONNECTOR", Bench.onPart(session, "brick_1x1", "top_0_0", "p1", "top_0_1") },
			{ "WRONG_CONNECTOR", Bench.onPart(session, "brick_1x1", "bottom_0_0", "p1", "top_0_1", flipped) },
			{ "NO_SUCH_SOCKET", Bench.onPart(session, "brick_1x1", "bottom_0_0", "p9", "top_0_0") },
			{ "NO_SUCH_SOCKET", Bench.onPart(session, "brick_1x1", "bottom_7_7", "p1", "top_0_1") },
			{ "UNKNOWN_PART", Bench.onBench(session, "brick_9x9", 0, 0) },
			{ "BAD_ROTATION", Bench.onBench(session, "brick_1x1", 0, 0, 24) },
			{ "BAD_ROTATION", Bench.onBench(session, "brick_1x1", 0, 0, 0.5) },
			-- On its side, its stud would press into the neighbouring brick's plain face.
			{ "STUD_BLOCKED", Bench.onBench(session, "brick_1x1", 12, 10, quarter) },
		}
		for index, case in cases do
			local outcome = case[2] :: any
			t:equal(Bench.code(outcome), case[1], `case {index}`)
			t:truthy(#outcome.problem.message > 0 and #outcome.problem.fix > 0, `case {index} explains itself`)
		end
		t:equal(Bench.canonical(session), before, "design")
		t:equal(session.build.revision, revision, "revision")
	end)

	t:test("T03 all five parts can rest on the bench in all 24 rotations", function()
		for _, id in Catalog.order do
			for rot = 0, Orientation.COUNT - 1 do
				local session = Bench.session()
				local outcome = Bench.onBench(session, id, 40, 40, rot)
				t:equal(Bench.code(outcome), "OK", `{id} rotation {rot}`)
				t:equal(session.build.geometry.p1.solid.min[2], 0, `{id} rotation {rot} sits on the bench`)
				local copy = Codec.decode(session:snapshot())
				t:truthy(copy, `{id} rotation {rot} round trip`)
			end
		end
	end)

	t:test("T03 a part between two others joins both", function()
		local session = Bench.session()
		Bench.onBench(session, "brick_1x1", 10, 10)
		Bench.onPart(session, "brick_1x1", "bottom_0_0", "p1", "top_0_0")
		Bench.onPart(session, "brick_1x1", "bottom_0_0", "p2", "top_0_0")
		Bench.edit(session, "Remove", { parts = { "p2" } })
		t:equal(session.build.linkCount, 0, "links after removal")
		t:equal(Bench.code(Bench.onPart(session, "brick_1x1", "bottom_0_0", "p1", "top_0_0")), "OK", "refill")
		t:equal(session.build.linkCount, 2, "links after refill")
	end)

	t:test("T03 the piece budget is enforced", function()
		local session = Bench.session()
		for index = 0, 299 do
			Bench.onBench(session, "brick_1x1", index % 90, index // 90)
		end
		t:equal(session.build.partCount, 300, "pieces placed")
		t:equal(Bench.code(Bench.onBench(session, "brick_1x1", 0, 50)), "PIECE_BUDGET", "piece 301")
	end)

	t:test("damaged blueprints are refused, never half loaded", function()
		local function broken(change: (any) -> ()): string?
			local copy: any = Bench.session():snapshot()
			copy.parts = {
				{ id = "p1", type = "brick_1x1", pos = { 0, 0, 0 }, rot = 0, color = 3, settings = {} },
				{ id = "p2", type = "brick_1x1", pos = { 0, 12, 0 }, rot = 0, color = 6, settings = {} },
			}
			copy.links = { { id = "l1", kind = "rigid", a = { "p1", "top_0_0" }, b = { "p2", "bottom_0_0" } } }
			change(copy)
			local build, problem = Codec.decode(copy)
			t:truthy(build == nil or problem == nil, "never both a build and a problem")
			return problem
		end
		t:equal(broken(function() end), nil, "the unmodified copy")
		local changes: { [string]: (any) -> () } = {
			["future schema"] = function(s)
				s.schema = 2
			end,
			["unknown part"] = function(s)
				s.parts[1].type = "script"
			end,
			["not a number"] = function(s)
				s.parts[1].pos[1] = 0 / 0
			end,
			["infinite"] = function(s)
				s.parts[1].pos[1] = math.huge
			end,
			["fractional"] = function(s)
				s.parts[1].pos[1] = 0.5
			end,
			["outside the bay"] = function(s)
				s.parts[1].pos[1] = -12
			end,
			["overlap"] = function(s)
				s.parts[2].pos[2] = 6
			end,
			["repeated id"] = function(s)
				s.parts[2].id = "p1"
			end,
			["missing link"] = function(s)
				s.links = {}
			end,
			["false link"] = function(s)
				s.links[1].b[2] = "top_0_0"
			end,
			["extra field"] = function(s)
				s.owner = 5
			end,
			["extra part field"] = function(s)
				s.parts[1].script = "x"
			end,
			["unsupported setting"] = function(s)
				s.parts[1].settings.power = 5
			end,
			["no parts list"] = function(s)
				s.parts = nil
			end,
		}
		for name, change in changes do
			t:truthy(broken(change), `{name} should be refused`)
		end
		for _, junk in { 1, "x", false, {} } :: { any } do
			t:truthy(Codec.decode(junk) == nil, "junk should be refused")
		end
	end)
end
