--!strict
-- A very small test runner that works both in Studio and in the command-line engine stand-in.

local Harness = {}
Harness.__index = Harness

export type Harness = typeof(setmetatable({} :: { passed: number, failures: { string } }, Harness))

function Harness.new(): Harness
	return setmetatable({ passed = 0, failures = {} }, Harness)
end

function Harness.test(self: Harness, name: string, body: () -> ())
	local ok, message = (xpcall :: any)(body, function(problem: any)
		return tostring(problem) .. "\n" .. debug.traceback()
	end)
	if ok then
		self.passed += 1
	else
		table.insert(self.failures, `{name}\n    {message}`)
	end
end

function Harness.equal(_self: Harness, actual: any, expected: any, what: string)
	if actual ~= expected then
		error(`{what}: expected {tostring(expected)}, got {tostring(actual)}`, 2)
	end
end

function Harness.truthy(_self: Harness, value: any, what: string)
	if not value then
		error(what, 2)
	end
end

return Harness
