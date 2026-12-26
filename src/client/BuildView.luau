--!strict
-- Draws the blueprint, ghost and selection. Everything here is local, disposable and never collides.

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("BrickWorks"):WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Orientation = require(Shared.Orientation)
local Snap = require(Shared.Snap)
local Types = require(Shared.Types)
local Units = require(Shared.Units)

local GAP = 0.01 -- a hairline between neighbours so seams stay readable
local TEAL = Color3.fromRGB(64, 210, 190)
local RED = Color3.fromRGB(232, 74, 66)
local AMBER = Color3.fromRGB(240, 166, 48)

local BuildView = {}
BuildView.__index = BuildView

export type BuildView = typeof(setmetatable(
	{} :: {
		root: Folder,
		parts: Folder,
		overlay: Folder,
		origin: CFrame,
		models: { [string]: Model },
		outlines: { [string]: Highlight },
		ghostKey: string,
	},
	BuildView
))

local function studs(v: Types.Vec): Vector3
	return Vector3.new(Units.toStuds(v[1]), Units.toStuds(v[2]), Units.toStuds(v[3]))
end

local function solid(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = Enum.Material.SmoothPlastic
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Parent = parent
	return part
end

-- Roblox cylinders run along X, so stand them up along local Y.
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

function BuildView.paletteColor(color: number): Color3
	local rgb = Catalog.palette[color].rgb
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function drawPart(def: Types.PartDef, base: CFrame, color: Color3, parent: Instance)
	local size = studs(def.size)
	local middle = base * CFrame.new(size / 2)
	solid("Body", size - Vector3.one * GAP * 2, middle, color, parent)

	local dark = color:Lerp(Color3.new(0, 0, 0), 0.45)
	-- A dark recessed underside shows which way up a part is.
	solid(
		"Underside",
		Vector3.new(size.X - 0.2, 0.03, size.Z - 0.2),
		base * CFrame.new(size.X / 2, 0.019, size.Z / 2),
		dark,
		parent
	)
	if def.style == "beam" then
		solid("Channel", Vector3.new(size.X + 0.004, 0.34, size.Z - 0.4), middle, dark, parent)
	end

	local height = Units.toStuds(Units.STUD_HEIGHT_TICKS)
	local width = Units.toStuds(Units.STUD_HALF_WIDTH_TICKS * 2) - 0.04
	for _, socket in def.sockets do
		if socket.kind == "stud" then
			local stud = solid(
				"Stud",
				Vector3.new(height + GAP, width, width),
				base * CFrame.new(studs(socket.pos) + Vector3.new(0, height / 2 - GAP / 2, 0)) * UPRIGHT,
				color,
				parent
			)
			stud.Shape = Enum.PartType.Cylinder
			stud.CastShadow = false
		end
	end
end

local function rotationOf(rot: number): CFrame
	local m = Orientation.matrix(rot)
	return CFrame.new(0, 0, 0, m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9])
end

function BuildView.new(): BuildView
	local previous = Workspace:FindFirstChild("BrickWorksView")
	if previous then
		previous:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "BrickWorksView"
	local parts = Instance.new("Folder")
	parts.Name = "Parts"
	parts.Parent = root
	local overlay = Instance.new("Folder")
	overlay.Name = "Overlay"
	overlay.Parent = root
	root.Parent = Workspace
	return setmetatable({
		root = root,
		parts = parts,
		overlay = overlay,
		origin = CFrame.new(),
		models = {},
		outlines = {},
		ghostKey = "",
	}, BuildView)
end

function BuildView.setOrigin(self: BuildView, origin: CFrame)
	self.origin = origin
	local old = self.root:FindFirstChild("Grid")
	if old then
		old:Destroy()
	end
	local grid = Instance.new("Folder")
	grid.Name = "Grid"
	local width = Units.toStuds(Units.PLOT_TICKS[1])
	local depth = Units.toStuds(Units.PLOT_TICKS[3])
	local minor, major = Color3.fromRGB(136, 140, 143), Color3.fromRGB(104, 110, 116)
	for x = 0, width do
		local strong = x % 8 == 0
		local thickness = if strong then 0.06 else 0.03
		local at = origin * CFrame.new(x, 0, depth / 2)
		solid("Line", Vector3.new(thickness, 0.01, depth), at, if strong then major else minor, grid).CastShadow = false
	end
	for z = 0, depth do
		local strong = z % 8 == 0
		local thickness = if strong then 0.06 else 0.03
		local at = origin * CFrame.new(width / 2, 0, z)
		solid("Line", Vector3.new(width, 0.01, thickness), at, if strong then major else minor, grid).CastShadow = false
	end
	grid.Parent = self.root
end

local function addModel(self: BuildView, part: Types.Part)
	local def = Catalog.get(part.type)
	if not def then
		return
	end
	local model = Instance.new("Model")
	model.Name = part.id
	local base = self.origin * CFrame.new(studs(part.pos)) * rotationOf(part.rot)
	drawPart(def, base, BuildView.paletteColor(part.color), model)
	model.Parent = self.parts
	self.models[part.id] = model
end

local function removeModel(self: BuildView, id: string)
	local model = self.models[id]
	if model then
		model:Destroy()
		self.models[id] = nil
	end
end

-- Pass a change to apply just that, or nil to redraw everything.
function BuildView.show(self: BuildView, build: Types.Build, change: Types.Change?)
	if change then
		for _, part in change.removeParts do
			removeModel(self, part.id)
		end
		for _, part in change.addParts do
			addModel(self, part)
		end
		return
	end
	for id in table.clone(self.models) do
		removeModel(self, id)
	end
	for _, part in build.parts do
		addModel(self, part)
	end
end

function BuildView.showSelection(self: BuildView, selection: { [string]: boolean })
	for id, outline in table.clone(self.outlines) do
		if not selection[id] or not self.models[id] then
			outline:Destroy()
			self.outlines[id] = nil
		end
	end
	for id in selection do
		local model = self.models[id]
		if model and not self.outlines[id] then
			local outline = Instance.new("Highlight")
			outline.Name = "Selected"
			outline.FillColor = AMBER
			outline.FillTransparency = 0.7
			outline.OutlineColor = AMBER
			outline.Adornee = model
			outline.Parent = self.root
			self.outlines[id] = outline
		end
	end
end

-- Draws the ghost, every connector it would use, and the axis it turns around.
function BuildView.showGhost(self: BuildView, typeId: string, candidate: Snap.Candidate?, color: number, axis: number)
	local ok = candidate ~= nil and candidate.evaluation.ok
	local key = if candidate then `{typeId}|{candidate.key}|{color}|{axis}|{ok}` else ""
	if key == self.ghostKey then
		return
	end
	self.ghostKey = key
	self.overlay:ClearAllChildren()
	local def = Catalog.get(typeId)
	if not candidate or not def then
		return
	end

	local ghost = Instance.new("Model")
	ghost.Name = "Ghost"
	local base = self.origin * CFrame.new(studs(candidate.pos)) * rotationOf(candidate.rot)
	local tint = if ok then BuildView.paletteColor(color):Lerp(TEAL, 0.35) else RED
	drawPart(def, base, tint, ghost)
	for _, child in ghost:GetChildren() do
		local part = child :: Part
		part.Transparency = 0.45
		part.CastShadow = false
	end

	for _, contact in candidate.evaluation.contacts do
		for _, mate in contact.mates do
			-- A disc wider than the stud, so it shows as a ring around each connector in use.
			local at = (self.origin * CFrame.new(studs(mate.pos))).Position
			local dot = solid("Connector", Vector3.new(0.05, 0.86, 0.86), base.Rotation * UPRIGHT + at, TEAL, ghost)
			dot.Shape = Enum.PartType.Cylinder
			dot.Material = Enum.Material.Neon
			dot.CastShadow = false
		end
	end

	local center = (base * CFrame.new(studs(def.size) / 2)).Position
	local length = 0.8
	for _, extent in def.size do
		length = math.max(length, Units.toStuds(extent) + 1)
	end
	local turn = if axis == 1
		then CFrame.new()
		elseif axis == 2 then CFrame.Angles(0, 0, math.rad(90))
		else CFrame.Angles(0, math.rad(90), 0)
	local rod = solid("TurnAxis", Vector3.new(length, 0.08, 0.08), self.origin.Rotation * turn + center, AMBER, ghost)
	rod.Material = Enum.Material.Neon
	rod.CastShadow = false
	ghost.Parent = self.overlay
end

return BuildView
