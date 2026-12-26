--!strict
-- One player's live build: admission, commit, history and retry safety.
-- Makes no Roblox calls beyond locating its modules and never yields, so an edit is all or nothing.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("BrickWorks"):WaitForChild("Shared")
local Budgets = require(Shared.Budgets)
local Catalog = require(Shared.Catalog)
local Codec = require(Shared.Codec)
local Graph = require(Shared.Graph)
local Payload = require(Shared.Payload)
local Placement = require(Shared.Placement)
local Types = require(Shared.Types)

local BuildSession = {}
BuildSession.__index = BuildSession

type Remembered = { fingerprint: string, outcome: Types.Outcome }

export type BuildSession = typeof(setmetatable(
	{} :: {
		ownerId: number,
		build: Types.Build,
		undoStack: { Types.Change },
		redoStack: { Types.Change },
		nextPart: number,
		nextLink: number,
		remembered: { [string]: Remembered },
		rememberedOrder: { string },
	},
	BuildSession
))

function BuildSession.new(ownerId: number, buildId: string): BuildSession
	return setmetatable({
		ownerId = ownerId,
		build = Graph.new(buildId),
		undoStack = {},
		redoStack = {},
		nextPart = 1,
		nextLink = 1,
		remembered = {},
		rememberedOrder = {},
	}, BuildSession)
end

function BuildSession.snapshot(self: BuildSession): Types.Snapshot
	return Codec.encode(self.build)
end

function BuildSession.canUndo(self: BuildSession): boolean
	return #self.undoStack > 0
end

function BuildSession.canRedo(self: BuildSession): boolean
	return #self.redoStack > 0
end

local function refuse(self: BuildSession, requestId: string, problem: Types.Problem): Types.Outcome
	return {
		requestId = requestId,
		ok = false,
		revision = self.build.revision,
		canUndo = self:canUndo(),
		canRedo = self:canRedo(),
		problem = problem,
		delta = nil,
		createdPart = nil,
	}
end

local MALFORMED = Placement.problem("MALFORMED", "That request could not be read.", "Try the action again.")

local function commit(self: BuildSession, change: Types.Change): Types.Delta
	local from = self.build.revision
	Graph.apply(self.build, change)
	self.build.revision = from + 1
	return { from = from, to = from + 1, change = change }
end

local function record(self: BuildSession, change: Types.Change): Types.Delta
	local delta = commit(self, change)
	table.insert(self.undoStack, change)
	if #self.undoStack > Budgets.MAX_HISTORY then
		table.remove(self.undoStack, 1)
	end
	table.clear(self.redoStack)
	return delta
end

local function onlyFields(record_: any, fields: { [string]: boolean }): boolean
	if type(record_) ~= "table" then
		return false
	end
	for key in record_ do
		if not fields[key] then
			return false
		end
	end
	return true
end

local PLACE_FIELDS = { type = true, color = true, rot = true, mount = true, settings = true }
local BENCH_FIELDS = { kind = true, x = true, z = true }
local SOCKET_FIELDS = { kind = true, source = true, target = true, socket = true }

local function readMount(mount: any): Types.Mount?
	if type(mount) ~= "table" then
		return nil
	end
	if mount.kind == "bench" and onlyFields(mount, BENCH_FIELDS) then
		if Codec.isInteger(mount.x, -10000, 10000) and Codec.isInteger(mount.z, -10000, 10000) then
			return { kind = "bench", x = mount.x, z = mount.z }
		end
	elseif mount.kind == "socket" and onlyFields(mount, SOCKET_FIELDS) then
		if type(mount.source) == "string" and type(mount.socket) == "string" and Codec.isId(mount.target, "p") then
			return { kind = "socket", source = mount.source, target = mount.target, socket = mount.socket }
		end
	end
	return nil
end

type VerbResult = { problem: Types.Problem?, delta: Types.Delta?, createdPart: string? }

local VERBS: { [string]: (self: BuildSession, args: any) -> VerbResult } = {}

function VERBS.Place(self: BuildSession, args: any): VerbResult
	if not onlyFields(args, PLACE_FIELDS) then
		return { problem = MALFORMED }
	end
	local mount = readMount(args.mount)
	if not mount or type(args.type) ~= "string" or type(args.rot) ~= "number" then
		return { problem = MALFORMED }
	end
	-- No part has settings yet, so any setting is refused rather than ignored.
	if args.settings ~= nil and (type(args.settings) ~= "table" or next(args.settings) ~= nil) then
		return { problem = MALFORMED }
	end
	if not Catalog.isColor(args.color) then
		return { problem = Placement.problem("BAD_COLOR", "That color is not available.", "Pick a palette color.") }
	end

	local pos, unresolved = Placement.resolve(self.build, args.type, args.rot, mount)
	if not pos then
		return { problem = unresolved }
	end
	local evaluation = Placement.evaluate(self.build, args.type, args.rot, pos)
	if not evaluation.ok then
		return { problem = evaluation.problem }
	end

	local id = `p{self.nextPart}`
	local links: { Types.Link } = {}
	for index, contact in evaluation.contacts do
		local mate = contact.mates[1]
		local function real(part: string): string
			return if part == Placement.NEW_PART then id else part
		end
		table.insert(links, {
			id = `l{self.nextLink + index - 1}`,
			kind = "rigid" :: "rigid",
			a = { real(mate.studPart), mate.stud },
			b = { real(mate.receiverPart), mate.receiver },
		})
	end
	self.nextPart += 1
	self.nextLink += #links
	local part: Types.Part = {
		id = id,
		type = args.type,
		pos = pos,
		rot = args.rot,
		color = args.color,
		settings = {},
	}
	local delta = record(self, { addParts = { part }, removeParts = {}, addLinks = links, removeLinks = {} })
	return { delta = delta, createdPart = id }
end

function VERBS.Remove(self: BuildSession, args: any): VerbResult
	if not onlyFields(args, { parts = true }) or type(args.parts) ~= "table" then
		return { problem = MALFORMED }
	end
	local ids = args.parts
	local count = 0
	for _ in ids do
		count += 1
	end
	if count == 0 or count ~= #ids or count > Budgets.MAX_SELECTION then
		return { problem = MALFORMED }
	end

	local parts: { Types.Part } = {}
	local links: { Types.Link } = {}
	local seenPart: { [string]: boolean } = {}
	local seenLink: { [string]: boolean } = {}
	for _, id in ids do
		if not Codec.isId(id, "p") or seenPart[id] then
			return { problem = MALFORMED }
		end
		local part = self.build.parts[id]
		if not part then
			return { problem = Placement.problem("NO_SUCH_PART", "That piece is already gone.", "Select it again.") }
		end
		seenPart[id] = true
		table.insert(parts, Graph.copyPart(part))
		for _, linkId in Graph.linksOf(self.build, id) do
			if not seenLink[linkId] then
				seenLink[linkId] = true
				table.insert(links, Graph.copyLink(self.build.links[linkId]))
			end
		end
	end
	return { delta = record(self, { addParts = {}, removeParts = parts, addLinks = {}, removeLinks = links }) }
end

function VERBS.Undo(self: BuildSession, args: any): VerbResult
	if not onlyFields(args, {}) then
		return { problem = MALFORMED }
	end
	local change = table.remove(self.undoStack)
	if not change then
		return { problem = Placement.problem("NOTHING_TO_UNDO", "There is nothing to undo.", "Place a part first.") }
	end
	table.insert(self.redoStack, change)
	return { delta = commit(self, Graph.invert(change)) }
end

function VERBS.Redo(self: BuildSession, args: any): VerbResult
	if not onlyFields(args, {}) then
		return { problem = MALFORMED }
	end
	local change = table.remove(self.redoStack)
	if not change then
		return { problem = Placement.problem("NOTHING_TO_REDO", "There is nothing to redo.", "Undo something first.") }
	end
	table.insert(self.undoStack, change)
	return { delta = commit(self, change) }
end

local REQUEST_FIELDS = { requestId = true, buildId = true, revision = true, verb = true, args = true }

-- The request id if it is usable, so that even a malformed request can be answered.
function BuildSession.readRequestId(request: any): string?
	local id = if type(request) == "table" then request.requestId else nil
	if type(id) == "string" and #id <= 40 and string.match(id, "^[%w%-]+$") then
		return id
	end
	return nil
end

function BuildSession.submit(self: BuildSession, actorId: number, request: any): Types.Outcome
	local requestId = BuildSession.readRequestId(request)
	if not requestId then
		return refuse(self, "", MALFORMED)
	end
	local fingerprint = Payload.fingerprint(request)
	if
		not fingerprint
		or not onlyFields(request, REQUEST_FIELDS)
		or type(request.buildId) ~= "string"
		or not Codec.isInteger(request.revision, 0, 2 ^ 53)
		or type(request.verb) ~= "string"
		or type(request.args) ~= "table"
	then
		return refuse(self, requestId, MALFORMED)
	end
	if actorId ~= self.ownerId or request.buildId ~= self.build.buildId then
		return refuse(
			self,
			requestId,
			Placement.problem("NOT_YOUR_BUILD", "You cannot edit that build.", "Build on your own bench.")
		)
	end

	local previous = self.remembered[requestId]
	if previous then
		if previous.fingerprint == fingerprint then
			return previous.outcome
		end
		return refuse(
			self,
			requestId,
			Placement.problem("REUSED_REQUEST", "That request id was already used.", "Try the action again.")
		)
	end

	local outcome: Types.Outcome
	local verb = VERBS[request.verb]
	if not verb then
		outcome = refuse(self, requestId, MALFORMED)
	elseif request.revision ~= self.build.revision then
		outcome = refuse(
			self,
			requestId,
			Placement.problem("STALE", "The build changed since that action began.", "Look again, then retry.")
		)
	else
		local result = verb(self, request.args)
		if result.delta then
			outcome = {
				requestId = requestId,
				ok = true,
				revision = self.build.revision,
				canUndo = self:canUndo(),
				canRedo = self:canRedo(),
				problem = nil,
				delta = result.delta,
				createdPart = result.createdPart,
			}
		else
			outcome = refuse(self, requestId, result.problem or MALFORMED)
		end
	end

	self.remembered[requestId] = { fingerprint = fingerprint, outcome = outcome }
	table.insert(self.rememberedOrder, requestId)
	if #self.rememberedOrder > Budgets.REMEMBERED_REQUESTS then
		self.remembered[table.remove(self.rememberedOrder, 1) :: string] = nil
	end
	return outcome
end

return BuildSession
