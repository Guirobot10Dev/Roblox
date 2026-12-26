--!strict
-- The client's editor and sync logic, driven by rays instead of a device.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("BrickWorks"):WaitForChild("Shared")
local StarterPlayerScripts = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
local Bench = require(script.Parent.Bench)
local BuildClient = require(StarterPlayerScripts:WaitForChild("BrickWorks").BuildClient)
local Codec = require(Shared.Codec)
local Editor = require(StarterPlayerScripts:WaitForChild("BrickWorks").Editor)
local Harness = require(script.Parent.Harness)
local Snap = require(Shared.Snap)

-- A client wired straight to a session. `lose` drops that many replies.
local function connect()
	local session = Bench.session()
	local inbox: { any } = {}
	local link = { lose = 0, sent = 0, syncs = 0, trouble = "" }
	local editor: any = nil
	local client: BuildClient.BuildClient
	client = BuildClient.new("test", {
		sendEdit = function(payload)
			link.sent += 1
			local outcome = session:submit(Bench.OWNER, payload)
			if link.lose > 0 then
				link.lose -= 1
			else
				table.insert(inbox, { outcome = outcome })
			end
		end,
		requestSync = function()
			link.syncs += 1
			table.insert(inbox, {
				snapshot = session:snapshot(),
				canUndo = session:canUndo(),
				canRedo = session:canRedo(),
			})
		end,
		changed = function()
			if editor then
				editor:buildChanged()
			end
		end,
		settled = function(outcome)
			editor:settled(outcome)
		end,
		trouble = function(message)
			link.trouble = message
		end,
	})
	editor = Editor.new(client)
	local function deliver(now: number)
		while #inbox > 0 do
			local message = table.remove(inbox, 1) :: any
			if message.outcome then
				client:receiveOutcome(message.outcome, now)
			else
				client:receiveSnapshot(message)
			end
		end
	end
	client:sync(0)
	deliver(0)
	return session, client, editor :: Editor.Editor, deliver, link
end

-- Straight down onto a point given in pitches.
local function down(x: number, z: number): Snap.Ray
	return { origin = { x * 12, 600, z * 12 }, direction = { 0, -1, 0 } }
end

return function(t: Harness.Harness)
	t:test("the player path: place, stack, refuse, delete, undo", function()
		local session, client, editor, deliver = connect()
		editor:pick("plate_2x4")
		editor:aim(down(41, 42))
		editor:place(0)
		deliver(0)
		t:equal(session.build.partCount, 1, "plate placed")
		t:equal(session.build.parts.p1.pos[1], 40 * 12, "plate is centred on the pointer")

		editor:pick("brick_1x2")
		editor:rotate(1)
		editor:aim(down(41, 41.5))
		editor:place(0)
		deliver(0)
		t:equal(session.build.linkCount, 1, "brick snapped onto the plate")
		t:equal(session.build.parts.p2.pos[2], 4, "brick sits one plate up")

		-- Half over the plate's edge, resting on the bench, there is nowhere to go.
		editor:pick("brick_2x4")
		editor:aim(down(42.4, 42))
		assert(editor.result and editor.result.chosen)
		t:equal(editor.result.chosen.evaluation.ok, false, "overlap is shown before clicking")
		editor:place(0)
		deliver(0)
		t:equal(session.build.partCount, 2, "nothing was placed")
		t:truthy(editor.notice and editor.notice.kind == "blocked", "the reason is shown")

		editor:cancel()
		editor:aim(down(41, 41.5))
		editor:select(false)
		t:equal(table.concat(editor:selectedIds(), " "), "p2", "selection")
		editor:delete(0)
		deliver(0)
		t:equal(session.build.partCount, 1, "deleted")
		t:equal(#editor:selectedIds(), 0, "selection of a deleted piece is dropped")
		editor:undo(0)
		deliver(0)
		assert(client.build)
		t:equal(Codec.canonical(client.build), Bench.canonical(session), "client matches server")
		t:equal(client.build.partCount, 2, "restored")
	end)

	t:test("ghost and server agree everywhere on a crowded bench", function()
		local session, client, editor, deliver = connect()
		Bench.bridge(session)
		client:sync(0)
		deliver(0)
		assert(client.build)
		local tried, legal = 0, 0
		for _, part in { "brick_1x1", "plate_2x4", "beam_1x4" } do
			for rot = 0, 23, 5 do
				for x = 38, 50, 3 do
					for z = 38, 46, 3 do
						editor:pick(part)
						editor.rot = rot
						editor:aim(down(x + 0.3, z + 0.4))
						local chosen = if editor.result then editor.result.chosen else nil
						assert(chosen, "something is always offered over the bench")
						if not chosen.mount then
							t:equal(chosen.evaluation.ok, false, "a ghost with nothing to hold it is blocked")
							continue
						end
						tried += 1
						local outcome = Bench.edit(session, "Place", {
							type = part,
							color = 1,
							rot = rot,
							mount = chosen.mount,
						})
						t:equal(outcome.ok, chosen.evaluation.ok, `{part} rot {rot} at {x},{z}`)
						if outcome.ok then
							legal += 1
							assert(outcome.createdPart)
							local pos = session.build.parts[outcome.createdPart].pos
							t:equal(table.concat(pos, ","), table.concat(chosen.pos, ","), "same position")
							Bench.edit(session, "Undo", {})
						end
					end
				end
			end
		end
		t:truthy(legal > tried / 4, `enough legal fits to be meaningful: {legal} of {tried}`)
	end)

	t:test("cycling visits every fit once and returns to the first", function()
		local _, _, editor, deliver = connect()
		editor:pick("brick_2x4")
		editor:aim(down(41, 42))
		editor:place(0)
		deliver(0)
		editor:pick("brick_1x1")
		editor:aim(down(40.5, 40.5))
		assert(editor.result and editor.result.chosen)
		local count = #editor.result.legal
		t:truthy(count > 1, "several fits")
		local first = editor.result.chosen.key
		local seen: { [string]: boolean } = {}
		for _ = 1, count do
			assert(editor.result and editor.result.chosen)
			t:truthy(not seen[editor.result.chosen.key], "fit repeated early")
			seen[editor.result.chosen.key] = true
			editor:nextFit()
		end
		assert(editor.result and editor.result.chosen)
		t:equal(editor.result.chosen.key, first, "back at the start")
	end)

	t:test("a lost reply is retried and still edits once", function()
		local session, client, editor, deliver, link = connect()
		editor:pick("brick_1x1")
		editor:aim(down(20.5, 20.5))
		link.lose = 1
		editor:place(0)
		deliver(0)
		t:truthy(client.pending, "still waiting")
		editor:place(0.1)
		t:equal(link.sent, 1, "a second click does not send a second edit")
		client:step(3)
		deliver(3)
		t:equal(session.build.partCount, 1, "one piece on the server")
		assert(client.build)
		t:equal(client.build.partCount, 1, "one piece on the client")
		t:equal(client.pending, nil, "settled")
	end)

	t:test("a client that fell behind catches up", function()
		local session, client, editor, deliver = connect()
		Bench.onBench(session, "brick_1x1", 3, 3)
		editor:pick("brick_1x1")
		editor:aim(down(20.5, 20.5))
		editor:place(0)
		deliver(0)
		assert(client.build)
		t:equal(client.build.revision, session.build.revision, "revision")
		t:equal(Codec.canonical(client.build), Bench.canonical(session), "design")
		t:equal(editor.tool, "place", "the tool is kept")
	end)

	t:test("giving up on a silent server says so and resyncs", function()
		local _, client, editor, deliver, link = connect()
		editor:pick("brick_1x1")
		editor:aim(down(20.5, 20.5))
		link.lose = 99
		editor:place(0)
		for second = 1, 20 do
			client:step(second)
			deliver(second)
		end
		t:truthy(#link.trouble > 0, "the player is told")
		assert(client.build)
		t:equal(client.build.partCount, 1, "the resync shows what really happened")
		t:equal(client.pending, nil, "ready for the next edit")
	end)
end
