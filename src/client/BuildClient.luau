--!strict
-- The client's copy of the build. Sends one edit at a time, applies accepted deltas in order,
-- retries lost requests under the same id, and asks for a fresh snapshot whenever it falls out of step.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("BrickWorks"):WaitForChild("Shared")
local Codec = require(Shared.Codec)
local Graph = require(Shared.Graph)
local Types = require(Shared.Types)

local RETRY_SECONDS = 2
local MAX_ATTEMPTS = 4

local BuildClient = {}
BuildClient.__index = BuildClient

type Pending = { payload: any, sentAt: number, attempts: number }

export type Handlers = {
	sendEdit: (payload: any) -> (),
	requestSync: () -> (),
	changed: (change: Types.Change?) -> (), -- nil means everything was replaced
	settled: (outcome: Types.Outcome) -> (),
	trouble: (message: string) -> (),
}

export type BuildClient = typeof(setmetatable(
	{} :: {
		build: Types.Build?,
		pending: Pending?,
		canUndo: boolean,
		canRedo: boolean,
		handlers: Handlers,
		idPrefix: string,
		counter: number,
		syncSentAt: number?,
	},
	BuildClient
))

function BuildClient.new(idPrefix: string, handlers: Handlers): BuildClient
	return setmetatable({
		build = nil,
		pending = nil,
		canUndo = false,
		canRedo = false,
		handlers = handlers,
		idPrefix = idPrefix,
		counter = 0,
		syncSentAt = nil,
	}, BuildClient)
end

function BuildClient.sync(self: BuildClient, now: number)
	self.syncSentAt = now
	self.handlers.requestSync()
end

-- Returns false when the edit was not sent because the last one is still being answered.
function BuildClient.request(self: BuildClient, verb: string, args: any, now: number): boolean
	local build = self.build
	if not build or self.pending or self.syncSentAt then
		return false
	end
	self.counter += 1
	local payload = {
		requestId = `{self.idPrefix}-{self.counter}`,
		buildId = build.buildId,
		revision = build.revision,
		verb = verb,
		args = args,
	}
	self.pending = { payload = payload, sentAt = now, attempts = 1 }
	self.handlers.sendEdit(payload)
	return true
end

function BuildClient.receiveOutcome(self: BuildClient, outcome: Types.Outcome, now: number)
	local pending = self.pending
	local build = self.build
	if not pending or not build or outcome.requestId ~= pending.payload.requestId then
		return -- a duplicate acknowledgement of something already settled
	end
	self.pending = nil
	self.canUndo = outcome.canUndo
	self.canRedo = outcome.canRedo
	local delta = outcome.delta
	if outcome.ok and delta then
		if delta.from == build.revision then
			Graph.apply(build, delta.change)
			build.revision = delta.to
			self.handlers.changed(delta.change)
		elseif delta.to > build.revision then
			self:sync(now)
		end
	elseif outcome.revision ~= build.revision then
		self:sync(now)
	end
	self.handlers.settled(outcome)
end

function BuildClient.receiveSnapshot(self: BuildClient, message: any)
	local build, problem = Codec.decode(message.snapshot)
	self.syncSentAt = nil
	if not build then
		self.handlers.trouble(problem or "The build could not be read.")
		return
	end
	if self.build and self.build.buildId == build.buildId and build.revision < self.build.revision then
		return -- an older snapshot that arrived late
	end
	self.build = build
	self.pending = nil
	self.canUndo = message.canUndo == true
	self.canRedo = message.canRedo == true
	self.handlers.changed(nil)
end

function BuildClient.step(self: BuildClient, now: number)
	local pending = self.pending
	if pending and now - pending.sentAt > RETRY_SECONDS then
		if pending.attempts >= MAX_ATTEMPTS then
			self.pending = nil
			self.handlers.trouble("The server is not answering. Your last action was not confirmed.")
			self:sync(now)
		else
			pending.attempts += 1
			pending.sentAt = now
			self.handlers.sendEdit(pending.payload)
		end
	end
	if self.syncSentAt and now - self.syncSentAt > RETRY_SECONDS * 2 then
		self:sync(now)
	end
end

return BuildClient
