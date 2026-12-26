--!strict
-- T02: catalog fixture and the 24 orientations.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("BrickWorks"):WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Geometry = require(Shared.Geometry)
local Harness = require(script.Parent.Harness)
local Orientation = require(Shared.Orientation)
local Units = require(Shared.Units)

-- Saved rotations depend on this exact order. If this test fails, the save format has changed.
local FROZEN_ORDER = {
	"1,0,0,0,1,0,0,0,1",
	"-1,0,0,0,-1,0,0,0,1",
	"-1,0,0,0,1,0,0,0,-1",
	"1,0,0,0,-1,0,0,0,-1",
}

return function(t: Harness.Harness)
	t:test("T02 there are 24 unique proper rotations and 0 is the identity", function()
		local seen: { [string]: boolean } = {}
		local count = 0
		for index = 0, Orientation.COUNT - 1 do
			local m = Orientation.matrix(index)
			local key = table.concat(m, ",")
			t:truthy(not seen[key], `rotation {index} repeats another`)
			seen[key] = true
			count += 1
			local det = m[1] * (m[5] * m[9] - m[6] * m[8])
				- m[2] * (m[4] * m[9] - m[6] * m[7])
				+ m[3] * (m[4] * m[8] - m[5] * m[7])
			t:equal(det, 1, `determinant of {index}`)
			if FROZEN_ORDER[index + 1] then
				t:equal(key, FROZEN_ORDER[index + 1], `saved meaning of rotation {index}`)
			end
		end
		t:equal(count, 24, "rotation count")
	end)

	t:test("T02 four quarter turns restore every pose on every axis", function()
		for index = 0, Orientation.COUNT - 1 do
			for axis = 1, 3 do
				local turned = index
				for step = 1, 4 do
					turned = Orientation.turn(turned, axis, 1)
					t:truthy((turned == index) == (step == 4), `rotation {index} axis {axis} after {step} turns`)
				end
				t:equal(Orientation.turn(Orientation.turn(index, axis, 1), axis, -1), index, "turn and turn back")
			end
		end
	end)

	t:test("T02 a quarter turn about Y takes +Z to +X", function()
		local turned = Orientation.apply(Orientation.turn(0, 2, 1), { 0, 0, 1 })
		t:equal(turned[1], 1, "x")
		t:equal(turned[3], 0, "z")
	end)

	t:test("T02 every catalog part is well formed in every rotation", function()
		t:equal(#Catalog.order, 5, "starter part count")
		for _, id in Catalog.order do
			local def = Catalog.parts[id]
			local cells = def.size[1] * def.size[3] / Units.TICKS_PER_PITCH ^ 2
			t:equal(#def.studs, cells, `{id} studs`)
			t:equal(#def.sockets, cells * 2, `{id} sockets`)
			for rot = 0, Orientation.COUNT - 1 do
				local at = Geometry.place(def, rot, { 0, 0, 0 })
				local volume = 1
				for axis = 1, 3 do
					volume *= at.body.max[axis] - at.body.min[axis]
				end
				t:equal(volume, def.size[1] * def.size[2] * def.size[3], `{id} volume in rotation {rot}`)
				for _, socket in at.sockets do
					for axis = 1, 3 do
						t:equal(socket.pos[axis] % 1, 0, `{id} socket stays on whole ticks`)
					end
				end
			end
		end
	end)
end
