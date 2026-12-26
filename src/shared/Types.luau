--!strict
-- Data shapes shared by client, server and tests. No behaviour lives here.

-- Integer ticks in plot space, ordered x, y, z. 12 ticks = 1 connector pitch.
export type Vec = { number }

export type Box = { min: Vec, max: Vec }

export type PortKind = "stud" | "receiver"

export type Socket = { name: string, kind: PortKind, pos: Vec, normal: Vec }

export type Stud = { socket: string, box: Box }

export type PartDef = {
	id: string,
	version: number,
	family: string,
	label: string,
	synonyms: { string },
	size: Vec, -- body extents in ticks before rotation
	body: Box,
	studs: { Stud },
	sockets: { Socket },
	socketByName: { [string]: Socket },
	style: "block" | "beam",
	mass: number, -- relative game mass, first used by the M2 compiler
	cost: number, -- pieces charged against the blueprint budget
	assetSource: string,
}

export type Part = {
	id: string,
	type: string,
	pos: Vec,
	rot: number,
	color: number,
	settings: { [string]: number },
}

export type Link = { id: string, kind: "rigid", a: { string }, b: { string } }

-- A part's geometry after rotation and translation into plot space.
export type Geometry = {
	def: PartDef,
	body: Box,
	studs: { Stud },
	sockets: { Socket },
	socketByName: { [string]: Socket },
	solid: Box, -- bounds of body plus studs
}

export type Build = {
	buildId: string,
	revision: number,
	parts: { [string]: Part },
	links: { [string]: Link },
	-- Everything below is derived from parts and links and is never persisted.
	geometry: { [string]: Geometry },
	occupied: { [string]: { [string]: string } }, -- part id -> socket -> link id
	partCount: number,
	linkCount: number,
}

export type Snapshot = {
	schema: number,
	catalog: number,
	buildId: string,
	revision: number,
	parts: { Part },
	links: { Link },
	fixtures: { any },
	controls: { any },
}

export type Change = {
	addParts: { Part },
	removeParts: { Part },
	addLinks: { Link },
	removeLinks: { Link },
}

export type Delta = { from: number, to: number, change: Change }

export type Mate = { studPart: string, stud: string, receiverPart: string, receiver: string, pos: Vec }

export type Problem = { code: string, message: string, fix: string }

export type Mount =
	{ kind: "bench", x: number, z: number }
	| { kind: "socket", source: string, target: string, socket: string }

export type Outcome = {
	requestId: string,
	ok: boolean,
	revision: number,
	canUndo: boolean,
	canRedo: boolean,
	problem: Problem?,
	delta: Delta?,
	createdPart: string?,
}

return {}
