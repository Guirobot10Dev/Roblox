--!strict
-- Exact integer geometry: place a catalog part in plot space, test overlap, find mating connectors.

local Orientation = require(script.Parent.Orientation)
local Ports = require(script.Parent.Ports)
local Types = require(script.Parent.Types)
type Vec = Types.Vec
type Box = Types.Box

local Geometry = {}

local function transformBox(rot: number, pos: Vec, box: Box): Box
	local a = Orientation.apply(rot, box.min)
	local b = Orientation.apply(rot, box.max)
	return {
		min = {
			math.min(a[1], b[1]) + pos[1],
			math.min(a[2], b[2]) + pos[2],
			math.min(a[3], b[3]) + pos[3],
		},
		max = {
			math.max(a[1], b[1]) + pos[1],
			math.max(a[2], b[2]) + pos[2],
			math.max(a[3], b[3]) + pos[3],
		},
	}
end

function Geometry.place(def: Types.PartDef, rot: number, pos: Vec): Types.Geometry
	local body = transformBox(rot, pos, def.body)
	local solid: Box = { min = table.clone(body.min), max = table.clone(body.max) }
	local studs: { Types.Stud } = {}
	for _, stud in def.studs do
		local box = transformBox(rot, pos, stud.box)
		for axis = 1, 3 do
			solid.min[axis] = math.min(solid.min[axis], box.min[axis])
			solid.max[axis] = math.max(solid.max[axis], box.max[axis])
		end
		table.insert(studs, { socket = stud.socket, box = box })
	end

	local sockets: { Types.Socket } = {}
	local byName: { [string]: Types.Socket } = {}
	for _, socket in def.sockets do
		local at = Orientation.apply(rot, socket.pos)
		local placed: Types.Socket = {
			name = socket.name,
			kind = socket.kind,
			pos = { at[1] + pos[1], at[2] + pos[2], at[3] + pos[3] },
			normal = Orientation.apply(rot, socket.normal),
		}
		table.insert(sockets, placed)
		byName[socket.name] = placed
	end
	return { def = def, body = body, studs = studs, sockets = sockets, socketByName = byName, solid = solid }
end

-- Shared faces do not overlap.
function Geometry.overlaps(a: Box, b: Box): boolean
	return a.min[1] < b.max[1]
		and b.min[1] < a.max[1]
		and a.min[2] < b.max[2]
		and b.min[2] < a.max[2]
		and a.min[3] < b.max[3]
		and b.min[3] < a.max[3]
end

-- Touching boxes count, unlike overlaps.
function Geometry.touches(a: Box, b: Box): boolean
	return a.min[1] <= b.max[1]
		and b.min[1] <= a.max[1]
		and a.min[2] <= b.max[2]
		and b.min[2] <= a.max[2]
		and a.min[3] <= b.max[3]
		and b.min[3] <= a.max[3]
end

-- Every connector pair that coincides between two placed parts.
function Geometry.mates(idA: string, a: Types.Geometry, idB: string, b: Types.Geometry): { Types.Mate }
	local found: { Types.Mate } = {}
	if not Geometry.touches(a.solid, b.solid) then
		return found
	end
	for _, p in a.sockets do
		for _, q in b.sockets do
			if p.pos[1] == q.pos[1] and p.pos[2] == q.pos[2] and p.pos[3] == q.pos[3] and Ports.aligned(p, q) then
				local studFirst = p.kind == "stud"
				table.insert(found, {
					studPart = if studFirst then idA else idB,
					stud = if studFirst then p.name else q.name,
					receiverPart = if studFirst then idB else idA,
					receiver = if studFirst then q.name else p.name,
					pos = p.pos,
				})
			end
		end
	end
	-- Same order whichever part was passed first, because the first mate names the saved link.
	table.sort(found, function(x, y)
		if x.studPart ~= y.studPart then
			return x.studPart < y.studPart
		end
		return x.stud < y.stud
	end)
	return found
end

-- How two parts collide: solid bodies, a stud with nowhere to go, or not at all.
function Geometry.conflict(
	a: Types.Geometry,
	b: Types.Geometry,
	mates: { Types.Mate },
	idA: string,
	idB: string
): ("body" | "stud")?
	if not Geometry.overlaps(a.solid, b.solid) then
		return nil
	end
	if Geometry.overlaps(a.body, b.body) then
		return "body"
	end
	local seated: { [string]: boolean } = {}
	for _, mate in mates do
		seated[mate.studPart .. "/" .. mate.stud] = true
	end
	for _, stud in a.studs do
		if not seated[idA .. "/" .. stud.socket] and Geometry.overlaps(stud.box, b.body) then
			return "stud"
		end
		for _, other in b.studs do
			if Geometry.overlaps(stud.box, other.box) then
				return "stud"
			end
		end
	end
	for _, stud in b.studs do
		if not seated[idB .. "/" .. stud.socket] and Geometry.overlaps(stud.box, a.body) then
			return "stud"
		end
	end
	return nil
end

return table.freeze(Geometry)
