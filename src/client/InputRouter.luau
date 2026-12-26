--!strict
-- Translates mouse, keyboard, touch and controller into one set of editor actions.

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

export type Device = "mouse" | "touch" | "gamepad"

export type Actions = {
	aimAt: (point: Vector2) -> (),
	aimCenter: () -> (),
	primary: (additive: boolean) -> (),
	tap: () -> (),
	orbit: (dx: number, dy: number) -> (),
	pan: (right: number, forward: number) -> (),
	drag: (right: number, up: number) -> (),
	zoom: (factor: number) -> (),
	rotate: (direction: number) -> (),
	cycleAxis: () -> (),
	nextFit: () -> (),
	cancel: () -> (),
	delete: () -> (),
	undo: () -> (),
	redo: () -> (),
	focus: () -> (),
	pickSlot: (index: number) -> (),
	nextPart: () -> (),
	nextColor: () -> (),
	help: () -> (),
	deviceChanged: (device: Device) -> (),
}

local ORBIT_PER_PIXEL = 0.007
local TAP_SLOP = 12 -- pixels a finger may wander and still count as a tap
local FINGER_OFFSET = 56 -- keeps the ghost visible above the finger while dragging
local STICK_DEADZONE = 0.15

local InputRouter = {}

local SLOT_KEYS: { [string]: number } = {
	One = 1,
	Two = 2,
	Three = 3,
	Four = 4,
	Five = 5,
}

local function viewportHeight(): number
	local camera = Workspace.CurrentCamera
	return if camera then math.max(camera.ViewportSize.Y, 1) else 1
end

local function deviceFor(kind: Enum.UserInputType): Device?
	if kind == Enum.UserInputType.Touch then
		return "touch"
	elseif kind == Enum.UserInputType.Gamepad1 then
		return "gamepad"
	elseif
		kind == Enum.UserInputType.Keyboard
		or kind == Enum.UserInputType.MouseMovement
		or kind == Enum.UserInputType.MouseButton1
		or kind == Enum.UserInputType.MouseButton2
		or kind == Enum.UserInputType.MouseButton3
		or kind == Enum.UserInputType.MouseWheel
	then
		return "mouse"
	end
	return nil
end

function InputRouter.start(actions: Actions): (dt: number) -> ()
	local device: Device = if UserInputService.TouchEnabled and not UserInputService.MouseEnabled
		then "touch"
		elseif UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then "gamepad"
		else "mouse"
	local dragging: ("orbit" | "pan")? = nil
	local mousePoint: Vector2? = nil
	local moveStick, lookStick = Vector2.zero, Vector2.zero
	local zoomIn, zoomOut = false, false

	type Finger = { start: Vector2, now: Vector2, moved: boolean }
	local fingers: { [InputObject]: Finger } = {}
	local multiTouch = false -- stays on until every finger lifts, so a pinch never ends in a tap

	local function setDevice(next_: Device)
		if next_ ~= device then
			device = next_
			actions.deviceChanged(device)
		end
	end

	local function flat(input: InputObject): Vector2
		return Vector2.new(input.Position.X, input.Position.Y)
	end

	local function fingerList(): { Finger }
		local list = {}
		for _, finger in fingers do
			table.insert(list, finger)
		end
		return list
	end

	local function endDrag()
		if dragging then
			dragging = nil
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
	end

	local function key(code: Enum.KeyCode)
		local shift = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
			or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
		if code == Enum.KeyCode.R then
			actions.rotate(if shift then -1 else 1)
		elseif code == Enum.KeyCode.T then
			actions.cycleAxis()
		elseif code == Enum.KeyCode.C then
			actions.nextFit()
		elseif code == Enum.KeyCode.Q then
			actions.cancel()
		elseif code == Enum.KeyCode.Delete or code == Enum.KeyCode.Backspace or code == Enum.KeyCode.X then
			actions.delete()
		elseif code == Enum.KeyCode.Z then
			if shift then
				actions.redo()
			else
				actions.undo()
			end
		elseif code == Enum.KeyCode.Y then
			actions.redo()
		elseif code == Enum.KeyCode.F then
			actions.focus()
		elseif code == Enum.KeyCode.H then
			actions.help()
		elseif SLOT_KEYS[code.Name] then
			actions.pickSlot(SLOT_KEYS[code.Name])
		end
	end

	local function button(code: Enum.KeyCode)
		if code == Enum.KeyCode.ButtonA then
			actions.primary(false)
		elseif code == Enum.KeyCode.ButtonB then
			actions.cancel()
		elseif code == Enum.KeyCode.ButtonX then
			actions.delete()
		elseif code == Enum.KeyCode.ButtonY then
			actions.cycleAxis()
		elseif code == Enum.KeyCode.ButtonR1 then
			actions.rotate(1)
		elseif code == Enum.KeyCode.ButtonL1 then
			actions.rotate(-1)
		elseif code == Enum.KeyCode.ButtonR2 then
			zoomIn = true
		elseif code == Enum.KeyCode.ButtonL2 then
			zoomOut = true
		elseif code == Enum.KeyCode.ButtonR3 then
			actions.nextFit()
		elseif code == Enum.KeyCode.ButtonL3 then
			actions.nextColor()
		elseif code == Enum.KeyCode.DPadLeft then
			actions.undo()
		elseif code == Enum.KeyCode.DPadRight then
			actions.redo()
		elseif code == Enum.KeyCode.DPadDown then
			actions.nextPart()
		elseif code == Enum.KeyCode.DPadUp then
			actions.focus()
		end
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		local from = deviceFor(input.UserInputType)
		if from then
			setDevice(from :: Device)
		end
		if processed or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() then
			return
		end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Keyboard then
			key(input.KeyCode)
		elseif kind == Enum.UserInputType.Gamepad1 then
			button(input.KeyCode)
		elseif kind == Enum.UserInputType.MouseButton1 then
			local at = flat(input)
			mousePoint = at
			actions.aimAt(at)
			actions.primary(
				UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
					or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
			)
		elseif kind == Enum.UserInputType.MouseButton2 or kind == Enum.UserInputType.MouseButton3 then
			dragging = if kind == Enum.UserInputType.MouseButton2 then "orbit" else "pan"
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		elseif kind == Enum.UserInputType.Touch then
			local at = flat(input)
			fingers[input] = { start = at, now = at, moved = false }
			if #fingerList() > 1 then
				multiTouch = true
			end
		end
	end)

	UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseMovement then
			if dragging == "orbit" then
				actions.orbit(input.Delta.X * ORBIT_PER_PIXEL, input.Delta.Y * ORBIT_PER_PIXEL)
			elseif dragging == "pan" then
				actions.drag(-input.Delta.X / viewportHeight(), input.Delta.Y / viewportHeight())
			else
				if input.Delta.Magnitude > 0 then
					setDevice("mouse")
				end
				mousePoint = if processed then nil else flat(input)
			end
		elseif kind == Enum.UserInputType.MouseWheel then
			if not processed then
				actions.zoom(if input.Position.Z > 0 then 0.88 else 1 / 0.88)
			end
		elseif kind == Enum.UserInputType.Gamepad1 then
			local value = if processed then Vector2.zero else flat(input)
			if value.Magnitude < STICK_DEADZONE then
				value = Vector2.zero
			else
				setDevice("gamepad")
			end
			if input.KeyCode == Enum.KeyCode.Thumbstick1 then
				moveStick = value
			elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
				lookStick = value
			end
		elseif kind == Enum.UserInputType.Touch then
			local finger = fingers[input]
			if not finger then
				return -- this touch began on a button
			end
			local at = flat(input)
			local list = fingerList()
			if #list == 1 and not multiTouch then
				finger.now = at
				if finger.moved or (at - finger.start).Magnitude > TAP_SLOP then
					finger.moved = true
					actions.aimAt(at - Vector2.new(0, FINGER_OFFSET))
				end
				return
			end
			local delta = at - finger.now
			if #list == 2 then
				local other = if list[1] == finger then list[2] else list[1]
				local before = (finger.now - other.now).Magnitude
				local after = (at - other.now).Magnitude
				if before > 1 and after > 1 then
					actions.zoom(before / after)
				end
				-- Each finger reports separately, so each contributes half of the movement.
				actions.orbit(delta.X / 2 * ORBIT_PER_PIXEL, delta.Y / 2 * ORBIT_PER_PIXEL)
			elseif #list >= 3 then
				local share = #list * viewportHeight()
				actions.drag(-delta.X / share, delta.Y / share)
			end
			finger.now = at
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton2 or kind == Enum.UserInputType.MouseButton3 then
			endDrag()
		elseif kind == Enum.UserInputType.Gamepad1 then
			if input.KeyCode == Enum.KeyCode.ButtonR2 then
				zoomIn = false
			elseif input.KeyCode == Enum.KeyCode.ButtonL2 then
				zoomOut = false
			elseif input.KeyCode == Enum.KeyCode.Thumbstick1 then
				moveStick = Vector2.zero
			elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
				lookStick = Vector2.zero
			end
		elseif kind == Enum.UserInputType.Touch then
			local finger = fingers[input]
			fingers[input] = nil
			if finger and not finger.moved and not multiTouch then
				actions.aimAt(finger.start)
				actions.tap()
			end
			if next(fingers) == nil then
				multiTouch = false
			end
		end
	end)

	UserInputService.WindowFocusReleased:Connect(function()
		endDrag()
		table.clear(fingers)
		multiTouch = false
		moveStick, lookStick = Vector2.zero, Vector2.zero
		zoomIn, zoomOut = false, false
	end)

	actions.deviceChanged(device)

	-- Per-frame part: held keys, sticks, and keeping the ghost under a still pointer as the camera moves.
	return function(dt: number)
		if not UserInputService:GetFocusedTextBox() and not GuiService.MenuIsOpen then
			local right, forward = moveStick.X, moveStick.Y
			local function held(code: Enum.KeyCode): number
				return if UserInputService:IsKeyDown(code) then 1 else 0
			end
			right += held(Enum.KeyCode.D) - held(Enum.KeyCode.A)
			forward += held(Enum.KeyCode.W) - held(Enum.KeyCode.S)
			if right ~= 0 or forward ~= 0 then
				actions.pan(right * dt * 0.8, forward * dt * 0.8)
			end
			if lookStick ~= Vector2.zero then
				actions.orbit(lookStick.X * dt * 2.4, -lookStick.Y * dt * 1.8)
			end
			if zoomIn ~= zoomOut then
				actions.zoom(if zoomIn then math.exp(-1.4 * dt) else math.exp(1.4 * dt))
			end
		end
		if device == "mouse" then
			-- Over a panel there is no point, and the ghost stays put so its buttons still act on it.
			if not dragging and mousePoint then
				actions.aimAt(mousePoint)
			end
		elseif device == "gamepad" then
			actions.aimCenter()
		end
	end
end

return InputRouter
