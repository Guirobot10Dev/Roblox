--!strict
-- Bounded inspection of untrusted remote arguments, before anything else looks at them.

local Budgets = require(script.Parent.Budgets)

local Payload = {}

-- Returns a stable fingerprint of a plain-data value, or nil if it is not acceptable.
function Payload.fingerprint(value: any): string?
	local nodes = 0
	local out: { string } = {}

	local function visit(item: any, depth: number): boolean
		nodes += 1
		if nodes > Budgets.MAX_PAYLOAD_NODES or depth > Budgets.MAX_PAYLOAD_DEPTH then
			return false
		end
		local kind = type(item)
		if kind == "string" then
			if #item > Budgets.MAX_STRING_BYTES then
				return false
			end
			table.insert(out, `s{#item}:{item}`)
			return true
		elseif kind == "number" then
			if item ~= item or math.abs(item) == math.huge then
				return false
			end
			table.insert(out, "n" .. string.format("%.17g", item))
			return true
		elseif kind == "boolean" then
			table.insert(out, if item then "t" else "f")
			return true
		elseif kind == "table" then
			local keys: { any } = {}
			for key in item do
				if type(key) ~= "string" and type(key) ~= "number" then
					return false
				end
				table.insert(keys, key)
				if #keys > Budgets.MAX_PAYLOAD_NODES then
					return false
				end
			end
			table.sort(keys, function(a, b)
				if type(a) ~= type(b) then
					return type(a) == "number"
				end
				return a < b
			end)
			table.insert(out, "{")
			for _, key in keys do
				if not visit(key, depth) or not visit(item[key], depth + 1) then
					return false
				end
			end
			table.insert(out, "}")
			return true
		end
		return false
	end

	return if visit(value, 1) then table.concat(out, ";") else nil
end

return table.freeze(Payload)
