--!strict
-- Client entry point. Wires input to the editor, the editor to the server, and both to the view.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local BuildClient = require(script.Parent.BuildClient)
local BuildView = require(script.Parent.BuildView)
local CameraRig = require(script.Parent.CameraRig)
local Editor = require(script.Parent.Editor)
local EditorUI = require(script.Parent.EditorUI)
local InputRouter = require(script.Parent.InputRouter)

local root = ReplicatedStorage:WaitForChild("BrickWorks")
local Budgets = require(root:WaitForChild("Shared").Budgets)
local Catalog = require(root:WaitForChild("Shared").Catalog)
local Snap = require(root:WaitForChild("Shared").Snap)
local Units = require(root:WaitForChild("Shared").Units)
local network = root:WaitForChild("Network")
local requestEdit = network:WaitForChild("RequestEdit") :: RemoteEvent
local editResult = network:WaitForChild("EditResult") :: RemoteEvent
local syncBuild = network:WaitForChild("SyncBuild") :: RemoteEvent

local NOTICE_SECONDS = 2.5

-- Roblox's own chat, player list and backpack would sit on top of the workbench panels, and nothing in
-- a private bench uses them.
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)

local player = Players.LocalPlayer
local view = BuildView.new()
local camera = CameraRig.new()

local device: InputRouter.Device = "mouse"
local origin = CFrame.new()
local noticeUntil = 0
local lastNotice: any = nil
local arrived = false

local editor: Editor.Editor
local ui: EditorUI.EditorUI

local client = BuildClient.new(string.sub(HttpService:GenerateGUID(false), 1, 8), {
	sendEdit = function(payload)
		requestEdit:FireServer(payload)
	end,
	requestSync = function()
		syncBuild:FireServer()
	end,
	changed = function(change)
		if editor.client.build then
			view:show(editor.client.build, change)
		end
		editor:buildChanged()
	end,
	settled = function(outcome)
		editor:settled(outcome)
		if not outcome.ok then
			ui:flash()
		end
	end,
	trouble = function(message)
		editor:say("blocked", message)
		ui:flash()
	end,
})
editor = Editor.new(client)

-- Screen ray to plot-space ticks.
local function plotRay(ray: Ray): Snap.Ray
	local from = origin:PointToObjectSpace(ray.Origin)
	local toward = origin:VectorToObjectSpace(ray.Direction).Unit
	return {
		origin = { Units.toTicks(from.X), Units.toTicks(from.Y), Units.toTicks(from.Z) },
		direction = { toward.X, toward.Y, toward.Z },
	}
end

local lastRay: Ray? = nil
local function aim(ray: Ray)
	if lastRay and lastRay.Origin == ray.Origin and lastRay.Direction == ray.Direction and editor.ray then
		return
	end
	lastRay = ray
	editor:aim(plotRay(ray))
	-- Once the player aims, what the ghost says matters more than an earlier remark. Refusals stay up.
	if editor.notice and editor.notice.kind ~= "blocked" then
		editor.notice = nil
	end
	editor.dirty = true
end

-- Input positions are measured below the top bar inset, which is what ScreenPointToRay expects.
local function aimAt(point: Vector2)
	local view_ = Workspace.CurrentCamera
	if view_ then
		aim(view_:ScreenPointToRay(point.X, point.Y))
	end
end

local function aimCenter()
	local view_ = Workspace.CurrentCamera
	if view_ then
		aim(view_:ViewportPointToRay(view_.ViewportSize.X / 2, view_.ViewportSize.Y / 2))
	end
end

local function place()
	editor:place(os.clock())
	local chosen = if editor.result then editor.result.chosen else nil
	if editor.tool == "place" and (not chosen or not chosen.evaluation.ok) then
		ui:flash()
	end
end

local function pick(partType: string)
	editor:pick(partType)
	if not editor.ray then
		aimCenter()
	end
end

-- Frame the whole build, or the middle of an empty bench.
local function focus()
	local build = client.build
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	if build then
		for _, geometry in build.geometry do
			local a, b = geometry.solid.min, geometry.solid.max
			low = low:Min(Vector3.new(a[1], a[2], a[3]))
			high = high:Max(Vector3.new(b[1], b[2], b[3]))
		end
	end
	if low.X > high.X then
		local middle = Vector3.new(Units.PLOT_TICKS[1] / 2, 0, Units.PLOT_TICKS[3] / 2)
		low, high = middle, middle
	end
	local toStuds = Units.toStuds(1)
	camera:focus(origin:PointToWorldSpace((low + high) / 2 * toStuds), (high - low).Magnitude * toStuds * 1.5 + 14)
end

ui = EditorUI.new(player:WaitForChild("PlayerGui"), {
	pick = pick,
	color = function(color)
		editor:setColor(color)
	end,
	rotate = function()
		editor:rotate(1)
	end,
	cycleAxis = function()
		editor:cycleAxis()
	end,
	nextFit = function()
		editor:nextFit()
	end,
	place = place,
	cancel = function()
		editor:cancel()
	end,
	delete = function()
		editor:delete(os.clock())
	end,
	undo = function()
		editor:undo(os.clock())
	end,
	redo = function()
		editor:redo(os.clock())
	end,
	focus = focus,
})

local function primary(additive: boolean)
	if editor.tool == "place" then
		place()
	else
		editor:select(additive)
	end
end

local stepInput = InputRouter.start({
	aimAt = aimAt,
	aimCenter = aimCenter,
	primary = primary,
	-- A tap positions the ghost and waits for the Place button; with no part picked it selects.
	tap = function()
		if editor.tool == "select" then
			editor:select(false)
		end
	end,
	orbit = function(dx, dy)
		camera:orbit(dx, dy)
	end,
	pan = function(right, forward)
		camera:pan(right, forward)
	end,
	drag = function(right, up)
		camera:drag(right, up)
	end,
	zoom = function(factor)
		camera:zoom(factor)
	end,
	rotate = function(direction)
		if editor.tool == "place" then
			editor:rotate(direction)
		end
	end,
	cycleAxis = function()
		if editor.tool == "place" then
			editor:cycleAxis()
		end
	end,
	nextFit = function()
		if editor.tool == "place" then
			editor:nextFit()
		end
	end,
	cancel = function()
		editor:cancel()
	end,
	delete = function()
		editor:delete(os.clock())
	end,
	undo = function()
		editor:undo(os.clock())
	end,
	redo = function()
		editor:redo(os.clock())
	end,
	focus = focus,
	pickSlot = function(index)
		if Catalog.order[index] then
			pick(Catalog.order[index])
		end
	end,
	nextPart = function()
		editor:pickNext(1)
	end,
	nextColor = function()
		editor:setColor(editor.color % #Catalog.palette + 1)
	end,
	help = function()
		ui:toggleHelp()
	end,
	deviceChanged = function(next_)
		device = next_
		editor.dirty = true
	end,
})

local function describe(): { kind: "info" | "good" | "warning" | "blocked", text: string }
	local build = client.build
	if not build then
		return { kind = "info", text = "Setting up your bench…" }
	end
	if editor.notice and os.clock() < noticeUntil then
		return editor.notice
	end
	if editor.tool == "place" then
		local chosen = if editor.result then editor.result.chosen else nil
		if not chosen then
			return { kind = "info", text = "Aim at the bench or at another part." }
		end
		local problem = chosen.evaluation.problem
		if problem then
			return { kind = "blocked", text = `{problem.message} {problem.fix}` }
		end
		local contacts = chosen.evaluation.contacts
		if #contacts == 0 then
			if build.partCount == 0 then
				return { kind = "good", text = "Fits on the bench." }
			end
			return { kind = "warning", text = "Fits on the bench, but joins no other piece." }
		end
		local seats = 0
		for _, contact in contacts do
			seats += #contact.mates
		end
		return {
			kind = "good",
			text = `Joins {#contacts} {if #contacts == 1 then "piece" else "pieces"} with {seats} {if seats == 1
				then "stud"
				else "studs"}.`,
		}
	end
	local count = #editor:selectedIds()
	if count > 0 then
		return { kind = "info", text = `{count} selected.` }
	end
	if build.partCount == 0 then
		return { kind = "info", text = "Pick a part to start building. Builds last until you leave." }
	end
	return { kind = "info", text = "Select a piece, or pick a part to place." }
end

editResult.OnClientEvent:Connect(function(outcome: any)
	client:receiveOutcome(outcome, os.clock())
end)

syncBuild.OnClientEvent:Connect(function(message: any)
	if typeof(message.origin) == "CFrame" and (not arrived or message.origin ~= origin) then
		origin = message.origin
		view:setOrigin(origin)
		local size = Units.PLOT_TICKS
		camera:limit(
			origin.Position,
			origin.Position + Vector3.new(Units.toStuds(size[1]), Units.toStuds(size[2]), Units.toStuds(size[3]))
		)
	end
	client:receiveSnapshot(message)
	if not arrived and client.build then
		arrived = true
		focus()
	end
end)
client:sync(os.clock())

local noticeShowing = false
RunService.RenderStepped:Connect(function(dt: number)
	stepInput(dt)
	camera:update()
	local now = os.clock()
	client:step(now)

	if editor.notice ~= lastNotice then
		lastNotice = editor.notice
		noticeUntil = if lastNotice then now + NOTICE_SECONDS else 0
		editor.dirty = true
	end
	if noticeShowing ~= (now < noticeUntil) then
		noticeShowing = now < noticeUntil
		editor.dirty = true
	end
	if not editor.dirty then
		return
	end
	editor.dirty = false

	local result = editor.result
	view:showGhost(
		editor.partType,
		if editor.tool == "place" and result then result.chosen else nil,
		editor.color,
		editor.axis
	)
	view:showSelection(editor.selection)
	local build = client.build
	ui:update({
		device = device,
		tool = editor.tool,
		partType = editor.partType,
		color = editor.color,
		axis = editor:axisName(),
		selected = #editor:selectedIds(),
		pieces = if build then build.partCount else 0,
		pieceLimit = Budgets.MAX_PIECES,
		canUndo = client.canUndo,
		canRedo = client.canRedo,
		ready = build ~= nil,
		status = describe(),
		fits = if result then #result.legal else 0,
	})
end)
