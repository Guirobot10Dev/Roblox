--!strict
-- The single rule set for whether a part may sit somewhere. The client uses it for previews and the
-- server uses it for the decision, so a green ghost and an accepted edit mean the same thing.

local Budgets = require(script.Parent.Budgets)
local Catalog = require(script.Parent.Catalog)
local Geometry = require(script.Parent.Geometry)
local Orientation = require(script.Parent.Orientation)
local Ports = require(script.Parent.Ports)
local Types = require(script.Parent.Types)
local Units = require(script.Parent.Units)
type Vec = Types.Vec

local Placement = {}

-- Stands in for the id of a part that does not exist yet. "~" sorts after every real id.
Placement.NEW_PART = "~new"

export type Contact = { other: string, mates: { Types.Mate } }

export type Evaluation = {
	ok: boolean,
	problem: Types.Problem?,
	contacts: { Contact },
	geometry: Types.Geometry?,
}

function Placement.problem(code: string, message: string, fix: string): Types.Problem
	return { code = code, message = message, fix = fix }
end

local function blocked(code: string, message: string, fix: string, geometry: Types.Geometry?): Evaluation
	return { ok = false, problem = Placement.problem(code, message, fix), contacts = {}, geometry = geometry }
end

-- Plot position that rests a rotated part on the bench with its body in the given pitch cell.
function Placement.benchPosition(def: Types.PartDef, rot: number, x: number, z: number): Vec
	local pitch = Units.TICKS_PER_PITCH
	local at = Geometry.place(def, rot, { 0, 0, 0 })
	-- Subtracting from zero, unlike negating, never produces -0, which would print differently in saves.
	return { x * pitch - at.body.min[1], 0 - at.solid.min[2], z * pitch - at.body.min[3] }
end

local function labelOf(build: Types.Build, id: string): string
	return build.geometry[id].def.label
end

function Placement.evaluate(build: Types.Build, typeId: string, rot: number, pos: Vec): Evaluation
	local def = Catalog.get(typeId)
	if not def then
		return blocked("UNKNOWN_PART", "That part is not in the catalog.", "Pick a part from the drawer.")
	end
	if not Orientation.isValid(rot) then
		return blocked("BAD_ROTATION", "That rotation is not allowed.", "Turn the part in quarter turns.")
	end

	local geometry = Geometry.place(def, rot, pos)
	for axis = 1, 3 do
		if geometry.solid.min[axis] < 0 or geometry.solid.max[axis] > Units.PLOT_TICKS[axis] then
			return blocked(
				"OUT_OF_BOUNDS",
				if axis == 2 then "That is outside the bay's height." else "That is off the bench.",
				"Move the part back inside the bench edge.",
				geometry
			)
		end
	end

	if build.partCount + def.cost > Budgets.MAX_PIECES then
		return blocked(
			"PIECE_BUDGET",
			`This build is at its limit of {Budgets.MAX_PIECES} pieces.`,
			"Delete a piece to make room.",
			geometry
		)
	end

	local new = Placement.NEW_PART
	local contacts: { Contact } = {}
	local conflictWith: string? = nil
	local conflictKind: ("body" | "stud")? = nil
	for id, other in build.geometry do
		if Geometry.touches(geometry.solid, other.solid) then
			local mates = Geometry.mates(new, geometry, id, other)
			local kind = Geometry.conflict(geometry, other, mates, new, id)
			if kind then
				-- Report the same culprit every time, preferring solid overlap.
				if
					conflictWith == nil
					or (kind == "body" and conflictKind == "stud")
					or (kind == conflictKind and id < conflictWith)
				then
					conflictWith, conflictKind = id, kind
				end
			elseif #mates > 0 then
				table.insert(contacts, { other = id, mates = mates })
			end
		end
	end

	if conflictWith then
		local label = labelOf(build, conflictWith)
		if conflictKind == "body" then
			return blocked("OVERLAP", `It would overlap a {label}.`, "Move it to a free space.", geometry)
		end
		return blocked(
			"STUD_BLOCKED",
			`A stud would press into a {label} with no matching socket.`,
			"Turn the part, or line its studs up with sockets.",
			geometry
		)
	end

	if #contacts == 0 and geometry.solid.min[2] ~= 0 then
		return blocked(
			"NO_SUPPORT",
			"Nothing holds the part there.",
			"Rest it on the bench or snap it to another part.",
			geometry
		)
	end

	if build.linkCount + #contacts > Budgets.MAX_LINKS then
		return blocked(
			"LINK_BUDGET",
			`This build is at its limit of {Budgets.MAX_LINKS} links.`,
			"Delete a connected piece to make room.",
			geometry
		)
	end

	table.sort(contacts, function(a, b)
		return a.other < b.other
	end)
	return { ok = true, problem = nil, contacts = contacts, geometry = geometry }
end

-- Turns a requested mount into a position, checking everything the client claimed about it.
function Placement.resolve(build: Types.Build, typeId: string, rot: number, mount: Types.Mount): (Vec?, Types.Problem?)
	local def = Catalog.get(typeId)
	if not def then
		return nil,
			Placement.problem("UNKNOWN_PART", "That part is not in the catalog.", "Pick a part from the drawer.")
	end
	if not Orientation.isValid(rot) then
		return nil,
			Placement.problem("BAD_ROTATION", "That rotation is not allowed.", "Turn the part in quarter turns.")
	end
	if mount.kind == "bench" then
		return Placement.benchPosition(def, rot, mount.x, mount.z), nil
	end

	local target = build.geometry[mount.target]
	local socket = if target then target.socketByName[mount.socket] else nil
	local source = def.socketByName[mount.source]
	if not target or not socket or not source then
		return nil, Placement.problem("NO_SUCH_SOCKET", "That connector no longer exists.", "Aim at the part again.")
	end
	if build.occupied[mount.target][mount.socket] then
		return nil,
			Placement.problem(
				"SOCKET_OCCUPIED",
				`That connector on the {target.def.label} is already in use.`,
				"Choose the next free connector."
			)
	end
	local turned: Types.Socket = {
		name = source.name,
		kind = source.kind,
		pos = Orientation.apply(rot, source.pos),
		normal = Orientation.apply(rot, source.normal),
	}
	if not Ports.aligned(turned, socket) then
		return nil,
			Placement.problem(
				"WRONG_CONNECTOR",
				"Those connectors do not fit together.",
				"Turn the part and try again."
			)
	end
	return {
		socket.pos[1] - turned.pos[1],
		socket.pos[2] - turned.pos[2],
		socket.pos[3] - turned.pos[3],
	}, nil
end

return table.freeze(Placement)
