--!strict
-- The live build graph. Client and server apply the same changes through this module.

local Catalog = require(script.Parent.Catalog)
local Geometry = require(script.Parent.Geometry)
local Types = require(script.Parent.Types)
type Build = Types.Build
type Change = Types.Change

local Graph = {}

function Graph.new(buildId: string): Build
	return {
		buildId = buildId,
		revision = 0,
		parts = {},
		links = {},
		geometry = {},
		occupied = {},
		partCount = 0,
		linkCount = 0,
	}
end

function Graph.idNumber(id: string): number
	return tonumber(string.sub(id, 2)) or 0
end

-- p2 sorts before p10.
function Graph.sortedIds(records: { [string]: any }): { string }
	local ids = {}
	for id in records do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		return Graph.idNumber(a) < Graph.idNumber(b)
	end)
	return ids
end

function Graph.copyPart(part: Types.Part): Types.Part
	return {
		id = part.id,
		type = part.type,
		pos = table.clone(part.pos),
		rot = part.rot,
		color = part.color,
		settings = table.clone(part.settings),
	}
end

function Graph.copyLink(link: Types.Link): Types.Link
	return { id = link.id, kind = link.kind, a = table.clone(link.a), b = table.clone(link.b) }
end

function Graph.addPart(build: Build, part: Types.Part)
	assert(build.parts[part.id] == nil, "part id already in use")
	local def = assert(Catalog.get(part.type), "unknown catalog part")
	build.parts[part.id] = Graph.copyPart(part)
	build.geometry[part.id] = Geometry.place(def, part.rot, part.pos)
	build.occupied[part.id] = {}
	build.partCount += 1
end

function Graph.removePart(build: Build, id: string)
	assert(build.parts[id], "no such part")
	assert(next(build.occupied[id]) == nil, "remove a part's links before the part")
	build.parts[id] = nil
	build.geometry[id] = nil
	build.occupied[id] = nil
	build.partCount -= 1
end

local function matesOf(build: Build, link: Types.Link): { Types.Mate }
	local a, b = link.a[1], link.b[1]
	return Geometry.mates(a, build.geometry[a], b, build.geometry[b])
end

function Graph.addLink(build: Build, link: Types.Link)
	assert(build.links[link.id] == nil, "link id already in use")
	build.links[link.id] = Graph.copyLink(link)
	build.linkCount += 1
	-- One rigid link records the first seat; every overlapping seat becomes occupied.
	for _, mate in matesOf(build, link) do
		build.occupied[mate.studPart][mate.stud] = link.id
		build.occupied[mate.receiverPart][mate.receiver] = link.id
	end
end

function Graph.removeLink(build: Build, id: string)
	local link = assert(build.links[id], "no such link")
	for _, partId in { link.a[1], link.b[1] } do
		local seats = build.occupied[partId]
		for socket, linkId in seats do
			if linkId == id then
				seats[socket] = nil
			end
		end
	end
	build.links[id] = nil
	build.linkCount -= 1
end

function Graph.linksOf(build: Build, partId: string): { string }
	local seen: { [string]: boolean } = {}
	local seats = build.occupied[partId]
	if seats then
		for _, linkId in seats do
			seen[linkId] = true
		end
	end
	return Graph.sortedIds(seen)
end

function Graph.apply(build: Build, change: Change)
	for _, link in change.removeLinks do
		Graph.removeLink(build, link.id)
	end
	for _, part in change.removeParts do
		Graph.removePart(build, part.id)
	end
	for _, part in change.addParts do
		Graph.addPart(build, part)
	end
	for _, link in change.addLinks do
		Graph.addLink(build, link)
	end
end

function Graph.invert(change: Change): Change
	return {
		addParts = change.removeParts,
		removeParts = change.addParts,
		addLinks = change.removeLinks,
		removeLinks = change.addLinks,
	}
end

return table.freeze(Graph)
