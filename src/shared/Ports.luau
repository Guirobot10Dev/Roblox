--!strict
-- Which connector kinds may mate, and what the join does once the machine runs.

local Types = require(script.Parent.Types)

local Ports = {}

type Pair = { link: "rigid", facing: "opposed" }

local PAIRS: { [string]: { [string]: Pair } } = {
	stud = { receiver = { link = "rigid", facing = "opposed" } },
	receiver = { stud = { link = "rigid", facing = "opposed" } },
}

function Ports.pair(a: Types.PortKind, b: Types.PortKind): Pair?
	local row = PAIRS[a]
	return if row then row[b] else nil
end

function Ports.aligned(a: Types.Socket, b: Types.Socket): boolean
	return Ports.pair(a.kind, b.kind) ~= nil
		and a.normal[1] == -b.normal[1]
		and a.normal[2] == -b.normal[2]
		and a.normal[3] == -b.normal[3]
end

return table.freeze(Ports)
