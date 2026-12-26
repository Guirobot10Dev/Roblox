-- A stand-in for the parts of the Roblox engine that BrickWorks scripts touch.
--
-- It loads the real built place file and runs the real server and client scripts against it, with two
-- separate clients and copied remote traffic. Instances, properties and datatypes come from Lune's
-- Roblox library, so misspelt members and wrong value types fail here as they would in Studio.
--
-- It is NOT Roblox: there is no physics, rendering, text measurement, real input or network delay.
-- Passing here is evidence about script logic only.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local Engine = {}

type Context = { [string]: any }

local current: Context = nil :: any
local clock = 0

-- Signals -------------------------------------------------------------------------------------------

local function newSignal()
	local signal = { handlers = {} }
	function signal:Connect(callback)
		local entry = { callback = callback, context = current, Connected = true }
		function entry:Disconnect()
			entry.Connected = false
			local index = table.find(signal.handlers, entry)
			if index then
				table.remove(signal.handlers, index)
			end
		end
		table.insert(signal.handlers, entry)
		return entry
	end
	function signal:Fire(...)
		for _, entry in table.clone(signal.handlers) do
			local before = current
			current = entry.context
			entry.callback(...)
			current = before
		end
	end
	return signal
end

local signals: { [any]: { [string]: any } } = {}
local function signalOf(instance: any, name: string)
	local mine = signals[instance]
	if not mine then
		mine = {}
		signals[instance] = mine
	end
	mine[name] = mine[name] or newSignal()
	return mine[name]
end
Engine.signalOf = signalOf

local function event(className: string, name: string)
	roblox.implementProperty(className, name, function(instance)
		return signalOf(instance, name)
	end)
end

event("RemoteEvent", "OnServerEvent")
event("RemoteEvent", "OnClientEvent")
event("Players", "PlayerAdded")
event("Players", "PlayerRemoving")
event("GuiButton", "Activated")
event("RunService", "RenderStepped")
for _, name in { "InputBegan", "InputChanged", "InputEnded", "WindowFocusReleased" } do
	event("UserInputService", name)
end

-- Properties and methods ------------------------------------------------------------------------------

roblox.implementMethod("UserInputService", "IsKeyDown", function(_, code)
	return current.keys[code.Name] == true
end)
roblox.implementMethod("UserInputService", "GetFocusedTextBox", function()
	return nil
end)
roblox.implementMethod("Instance", "WaitForChild", function(instance, name)
	local child = instance:FindFirstChild(name)
	if not child then
		error(`WaitForChild would wait forever for {name} in {instance:GetFullName()}`, 2)
	end
	return child
end)
roblox.implementMethod("Instance", "GetPropertyChangedSignal", function(instance, name)
	return signalOf(instance, "Changed." .. name)
end)
roblox.implementMethod("Players", "GetPlayers", function(players)
	local list = {}
	for _, child in players:GetChildren() do
		if child.ClassName == "Player" then
			table.insert(list, child)
		end
	end
	return list
end)
roblox.implementMethod("RunService", "IsStudio", function()
	return current.isStudio == true
end)
roblox.implementMethod("StarterGui", "SetCoreGuiEnabled", function() end)
local guids = 0
roblox.implementMethod("HttpService", "GenerateGUID", function()
	guids += 1
	return string.format("%08x-0000-4000-8000-000000000000", guids * 7919)
end)
roblox.implementMethod("TweenService", "Create", function(_, instance, _info, goal)
	return {
		Play = function()
			for name, value in goal do
				instance[name] = value
			end
		end,
	}
end)

local function cameraRay(camera, x: number, y: number)
	local size = current.viewport
	local up = math.tan(math.rad(camera.FieldOfView) / 2)
	local right = up * size.X / size.Y
	local toward = roblox.Vector3.new((x / size.X * 2 - 1) * right, (1 - y / size.Y * 2) * up, -1)
	return roblox.Ray.new(camera.CFrame.Position, camera.CFrame:VectorToWorldSpace(toward).Unit)
end
roblox.implementMethod("Camera", "ViewportPointToRay", cameraRay)
roblox.implementMethod("Camera", "ScreenPointToRay", function(camera, x, y)
	return cameraRay(camera, x, y + current.inset)
end)

-- Remotes: plain data is copied, exactly one server, any number of clients ----------------------------

local function copy(value: any): any
	if type(value) == "table" then
		local out = {}
		for key, item in value do
			out[copy(key)] = copy(item)
		end
		return out
	end
	assert(type(value) ~= "function", "functions cannot cross a remote")
	return value
end

local server: Context
local clients: { Context } = {}

local function counterpart(remote: any, context: Context): any
	local node = context.game
	local path = string.split(remote:GetFullName(), ".")
	node = node:GetService(path[1])
	for index = 2, #path do
		node = node:FindFirstChild(path[index])
	end
	return node
end

roblox.implementMethod("RemoteEvent", "FireServer", function(remote, ...)
	table.insert(
		server.queue,
		{ signalOf(counterpart(remote, server), "OnServerEvent"), current.serverPlayer, copy({ ... }) }
	)
end)
roblox.implementMethod("RemoteEvent", "FireClient", function(remote, player, ...)
	for _, client in clients do
		if client.serverPlayer == player then
			table.insert(client.queue, { signalOf(counterpart(remote, client), "OnClientEvent"), nil, copy({ ... }) })
		end
	end
end)

local function deliver(context: Context)
	local queue = context.queue
	context.queue = {}
	for _, message in queue do
		if message[2] then
			message[1]:Fire(message[2], table.unpack(message[3]))
		else
			message[1]:Fire(table.unpack(message[3]))
		end
	end
end

-- Running scripts ----------------------------------------------------------------------------------------

local function execute(context: Context, script: any): any
	local environment = {
		game = context.game,
		workspace = context.game:GetService("Workspace"),
		script = script,
		warn = function(...)
			table.insert(context.warnings, table.concat({ ... } :: { any }, " "))
			print("  [warn]", ...)
		end,
		os = setmetatable({
			clock = function()
				return clock
			end,
		}, { __index = os }),
		task = {
			spawn = function(callback, ...)
				local thread = coroutine.create(callback)
				local ok, problem = coroutine.resume(thread, ...)
				assert(ok, problem)
				return thread
			end,
		},
		require = function(module)
			assert(module and module.ClassName == "ModuleScript", "require needs a ModuleScript")
			local cached = context.modules[module]
			if cached == nil then
				context.modules[module] = "loading"
				cached = execute(context, module)
				assert(cached ~= nil, `{module.Name} must return a value`)
				context.modules[module] = cached
			end
			assert(cached ~= "loading", `{module.Name} requires itself`)
			return cached
		end,
	}
	environment.Instance = {
		new = function(className, parent)
			local instance = roblox.Instance.new(className, parent)
			if className == "ScreenGui" then
				instance.AbsoluteSize = context.viewport - roblox.Vector2.new(0, context.inset)
			end
			return instance
		end,
	}
	for _, name in { "Enum", "Vector2", "Vector3", "CFrame", "Color3", "UDim", "UDim2", "Ray", "Rect", "NumberRange" } do
		environment[name] = roblox[name]
	end
	environment.TweenInfo = {
		new = function(...)
			return { ... }
		end,
	}
	local before = current
	current = context
	local chunk = luau.load(luau.compile(script.Source), {
		debugName = script:GetFullName(),
		environment = environment,
		injectGlobals = true,
	})
	local result = chunk()
	current = before
	return result
end

local function newContext(place: string, name: string): Context
	return {
		name = name,
		game = roblox.deserializePlace(fs.readFile(place)),
		modules = {},
		queue = {},
		warnings = {},
		viewport = roblox.Vector2.new(1280, 720),
		inset = 58,
		keys = {},
		has = { MouseEnabled = true, KeyboardEnabled = true },
	}
end

function Engine.startServer(place: string, isStudio: boolean): Context
	server = newContext(place, "server")
	server.isStudio = isStudio
	clients = {}
	current = server
	for _, item in server.game:GetService("ServerScriptService"):GetDescendants() do
		if item.ClassName == "Script" then
			execute(server, item)
		end
	end
	return server
end

function Engine.join(place: string, userId: number, options: { [string]: any }?): Context
	local client = newContext(place, `client {userId}`)
	for key, value in options or {} do
		client[key] = value
	end
	-- Nothing under the server containers ever reaches a real client.
	client.game:GetService("ServerScriptService"):ClearAllChildren()
	client.game:GetService("ServerStorage"):ClearAllChildren()

	client.serverPlayer = roblox.Instance.new("Player")
	client.serverPlayer.Name = `Player{userId}`
	client.serverPlayer.UserId = userId
	client.serverPlayer.Parent = server.game:GetService("Players")
	table.insert(clients, client)
	signalOf(server.game:GetService("Players"), "PlayerAdded"):Fire(client.serverPlayer)

	client.player = roblox.Instance.new("Player")
	client.player.Name = client.serverPlayer.Name
	client.player.UserId = userId
	client.player.Parent = client.game:GetService("Players")
	client.game:GetService("Players").LocalPlayer = client.player
	client.gui = roblox.Instance.new("PlayerGui")
	client.gui.Name = "PlayerGui"
	client.gui.Parent = client.player
	client.camera = roblox.Instance.new("Camera")
	client.camera.Parent = client.game:GetService("Workspace")
	client.game:GetService("Workspace").CurrentCamera = client.camera
	client.camera.ViewportSize = client.viewport
	client.game:GetService("GuiService").MenuIsOpen = false
	local inputService = client.game:GetService("UserInputService")
	inputService.MouseBehavior = roblox.Enum.MouseBehavior.Default
	for _, name in { "TouchEnabled", "MouseEnabled", "KeyboardEnabled", "GamepadEnabled" } do
		inputService[name] = client.has[name] == true
	end

	local scripts = roblox.Instance.new("PlayerScripts")
	scripts.Name = "PlayerScripts"
	scripts.Parent = client.player
	for _, item in client.game:GetService("StarterPlayer").StarterPlayerScripts:GetChildren() do
		item:Clone().Parent = scripts
	end
	for _, item in scripts:GetDescendants() do
		if item.ClassName == "LocalScript" then
			execute(client, item)
		end
	end
	Engine.step(3)
	return client
end

function Engine.leave(client: Context)
	table.remove(clients, table.find(clients, client) :: number)
	client.serverPlayer.Parent = nil
	signalOf(server.game:GetService("Players"), "PlayerRemoving"):Fire(client.serverPlayer)
end

function Engine.step(frames: number)
	for _ = 1, frames do
		clock += 1 / 60
		deliver(server)
		for _, client in clients do
			deliver(client)
			signalOf(client.game:GetService("RunService"), "RenderStepped"):Fire(1 / 60)
		end
	end
end

function Engine.wait(seconds: number)
	Engine.step(math.ceil(seconds * 60))
end

-- Runs a function as if it were code on that client or server.
function Engine.as(context: Context, callback: () -> ...any): ...any
	local before = current
	current = context
	local results = table.pack(callback())
	current = before
	return table.unpack(results, 1, results.n)
end

function Engine.requireIn(context: Context, module: any): any
	return execute(context, module)
end

-- Input -----------------------------------------------------------------------------------------------------

function Engine.input(client: Context, eventName: string, input: { [string]: any }, processed: boolean?)
	input.Delta = input.Delta or roblox.Vector3.zero
	input.Position = input.Position or roblox.Vector3.zero
	input.KeyCode = input.KeyCode or { Name = "Unknown" }
	signalOf(client.game:GetService("UserInputService"), eventName):Fire(input, processed == true)
end

function Engine.key(client: Context, name: string)
	local input = { UserInputType = roblox.Enum.UserInputType.Keyboard, KeyCode = (roblox.Enum.KeyCode :: any)[name] }
	client.keys[name] = true
	Engine.input(client, "InputBegan", input)
	client.keys[name] = nil
	Engine.input(client, "InputEnded", input)
	Engine.step(3)
end

function Engine.pad(client: Context, name: string)
	local input = { UserInputType = roblox.Enum.UserInputType.Gamepad1, KeyCode = (roblox.Enum.KeyCode :: any)[name] }
	Engine.input(client, "InputBegan", input)
	Engine.input(client, "InputEnded", input)
	Engine.step(3)
end

-- Where a world point appears, in the coordinates that InputObject.Position uses.
function Engine.project(client: Context, point: any): any
	local at = client.camera.CFrame:PointToObjectSpace(point)
	local up = math.tan(math.rad(client.camera.FieldOfView) / 2)
	local size = client.viewport
	local right = up * size.X / size.Y
	assert(at.Z < 0, "point is behind the camera")
	return roblox.Vector3.new(
		(at.X / -at.Z / right + 1) / 2 * size.X,
		(1 - at.Y / -at.Z / up) / 2 * size.Y - client.inset,
		0
	)
end

function Engine.mouseMove(client: Context, point: any)
	Engine.input(client, "InputChanged", {
		UserInputType = roblox.Enum.UserInputType.MouseMovement,
		Position = point,
		Delta = roblox.Vector3.new(1, 0, 0),
	})
	Engine.step(1)
end

function Engine.click(client: Context, point: any)
	Engine.mouseMove(client, point)
	local input = { UserInputType = roblox.Enum.UserInputType.MouseButton1, Position = point }
	Engine.input(client, "InputBegan", input)
	Engine.input(client, "InputEnded", input)
	Engine.step(3)
end

function Engine.tap(client: Context, point: any)
	local input = { UserInputType = roblox.Enum.UserInputType.Touch, Position = point }
	Engine.input(client, "InputBegan", input)
	Engine.input(client, "InputEnded", input)
	Engine.step(3)
end

function Engine.find(client: Context, name: string): any
	for _, item in client.gui:GetDescendants() do
		if item.Name == name and item.ClassName == "TextButton" then
			return item
		end
	end
	error(`no button called {name}`, 2)
end

function Engine.isShown(client: Context, name: string): boolean
	local item = Engine.find(client, name)
	while item and item.ClassName ~= "ScreenGui" do
		if not item.Visible then
			return false
		end
		item = item.Parent
	end
	return true
end

function Engine.press(client: Context, name: string)
	assert(Engine.isShown(client, name), `{name} is not on screen`)
	local button = Engine.find(client, name)
	if button.Active then
		signalOf(button, "Activated"):Fire()
	end
	Engine.step(3)
end

Engine.roblox = roblox
return Engine
