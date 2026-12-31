--!strict
-- The phone's controls. Left thumb walks (further is faster). Right thumb looks. One big button uses what you're
-- holding, and dragging as you press steers the swing. One smaller button becomes whatever is in front of you.
-- Everything fades when there's nothing to do.
local UIS = game:GetService("UserInputService")
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local Input = require(script.Parent.Input)
local Settings = require(script.Parent.Settings)

local Touch = { context = nil :: string?, climb = nil :: string?, danger = 0, useLabel = "", shoveLabel = "SHOVE", lightLabel = "LIGHT", watchLabel = "WATCH", held = false, flash = 0, ready = 0, guarding = false, fill = 0, fallen = false, bed = false, span = 390, lit = {} :: { [string]: boolean }, ping = 0 } -- lit: what's switched on, whichever device did it; ping: how much your watch wants looking at; fill: how much is left of whatever the big one's for (Handbell)

type Button = { action: string, frame: Frame, label: TextLabel, x: number, y: number, r: number, left: boolean, alpha: number, want: number, toggle: boolean, touch: InputObject?, press: number }

local gui: ScreenGui
local ring: Frame, knob: Frame
local buttons: { Button } = {}
local moveTouch: InputObject?, moveFrom, moveAt = nil, Vector2.zero, Vector2.zero
local lookTouch: InputObject?, lookAt = nil, Vector2.zero
local useFrom, dragged = Vector2.zero, Vector2.zero
local pendingLook = Vector2.zero
local ringAlpha = 0
local used: { [string]: number } = {} -- buttons you know can fade further out of the way
local size = Vector2.new(800, 400)
local span = 390 -- what everything is measured in: a phone's height, and not much more on a tablet, because thumbs don't grow
local INK = Color3.fromRGB(226, 224, 214)

local function disc(parent: Instance, d: number, fill: number, stroke: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(d, d)
	f.BackgroundColor3 = Color3.fromRGB(18, 19, 20)
	f.BackgroundTransparency = fill
	f.BorderSizePixel = 0
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	local s = Instance.new("UIStroke")
	s.Color = INK
	s.Thickness = 1.6
	s.Transparency = stroke
	s.Parent = f
	f.Parent = parent
	return f
end

-- x and y are from the bottom corner on the right, or the one on the left
local function button(action: string, text: string, x: number, y: number, r: number, toggle: boolean, left: boolean?): Button
	local f = disc(gui, 60, 0.6, 0.45)
	f.Name = action
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(0.88, 0.56)
	l.Position = UDim2.fromScale(0.5, 0.5)
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.FontFace = Font.new("rbxasset://fonts/families/HighwayGothic.json")
	l.TextColor3 = INK
	l.TextStrokeColor3 = Color3.fromRGB(18, 19, 20)
	l.TextScaled = true
	l.Text = text
	l.Parent = f
	local lim = Instance.new("UITextSizeConstraint")
	lim.MaxTextSize = 19
	lim.MinTextSize = 5
	lim.Parent = l
	local b: Button = { action = action, frame = f, label = l, x = x, y = y, r = r, left = left or false, alpha = 0.8, want = 0.8, toggle = toggle, touch = nil, press = 0 }
	table.insert(buttons, b)
	return b
end

local level: Frame, levelAt: UIGradient
local use: Button, context: Button, climb: Button, crouch: Button, breath: Button, shove: Button, light: Button, watch: Button

local lastCover = false

local function layout()
	size = gui.AbsoluteSize
	lastCover = Settings.coverScreen
	local cover = Settings.coverScreen
	local h = math.max(if cover then math.min(size.Y * 0.78, size.X * 0.56) else math.min(size.Y, size.X * 0.62), 1)
	if h > 390 then
		h = 390 * (h / 390) ^ 0.4
	end
	local padX, padY = 0, 0
	if cover then
		padX = math.max(8, size.X * 0.025)
		padY = math.max(8, size.Y * 0.025)
	end
	span = h
	Touch.span = h
	for _, b in buttons do
		local d = b.r * 2 * h
		b.frame.Size = UDim2.fromOffset(d, d)
		b.frame.Position = if b.left then UDim2.new(0, b.x * h + padX, 1, -(b.y * h + padY)) else UDim2.new(1, -(b.x * h + padX), 1, -(b.y * h + padY));
		(b.label:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint).MaxTextSize = math.max(6, math.floor(18 * h / 390))
	end
	ring.Size = UDim2.fromOffset(h * 0.34, h * 0.34)
	knob.Size = UDim2.fromOffset(h * 0.14, h * 0.14)
end

-- Where one of them is, and how far across: for something that's to be written next to it
function Touch.spot(action: string): (UDim2, number)
	for _, b in buttons do
		if b.action == action then
			return b.frame.Position, b.frame.Size.X.Offset
		end
	end
	return UDim2.fromScale(0.5, 0.5), 0
end

function Touch.refresh()
	if gui then
		layout()
	end
end

local function hit(p: Vector2): Button?
	local best: Button?, score = nil, 1.18 -- a little generous round the edges
	for _, b in buttons do
		if b.want > 0.05 then
			local f = b.frame
			local c = f.AbsolutePosition + f.AbsoluteSize / 2
			local d = (p - c).Magnitude / math.max(f.AbsoluteSize.X / 2, 1)
			if d < score then
				best, score = b, d
			end
		end
	end
	return best
end

local function xy(io: InputObject): Vector2
	return Vector2.new(io.Position.X, io.Position.Y)
end

-- What it's on, if it's a button
local function on(io: InputObject?): Button?
	for _, b in buttons do
		if io and b.touch == io then
			return b
		end
	end
	return nil
end

function Touch.start()
	gui = Instance.new("ScreenGui")
	gui.Name = "Touch"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	ring = disc(gui, 130, 0.82, 0.6)
	knob = disc(gui, 54, 0.45, 0.3)
	ring.Visible, knob.Visible = false, false
	use = button("use", "", 0.27, 0.27, 0.135, false)
	do
		-- how much there's left of it, as if there were something in it
		level = Instance.new("Frame")
		level.Name = "Level"
		level.Size = UDim2.fromScale(1, 1)
		level.BackgroundColor3 = INK
		level.BorderSizePixel = 0
		level.Visible = false
		level.ZIndex = 0
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = level
		levelAt = Instance.new("UIGradient")
		levelAt.Rotation = 90
		levelAt.Parent = level
		level.Parent = use.frame
	end
	context = button("context", "", 0.60, 0.20, 0.095, false)
	shove = button("shove", "SHOVE", 0.56, 0.45, 0.08, false)
	climb = button("climb", "VAULT", 0.54, 0.66, 0.075, false)
	crouch = button("crouch", "CROUCH", 0.14, 0.55, 0.07, false)
	breath = button("breath", "BREATH", 0.33, 0.56, 0.07, true)
	light = button("light", "LIGHT", 0.13, 0.75, 0.06, false)
	watch = button("watch", "WATCH", 0.13, 0.75, 0.06, false, true)
	layout()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

	UIS.TouchStarted:Connect(function(io, taken)
		if taken then
			return
		end
		Input.usedTouch()
		if not Input.enabled then
			return -- there's a menu up, and the buttons it's over aren't there to be pressed
		end
		local p = xy(io)
		local b = hit(p)
		if b then
			b.touch = io
			b.press = 1
			used[b.action] = (used[b.action] or 0) + 1
			if b == use then
				useFrom, dragged = p, Vector2.zero
			end
			if b.toggle and Input.down[b.action] then
				Input.release(b.action)
			else
				Input.press(b.action)
			end
			-- the thumb on a button can still turn the head
			if not lookTouch and not b.left then
				lookTouch, lookAt = io, p
			end
		elseif p.X < gui.AbsolutePosition.X + size.X * (if Settings.coverScreen then 0.38 else 0.42) then
			if not moveTouch then
				moveTouch, moveFrom, moveAt = io, p, p
			end
		elseif not lookTouch or on(lookTouch) then
			-- (one with nothing else to do turns your head better than one that's holding a button down)
			lookTouch, lookAt = io, p
		end
	end)
	UIS.WindowFocusReleased:Connect(Touch.drop)
	GuiService.MenuOpened:Connect(Touch.drop)
	UIS.TouchMoved:Connect(function(io)
		local p = xy(io)
		if io == moveTouch then
			moveAt = p
			-- the ring follows a thumb that has wandered well past it
			local r = ring.AbsoluteSize.X / 2
			local d = p - moveFrom
			if d.Magnitude > r * 1.75 then
				moveFrom = p - d.Unit * r * 1.75
			end
		end
		if use.touch == io then
			dragged = p - useFrom
		end
		if io == lookTouch then
			pendingLook += p - lookAt
			lookAt = p
		end
	end)
	UIS.TouchEnded:Connect(function(io)
		if io == moveTouch then
			moveTouch = nil
		end
		if io == lookTouch then
			lookTouch = nil
		end
		for _, b in buttons do
			if b.touch == io then
				b.touch = nil
				if not b.toggle then
					Input.release(b.action)
				end
			elseif b.touch and not b.left and not lookTouch then
				lookTouch, lookAt = b.touch, xy(b.touch) -- and that one has it back
			end
		end
	end)
end

-- Every thumb, forgotten. When the phone rings, or Roblox's own menu comes up over the top, nobody always says that the
-- thumbs came off: and one that's still thought to be there walks you off into the dark, and won't let the next one steer
function Touch.drop()
	moveTouch, lookTouch = nil, nil
	pendingLook, dragged = Vector2.zero, Vector2.zero
	for _, b in buttons do
		if b.touch then
			b.touch = nil
			if not b.toggle then
				Input.release(b.action)
			end
		end
	end
end

-- Something else (running out of air) can let go of a held toggle
function Touch.letGo(action: string)
	if Input.down[action] then
		Input.release(action)
	end
end

function Touch.step(dt: number)
	local shown = Input.device == "touch" and Input.enabled
	gui.Enabled = shown
	if not shown then
		-- nobody's walking, as far as the glass goes. (Under a menu it's still there for afterwards: it may never have come off)
		Input.touch(Vector2.zero, false, Vector2.zero)
		pendingLook = Vector2.zero
		if Input.device ~= "touch" then
			moveTouch, lookTouch = nil, nil
		end
		return
	end
	if lastCover ~= Settings.coverScreen then
		layout()
	end
	local h = span
	-- legs
	local move, run = Vector2.zero, false
	if moveTouch then
		local r = ring.AbsoluteSize.X / 2
		local d = (moveAt - moveFrom) / r
		local m = d.Magnitude
		if m > 0.14 then
			move = Vector2.new(d.X, -d.Y) / m * math.min(1, (m - 0.14) / 0.86)
			run = m > 1.28 and d.Y < -0.45
		end
		local off = gui.AbsolutePosition
		ring.Position = UDim2.fromOffset(moveFrom.X - off.X, moveFrom.Y - off.Y)
		local k = if m > 1.3 then d / m * 1.3 else d
		knob.Position = UDim2.fromOffset(moveFrom.X - off.X + k.X * r, moveFrom.Y - off.Y + k.Y * r)
	end
	ringAlpha += ((if moveTouch then 1 else 0) - ringAlpha) * math.min(1, dt * 12)
	ring.Visible, knob.Visible = ringAlpha > 0.02, ringAlpha > 0.02
	ring.BackgroundTransparency = 1 - 0.16 * ringAlpha;
	(ring:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency = 1 - (if run then 0.8 else 0.35) * ringAlpha
	knob.BackgroundTransparency = 1 - 0.5 * ringAlpha;
	(knob:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency = 1 - 0.7 * ringAlpha

	-- eyes: a slow drag is exact, a flick carries further
	local px = pendingLook / h
	pendingLook = Vector2.zero
	local rate = px.Magnitude / math.max(dt, 1 / 240)
	local boost = 1 + math.min(rate / 2.6, 1) * 0.7
	local look = Vector2.new(px.X, -px.Y * 0.8) * 2.7 * boost

	local swipe: Vector2? = nil
	if use.touch then
		local d = dragged / h * 9
		swipe = Vector2.new(d.X, -d.Y)
		if (swipe :: Vector2).Magnitude > 1 then
			swipe = (swipe :: Vector2).Unit
		end
	end
	local down = moveTouch ~= nil or lookTouch ~= nil
	for _, b in buttons do
		down = down or b.touch ~= nil
	end
	Input.touch(move, run, look, swipe, down)

	-- what each button has to say for itself right now
	context.want = if not Touch.context then 0 elseif Touch.fallen then 0.5 else 1
	if Touch.context then
		context.label.Text = Touch.context
	end
	climb.want = if not Touch.climb or Touch.fallen then 0 else 1
	if Touch.climb then
		climb.label.Text = Touch.climb
	end
	shove.want = math.clamp(Touch.danger, 0, 1)
	shove.label.Text = if Touch.guarding or (Touch.flash > 0.5 and not Touch.fallen) then "BLOCK" else Touch.shoveLabel
	if Touch.flash > 0 and not Touch.fallen then
		shove.want = 1
	end
	shove.frame.BackgroundColor3 = Color3.fromRGB(18, 19, 20):Lerp(Color3.fromRGB(236, 170, 62), Touch.flash)
	do
		-- now, and not a moment later
		local s = shove.frame:FindFirstChildOfClass("UIStroke") :: UIStroke
		s.Thickness = 1.6 + 2.6 * Touch.flash
		s.Color = INK:Lerp(Color3.fromRGB(255, 214, 130), Touch.flash)
	end
	do
		-- held long enough: there's all of you behind it now
		local s = use.frame:FindFirstChildOfClass("UIStroke") :: UIStroke
		s.Thickness = 1.6 + 3 * Touch.ready
		s.Color = INK:Lerp(Color3.fromRGB(255, 214, 130), Touch.ready)
	end
	level.Visible = Touch.fill > 0.005
	if level.Visible then
		-- (it goes the colour of a warning, for the last of it)
		local f = math.clamp(1 - Touch.fill, 0.004, 0.99)
		level.BackgroundColor3 = INK:Lerp(Color3.fromRGB(236, 140, 62), math.clamp((0.3 - Touch.fill) * 8, 0, 1))
		levelAt.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(f, 1), NumberSequenceKeypoint.new(math.min(f + 0.008, 0.998), 0.55), NumberSequenceKeypoint.new(1, 0.62) })
	end
	use.label.Text = Touch.useLabel
	use.want = if Touch.useLabel == "" then 0.12 elseif Touch.held then 0.9 else 0.35
	crouch.want = if Touch.fallen then 0 elseif Touch.lit.crouch then 1 else 0.4
	breath.want = if Input.down.breath then 1 elseif Touch.fallen then 0.9 else math.max(0.35, Touch.danger)
	light.label.Text = Touch.lightLabel
	light.want = if Touch.fallen then 0 elseif Touch.lightLabel == "THROW" then 0.95 elseif Touch.lit.light then 0.7 else 0.4
	watch.label.Text = Touch.watchLabel
	watch.want = if Touch.fallen then 0 elseif Touch.lit.watch or Touch.watchLabel ~= "WATCH" then 1 else math.max(0.4, Touch.ping)
	if Touch.bed then
		for _, b in buttons do
			b.want = if b == context then 0.4 * b.want else 0
		end
	end
	for _, b in buttons do
		local want = b.want
		if want > 0.15 and want < 0.9 then
			want += (0.92 - want) * math.max(0, 1 - (used[b.action] or 0) / 4)
		end
		b.alpha += (want - b.alpha) * math.min(1, dt * 9)
		b.press = math.max(0, b.press - dt * 5)
		local lit = b.touch ~= nil or Touch.lit[b.action] or (b.toggle and Input.down[b.action])
		b.frame.Visible = b.alpha > 0.03
		b.frame.BackgroundTransparency = 1 - b.alpha * (if lit then 0.62 else 0.34);
		(b.frame:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency = 1 - b.alpha * (if lit then 0.95 else 0.5)
		b.label.TextTransparency = 1 - b.alpha
		b.label.TextStrokeTransparency = 1 - 0.45 * b.alpha
	end
end

return Touch
