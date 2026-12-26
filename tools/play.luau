-- Plays the built place through the engine stand-in: self-tests, then scripted sessions with a mouse,
-- a touch screen, a controller and two clients at once.
-- Usage: lune run tools/play BrickWorks.rbxl [folder for scene dumps]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local Engine = require("./engine")
local roblox = Engine.roblox
local Vector3 = roblox.Vector3

local place = process.args[1] or "BrickWorks.rbxl"
local dumpFolder = process.args[2]
local failures = 0

local function check(name: string, body: () -> ())
	local ok, problem = pcall(body)
	if ok then
		print("  pass  " .. name)
	else
		failures += 1
		print("  FAIL  " .. name .. "\n        " .. tostring(problem))
	end
end

local function same(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(`{what}: expected {tostring(expected)}, got {tostring(actual)}`, 2)
	end
end

local function pieces(client: any): number
	return #client.game:GetService("Workspace").BrickWorksView.Parts:GetChildren()
end

local function status(client: any): string
	return client.gui.BrickWorksEditor.BottomStrip.Status.Text
end

local function ghosts(client: any): number
	return #client.game:GetService("Workspace").BrickWorksView.Overlay:GetChildren()
end

-- World position of a point on the player's bench, in pitches from its corner.
local function bench(client: any, x: number, y: number, z: number): any
	local corner = client.benchCorner
	return corner + Vector3.new(x, y, z)
end

local function benchOf(server: any, userId: number): any
	for _, model in server.game:GetService("Workspace").BrickWorks.AllocatedPlots:GetChildren() do
		if model:GetAttribute("OwnerId") == userId then
			return model
		end
	end
	return nil
end

local function join(server: any, userId: number, options: any?): any
	local client = Engine.join(place, userId, options)
	local surface = assert(benchOf(server, userId), "no bench was allocated").Surface
	client.benchCorner = surface.CFrame.Position + Vector3.new(-surface.Size.X / 2, 0.5, -surface.Size.Z / 2)
	return client
end

local function dump(client: any, name: string)
	if not dumpFolder then
		return
	end
	local parts = {}
	for _, root in { client.game:GetService("Workspace"), Engine.server.game:GetService("Workspace") } do
		for _, item in root:GetDescendants() do
			if item.ClassName == "Part" then
				table.insert(parts, {
					size = { item.Size.X, item.Size.Y, item.Size.Z },
					cframe = { item.CFrame:GetComponents() },
					color = { item.Color.R, item.Color.G, item.Color.B },
					transparency = item.Transparency,
					shape = item.Shape.Name,
					neon = item.Material.Name == "Neon",
				})
			end
		end
	end
	local function gui(item: any): any
		local node: any = { class = item.ClassName, name = item.Name, children = {} }
		local function vector(v: any)
			return { v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset }
		end
		if item:IsA("GuiObject") then
			node.position, node.size = vector(item.Position), vector(item.Size)
			node.anchor = { item.AnchorPoint.X, item.AnchorPoint.Y }
			node.visible, node.z, node.order = item.Visible, item.ZIndex, item.LayoutOrder
			local c = item.BackgroundColor3
			node.background = { c.R, c.G, c.B, 1 - item.BackgroundTransparency }
		end
		if item.ClassName == "TextLabel" or item.ClassName == "TextButton" then
			local c = item.TextColor3
			node.text, node.textSize = item.Text, item.TextSize
			node.color = { c.R, c.G, c.B, 1 - item.TextTransparency }
			node.alignX, node.alignY = item.TextXAlignment.Name, item.TextYAlignment.Name
			node.wrapped, node.bold = item.TextWrapped, item.Font.Name == "GothamBold"
			node.lineHeight = item.LineHeight
		elseif item.ClassName == "UICorner" then
			node.radius = item.CornerRadius.Offset
		elseif item.ClassName == "UIPadding" then
			node.pad = item.PaddingLeft.Offset
		elseif item.ClassName == "UIListLayout" then
			node.gap, node.align = item.Padding.Offset, item.HorizontalAlignment.Name
		elseif item.ClassName == "UIGridLayout" then
			node.cell, node.cellPad = vector(item.CellSize), vector(item.CellPadding)
		elseif item.ClassName == "UISizeConstraint" then
			node.max = { item.MaxSize.X, item.MaxSize.Y }
		elseif item.ClassName == "ScreenGui" then
			node.enabled, node.fullscreen = item.Enabled, item.ScreenInsets.Name == "None"
		elseif item.ClassName == "UIStroke" then
			node.thickness = item.Thickness
		end
		for _, child in item:GetChildren() do
			table.insert(node.children, gui(child))
		end
		return node
	end
	fs.writeFile(
		`{dumpFolder}/{name}.json`,
		serde.encode("json", {
			viewport = { client.viewport.X, client.viewport.Y },
			inset = client.inset,
			fov = client.camera.FieldOfView,
			camera = { client.camera.CFrame:GetComponents() },
			parts = parts,
			gui = gui(client.gui),
		})
	)
end

local function clickBench(client: any, x: number, y: number, z: number)
	Engine.click(client, Engine.project(client, bench(client, x, y, z)))
end

print("Self-tests, as Studio runs them:")
local server = Engine.startServer(place, true)
Engine.server = server
if #server.warnings > 0 then
	failures += 1
end

print("Mouse and keyboard:")
server = Engine.startServer(place, false)
Engine.server = server
local ana = join(server, 101)

check("T01 one bench, one interface, a usable camera and no rigs", function()
	same(#server.game:GetService("Workspace").BrickWorks.AllocatedPlots:GetChildren(), 1, "benches")
	same(#server.game:GetService("Workspace").BrickWorks.ActiveTestRigs:GetChildren(), 0, "rigs")
	same(#ana.gui:GetChildren(), 2, "screen guis: editor and reticle")
	same(pieces(ana), 0, "pieces")
	same(ana.camera.CameraType.Name, "Scriptable", "camera type")
	local middle = Engine.project(ana, bench(ana, 48, 0, 48))
	same(math.round(middle.X), 640, "the bench centre is centred across the screen")
	same(math.round(middle.Y + ana.inset), 360, "the bench centre is centred down the screen")
end)
dump(ana, "1-empty")

check("a plate goes down where the mouse clicks", function()
	Engine.press(ana, "2×4 plate")
	Engine.mouseMove(ana, Engine.project(ana, bench(ana, 48, 0, 48)))
	same(ghosts(ana), 1, "ghosts while aiming")
	clickBench(ana, 48, 0, 48)
	same(pieces(ana), 1, "pieces")
end)
check("a turned 1×2 brick snaps on top", function()
	Engine.key(ana, "Two")
	Engine.key(ana, "R")
	Engine.mouseMove(ana, Engine.project(ana, bench(ana, 48, 0.34, 47.5)))
	assert(string.find(status(ana), "Joins 1 piece with 2 studs"), status(ana))
	dump(ana, "2-snap")
	clickBench(ana, 48, 0.34, 47.5)
	same(pieces(ana), 2, "pieces")
end)
check("an overlap is refused in words and changes nothing", function()
	Engine.key(ana, "Three")
	Engine.mouseMove(ana, Engine.project(ana, bench(ana, 49.6, 0, 48)))
	assert(string.find(status(ana), "overlap"), status(ana))
	dump(ana, "3-blocked")
	clickBench(ana, 49.6, 0, 48)
	same(pieces(ana), 2, "pieces")
end)
check("undo and redo from the keyboard and the buttons", function()
	Engine.key(ana, "Z")
	same(pieces(ana), 1, "after undo")
	Engine.key(ana, "Y")
	same(pieces(ana), 2, "after redo")
	Engine.press(ana, "Undo")
	same(pieces(ana), 1, "after the undo button")
	Engine.press(ana, "Redo")
	same(pieces(ana), 2, "after the redo button")
end)
check("select and delete, then undo", function()
	Engine.key(ana, "Q")
	same(ghosts(ana), 0, "no ghost after cancelling")
	clickBench(ana, 48, 1.33, 47.5)
	assert(string.find(status(ana), "1×2 brick selected"), status(ana))
	Engine.key(ana, "X")
	same(pieces(ana), 1, "after delete")
	Engine.key(ana, "Z")
	same(pieces(ana), 2, "after undo")
end)
check("orbiting with the right mouse button never places or moves pieces", function()
	Engine.key(ana, "One")
	local before = ana.camera.CFrame
	local held = { UserInputType = roblox.Enum.UserInputType.MouseButton2, Position = Vector3.new(600, 300, 0) }
	Engine.input(ana, "InputBegan", held)
	Engine.input(ana, "InputChanged", {
		UserInputType = roblox.Enum.UserInputType.MouseMovement,
		Position = Vector3.new(600, 300, 0),
		Delta = Vector3.new(80, 20, 0),
	})
	Engine.input(ana, "InputEnded", held)
	Engine.step(2)
	assert(ana.camera.CFrame ~= before, "the camera should have moved")
	same(ana.game:GetService("UserInputService").MouseBehavior.Name, "Default", "the mouse is released")
	same(pieces(ana), 2, "pieces")
	Engine.key(ana, "Q")
end)

print("Two clients:")
local ben = join(server, 202, {
	viewport = roblox.Vector2.new(844, 390),
	inset = 40,
	has = { TouchEnabled = true },
})
check("T05 each player has a separate bench and never receives the other's build", function()
	same(#server.game:GetService("Workspace").BrickWorks.AllocatedPlots:GetChildren(), 2, "benches")
	assert((ana.benchCorner - ben.benchCorner).Magnitude > 100, "benches are apart")
	same(pieces(ben), 0, "pieces the second player can see")
end)
check("T05 edits aimed at another player's build are refused", function()
	local captured: any = nil
	local remote = server.game:GetService("ReplicatedStorage").BrickWorks.Network.RequestEdit
	Engine.as(server, function()
		remote.OnServerEvent:Connect(function(player, request)
			if player.UserId == 101 then
				captured = request
			end
		end)
	end)
	Engine.key(ana, "One")
	clickBench(ana, 40.5, 0, 50.5)
	same(pieces(ana), 3, "the owner can build")
	local reply: any = nil
	local network = ben.game:GetService("ReplicatedStorage").BrickWorks.Network
	Engine.as(ben, function()
		network.EditResult.OnClientEvent:Connect(function(outcome)
			reply = outcome
		end)
		network.RequestEdit:FireServer({
			requestId = "intruder-1",
			buildId = captured.buildId,
			revision = captured.revision + 1,
			verb = "Remove",
			args = { parts = { "p1" } },
		})
	end)
	Engine.step(3)
	same(reply.problem.code, "NOT_YOUR_BUILD", "reply")
	same(pieces(ana), 3, "the owner's pieces")
	Engine.key(ana, "Q")
end)

print("Touch only, no mouse:")
check("T05 tap to aim, press Place, then cancel", function()
	Engine.press(ben, "Parts")
	dump(ben, "4-phone-drawer")
	Engine.press(ben, "2×4 brick")
	Engine.tap(ben, Engine.project(ben, bench(ben, 48, 0, 48)))
	same(pieces(ben), 0, "a tap alone places nothing")
	same(ghosts(ben), 1, "ghost")
	dump(ben, "5-phone-ghost")
	Engine.press(ben, "Place")
	same(pieces(ben), 1, "after Place")
	Engine.press(ben, "Cancel")
	same(ghosts(ben), 0, "after Cancel")
	Engine.tap(ben, Engine.project(ben, bench(ben, 48, 1, 48)))
	Engine.press(ben, "Delete")
	same(pieces(ben), 0, "after Delete")
	Engine.press(ben, "Undo")
	same(pieces(ben), 1, "after Undo")
end)
check("a two-finger pinch zooms and never counts as a tap", function()
	Engine.press(ben, "Parts")
	Engine.press(ben, "1×1 brick")
	local kind = roblox.Enum.UserInputType.Touch
	local a = { UserInputType = kind, Position = Vector3.new(300, 150, 0) }
	local b = { UserInputType = kind, Position = Vector3.new(400, 150, 0) }
	local before = (ben.camera.CFrame.Position - ben.camera.Focus.Position).Magnitude
	Engine.input(ben, "InputBegan", a)
	Engine.input(ben, "InputBegan", b)
	b.Position = Vector3.new(500, 150, 0)
	Engine.input(ben, "InputChanged", b)
	Engine.input(ben, "InputEnded", a)
	Engine.input(ben, "InputEnded", b)
	Engine.step(2)
	local after = (ben.camera.CFrame.Position - ben.camera.Focus.Position).Magnitude
	assert(after < before * 0.6, `spreading two fingers should zoom in: {before} to {after}`)
	same(pieces(ben), 1, "pieces")
end)

print("Controller only, no mouse:")
local cy = join(server, 303, { has = { GamepadEnabled = true } })
check("T05 place, stack, cancel, undo and delete with a controller", function()
	same(cy.gui.BrickWorksReticle.Enabled, true, "reticle")
	Engine.pad(cy, "DPadDown")
	Engine.pad(cy, "ButtonA")
	same(pieces(cy), 1, "first piece")
	Engine.pad(cy, "ButtonA")
	same(pieces(cy), 2, "a second piece lands on the first")
	dump(cy, "6-controller")
	Engine.pad(cy, "ButtonB")
	same(ghosts(cy), 0, "cancelled")
	Engine.pad(cy, "ButtonA")
	Engine.pad(cy, "ButtonX")
	same(pieces(cy), 1, "deleted")
	Engine.pad(cy, "DPadLeft")
	same(pieces(cy), 2, "undone")
end)

print("Leaving and rejoining:")
check("T01 leaving frees the bench and rejoining gives one clean one", function()
	Engine.leave(ana)
	same(benchOf(server, 101), nil, "bench after leaving")
	local again = join(server, 101)
	same(#server.game:GetService("Workspace").BrickWorks.AllocatedPlots:GetChildren(), 3, "benches")
	same(#again.gui:GetChildren(), 2, "screen guis")
	same(pieces(again), 0, "pieces")
	same(pieces(ben), 1, "other players are undisturbed")
end)

check("a flood of edits is limited and the player recovers", function()
	local network = cy.game:GetService("ReplicatedStorage").BrickWorks.Network
	local replies = 0
	Engine.as(cy, function()
		network.EditResult.OnClientEvent:Connect(function()
			replies += 1
		end)
		for index = 1, 500 do
			network.RequestEdit:FireServer({ requestId = `flood-{index}` })
		end
	end)
	Engine.step(3)
	assert(replies < 40, `{replies} replies to 500 requests`)
	Engine.wait(3)
	Engine.pad(cy, "DPadLeft")
	same(pieces(cy), 1, "normal edits work again")
end)

if dumpFolder then
	local dee = join(server, 404)
	local function put(part: string, turned: boolean, x: number, y: number, z: number)
		Engine.press(dee, part)
		if turned then
			Engine.key(dee, "R")
		end
		local before = pieces(dee)
		clickBench(dee, x, y, z)
		if pieces(dee) ~= before + 1 then
			print("        (demo) not placed: " .. part .. " " .. status(dee))
		end
		if turned then
			Engine.press(dee, part)
			dee.keys.LeftShift = true
			Engine.key(dee, "R")
			dee.keys.LeftShift = nil
		end
	end
	for level = 0, 3 do
		Engine.press(dee, if level % 2 == 0 then "Amber" else "Workshop blue")
		put("2×4 brick", false, 45, level, 48)
		put("2×4 brick", false, 51, level, 48)
	end
	Engine.press(dee, "Slate")
	for z = 0, 3 do
		put("1×4 beam", true, 46, 4, 46.5 + z)
		put("1×4 beam", true, 50, 4, 46.5 + z)
	end
	Engine.press(dee, "Warm white")
	put("2×4 plate", false, 48, 5, 48)
	Engine.press(dee, "Brick red")
	put("1×2 brick", false, 45.5, 5, 48)
	Engine.key(dee, "Q")
	Engine.key(dee, "F")
	dump(dee, "7-bridge")
end

print(if failures == 0 then "All sessions passed." else `{failures} failed.`)
process.exit(if failures == 0 then 0 else 1)
