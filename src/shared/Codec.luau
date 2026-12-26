--!strict
-- Blueprint snapshot <-> live graph. Decoding trusts nothing: a snapshot either validates completely
-- or is refused with a reason, so a damaged record can never become an empty or partial build.

local Budgets = require(script.Parent.Budgets)
local Catalog = require(script.Parent.Catalog)
local Geometry = require(script.Parent.Geometry)
local Graph = require(script.Parent.Graph)
local Orientation = require(script.Parent.Orientation)
local Types = require(script.Parent.Types)
local Units = require(script.Parent.Units)

local Codec = { SCHEMA = 1 }

function Codec.encode(build: Types.Build): Types.Snapshot
	local parts: { Types.Part } = {}
	for _, id in Graph.sortedIds(build.parts) do
		table.insert(parts, Graph.copyPart(build.parts[id]))
	end
	local links: { Types.Link } = {}
	for _, id in Graph.sortedIds(build.links) do
		table.insert(links, Graph.copyLink(build.links[id]))
	end
	return {
		schema = Codec.SCHEMA,
		catalog = Catalog.VERSION,
		buildId = build.buildId,
		revision = build.revision,
		parts = parts,
		links = links,
		fixtures = {},
		controls = {},
	}
end

-- Stable text for comparing designs. The revision counter is deliberately left out.
function Codec.canonical(build: Types.Build): string
	local lines = { `schema {Codec.SCHEMA} catalog {Catalog.VERSION}` }
	for _, id in Graph.sortedIds(build.parts) do
		local part = build.parts[id]
		local settings: { string } = {}
		for name, value in part.settings do
			table.insert(settings, `{name}={value}`)
		end
		table.sort(settings)
		table.insert(
			lines,
			`{id} {part.type} {table.concat(part.pos, ",")} r{part.rot} c{part.color} [{table.concat(settings, " ")}]`
		)
	end
	for _, id in Graph.sortedIds(build.links) do
		local link = build.links[id]
		table.insert(lines, `{id} {link.kind} {table.concat(link.a, ".")} {table.concat(link.b, ".")}`)
	end
	return table.concat(lines, "\n")
end

function Codec.isInteger(value: any, low: number, high: number): boolean
	return type(value) == "number" and value % 1 == 0 and value >= low and value <= high
end

function Codec.isId(value: any, prefix: string): boolean
	if type(value) ~= "string" or #value > 10 or not string.match(value, `^{prefix}[1-9]%d*$`) then
		return false
	end
	return Graph.idNumber(value) <= Budgets.MAX_ID_NUMBER
end

local function isList(value: any, limit: number): boolean
	if type(value) ~= "table" then
		return false
	end
	local count = 0
	for _ in value do
		count += 1
		if count > limit then
			return false
		end
	end
	return count == #value
end

local function hasOnly(record: any, fields: { [string]: boolean }): boolean
	if type(record) ~= "table" then
		return false
	end
	for key in record do
		if not fields[key] then
			return false
		end
	end
	return true
end

local TOP_FIELDS = {
	schema = true,
	catalog = true,
	buildId = true,
	revision = true,
	parts = true,
	links = true,
	fixtures = true,
	controls = true,
}
local PART_FIELDS = { id = true, type = true, pos = true, rot = true, color = true, settings = true }
local LINK_FIELDS = { id = true, kind = true, a = true, b = true }

local function isEnd(value: any): boolean
	return isList(value, 2) and #value == 2 and type(value[1]) == "string" and type(value[2]) == "string"
end

function Codec.decode(snapshot: any): (Types.Build?, string?)
	if not hasOnly(snapshot, TOP_FIELDS) then
		return nil, "The blueprint has unexpected contents."
	end
	if snapshot.schema ~= Codec.SCHEMA or snapshot.catalog ~= Catalog.VERSION then
		return nil, "The blueprint was made by a different version."
	end
	if type(snapshot.buildId) ~= "string" or #snapshot.buildId == 0 or #snapshot.buildId > Budgets.MAX_STRING_BYTES then
		return nil, "The build id is invalid."
	end
	if not Codec.isInteger(snapshot.revision, 0, 2 ^ 53) then
		return nil, "The revision is invalid."
	end
	if not isList(snapshot.parts, Budgets.MAX_PIECES) or not isList(snapshot.links, Budgets.MAX_LINKS) then
		return nil, "The blueprint is over budget or malformed."
	end
	if not isList(snapshot.fixtures, 0) or not isList(snapshot.controls, 0) then
		return nil, "Fixtures and controls are not supported yet."
	end

	local build = Graph.new(snapshot.buildId)
	build.revision = snapshot.revision
	local limit = math.max(Units.PLOT_TICKS[1], Units.PLOT_TICKS[2], Units.PLOT_TICKS[3])
	for _, part in snapshot.parts do
		if not hasOnly(part, PART_FIELDS) or not Codec.isId(part.id, "p") or build.parts[part.id] then
			return nil, "A part record is malformed or repeated."
		end
		local def = Catalog.get(part.type)
		if not def then
			return nil, `{part.id} uses a part that is not in the catalog.`
		end
		if
			not isList(part.pos, 3)
			or #part.pos ~= 3
			or not Codec.isInteger(part.pos[1], -limit, limit)
			or not Codec.isInteger(part.pos[2], -limit, limit)
			or not Codec.isInteger(part.pos[3], -limit, limit)
			or not Orientation.isValid(part.rot)
			or not Catalog.isColor(part.color)
			or not isList(part.settings, 0)
		then
			return nil, `{part.id} has an invalid position, rotation, color or setting.`
		end
		local solid = Geometry.place(def, part.rot, part.pos).solid
		for axis = 1, 3 do
			if solid.min[axis] < 0 or solid.max[axis] > Units.PLOT_TICKS[axis] then
				return nil, `{part.id} is outside the bay.`
			end
		end
		Graph.addPart(build, part)
	end

	-- Work out every join from the geometry, then require the saved links to say exactly the same.
	local expected: { [string]: Types.Mate } = {}
	local expectedCount = 0
	local ids = Graph.sortedIds(build.parts)
	for i, idA in ids do
		for j = i + 1, #ids do
			local idB = ids[j]
			local a, b = build.geometry[idA], build.geometry[idB]
			if Geometry.touches(a.solid, b.solid) then
				local mates = Geometry.mates(idA, a, idB, b)
				if Geometry.conflict(a, b, mates, idA, idB) then
					return nil, `{idA} and {idB} overlap.`
				end
				if #mates > 0 then
					expected[`{mates[1].studPart}/{mates[1].receiverPart}`] = mates[1]
					expectedCount += 1
				end
			end
		end
	end
	for _, link in snapshot.links do
		if
			not hasOnly(link, LINK_FIELDS)
			or not Codec.isId(link.id, "l")
			or build.links[link.id]
			or link.kind ~= "rigid"
			or not isEnd(link.a)
			or not isEnd(link.b)
		then
			return nil, "A link record is malformed or repeated."
		end
		local key = `{link.a[1]}/{link.b[1]}`
		local mate = expected[key]
		if not mate or mate.stud ~= link.a[2] or mate.receiver ~= link.b[2] then
			return nil, `{link.id} does not match the parts it joins.`
		end
		expected[key] = nil
		Graph.addLink(build, link)
	end
	if build.linkCount ~= expectedCount then
		return nil, "A connection between touching parts is missing."
	end
	return build, nil
end

return table.freeze(Codec)
