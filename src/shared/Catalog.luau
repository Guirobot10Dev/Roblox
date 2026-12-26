--!strict
-- Part definitions, generated per family. Ids are permanent: never reuse a discontinued one.
-- A part's origin is the corner datum on its lower face, so it occupies [0, size] before rotation.

local Types = require(script.Parent.Types)
local Units = require(script.Parent.Units)
type PartDef = Types.PartDef

local Catalog = {
	VERSION = 1,
	parts = {} :: { [string]: PartDef },
	order = {} :: { string },
	-- Colour ids are game-defined and saved in blueprints. Append only.
	palette = {
		{ name = "Warm white", rgb = { 236, 230, 216 } },
		{ name = "Slate", rgb = { 120, 128, 136 } },
		{ name = "Amber", rgb = { 240, 166, 48 } },
		{ name = "Brick red", rgb = { 196, 64, 52 } },
		{ name = "Leaf", rgb = { 84, 148, 84 } },
		{ name = "Workshop blue", rgb = { 52, 116, 188 } },
		{ name = "Charcoal", rgb = { 58, 62, 70 } },
		{ name = "Signal yellow", rgb = { 246, 208, 60 } },
	} :: { { name: string, rgb: { number } } },
}

type Recipe = {
	id: string,
	family: string,
	label: string,
	synonyms: { string },
	width: number,
	depth: number,
	height: number,
	style: "block" | "beam",
}

local function define(recipe: Recipe)
	local pitch = Units.TICKS_PER_PITCH
	local size = { recipe.width * pitch, recipe.height, recipe.depth * pitch }
	local def: PartDef = {
		id = recipe.id,
		version = 1,
		family = recipe.family,
		label = recipe.label,
		synonyms = recipe.synonyms,
		size = size,
		body = { min = { 0, 0, 0 }, max = table.clone(size) },
		studs = {},
		sockets = {},
		socketByName = {},
		style = recipe.style,
		mass = recipe.width * recipe.depth * recipe.height / Units.BRICK_TICKS,
		cost = 1,
		assetSource = "Original geometry generated from primitives",
	}

	local half = Units.STUD_HALF_WIDTH_TICKS
	for column = 0, recipe.width - 1 do
		for row = 0, recipe.depth - 1 do
			local x, z = (column + 0.5) * pitch, (row + 0.5) * pitch
			local top: Types.Socket = {
				name = `top_{column}_{row}`,
				kind = "stud",
				pos = { x, recipe.height, z },
				normal = { 0, 1, 0 },
			}
			local bottom: Types.Socket = {
				name = `bottom_{column}_{row}`,
				kind = "receiver",
				pos = { x, 0, z },
				normal = { 0, -1, 0 },
			}
			table.insert(def.sockets, top)
			table.insert(def.sockets, bottom)
			def.socketByName[top.name] = top
			def.socketByName[bottom.name] = bottom
			table.insert(def.studs, {
				socket = top.name,
				box = {
					min = { x - half, recipe.height, z - half },
					max = { x + half, recipe.height + Units.STUD_HEIGHT_TICKS, z + half },
				},
			})
		end
	end

	assert(Catalog.parts[def.id] == nil, "duplicate catalog id " .. def.id)
	Catalog.parts[def.id] = def
	table.insert(Catalog.order, def.id)
end

local BRICK, PLATE = Units.BRICK_TICKS, Units.PLATE_TICKS

local function structure(
	id: string,
	label: string,
	width: number,
	depth: number,
	height: number,
	style: "block" | "beam",
	synonyms: { string }
)
	define({
		id = id,
		family = "Structure",
		label = label,
		synonyms = synonyms,
		width = width,
		depth = depth,
		height = height,
		style = style,
	})
end

structure("brick_1x1", "1×1 brick", 1, 1, BRICK, "block", { "block", "cube" })
structure("brick_1x2", "1×2 brick", 1, 2, BRICK, "block", { "block" })
structure("brick_2x4", "2×4 brick", 2, 4, BRICK, "block", { "block", "wall" })
structure("plate_2x4", "2×4 plate", 2, 4, PLATE, "block", { "flat", "tile", "floor" })
structure("beam_1x4", "1×4 beam", 1, 4, BRICK, "beam", { "girder", "bar", "bridge" })

function Catalog.get(id: any): PartDef?
	return if type(id) == "string" then Catalog.parts[id] else nil
end

function Catalog.isColor(color: any): boolean
	return type(color) == "number" and color % 1 == 0 and Catalog.palette[color] ~= nil
end

return table.freeze(Catalog)
