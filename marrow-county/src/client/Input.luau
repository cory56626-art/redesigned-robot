--!strict
-- One set of intentions from three kinds of hands: touch, keyboard and mouse, controller.
-- Nothing else in the game asks what a key or a button is. Whichever device was used last is the one in charge.
local UIS = game:GetService("UserInputService")
local Settings = require(script.Parent.Settings)

export type Device = "touch" | "keys" | "pad"

local Input = {
	device = "keys" :: Device,
	move = Vector2.zero, -- x right, y forward; length 0..1 is a creep to a jog
	run = false, -- pushed past a jog
	look = Vector2.zero, -- radians this frame: x turns right, y looks up
	swipe = Vector2.zero, -- which way the use button is being dragged, or the mouse is moving; unit-ish
	squeeze = 0, -- how hard the use trigger is pulled, 0..1
	down = {} :: { [string]: boolean },
	pressed = {} :: { [string]: boolean },
	released = {} :: { [string]: boolean },
	since = {} :: { [string]: number }, -- when each action went down
	changed = Instance.new("BindableEvent"), -- fires with the new device
	enabled = true,
	free = false, -- true while a menu wants the mouse pointer
}

local KEYS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.E] = "context", [Enum.KeyCode.C] = "crouch", [Enum.KeyCode.LeftControl] = "crouch", [Enum.KeyCode.Q] = "breath", [Enum.KeyCode.F] = "light",
	[Enum.KeyCode.Space] = "climb", [Enum.KeyCode.LeftShift] = "run", [Enum.KeyCode.X] = "creep", [Enum.KeyCode.Tab] = "pack", [Enum.KeyCode.R] = "mend", [Enum.KeyCode.G] = "drop", [Enum.KeyCode.V] = "shove",
	[Enum.KeyCode.One] = "slot1", [Enum.KeyCode.Two] = "slot2", [Enum.KeyCode.Three] = "slot3", [Enum.KeyCode.Four] = "slot4", [Enum.KeyCode.P] = "menu",
	[Enum.KeyCode.ButtonX] = "context", [Enum.KeyCode.ButtonB] = "crouch", [Enum.KeyCode.ButtonL1] = "breath", [Enum.KeyCode.ButtonR1] = "light", [Enum.KeyCode.ButtonA] = "climb",
	[Enum.KeyCode.ButtonL2] = "shove", [Enum.KeyCode.ButtonR2] = "use", [Enum.KeyCode.ButtonL3] = "run", [Enum.KeyCode.ButtonY] = "swap", [Enum.KeyCode.ButtonR3] = "mend", [Enum.KeyCode.ButtonSelect] = "pack",
	[Enum.KeyCode.DPadUp] = "slot1", [Enum.KeyCode.DPadRight] = "slot2", [Enum.KeyCode.DPadDown] = "slot3", [Enum.KeyCode.DPadLeft] = "slot4",
}

local held: { [Enum.KeyCode]: boolean } = {}
local stick, aim = Vector2.zero, Vector2.zero
local mouse = Vector2.zero
local touchLook, touchMove, touchRun = Vector2.zero, Vector2.zero, false
local padRun = false
local drag = Vector2.zero
local aimRamp = 0
local queueDown: { string }, queueUp: { string } = {}, {}

local function use(device: Device)
	if Input.device ~= device then
		Input.device = device;
		(Input.changed :: BindableEvent):Fire(device)
	end
end

-- Buttons, from any device
function Input.press(action: string)
	table.insert(queueDown, action)
end
function Input.release(action: string)
	table.insert(queueUp, action)
end

-- The touch layer's thumbs
function Input.touch(move: Vector2, run: boolean, look: Vector2, swipe: Vector2?)
	touchMove, touchRun = move, run
	touchLook += look
	if swipe then
		drag = swipe
	end
end
function Input.usedTouch()
	use("touch")
end

local function dead(v: Vector2, inner: number): Vector2
	local m = v.Magnitude
	if m < inner then
		return Vector2.zero
	end
	return v / m * math.min(1, (m - inner) / (0.96 - inner))
end

local PADS = { [Enum.UserInputType.Gamepad1] = true, [Enum.UserInputType.Gamepad2] = true, [Enum.UserInputType.Gamepad3] = true, [Enum.UserInputType.Gamepad4] = true } :: { [Enum.UserInputType]: boolean }

function Input.start()
	Input.device = if UIS.TouchEnabled and not UIS.KeyboardEnabled then "touch" elseif UIS.GamepadEnabled and not UIS.KeyboardEnabled then "pad" else "keys"
	UIS.InputBegan:Connect(function(io, taken)
		local t = io.UserInputType
		if t == Enum.UserInputType.Keyboard then
			use("keys")
		elseif PADS[t] then
			use("pad")
		elseif t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.MouseButton2 then
			use("keys")
		end
		if taken and not PADS[t] then
			return
		end
		if t == Enum.UserInputType.MouseButton1 then
			Input.press("use")
		elseif t == Enum.UserInputType.MouseButton2 then
			Input.press("shove")
		elseif t == Enum.UserInputType.Keyboard or PADS[t] then
			held[io.KeyCode] = true
			local a = KEYS[io.KeyCode]
			if a == "run" and io.KeyCode == Enum.KeyCode.ButtonL3 then
				padRun = not padRun
			elseif a then
				Input.press(a)
			end
		end
	end)
	UIS.InputEnded:Connect(function(io)
		local t = io.UserInputType
		if t == Enum.UserInputType.MouseButton1 then
			Input.release("use")
		elseif t == Enum.UserInputType.MouseButton2 then
			Input.release("shove")
		elseif t == Enum.UserInputType.Keyboard or PADS[t] then
			held[io.KeyCode] = nil
			local a = KEYS[io.KeyCode]
			if a and io.KeyCode ~= Enum.KeyCode.ButtonL3 then
				Input.release(a)
			end
			if io.KeyCode == Enum.KeyCode.ButtonR2 then
				Input.squeeze = 0
			end
		end
	end)
	UIS.InputChanged:Connect(function(io, taken)
		local t = io.UserInputType
		if t == Enum.UserInputType.MouseMovement then
			mouse += Vector2.new(io.Delta.X, io.Delta.Y)
			if Input.device ~= "touch" and io.Delta.Magnitude > 2 then
				use("keys")
			end
		elseif t == Enum.UserInputType.MouseWheel and not taken then
			Input.press(if io.Position.Z > 0 then "prev" else "swap")
		elseif PADS[t] then
			if io.KeyCode == Enum.KeyCode.Thumbstick1 then
				stick = dead(Vector2.new(io.Position.X, io.Position.Y), 0.16)
				if stick.Magnitude > 0.1 then
					use("pad")
				end
			elseif io.KeyCode == Enum.KeyCode.Thumbstick2 then
				aim = dead(Vector2.new(io.Position.X, io.Position.Y), 0.12)
				if aim.Magnitude > 0.1 then
					use("pad")
				end
			elseif io.KeyCode == Enum.KeyCode.ButtonR2 then
				Input.squeeze = io.Position.Z
			end
		end
	end)
	-- the app losing focus must never leave someone running into the dark
	UIS.WindowFocusReleased:Connect(function()
		table.clear(held)
		stick, aim, touchMove, touchRun, padRun = Vector2.zero, Vector2.zero, Vector2.zero, false, false
		for a in Input.down do
			Input.release(a)
		end
	end)
end

function Input.step(dt: number, viewport: Vector2)
	table.clear(Input.pressed)
	table.clear(Input.released)
	local now = os.clock()
	for _, a in queueDown do
		if not Input.down[a] then
			Input.down[a] = true
			Input.pressed[a] = true
			Input.since[a] = now
		end
	end
	for _, a in queueUp do
		if Input.down[a] then
			Input.down[a] = nil
			Input.released[a] = true
		end
	end
	table.clear(queueDown)
	table.clear(queueUp)

	local wantLock = Input.device == "keys" and not Input.free
	UIS.MouseBehavior = if wantLock then Enum.MouseBehavior.LockCenter else Enum.MouseBehavior.Default
	UIS.MouseIconEnabled = Input.free and Input.device == "keys"

	local move, run, look = Vector2.zero, false, Vector2.zero
	local sens, invert = Settings.look, Settings.lookY
	if Input.device == "touch" then
		move, run = touchMove, touchRun
		look = touchLook * sens
		Input.swipe = drag
	elseif Input.device == "pad" then
		move = stick
		if stick.Magnitude < 0.6 then
			padRun = false
		end
		run = padRun
		-- fine near the middle, quick at the edge, and it keeps building while the stick is held over
		local m = aim.Magnitude
		aimRamp = if m > 0.92 then math.min(1, aimRamp + dt * 1.6) else math.max(0, aimRamp - dt * 5)
		if m > 0 then
			local rate = m ^ 1.7 * (2.7 + 1.6 * aimRamp) * sens
			local d = aim / m
			look = Vector2.new(d.X * rate, d.Y * rate * 0.72) * dt
			Input.swipe = d
		end
	else
		local x = (if held[Enum.KeyCode.D] or held[Enum.KeyCode.Right] then 1 else 0) - (if held[Enum.KeyCode.A] or held[Enum.KeyCode.Left] then 1 else 0)
		local y = (if held[Enum.KeyCode.W] or held[Enum.KeyCode.Up] then 1 else 0) - (if held[Enum.KeyCode.S] or held[Enum.KeyCode.Down] then 1 else 0)
		move = Vector2.new(x, y)
		if move.Magnitude > 0 then
			move = move.Unit * (if Input.down.creep then 0.3 else 0.62)
		end
		run = Input.down.run == true
		if not Input.free then
			look = Vector2.new(mouse.X, -mouse.Y) * 0.0026 * sens
		end
		if mouse.Magnitude > 3 then
			local s = Vector2.new(mouse.X, -mouse.Y) / math.max(viewport.Y, 1) * 14
			Input.swipe = Input.swipe:Lerp(if s.Magnitude > 1 then s.Unit else s, math.min(1, dt * 22))
		else
			Input.swipe = Input.swipe * math.exp(-dt * 7)
		end
	end
	mouse, touchLook = Vector2.zero, Vector2.zero
	if not Input.enabled then
		move, run, look = Vector2.zero, false, Vector2.zero
	end
	Input.move, Input.run = move, run
	Input.look = Vector2.new(look.X, look.Y * invert)
end

function Input.held(action: string): number
	return if Input.down[action] then os.clock() - (Input.since[action] or 0) else 0
end

return Input
