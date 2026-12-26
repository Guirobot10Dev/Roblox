--!strict
-- The workbench panels. Shows editor state and forwards button presses; holds no build rules.

local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("BrickWorks"):WaitForChild("Shared")
local BuildView = require(script.Parent.BuildView)
local Catalog = require(Shared.Catalog)
local Units = require(Shared.Units)

type Device = "mouse" | "touch" | "gamepad"
type StatusKind = "info" | "good" | "warning" | "blocked"

export type State = {
	device: Device,
	tool: "select" | "place",
	partType: string,
	color: number,
	axis: string,
	selected: number,
	pieces: number,
	pieceLimit: number,
	canUndo: boolean,
	canRedo: boolean,
	ready: boolean,
	status: { kind: StatusKind, text: string },
	fits: number,
}

export type Callbacks = {
	pick: (partType: string) -> (),
	color: (color: number) -> (),
	rotate: () -> (),
	cycleAxis: () -> (),
	nextFit: () -> (),
	place: () -> (),
	cancel: () -> (),
	delete: () -> (),
	undo: () -> (),
	redo: () -> (),
	focus: () -> (),
}

local CHARCOAL = Color3.fromRGB(33, 35, 40)
local RAISED = Color3.fromRGB(52, 55, 62)
local WARM_WHITE = Color3.fromRGB(241, 236, 226)
local MUTED = Color3.fromRGB(178, 176, 170)
local AMBER = Color3.fromRGB(240, 166, 48)
local TEAL = Color3.fromRGB(64, 210, 190)
local RED = Color3.fromRGB(255, 122, 110)

local STATUS: { [StatusKind]: { icon: string, color: Color3 } } = {
	info = { icon = "•", color = WARM_WHITE },
	good = { icon = "✓", color = TEAL },
	warning = { icon = "▲", color = AMBER },
	blocked = { icon = "✕", color = RED },
}

local KEY_HINTS: { [string]: { [Device]: string } } = {
	Undo = { mouse = "Z", gamepad = "←", touch = "" },
	Redo = { mouse = "Y", gamepad = "→", touch = "" },
	Focus = { mouse = "F", gamepad = "↑", touch = "" },
	Help = { mouse = "H", gamepad = "", touch = "" },
	Rotate = { mouse = "R", gamepad = "RB", touch = "" },
	Axis = { mouse = "T", gamepad = "Y", touch = "" },
	["Next fit"] = { mouse = "C", gamepad = "R3", touch = "" },
	Place = { mouse = "Click", gamepad = "A", touch = "" },
	Cancel = { mouse = "Q", gamepad = "B", touch = "" },
	Delete = { mouse = "X", gamepad = "X", touch = "" },
}

local HELP: { [Device]: string } = {
	mouse = "Pick a part, aim, then click to place it.\n\n"
		.. "Click a piece  ·  select it (Shift adds more)\n"
		.. "Right drag  ·  orbit      Wheel  ·  zoom\n"
		.. "Middle drag or W A S D  ·  move the view\n"
		.. "R  ·  turn (Shift+R turns back)      T  ·  change turn axis\n"
		.. "C  ·  try the next fit      1 to 5  ·  pick a part\n"
		.. "Q  ·  cancel      X or Delete  ·  delete selection\n"
		.. "Z  ·  undo      Y  ·  redo      F  ·  center the build",
	touch = "Pick a part, tap where it should go, then press Place.\n\n"
		.. "Drag one finger  ·  slide the part, shown just above your finger\n"
		.. "Two fingers  ·  orbit and pinch to zoom\n"
		.. "Three fingers  ·  move the view\n"
		.. "Tap a piece with no part picked  ·  select it",
	gamepad = "Aim with the ring in the middle of the screen, then press A.\n\n"
		.. "Left stick  ·  move the view      Right stick  ·  orbit\n"
		.. "Triggers  ·  zoom      Bumpers  ·  turn the part\n"
		.. "Y  ·  change turn axis      R3  ·  next fit      L3  ·  next color\n"
		.. "D-pad down  ·  next part      D-pad up  ·  center the build\n"
		.. "D-pad left and right  ·  undo and redo\n"
		.. "B  ·  cancel      X  ·  delete selection",
}

local EditorUI = {}
EditorUI.__index = EditorUI

type Button = { frame: TextButton, name: string }

export type EditorUI = typeof(setmetatable(
	{} :: {
		gui: ScreenGui,
		reticle: ScreenGui,
		topBar: Frame,
		drawer: Frame,
		bottom: Frame,
		tools: Frame,
		status: TextLabel,
		help: Frame,
		helpText: TextLabel,
		budget: TextLabel,
		title: TextLabel,
		buttons: { [string]: Button },
		cards: { [string]: TextButton },
		swatches: { TextButton },
		compact: boolean,
		drawerOpen: boolean,
		bottomWidth: number,
		state: State?,
	},
	EditorUI
))

local function corner(parent: Instance, radius: number)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, radius)
	round.Parent = parent
end

local function pad(parent: Instance, amount: number)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, amount)
	padding.PaddingRight = UDim.new(0, amount)
	padding.PaddingTop = UDim.new(0, amount)
	padding.PaddingBottom = UDim.new(0, amount)
	padding.Parent = parent
end

local function panel(name: string, parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = CHARCOAL
	frame.BackgroundTransparency = 0.06
	frame.BorderSizePixel = 0
	frame.Active = true -- presses on a panel must not reach the bench behind it
	frame.Parent = parent
	corner(frame, 8)
	return frame
end

local function label(name: string, text: string, size: number, parent: Instance): TextLabel
	local item = Instance.new("TextLabel")
	item.Name = name
	item.BackgroundTransparency = 1
	item.Font = Enum.Font.GothamMedium
	item.Text = text
	item.TextColor3 = WARM_WHITE
	item.TextSize = size
	item.TextXAlignment = Enum.TextXAlignment.Left
	item.Parent = parent
	return item
end

local function row(parent: Instance, gap: number, align: Enum.HorizontalAlignment)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = align
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, gap)
	layout.Parent = parent
end

local function pressable(name: string, parent: Instance): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.AutoButtonColor = true
	button.BackgroundColor3 = RAISED
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamMedium
	button.Text = name
	button.TextColor3 = WARM_WHITE
	button.TextSize = 15
	button.Selectable = false -- the controller drives tools directly, so sticks stay free for the camera
	button.Parent = parent
	corner(button, 6)
	return button
end

function EditorUI.new(playerGui: Instance, callbacks: Callbacks): EditorUI
	for _, name in { "BrickWorksEditor", "BrickWorksReticle" } do
		local previous = playerGui:FindFirstChild(name)
		if previous then
			previous:Destroy()
		end
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "BrickWorksEditor"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 10

	-- Drawn against the full viewport so that it sits exactly where the controller aims.
	local reticle = Instance.new("ScreenGui")
	reticle.Name = "BrickWorksReticle"
	reticle.ResetOnSpawn = false
	reticle.ScreenInsets = Enum.ScreenInsets.None
	reticle.Enabled = false
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromOffset(18, 18)
	ring.BackgroundTransparency = 1
	ring.Parent = reticle
	corner(ring, 9)
	local stroke = Instance.new("UIStroke")
	stroke.Color = WARM_WHITE
	stroke.Thickness = 2
	stroke.Parent = ring

	local topBar = panel("TopBar", gui)
	local title = label("Title", "BrickWorks", 16, topBar)
	title.Font = Enum.Font.GothamBold
	title.Position = UDim2.fromOffset(14, 0)
	title.Size = UDim2.new(0, 110, 1, 0)
	local budget = label("Budget", "", 14, topBar)
	budget.TextColor3 = MUTED
	budget.TextTruncate = Enum.TextTruncate.AtEnd
	local topButtons = Instance.new("Frame")
	topButtons.Name = "Buttons"
	topButtons.BackgroundTransparency = 1
	topButtons.AnchorPoint = Vector2.new(1, 0)
	topButtons.Position = UDim2.new(1, -6, 0, 0)
	topButtons.Size = UDim2.new(1, -240, 1, 0)
	topButtons.Parent = topBar
	row(topButtons, 6, Enum.HorizontalAlignment.Right)

	local drawer = panel("PartsDrawer", gui)
	pad(drawer, 10)
	local cardHolder = Instance.new("Frame")
	cardHolder.Name = "Parts"
	cardHolder.BackgroundTransparency = 1
	cardHolder.Parent = drawer
	local cardGrid = Instance.new("UIGridLayout")
	cardGrid.SortOrder = Enum.SortOrder.LayoutOrder
	cardGrid.CellPadding = UDim2.fromOffset(6, 6)
	cardGrid.Parent = cardHolder
	local swatchHolder = Instance.new("Frame")
	swatchHolder.Name = "Colors"
	swatchHolder.BackgroundTransparency = 1
	swatchHolder.Parent = drawer
	local swatchGrid = Instance.new("UIGridLayout")
	swatchGrid.SortOrder = Enum.SortOrder.LayoutOrder
	swatchGrid.CellPadding = UDim2.fromOffset(6, 6)
	swatchGrid.Parent = swatchHolder

	local bottom = panel("BottomStrip", gui)
	local status = label("Status", "", 15, bottom)
	status.TextWrapped = true
	status.TextXAlignment = Enum.TextXAlignment.Center
	status.Position = UDim2.fromOffset(12, 4)
	status.Size = UDim2.new(1, -24, 0, 34)
	local tools = Instance.new("Frame")
	tools.Name = "Tools"
	tools.BackgroundTransparency = 1
	tools.Position = UDim2.fromOffset(6, 40)
	tools.Size = UDim2.new(1, -12, 0, 44)
	tools.Parent = bottom
	row(tools, 6, Enum.HorizontalAlignment.Center)

	local help = panel("Help", gui)
	help.AnchorPoint = Vector2.new(0.5, 0.5)
	help.Position = UDim2.fromScale(0.5, 0.5)
	help.Size = UDim2.new(1, -32, 0, 300)
	help.Visible = false
	help.ZIndex = 5
	local helpLimit = Instance.new("UISizeConstraint")
	helpLimit.MaxSize = Vector2.new(560, 300)
	helpLimit.Parent = help
	local helpTitle = label("Heading", "How to build", 18, help)
	helpTitle.Font = Enum.Font.GothamBold
	helpTitle.Position = UDim2.fromOffset(18, 10)
	helpTitle.Size = UDim2.new(1, -120, 0, 32)
	local helpText = label("Text", "", 15, help)
	helpText.TextWrapped = true
	helpText.TextYAlignment = Enum.TextYAlignment.Top
	helpText.LineHeight = 1.25
	helpText.Position = UDim2.fromOffset(18, 48)
	helpText.Size = UDim2.new(1, -36, 1, -60)
	local helpClose = pressable("Close", help)
	helpClose.AnchorPoint = Vector2.new(1, 0)
	helpClose.Position = UDim2.new(1, -8, 0, 8)
	helpClose.Size = UDim2.fromOffset(76, 40)

	local self: EditorUI = setmetatable({
		gui = gui,
		reticle = reticle,
		topBar = topBar,
		drawer = drawer,
		bottom = bottom,
		tools = tools,
		status = status,
		help = help,
		helpText = helpText,
		budget = budget,
		title = title,
		buttons = {},
		cards = {},
		swatches = {},
		compact = false,
		drawerOpen = false,
		bottomWidth = 620,
		state = nil,
	}, EditorUI)

	helpClose.Activated:Connect(function()
		help.Visible = false
	end)

	local function add(name: string, parent: Instance, order: number, activated: () -> ())
		local button = pressable(name, parent)
		button.LayoutOrder = order
		button.Activated:Connect(activated)
		self.buttons[name] = { frame = button, name = name }
	end
	add("Parts", topButtons, 1, function()
		self.drawerOpen = not self.drawerOpen
		self:arrange()
	end)
	add("Undo", topButtons, 2, callbacks.undo)
	add("Redo", topButtons, 3, callbacks.redo)
	add("Focus", topButtons, 4, callbacks.focus)
	add("Help", topButtons, 5, function()
		self:toggleHelp()
	end)
	add("Cancel", tools, 1, callbacks.cancel)
	add("Rotate", tools, 2, callbacks.rotate)
	add("Axis", tools, 3, callbacks.cycleAxis)
	add("Next fit", tools, 4, callbacks.nextFit)
	add("Delete", tools, 5, callbacks.delete)
	add("Place", tools, 6, callbacks.place)
	self.buttons.Place.frame.BackgroundColor3 = TEAL
	self.buttons.Place.frame.TextColor3 = CHARCOAL

	for index, id in Catalog.order do
		local def = Catalog.parts[id]
		local card = pressable(def.label, cardHolder)
		card.LayoutOrder = index
		card.Text = ""
		local name = label("Label", def.label, 15, card)
		name.Position = UDim2.fromOffset(52, 5)
		name.Size = UDim2.new(1, -56, 0, 20)
		local seats = #def.studs
		local detail = label("Detail", `{seats} {if seats == 1 then "stud" else "studs"}`, 13, card)
		detail.TextColor3 = MUTED
		detail.Position = UDim2.fromOffset(52, 24)
		detail.Size = UDim2.new(1, -56, 0, 16)

		-- A scaled top view, so size reads at a glance without any uploaded images.
		local cell = 8
		local columns = def.size[3] / Units.TICKS_PER_PITCH
		local rows = def.size[1] / Units.TICKS_PER_PITCH
		local plan = Instance.new("Frame")
		plan.Name = "Plan"
		plan.AnchorPoint = Vector2.new(0.5, 0.5)
		plan.Position = UDim2.new(0, 28, 0.5, 0)
		plan.Size = UDim2.fromOffset(columns * cell + 4, rows * cell + 4)
		plan.BackgroundColor3 = if def.style == "beam" then MUTED else WARM_WHITE
		plan.BorderSizePixel = 0
		plan.Parent = card
		corner(plan, 2)
		for column = 0, columns - 1 do
			for line = 0, rows - 1 do
				local dot = Instance.new("Frame")
				dot.Name = "Stud"
				dot.Position = UDim2.fromOffset(column * cell + 3, line * cell + 3)
				dot.Size = UDim2.fromOffset(cell - 2, cell - 2)
				dot.BackgroundColor3 = RAISED
				dot.BorderSizePixel = 0
				dot.Parent = plan
				corner(dot, 3)
			end
		end
		card.Activated:Connect(function()
			callbacks.pick(id)
			if self.compact then
				self.drawerOpen = false
				self:arrange()
			end
		end)
		self.cards[id] = card
	end

	for index, entry in Catalog.palette do
		local swatch = pressable(entry.name, swatchHolder)
		swatch.LayoutOrder = index
		swatch.Text = ""
		swatch.BackgroundColor3 = BuildView.paletteColor(index)
		swatch.Activated:Connect(function()
			callbacks.color(index)
		end)
		self.swatches[index] = swatch
	end

	gui.Parent = playerGui
	reticle.Parent = playerGui
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:arrange()
	end)
	self:arrange()
	return self
end

function EditorUI.toggleHelp(self: EditorUI)
	self.help.Visible = not self.help.Visible
end

-- Chooses between a side drawer and a bottom sheet from the space actually available.
function EditorUI.arrange(self: EditorUI)
	local size = self.gui.AbsoluteSize
	local width, height = size.X, size.Y
	if width < 1 or height < 1 then
		return
	end
	self.compact = width < 900 or height < 460
	local compact = self.compact
	local narrow = width < 560
	local margin = 8

	self.topBar.Position = UDim2.fromOffset(margin, margin)
	self.topBar.Size = UDim2.new(1, -margin * 2, 0, 52)
	self.title.Visible = not narrow
	self.budget.Position = UDim2.fromOffset(if narrow then 10 else 126, 0)
	self.budget.Size = UDim2.new(0, if narrow then 60 else 170, 1, 0)
	local buttons = self.topBar:FindFirstChild("Buttons") :: Frame
	buttons.Size = UDim2.new(1, if narrow then -76 else -306, 1, 0)

	local topWidth = if narrow then math.floor((width - margin * 2 - 76 - 6 * 4) / 5) elseif compact then 62 else 84
	for _, name in { "Parts", "Undo", "Redo", "Focus", "Help" } do
		self.buttons[name].frame.Size = UDim2.fromOffset(math.min(topWidth, 84), 44)
	end
	self.buttons.Parts.frame.Visible = compact

	local bottomWidth = math.min(width - margin * 2, 620)
	self.bottomWidth = bottomWidth
	self.bottom.AnchorPoint = Vector2.new(0.5, 1)
	self.bottom.Position = UDim2.new(0.5, 0, 1, -margin)
	self.bottom.Visible = not (compact and self.drawerOpen)
	local toolWidth = math.floor((bottomWidth - 12 - 6 * 4) / 5)
	for _, name in { "Cancel", "Rotate", "Axis", "Next fit", "Place", "Delete" } do
		self.buttons[name].frame.Size = UDim2.fromOffset(math.min(toolWidth, 110), 44)
	end

	local parts = self.drawer:FindFirstChild("Parts") :: Frame
	local colors = self.drawer:FindFirstChild("Colors") :: Frame
	local partGrid = parts:FindFirstChildOfClass("UIGridLayout") :: UIGridLayout
	local colorGrid = colors:FindFirstChildOfClass("UIGridLayout") :: UIGridLayout
	if compact then
		-- A sheet that takes the bottom strip's place while open.
		local columns = if narrow then 2 else 3
		local rows = math.ceil(#Catalog.order / columns)
		local inner = width - margin * 2 - 20
		partGrid.CellSize = UDim2.fromOffset(math.floor((inner - 6 * (columns - 1)) / columns), 46)
		parts.Position = UDim2.fromOffset(0, 0)
		parts.Size = UDim2.new(1, 0, 0, rows * 52)
		colorGrid.CellSize = UDim2.fromOffset(math.floor((inner - 6 * 7) / 8), 44)
		colors.Position = UDim2.fromOffset(0, rows * 52 + 4)
		colors.Size = UDim2.new(1, 0, 0, 44)
		self.drawer.AnchorPoint = Vector2.new(0, 1)
		self.drawer.Position = UDim2.new(0, margin, 1, -margin)
		self.drawer.Size = UDim2.new(1, -margin * 2, 0, rows * 52 + 4 + 44 + 20)
		self.drawer.ZIndex = 3
		self.drawer.Visible = self.drawerOpen
	else
		partGrid.CellSize = UDim2.new(1, 0, 0, 46)
		parts.Position = UDim2.fromOffset(0, 0)
		parts.Size = UDim2.new(1, 0, 0, #Catalog.order * 52)
		colorGrid.CellSize = UDim2.fromOffset(42, 32)
		colors.Position = UDim2.fromOffset(0, #Catalog.order * 52 + 6)
		colors.Size = UDim2.new(1, 0, 0, 70)
		self.drawer.AnchorPoint = Vector2.new(0, 0)
		self.drawer.Position = UDim2.fromOffset(margin, margin * 2 + 52)
		self.drawer.Size = UDim2.fromOffset(206, #Catalog.order * 52 + 6 + 70 + 20)
		self.drawer.ZIndex = 1
		self.drawer.Visible = true
	end
	local state = self.state
	if state then
		self:update(state)
	end
end

local function setEnabled(button: TextButton, enabled: boolean)
	button.Active = enabled
	button.AutoButtonColor = enabled
	button.TextTransparency = if enabled then 0 else 0.6
end

function EditorUI.update(self: EditorUI, state: State)
	self.state = state
	local placing = state.tool == "place"
	self.buttons.Cancel.frame.Visible = placing or state.selected > 0
	self.buttons.Rotate.frame.Visible = placing
	self.buttons.Axis.frame.Visible = placing
	self.buttons["Next fit"].frame.Visible = placing
	-- A mouse click already places, so only touch and controller need the button on screen.
	self.buttons.Place.frame.Visible = placing and state.device ~= "mouse"
	self.buttons.Delete.frame.Visible = not placing and state.selected > 0
	local hasTools = placing or state.selected > 0
	self.tools.Visible = hasTools
	self.bottom.Size = UDim2.fromOffset(self.bottomWidth, if hasTools then 90 else 42)
	setEnabled(self.buttons.Undo.frame, state.canUndo)
	setEnabled(self.buttons.Redo.frame, state.canRedo)
	setEnabled(self.buttons["Next fit"].frame, state.fits > 1)

	for name, button in self.buttons do
		local text = if name == "Axis" then `Axis {state.axis}` else name
		local hints = KEY_HINTS[name]
		local hint = if hints then hints[state.device] else ""
		button.frame.Text = if hint ~= "" and not self.compact then `{text}  [{hint}]` else text
		button.frame.TextSize = if self.compact then 14 else 13
	end

	for id, card in self.cards do
		local active = placing and id == state.partType
		card.BackgroundColor3 = if active then Color3.fromRGB(34, 92, 86) else RAISED
	end
	for index, swatch in self.swatches do
		-- A tick as well as an outline, so the choice never depends on colour alone.
		local active = index == state.color
		swatch.Text = if active then "✓" else ""
		local rgb = Catalog.palette[index].rgb
		swatch.TextColor3 = if rgb[1] + rgb[2] + rgb[3] > 400 then CHARCOAL else WARM_WHITE
		swatch.TextSize = 18
	end

	self.budget.Text = if self.title.Visible
		then `{state.pieces} of {state.pieceLimit} pieces`
		else `{state.pieces}/{state.pieceLimit}`
	local look = STATUS[state.status.kind]
	self.status.Text = `{look.icon}  {state.status.text}`
	self.status.TextColor3 = look.color
	self.helpText.Text = HELP[state.device]
	self.reticle.Enabled = state.device == "gamepad"
end

-- A brief flash so that a refused action is noticed even when the text has not changed.
function EditorUI.flash(self: EditorUI)
	self.bottom.BackgroundColor3 = Color3.fromRGB(96, 40, 38)
	TweenService:Create(self.bottom, TweenInfo.new(0.35), { BackgroundColor3 = CHARCOAL }):Play()
end

return EditorUI
