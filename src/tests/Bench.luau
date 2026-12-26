--!strict
-- Test helpers: a session driven the way a client drives it, without any networking.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("BrickWorks"):WaitForChild("Shared")
local BuildSession = require(ServerScriptService:WaitForChild("BrickWorks").BuildSession)
local Codec = require(Shared.Codec)
local Types = require(Shared.Types)

local Bench = {}

Bench.OWNER = 101
Bench.STRANGER = 202

local counter = 0

function Bench.session(): BuildSession.BuildSession
	return BuildSession.new(Bench.OWNER, "test_build")
end

function Bench.request(session: BuildSession.BuildSession, verb: string, args: any): any
	counter += 1
	return {
		requestId = `t-{counter}`,
		buildId = session.build.buildId,
		revision = session.build.revision,
		verb = verb,
		args = args,
	}
end

function Bench.edit(session: BuildSession.BuildSession, verb: string, args: any): Types.Outcome
	return session:submit(Bench.OWNER, Bench.request(session, verb, args))
end

function Bench.onBench(
	session: BuildSession.BuildSession,
	part: string,
	x: number,
	z: number,
	rot: number?
): Types.Outcome
	return Bench.edit(session, "Place", {
		type = part,
		color = 1,
		rot = rot or 0,
		mount = { kind = "bench", x = x, z = z },
	})
end

function Bench.onPart(
	session: BuildSession.BuildSession,
	part: string,
	source: string,
	target: string,
	socket: string,
	rot: number?
): Types.Outcome
	return Bench.edit(session, "Place", {
		type = part,
		color = 2,
		rot = rot or 0,
		mount = { kind = "socket", source = source, target = target, socket = socket },
	})
end

function Bench.code(outcome: Types.Outcome): string
	return if outcome.problem then outcome.problem.code else "OK"
end

function Bench.canonical(session: BuildSession.BuildSession): string
	return Codec.canonical(session.build)
end

-- Two five-brick towers joined by a deck of plates and beams: 20 pieces in all.
function Bench.bridge(session: BuildSession.BuildSession): { string }
	local problems: { string } = {}
	local function need(outcome: Types.Outcome): string
		if not outcome.ok then
			table.insert(problems, Bench.code(outcome))
		end
		return outcome.createdPart or "none"
	end
	local function tower(x: number): string
		local top = need(Bench.onBench(session, "brick_2x4", x, 40))
		for _ = 2, 5 do
			top = need(Bench.onPart(session, "brick_2x4", "bottom_0_0", top, "top_0_0"))
		end
		return top
	end
	local quarter = 0
	do
		local Orientation = require(Shared.Orientation)
		quarter = Orientation.turn(0, 2, 1) -- lengthways along X
	end
	local left, right = tower(40), tower(46)
	-- Each row spans the six-pitch gap with two overlapping four-long parts and a cap over the joint.
	local rows = 0
	for z = 0, 3 do
		local a = need(Bench.onPart(session, "beam_1x4", "bottom_0_0", left, `top_0_{z}`, quarter))
		need(Bench.onPart(session, "beam_1x4", "bottom_0_3", right, `top_1_{z}`, quarter))
		if a ~= "none" then
			rows += 1
		end
	end
	local first = "p11"
	need(Bench.onPart(session, "plate_2x4", "bottom_0_0", first, "top_0_2"))
	need(Bench.onPart(session, "brick_1x2", "bottom_0_0", first, "top_0_0"))
	if rows ~= 4 then
		table.insert(problems, "incomplete deck")
	end
	return problems
end

return Bench
