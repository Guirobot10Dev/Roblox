--!strict
-- The 24 right-handed axis-aligned orientations, stored as exact integer matrices.
-- Index 0 is the identity. The enumeration order is part of the save format: never reorder it.

local Types = require(script.Parent.Types)
type Vec = Types.Vec

export type Matrix = { number } -- row-major 3x3

local Orientation = { COUNT = 24, IDENTITY = 0 }

local PERMUTATIONS = {
	{ 1, 2, 3 },
	{ 1, 3, 2 },
	{ 2, 1, 3 },
	{ 2, 3, 1 },
	{ 3, 1, 2 },
	{ 3, 2, 1 },
}

local matrices: { [number]: Matrix } = {}
local indexOf: { [string]: number } = {}

local function determinant(m: Matrix): number
	return m[1] * (m[5] * m[9] - m[6] * m[8]) - m[2] * (m[4] * m[9] - m[6] * m[7]) + m[3] * (m[4] * m[8] - m[5] * m[7])
end

local function multiply(a: Matrix, b: Matrix): Matrix
	local out: Matrix = table.create(9, 0)
	for row = 0, 2 do
		for column = 1, 3 do
			local sum = 0
			for k = 1, 3 do
				sum += a[row * 3 + k] * b[(k - 1) * 3 + column]
			end
			out[row * 3 + column] = sum
		end
	end
	return out
end

-- "%d" keeps -0 and 0 identical.
local function keyOf(m: Matrix): string
	local text = table.create(9, "")
	for i, value in m do
		text[i] = string.format("%d", value)
	end
	return table.concat(text, ",")
end

do
	local nextIndex = 0
	for _, permutation in PERMUTATIONS do
		for signs = 0, 7 do
			local m: Matrix = table.create(9, 0)
			for row = 1, 3 do
				local negative = bit32.extract(signs, row - 1) == 1
				m[(row - 1) * 3 + permutation[row]] = if negative then -1 else 1
			end
			if determinant(m) == 1 then
				matrices[nextIndex] = table.freeze(m)
				indexOf[keyOf(m)] = nextIndex
				nextIndex += 1
			end
		end
	end
	assert(nextIndex == Orientation.COUNT, "expected exactly 24 proper rotations")
end

local composed: { [number]: number } = {}
for a = 0, Orientation.COUNT - 1 do
	for b = 0, Orientation.COUNT - 1 do
		composed[a * Orientation.COUNT + b] = indexOf[keyOf(multiply(matrices[a], matrices[b]))]
	end
end

local QUARTER_TURNS: { Matrix } = {
	{ 1, 0, 0, 0, 0, -1, 0, 1, 0 },
	{ 0, 0, 1, 0, 1, 0, -1, 0, 0 },
	{ 0, -1, 0, 1, 0, 0, 0, 0, 1 },
}

function Orientation.isValid(index: any): boolean
	return type(index) == "number" and index % 1 == 0 and index >= 0 and index < Orientation.COUNT
end

function Orientation.matrix(index: number): Matrix
	return matrices[index]
end

-- Orientation that applies `b` first and then `a`.
function Orientation.compose(a: number, b: number): number
	return composed[a * Orientation.COUNT + b]
end

-- Turn by 90 degrees about a plot axis (1 = X, 2 = Y, 3 = Z).
function Orientation.turn(index: number, axis: number, direction: number): number
	local quarter = indexOf[keyOf(QUARTER_TURNS[axis])]
	local times = if direction >= 0 then 1 else 3
	for _ = 1, times do
		index = Orientation.compose(quarter, index)
	end
	return index
end

function Orientation.apply(index: number, v: Vec): Vec
	local m = matrices[index]
	return {
		m[1] * v[1] + m[2] * v[2] + m[3] * v[3],
		m[4] * v[1] + m[5] * v[2] + m[6] * v[3],
		m[7] * v[1] + m[8] * v[2] + m[9] * v[3],
	}
end

return table.freeze(Orientation)
