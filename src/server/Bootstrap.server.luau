--!strict
-- Server entry point: one bench and one build session per player, plus the edit and sync remotes.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local BuildSession = require(script.Parent.BuildSession)
local PlotService = require(script.Parent.PlotService)
local RateLimiter = require(script.Parent.RateLimiter)

local root = ReplicatedStorage:WaitForChild("BrickWorks")
local Budgets = require(root:WaitForChild("Shared").Budgets)
local Placement = require(root:WaitForChild("Shared").Placement)
local network = root:WaitForChild("Network")
local requestEdit = network:WaitForChild("RequestEdit") :: RemoteEvent
local editResult = network:WaitForChild("EditResult") :: RemoteEvent
local syncBuild = network:WaitForChild("SyncBuild") :: RemoteEvent

type Workspace = {
	session: BuildSession.BuildSession,
	plot: PlotService.Plot,
	edits: RateLimiter.RateLimiter,
	syncs: RateLimiter.RateLimiter,
	refused: number,
}

local workspaces: { [Player]: Workspace } = {}

local function ensure(player: Player): Workspace?
	local existing = workspaces[player]
	if existing then
		return existing
	end
	if player.Parent ~= Players then
		return nil -- a late packet from someone who already left
	end
	local now = os.clock()
	local created: Workspace = {
		session = BuildSession.new(player.UserId, HttpService:GenerateGUID(false)),
		plot = PlotService.allocate(player.UserId),
		edits = RateLimiter.new(Budgets.EDIT_BURST, Budgets.EDIT_REFILL_PER_SECOND, now),
		syncs = RateLimiter.new(Budgets.SYNC_BURST, Budgets.SYNC_REFILL_PER_SECOND, now),
		refused = 0,
	}
	workspaces[player] = created
	return created
end

requestEdit.OnServerEvent:Connect(function(player: Player, request: any)
	local space = ensure(player)
	if not space then
		return
	end
	if not space.edits:take(os.clock()) then
		-- Answer the first few so an honest client can back off, then go quiet.
		space.refused += 1
		local requestId = BuildSession.readRequestId(request)
		if requestId and space.refused <= 5 then
			local busy: any = {
				requestId = requestId,
				ok = false,
				revision = space.session.build.revision,
				canUndo = space.session:canUndo(),
				canRedo = space.session:canRedo(),
				problem = Placement.problem(
					"TOO_FAST",
					"That was too many edits at once.",
					"Wait a moment and try again."
				),
			}
			editResult:FireClient(player, busy)
		end
		return
	end
	space.refused = 0
	editResult:FireClient(player, space.session:submit(player.UserId, request))
end)

syncBuild.OnServerEvent:Connect(function(player: Player)
	local space = ensure(player)
	if space and space.syncs:take(os.clock()) then
		syncBuild:FireClient(player, {
			snapshot = space.session:snapshot(),
			origin = space.plot.origin,
			canUndo = space.session:canUndo(),
			canRedo = space.session:canRedo(),
		})
	end
end)

PlotService.start()

Players.PlayerAdded:Connect(function(player)
	ensure(player)
end)
for _, player in Players:GetPlayers() do
	ensure(player)
end
Players.PlayerRemoving:Connect(function(player)
	workspaces[player] = nil
	PlotService.release(player.UserId)
end)

if RunService:IsStudio() then
	local tests = ServerStorage:WaitForChild("BrickWorks"):WaitForChild("Tests")
	task.spawn(require(tests.RunAll) :: any)
end
