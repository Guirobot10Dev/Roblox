--!strict
-- Turns a pointer ray into ranked placements. Pure integer-grid math: no physics queries, no Instances.

local Catalog = require(script.Parent.Catalog)
local Geometry = require(script.Parent.Geometry)
local Placement = require(script.Parent.Placement)
local Ports = require(script.Parent.Ports)
local Types = require(script.Parent.Types)
local Units = require(script.Parent.Units)
type Vec = Types.Vec

local Snap = {}

export type Ray = { origin: Vec, direction: Vec } -- plot space, in ticks
export type Hit = { part: string?, point: Vec, normal: Vec }
export type Candidate = {
	key: string,
	score: number,
	pos: Vec,
	rot: number,
	mount: Types.Mount?, -- missing when nothing here can hold the part
	evaluation: Placement.Evaluation,
}
export type Result = {
	hit: Hit?,
	chosen: Candidate?,
	legal: { Candidate },
}

local MAX_RAY_TICKS = 400 * 12
local SEARCH_RADIUS = 30 -- how far from the pointer a target connector may be
local STICKINESS = 2.5 -- a new match must beat the current one by this many ticks
local FORGIVENESS = 15 -- a legal spot this much further away still beats a blocked nearer one
local MAX_EVALUATIONS = 40
local MAX_LEGAL = 8

-- Slab test against an axis-aligned box. Returns the entry distance and face normal.
local function rayBox(ray: Ray, box: Types.Box): (number?, Vec?)
	local near, far = 0, math.huge
	local axisHit, sign = 0, 0
	for axis = 1, 3 do
		local origin, direction = ray.origin[axis], ray.direction[axis]
		if math.abs(direction) < 1e-9 then
			if origin < box.min[axis] or origin > box.max[axis] then
				return nil, nil
			end
		else
			local t1 = (box.min[axis] - origin) / direction
			local t2 = (box.max[axis] - origin) / direction
			local entry, exit = math.min(t1, t2), math.max(t1, t2)
			if entry > near then
				near, axisHit, sign = entry, axis, if direction > 0 then -1 else 1
			end
			far = math.min(far, exit)
			if near > far then
				return nil, nil
			end
		end
	end
	if axisHit == 0 then
		return nil, nil -- the camera is inside the box, so look through it
	end
	local normal = { 0, 0, 0 }
	normal[axisHit] = sign
	return near, normal
end

local function along(ray: Ray, t: number): Vec
	return {
		ray.origin[1] + ray.direction[1] * t,
		ray.origin[2] + ray.direction[2] * t,
		ray.origin[3] + ray.direction[3] * t,
	}
end

-- First part or bench surface under the ray. `direction` should be a unit vector.
function Snap.pick(build: Types.Build, ray: Ray): Hit?
	local best, hit = MAX_RAY_TICKS, nil :: Hit?
	for id, geometry in build.geometry do
		local t, normal = rayBox(ray, geometry.body)
		if t and normal and (t < best or (t == best and hit and hit.part and id < hit.part)) then
			best = t
			hit = { part = id, point = along(ray, t), normal = normal }
		end
	end
	if ray.direction[2] < -1e-6 and ray.origin[2] > 0 then
		local t = -ray.origin[2] / ray.direction[2]
		if t < best then
			hit = { part = nil, point = along(ray, t), normal = { 0, 1, 0 } }
		end
	end
	return hit
end

local function benchCell(center: number, extent: number): number
	return math.floor((center - extent / 2) / Units.TICKS_PER_PITCH + 0.5)
end

type Option = { key: string, score: number, pos: Vec, mount: Types.Mount }

local function listOptions(build: Types.Build, def: Types.PartDef, rot: number, hit: Hit): { Option }
	local options: { [string]: Option } = {}
	local origin = Geometry.place(def, rot, { 0, 0, 0 })
	local center: Vec, extent: Vec = { 0, 0, 0 }, { 0, 0, 0 }
	for axis = 1, 3 do
		center[axis] = (origin.body.min[axis] + origin.body.max[axis]) / 2
		extent[axis] = origin.body.max[axis] - origin.body.min[axis]
	end

	local function offer(pos: Vec, score: number, mount: Types.Mount)
		local key = `{pos[1]},{pos[2]},{pos[3]},{rot}`
		local rounded = math.floor(score * 1000 + 0.5) / 1000
		local existing = options[key]
		if not existing or rounded < existing.score then
			options[key] = { key = key, score = rounded, pos = pos, mount = mount }
		end
	end

	-- Resting on the bench, either under the pointer or beside the face being pointed at.
	if hit.part == nil or hit.normal[2] == 0 then
		local cx = hit.point[1] + hit.normal[1] * extent[1] / 2
		local cz = hit.point[3] + hit.normal[3] * extent[3] / 2
		local x, z = benchCell(cx, extent[1]), benchCell(cz, extent[3])
		local penalty = if hit.part then 6 + hit.point[2] / 2 else 0
		offer(Placement.benchPosition(def, rot, x, z), penalty, { kind = "bench", x = x, z = z })
	end

	-- Mating with a free connector near the pointer.
	if hit.part then
		local reach: Types.Box = { min = {}, max = {} }
		for axis = 1, 3 do
			reach.min[axis] = hit.point[axis] - SEARCH_RADIUS
			reach.max[axis] = hit.point[axis] + SEARCH_RADIUS
		end
		-- Sorted so that equal scores always resolve to the same target.
		local ids: { string } = {}
		for id, geometry in build.geometry do
			if Geometry.touches(geometry.solid, reach) then
				table.insert(ids, id)
			end
		end
		table.sort(ids)
		for _, id in ids do
			local occupied = build.occupied[id]
			for _, target in build.geometry[id].sockets do
				local dx = target.pos[1] - hit.point[1]
				local dy = target.pos[2] - hit.point[2]
				local dz = target.pos[3] - hit.point[3]
				if not occupied[target.name] and dx * dx + dy * dy + dz * dz <= SEARCH_RADIUS ^ 2 then
					for _, source in origin.sockets do
						if Ports.aligned(source, target) then
							local pos = {
								target.pos[1] - source.pos[1],
								target.pos[2] - source.pos[2],
								target.pos[3] - source.pos[3],
							}
							-- Distance from the pointer to the part's centre across the mating plane,
							-- plus how far the pointer is from that plane.
							local depth, across = 0, 0
							for axis = 1, 3 do
								if target.normal[axis] ~= 0 then
									depth = math.abs(target.pos[axis] - hit.point[axis])
								else
									across += (pos[axis] + center[axis] - hit.point[axis]) ^ 2
								end
							end
							offer(
								pos,
								math.sqrt(across) + depth,
								{ kind = "socket", source = source.name, target = id, socket = target.name }
							)
						end
					end
				end
			end
		end
	end

	local list: { Option } = {}
	for _, option in options do
		table.insert(list, option)
	end
	table.sort(list, function(a, b)
		if a.score ~= b.score then
			return a.score < b.score
		end
		return a.key < b.key
	end)
	return list
end

-- Shows the part resting where the player points, with the reason it cannot stay there.
local function noConnector(def: Types.PartDef, rot: number, hit: Hit): Candidate
	local origin = Geometry.place(def, rot, { 0, 0, 0 })
	local pos: Vec = {}
	for axis = 1, 3 do
		local low, high = origin.solid.min[axis], origin.solid.max[axis]
		local at = hit.point[axis] - (low + high) / 2 + hit.normal[axis] * (high - low) / 2
		pos[axis] = math.floor(at + 0.5)
	end
	return {
		key = `none,{pos[1]},{pos[2]},{pos[3]},{rot}`,
		score = 0,
		pos = pos,
		rot = rot,
		mount = nil,
		evaluation = {
			ok = false,
			problem = Placement.problem(
				"NO_MATCH",
				"No free connector here fits the part this way round.",
				"Turn the part or aim at another face."
			),
			contacts = {},
			geometry = nil,
		},
	}
end

-- `currentKey` keeps the existing match steady; `cycle` steps through the other legal fits.
function Snap.find(
	build: Types.Build,
	typeId: string,
	rot: number,
	ray: Ray,
	currentKey: string?,
	cycle: number?
): Result
	local def = Catalog.get(typeId)
	local hit = Snap.pick(build, ray)
	if not def or not hit then
		return { hit = hit, chosen = nil, legal = {} }
	end

	local options = listOptions(build, def, rot, hit)
	if #options == 0 then
		return { hit = hit, chosen = noConnector(def, rot, hit), legal = {} }
	end

	local nearest: Candidate? = nil
	local legal: { Candidate } = {}
	for index, option in options do
		if index > MAX_EVALUATIONS or #legal >= MAX_LEGAL then
			break
		end
		local candidate: Candidate = {
			key = option.key,
			score = option.score,
			pos = option.pos,
			rot = rot,
			mount = option.mount,
			evaluation = Placement.evaluate(build, typeId, rot, option.pos),
		}
		nearest = nearest or candidate
		if candidate.evaluation.ok then
			table.insert(legal, candidate)
		end
	end

	local best = legal[1]
	if not best or (nearest and best.score > nearest.score + FORGIVENESS) then
		return { hit = hit, chosen = nearest, legal = legal }
	end
	local steps = cycle or 0
	if steps > 0 then
		return { hit = hit, chosen = legal[steps % #legal + 1], legal = legal }
	end
	for _, candidate in legal do
		if candidate.key == currentKey and candidate.score <= best.score + STICKINESS then
			return { hit = hit, chosen = candidate, legal = legal }
		end
	end
	return { hit = hit, chosen = best, legal = legal }
end

return table.freeze(Snap)
