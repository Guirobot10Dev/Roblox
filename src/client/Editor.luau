--!strict
-- What the player is doing right now: active part, rotation, ghost and selection.
-- Every input device ends up calling these same methods.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("BrickWorks"):WaitForChild("Shared")
local BuildClient = require(script.Parent.BuildClient)
local Catalog = require(Shared.Catalog)
local Graph = require(Shared.Graph)
local Orientation = require(Shared.Orientation)
local Snap = require(Shared.Snap)
local Types = require(Shared.Types)

local AXIS_NAMES = { "X", "Y", "Z" }
local AXIS_ORDER = { [2] = 1, [1] = 3, [3] = 2 }

export type Notice = { kind: "info" | "good" | "warning" | "blocked", text: string }

local Editor = {}
Editor.__index = Editor

export type Editor = typeof(setmetatable(
	{} :: {
		client: BuildClient.BuildClient,
		tool: "select" | "place",
		partType: string,
		color: number,
		rot: number,
		axis: number,
		cycle: number,
		ray: Snap.Ray?,
		result: Snap.Result?,
		selection: { [string]: boolean },
		notice: Notice?,
		dirty: boolean,
		bestKey: string?,
	},
	Editor
))

function Editor.new(client: BuildClient.BuildClient): Editor
	return setmetatable({
		client = client,
		tool = "select" :: "select",
		partType = Catalog.order[1],
		color = 3,
		rot = Orientation.IDENTITY,
		axis = 2,
		cycle = 0,
		ray = nil,
		result = nil,
		selection = {},
		notice = nil,
		dirty = true,
		bestKey = nil,
	}, Editor)
end

function Editor.say(self: Editor, kind: "info" | "good" | "warning" | "blocked", text: string)
	self.notice = { kind = kind, text = text }
	self.dirty = true
end

function Editor.selectedIds(self: Editor): { string }
	return Graph.sortedIds(self.selection)
end

function Editor.axisName(self: Editor): string
	return AXIS_NAMES[self.axis]
end

-- Recompute the ghost for the current pointer.
function Editor.refresh(self: Editor)
	local build = self.client.build
	local ray = self.ray
	if self.tool ~= "place" or not build or not ray then
		self.result = nil
		return
	end
	local current = if self.result and self.result.chosen then self.result.chosen.key else nil
	local result = Snap.find(build, self.partType, self.rot, ray, current, self.cycle)
	-- Stepping through fits only lasts while the pointer stays on the same spot.
	local best = if result.legal[1] then result.legal[1].key else nil
	if self.cycle > 0 and best ~= self.bestKey then
		self.cycle = 0
		result = Snap.find(build, self.partType, self.rot, ray, nil, 0)
		best = if result.legal[1] then result.legal[1].key else nil
	end
	self.bestKey = best
	self.result = result
end

function Editor.aim(self: Editor, ray: Snap.Ray?)
	self.ray = ray
	self:refresh()
end

function Editor.pick(self: Editor, partType: string)
	local def = Catalog.get(partType)
	if not def then
		return
	end
	self.partType = partType
	self.tool = "place"
	self.cycle = 0
	table.clear(self.selection)
	self:say("info", `{def.label} ready. Aim at the bench or at another part.`)
	self:refresh()
end

function Editor.pickNext(self: Editor, step: number)
	local index = table.find(Catalog.order, self.partType) or 1
	if self.tool == "place" then
		index = (index - 1 + step) % #Catalog.order + 1
	end
	self:pick(Catalog.order[index])
end

function Editor.setColor(self: Editor, color: number)
	if Catalog.isColor(color) then
		self.color = color
		self.dirty = true
	end
end

function Editor.cancel(self: Editor)
	self.tool = "select"
	self.cycle = 0
	self.result = nil
	table.clear(self.selection)
	self:say("info", "Select a piece, or pick a part to place.")
end

function Editor.rotate(self: Editor, direction: number)
	self.rot = Orientation.turn(self.rot, self.axis, direction)
	self.cycle = 0
	self.dirty = true
	self:refresh()
end

function Editor.cycleAxis(self: Editor)
	self.axis = AXIS_ORDER[self.axis]
	self:say("info", `Turning around the {self:axisName()} axis.`)
end

function Editor.nextFit(self: Editor)
	local result = self.result
	if not result or #result.legal < 2 then
		self:say("info", "There is only one fit here.")
		return
	end
	-- Step on from the fit being shown, which may not be the top-ranked one.
	local shown = 1
	for index, candidate in result.legal do
		if result.chosen and candidate.key == result.chosen.key then
			shown = index
		end
	end
	local nextIndex = shown % #result.legal + 1
	self.cycle = if nextIndex == 1 then #result.legal else nextIndex - 1
	self.dirty = true
	self:refresh()
end

function Editor.place(self: Editor, now: number)
	local chosen = if self.result then self.result.chosen else nil
	if self.tool ~= "place" then
		return
	end
	if not chosen then
		self:say("blocked", "Aim at the bench or at a part first.")
		return
	end
	local problem = chosen.evaluation.problem
	if problem then
		self:say("blocked", `{problem.message} {problem.fix}`)
		return
	end
	self.client:request("Place", {
		type = self.partType,
		color = self.color,
		rot = chosen.rot,
		mount = chosen.mount,
	}, now)
end

function Editor.select(self: Editor, additive: boolean)
	local build = self.client.build
	local ray = self.ray
	if not build or not ray then
		return
	end
	local hit = Snap.pick(build, ray)
	local id = if hit then hit.part else nil
	if not id then
		if not additive then
			table.clear(self.selection)
		end
		self:say("info", "Nothing selected.")
		return
	end
	local was = self.selection[id] == true
	if not additive then
		table.clear(self.selection)
	end
	if was and additive then
		self.selection[id] = nil
	else
		self.selection[id] = true
	end
	local count = #self:selectedIds()
	if count == 1 then
		local only = self:selectedIds()[1]
		local links = #Graph.linksOf(build, only)
		self:say(
			"info",
			`{build.geometry[only].def.label} selected, joined to {links} other {if links == 1
				then "piece"
				else "pieces"}.`
		)
	else
		self:say("info", `{count} pieces selected.`)
	end
end

function Editor.delete(self: Editor, now: number)
	local ids = self:selectedIds()
	if #ids == 0 then
		self:say("info", "Select a piece to delete first.")
		return
	end
	self.client:request("Remove", { parts = ids }, now)
end

function Editor.undo(self: Editor, now: number)
	self.client:request("Undo", {}, now)
end

function Editor.redo(self: Editor, now: number)
	self.client:request("Redo", {}, now)
end

-- Called when the build changes underneath the tool.
function Editor.buildChanged(self: Editor)
	local build = self.client.build
	for id in self.selection do
		if not build or not build.parts[id] then
			self.selection[id] = nil
		end
	end
	self.dirty = true
	self:refresh()
end

function Editor.settled(self: Editor, outcome: Types.Outcome)
	local problem = outcome.problem
	if problem then
		self:say("blocked", `{problem.message} {problem.fix}`)
	elseif outcome.createdPart then
		self:say("good", "Placed.")
	elseif outcome.delta then
		local change = outcome.delta.change
		self:say("good", `{#change.addParts} added, {#change.removeParts} removed.`)
	end
end

return Editor
