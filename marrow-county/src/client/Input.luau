--!strict
-- One set of intentions from three kinds of hands: touch, keyboard and mouse, controller.
-- Nothing else in the game asks what a key or a button is. Whatever is being pushed counts, so a tablet's keyboard can
-- walk while a thumb on the glass looks; `device` only decides what the screen shows.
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
	calm = 1, pace = 1, wish = false, -- looking down a barrel: how much slower your head turns, and how fast your feet can go meanwhile; and whether they'd sooner be running
	free = false, -- true while a menu wants the mouse pointer
}

local KEYS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.E] = "context", [Enum.KeyCode.C] = "crouch", [Enum.KeyCode.LeftControl] = "crouch", [Enum.KeyCode.Q] = "breath", [Enum.KeyCode.F] = "light",
	[Enum.KeyCode.Space] = "climb", [Enum.KeyCode.LeftShift] = "run", [Enum.KeyCode.X] = "creep", [Enum.KeyCode.Tab] = "watch", [Enum.KeyCode.T] = "watch", [Enum.KeyCode.R] = "mend", [Enum.KeyCode.G] = "drop", [Enum.KeyCode.H] = "dogOrder", [Enum.KeyCode.B] = "craft", [Enum.KeyCode.V] = "shove",
	[Enum.KeyCode.One] = "slot1", [Enum.KeyCode.Two] = "slot2", [Enum.KeyCode.Three] = "slot3", [Enum.KeyCode.Four] = "slot4", [Enum.KeyCode.Five] = "slot5", [Enum.KeyCode.Six] = "slot6", [Enum.KeyCode.Seven] = "slot7", [Enum.KeyCode.Eight] = "slot8", [Enum.KeyCode.Nine] = "slot9", [Enum.KeyCode.P] = "menu", [Enum.KeyCode.I] = "pack",
	[Enum.KeyCode.ButtonX] = "context", [Enum.KeyCode.ButtonB] = "crouch", [Enum.KeyCode.ButtonL1] = "breath", [Enum.KeyCode.ButtonR1] = "light", [Enum.KeyCode.ButtonA] = "climb",
	[Enum.KeyCode.ButtonL2] = "aim", [Enum.KeyCode.ButtonR2] = "use", [Enum.KeyCode.ButtonL3] = "run", [Enum.KeyCode.ButtonY] = "swap", [Enum.KeyCode.ButtonR3] = "mend", [Enum.KeyCode.ButtonSelect] = "watch",
	[Enum.KeyCode.DPadUp] = "slot1", [Enum.KeyCode.DPadRight] = "slot2", [Enum.KeyCode.DPadDown] = "slot3", [Enum.KeyCode.DPadLeft] = "slot4",
}

local held: { [Enum.KeyCode]: boolean } = {}
local stick, aim = Vector2.zero, Vector2.zero
local mouse = Vector2.zero
local touchLook, touchMove, touchRun = Vector2.zero, Vector2.zero, false
local padRun = false
local drag = Vector2.zero
local aimRamp = 0
local glass = -1e9 -- when a finger was last on the screen
local queue: { { action: string, on: boolean } } = {}

-- (not while there's a finger on the glass: a stick that drifts, or a key that's leant on, would have the screen away from
-- under somebody's thumbs)
local function use(device: Device)
	if device ~= "touch" and os.clock() - glass < 0.25 then
		return
	end
	if Input.device ~= device then
		Input.device = device;
		(Input.changed :: BindableEvent):Fire(device)
	end
end

-- Buttons, from any device
function Input.press(action: string)
	table.insert(queue, { action = action, on = true })
end
function Input.release(action: string)
	table.insert(queue, { action = action, on = false })
end

-- The touch layer's thumbs. down: there's one on the glass, whatever it's doing
function Input.touch(move: Vector2, run: boolean, look: Vector2, swipe: Vector2?, down: boolean?)
	if down then
		glass = os.clock()
	end
	touchMove, touchRun = move, run
	touchLook += look
	if swipe then
		drag = swipe
	end
end
function Input.usedTouch()
	glass = os.clock()
	use("touch")
end
-- a key or a mouse: the screen goes over to it once the fingers have been away a while
local function usedKeys(patience: number)
	if Input.device ~= "touch" or os.clock() - glass > patience then
		use("keys")
	end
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
			usedKeys(6)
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
			Input.press("aim")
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
			Input.release("aim")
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
			if io.Delta.Magnitude > 2 and UIS.MouseEnabled then
				usedKeys(1.5)
			end
		elseif t == Enum.UserInputType.MouseWheel and not taken then
			local way = if io.Position.Z > 0 then "prev" else "swap"
			Input.press(way)
			Input.release(way) -- (a click of the wheel's over as soon as it's happened, or there'd only ever be the one)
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
	-- in the order it happened. One that's let go of and pressed again inside a slow frame is let go of now and pressed next
	-- time, or it'd be as if there was nobody holding it
	local again: { [string]: boolean } = {}
	for _, q in queue do
		local a = q.action
		if q.on then
			if Input.released[a] then
				again[a] = true
			elseif not Input.down[a] then
				Input.down[a] = true
				Input.pressed[a] = true
				Input.since[a] = now
			end
		elseif again[a] then
			again[a] = nil
		elseif Input.down[a] then
			Input.down[a] = nil
			Input.released[a] = true
		end
	end
	table.clear(queue)
	for a in again do
		Input.press(a)
	end

	local wantLock = Input.device == "keys" and not Input.free
	UIS.MouseBehavior = if wantLock then Enum.MouseBehavior.LockCenter else Enum.MouseBehavior.Default
	UIS.MouseIconEnabled = Input.free and Input.device == "keys"

	local sens, invert = Settings.look, Settings.lookY
	-- thumbs on the glass
	local move, run, look = touchMove, touchRun, touchLook * sens
	-- keys
	local x = (if held[Enum.KeyCode.D] or held[Enum.KeyCode.Right] then 1 else 0) - (if held[Enum.KeyCode.A] or held[Enum.KeyCode.Left] then 1 else 0)
	local y = (if held[Enum.KeyCode.W] or held[Enum.KeyCode.Up] then 1 else 0) - (if held[Enum.KeyCode.S] or held[Enum.KeyCode.Down] then 1 else 0)
	if x ~= 0 or y ~= 0 then
		move = Vector2.new(x, y).Unit * (if Input.down.creep then 0.3 else 0.62)
		run = Input.down.run == true
	end
	-- a stick
	if stick.Magnitude < 0.6 then
		padRun = false
	end
	if stick.Magnitude > move.Magnitude then
		move, run = stick, padRun
	end
	if Input.device == "touch" then
		Input.swipe = drag
	elseif Input.device == "pad" then
		-- fine near the middle, quick at the edge, and it keeps building while the stick is held over
		local m = aim.Magnitude
		aimRamp = if m > 0.92 then math.min(1, aimRamp + dt * 1.6) else math.max(0, aimRamp - dt * 5)
		if m > 0 then
			local rate = m ^ 1.7 * (2.7 + 1.6 * aimRamp) * sens
			local d = aim / m
			look += Vector2.new(d.X * rate, d.Y * rate * 0.72) * dt
			Input.swipe = d
		end
	else
		if not Input.free then
			look += Vector2.new(mouse.X, -mouse.Y) * 0.0026 * sens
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
	look *= Input.calm
	Input.wish = run
	if Input.pace < 1 then
		run = false
		if move.Magnitude > Input.pace then
			move = move.Unit * Input.pace
		end
	end
	Input.move, Input.run = move, run
	Input.look = Vector2.new(look.X, look.Y * invert)
end

function Input.held(action: string): number
	return if Input.down[action] then os.clock() - (Input.since[action] or 0) else 0
end

return Input
