--!strict
-- Gives each player one bench. Benches hold no build geometry: a private build is only ever sent to
-- its owner, so other clients never receive it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Units = require(ReplicatedStorage:WaitForChild("BrickWorks"):WaitForChild("Shared").Units)

export type Plot = { index: number, model: Model, origin: CFrame }

local PlotService = {}

local folder = Workspace:WaitForChild("BrickWorks"):WaitForChild("AllocatedPlots")
local plots: { [number]: Plot } = {} -- by player id
local taken: { [number]: boolean } = {} -- by bench index

local RIM = 2

local function slab(name: string, size: Vector3, position: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = CFrame.new(position)
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

function PlotService.start()
	if Workspace.BrickWorks:FindFirstChild("Floor") then
		return
	end
	slab("Floor", Vector3.new(2048, 1, 2048), Vector3.new(0, -8, 0), Color3.fromRGB(46, 49, 55), Workspace.BrickWorks)
end

function PlotService.allocate(userId: number): Plot
	local existing = plots[userId]
	if existing then
		return existing
	end
	local index = 0
	while taken[index] do
		index += 1
	end
	taken[index] = true

	local width = Units.toStuds(Units.PLOT_TICKS[1])
	local depth = Units.toStuds(Units.PLOT_TICKS[3])
	-- The plot's local origin is the bench's lower corner, level with its top surface.
	local corner = Vector3.new(index * Units.PLOT_SPACING_STUDS - width / 2, 0, -depth / 2)
	local center = corner + Vector3.new(width / 2, 0, depth / 2)

	local model = Instance.new("Model")
	model.Name = `Bench_{index}`
	model:SetAttribute("OwnerId", userId)
	slab("Surface", Vector3.new(width, 1, depth), center - Vector3.new(0, 0.5, 0), Color3.fromRGB(151, 154, 156), model)
	slab(
		"Rim",
		Vector3.new(width + RIM * 2, 2, depth + RIM * 2),
		center - Vector3.new(0, 1.25, 0),
		Color3.fromRGB(64, 68, 76),
		model
	)
	model.Parent = folder

	local plot: Plot = { index = index, model = model, origin = CFrame.new(corner) }
	plots[userId] = plot
	return plot
end

function PlotService.release(userId: number)
	local plot = plots[userId]
	if plot then
		plot.model:Destroy()
		taken[plot.index] = nil
		plots[userId] = nil
	end
end

return PlotService
