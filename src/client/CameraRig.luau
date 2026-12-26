--!strict
-- Orbit camera around a pivot on the bench.

local Workspace = game:GetService("Workspace")

local MIN_DISTANCE, MAX_DISTANCE = 4, 140
local MIN_PITCH, MAX_PITCH = math.rad(-20), math.rad(88)

local CameraRig = {}
CameraRig.__index = CameraRig

export type CameraRig = typeof(setmetatable(
	{} :: { pivot: Vector3, yaw: number, pitch: number, distance: number, low: Vector3, high: Vector3 },
	CameraRig
))

function CameraRig.new(): CameraRig
	return setmetatable({
		pivot = Vector3.zero,
		yaw = math.rad(35),
		pitch = math.rad(32),
		distance = 20,
		low = Vector3.new(-1e4, 0, -1e4),
		high = Vector3.new(1e4, 1e4, 1e4),
	}, CameraRig)
end

function CameraRig.limit(self: CameraRig, low: Vector3, high: Vector3)
	self.low, self.high = low, high
end

function CameraRig.orbit(self: CameraRig, dx: number, dy: number)
	self.yaw -= dx
	self.pitch = math.clamp(self.pitch + dy, MIN_PITCH, MAX_PITCH)
end

function CameraRig.zoom(self: CameraRig, factor: number)
	self.distance = math.clamp(self.distance * factor, MIN_DISTANCE, MAX_DISTANCE)
end

function CameraRig.focus(self: CameraRig, point: Vector3, distance: number?)
	self.pivot = point:Max(self.low):Min(self.high)
	if distance then
		self.distance = math.clamp(distance, MIN_DISTANCE, MAX_DISTANCE)
	end
end

function CameraRig.rotation(self: CameraRig): CFrame
	return CFrame.Angles(0, self.yaw, 0) * CFrame.Angles(-self.pitch, 0, 0)
end

-- Slide the pivot. Amounts are fractions of the current distance, so panning feels the same at any zoom.
function CameraRig.pan(self: CameraRig, right: number, forward: number)
	local heading = CFrame.Angles(0, self.yaw, 0)
	local move = heading:VectorToWorldSpace(Vector3.new(right, 0, -forward)) * self.distance
	self:focus(self.pivot + move)
end

-- Slide the pivot in the plane of the screen, which is what dragging with a pan gesture expects.
function CameraRig.drag(self: CameraRig, right: number, up: number)
	local move = self:rotation():VectorToWorldSpace(Vector3.new(right, up, 0)) * self.distance
	self:focus(self.pivot + move)
end

function CameraRig.update(self: CameraRig)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	camera.FieldOfView = 50
	camera.CFrame = CFrame.new(self.pivot) * self:rotation() * CFrame.new(0, 0, self.distance)
	camera.Focus = CFrame.new(self.pivot)
end

return CameraRig
