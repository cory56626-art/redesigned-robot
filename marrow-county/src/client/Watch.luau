--!strict
-- What's on your wrist, and the only thing that will tell you outright how you are: how hurt, how hungry, how dry, how
-- cold, and what time it's got to. You have to lift your arm to read it, and while you do there isn't much else to see.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Hash = require(Shared:WaitForChild("Hash"))
local Sea = require(Shared:WaitForChild("Sea"))
local Body = require(script.Parent.Body)
local Breath = require(script.Parent.Breath)
local Ear = require(script.Parent.Ear)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Sky = require(script.Parent.Sky)
local Swell = require(script.Parent.Swell)
local Touch = require(script.Parent.Touch)

local Watch = {
	up = false, -- your arm's up, or on its way
	k = 0, -- how far up it's got
	WRIST = CFrame.new(0, 0, -0.0118), -- the middle of the model from the middle of the wrist
}

local STAY = 4.2 -- seconds it stays up for a tap
local HOLD = 0.45 -- any longer than this on the button, and it comes down when you let go

-- Lifted to be read. All in the camera's axes: where the wrist goes, which way the fingers lie, which way the back of the
-- hand faces, and where the elbow's got to for that
local AT = Vector3.new(0.091, -0.034, -0.786)
local LIE = Vector3.new(0.975, 0.05, -0.2).Unit
local FACE = Vector3.new(0.05, 0.09, 1).Unit
local FOLD = Vector3.new(-0.77, 0.38, -0.51).Unit
local CLOSE = 42 -- how much of the world's left when you're reading it

local strap: BasePart?, dial: Part?, bulb: PointLight?
local gui: SurfaceGui
local since: number? = nil -- how long the button's been down
local left, clock, paint, chirped = 0, 0, 0, -9
local lit, pressed = 0, false -- how bright the bulb is; whether you've had to press for it

-- The face -------------------------------------------------------------------------------------------------------------
-- Printed plate, and in the middle of it a liquid crystal: every mark it could ever show is there all the time, very faint,
-- and the ones that matter are dark.

local WIDE, HIGH = 610, 500
local ROAD = Font.new("rbxasset://fonts/families/HighwayGothic.json")
local BRAND = Font.new("rbxasset://fonts/families/Michroma.json")
local PLATE, PRINT, RED = Color3.fromRGB(27, 33, 29), Color3.fromRGB(196, 190, 166), Color3.fromRGB(176, 74, 46)
local PAPER, INK = Color3.fromRGB(148, 157, 126), Color3.fromRGB(23, 27, 25)
local GLOW = Color3.fromRGB(172, 182, 116)
local GHOST = 0.93

type Mark = { on: boolean, set: (number) -> () }
local digits: { { Mark } } = {}
local colon: Mark, am: Mark, pm: Mark, day: TextLabel, beats: TextLabel, heart: Mark
type Row = { name: Mark, cells: { Mark }, shown: number }
local rows: { [string]: Row } = {}
local flags: { [string]: Mark } = {}
local back: Frame, shine: UIGradient

local function make(class: string, parent: Instance, set: { [string]: any }): any
	local x = Instance.new(class)
	for k, v in set do
		(x :: any)[k] = v
	end
	x.Parent = parent
	return x
end

local function mark(set: (number) -> ()): Mark
	set(GHOST)
	return { on = false, set = set }
end
local function show(m: Mark, on: boolean)
	if m.on ~= on then
		m.on = on
		m.set(if on then 0.04 else GHOST)
	end
end

local function block(parent: Instance, x: number, y: number, w: number, h: number): Mark
	local f = make("Frame", parent, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = INK, BorderSizePixel = 0 })
	return mark(function(t)
		f.BackgroundTransparency = t
	end)
end

local function word(parent: Instance, said: string, x: number, y: number, w: number, h: number, size: number, ax: Enum.TextXAlignment?): (Mark, TextLabel)
	local t = make("TextLabel", parent, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, FontFace = ROAD, TextSize = size, Text = said, TextColor3 = INK, TextXAlignment = ax or Enum.TextXAlignment.Left, BorderSizePixel = 0 })
	return mark(function(a)
		t.TextTransparency = a
	end), t
end

-- which of the seven are dark for each figure: across the top, down the right, across the bottom, up the left, the middle
local FIGURES = { [0] = "abcdef", "bc", "abged", "abgcd", "fgbc", "afgcd", "afgedc", "abc", "abcdefg", "abcdfg" }
local function figure(parent: Instance, x: number, y: number, w: number, h: number, t: number): { Mark }
	local side, half = h / 2 - 0.95 * t, h / 2 + 0.35 * t
	return {
		block(parent, x + 0.6 * t, y, w - 1.2 * t, t), block(parent, x + w - t, y + 0.6 * t, t, side), block(parent, x + w - t, y + half, t, side),
		block(parent, x + 0.6 * t, y + h - t, w - 1.2 * t, t), block(parent, x, y + half, t, side), block(parent, x, y + 0.6 * t, t, side),
		block(parent, x + 0.6 * t, y + (h - t) / 2, w - 1.2 * t, t),
	}
end
local function put(n: number, value: number?)
	local dark = if value then FIGURES[value] else ""
	for i, m in digits[n] do
		show(m, string.find(dark, string.sub("abcdefg", i, i), 1, true) ~= nil)
	end
end

local function face(on: Part)
	gui = make("SurfaceGui", on, { Name = "Face", Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize, CanvasSize = Vector2.new(WIDE, HIGH), LightInfluence = 1, Brightness = 1, ClipsDescendants = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, MaxDistance = 12, Active = false })
	local plate = make("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = PLATE, BorderSizePixel = 0 })
	make("TextLabel", plate, { Position = UDim2.fromOffset(40, 9), Size = UDim2.new(1, -80, 0, 32), BackgroundTransparency = 1, FontFace = BRAND, TextSize = 25, Text = "TAMARACK LUMBER CO.", TextColor3 = PRINT })
	make("TextLabel", plate, { Position = UDim2.fromOffset(40, 460), Size = UDim2.new(1, -80, 0, 30), BackgroundTransparency = 1, FontFace = ROAD, TextSize = 25, Text = "FIVE YEARS WITHOUT AN ACCIDENT", TextColor3 = PRINT })
	for _, y in { 45, 453 } do
		make("Frame", plate, { Position = UDim2.fromOffset(26, y), Size = UDim2.new(1, -52, 0, 2), BackgroundColor3 = RED, BorderSizePixel = 0 })
	end
	back = make("Frame", plate, { Position = UDim2.fromOffset(24, 53), Size = UDim2.fromOffset(562, 394), BackgroundColor3 = PAPER, BorderSizePixel = 0 })
	make("UICorner", back, { CornerRadius = UDim.new(0, 12) })
	shine = make("UIGradient", back, { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(0.86, 0.87, 0.86)), Rotation = 18 })
	local b = back
	-- what time it is
	for i, x in { 16, 76, 160, 220 } do
		digits[i] = figure(b, x, 14, 50, 88, 11)
	end
	local a1, a2 = block(b, 137, 36, 12, 12), block(b, 137, 68, 12, 12)
	colon = { on = false, set = function(t)
		a1.set(t)
		a2.set(t)
	end }
	am, pm = word(b, "AM", 278, 12, 60, 40, 32), word(b, "PM", 278, 64, 60, 40, 32)
	local shown: Mark
	shown, day = word(b, "DAY 1", 346, 8, 202, 46, 42, Enum.TextXAlignment.Right)
	show(shown, true)
	shown, beats = word(b, "66", 430, 58, 118, 46, 42, Enum.TextXAlignment.Right)
	show(shown, true)
	-- a heart, out of two rounds and a square stood on its corner
	local pieces: { Frame } = {}
	for i, at in { { 391, 65, 25 }, { 409, 65, 25 }, { 400.5, 74, 24.5 } } do
		local f = make("Frame", b, { Position = UDim2.fromOffset(at[1], at[2]), Size = UDim2.fromOffset(at[3], at[3]), BackgroundColor3 = INK, BorderSizePixel = 0, Rotation = if i == 3 then 45 else 0 })
		if i < 3 then
			make("UICorner", f, { CornerRadius = UDim.new(0.5, 0) })
		end
		pieces[i] = f
	end
	heart = mark(function(t)
		for _, f in pieces do
			f.BackgroundTransparency = if t > 0.5 then 1 else 0.04 -- (one over another, they'd not be faint)
		end
	end)
	-- how you are
	for i, name in { "HEALTH", "FOOD", "WATER", "WARMTH" } do
		local y = 116 + (i - 1) * 56
		local n = word(b, name, 16, y, 180, 46, 42)
		show(n, true)
		local cells: { Mark } = {}
		for k = 1, 10 do
			cells[k] = block(b, 202 + (k - 1) * 34.8, y + 4, 29, 38)
		end
		rows[name] = { name = n, cells = cells, shown = -1 }
	end
	-- and what's wrong with you
	for _, f in { { "BLEEDING", 16, 136 }, { "ANKLE", 150, 86 }, { "ARM", 236, 58 }, { "SET", 296, 58 }, { "TIDE", 372, 68 }, { "IN", 442, 34 }, { "OUT", 482, 70 } } do
		flags[f[1] :: string] = word(b, f[1] :: string, f[2] :: number, 344, f[3] :: number, 42, 30)
	end
	-- what the light does on the glass
	make("UIGradient", make("Frame", plate, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 5 }), {
		Rotation = 34, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.86), NumberSequenceKeypoint.new(0.3, 0.95), NumberSequenceKeypoint.new(0.31, 1), NumberSequenceKeypoint.new(1, 1) }),
	})
end

local function bar(name: string, much: number, low: number, on: boolean)
	local r = rows[name]
	local n = if much <= 0 then 0 else math.clamp(math.ceil(much * 10 - 0.05), 1, 10)
	if n ~= r.shown then
		r.shown = n
		for i, m in r.cells do
			show(m, i <= n)
		end
	end
	show(r.name, much > low or on)
end

local function read()
	local on = clock % 0.7 < 0.42
	local h, m = math.floor(Sky.hour), math.floor(Sky.hour % 1 * 60)
	local twelve = (h + 11) % 12 + 1
	put(1, if twelve > 9 then 1 else nil)
	put(2, twelve % 10)
	put(3, m // 10)
	put(4, m % 10)
	show(colon, clock % 1 < 0.5)
	show(am, h < 12)
	show(pm, h >= 12)
	day.Text = if Swell.tonight() and clock % 3 > 1.5 then "TONIGHT" else "DAY " .. Sky.day -- (turn and turn about, on the day)
	beats.Text = tostring(math.floor(Breath.pulse * 60 + 0.5))
	show(heart, Breath.beat < 0.35)
	bar("HEALTH", if Body.alive then Body.hp / 100 else 0, 0.3, on)
	bar("FOOD", Body.food, 0.2, on)
	bar("WATER", Body.water_, 0.2, on)
	bar("WARMTH", 1 - Body.cold, 0.3, on)
	show(flags.BLEEDING, Body.bleed > 0.02 and on)
	show(flags.ANKLE, Body.ankle > 0.3)
	show(flags.ARM, Body.arm > 0.3)
	show(flags.SET, Body.set > 0.14 and (on or Body.set < 0.8))
	-- the boats went out by it
	local rising = Sea.tide(Sky.day, Sky.hour + 0.1) > Sea.tide(Sky.day, Sky.hour)
	show(flags.TIDE, true)
	show(flags.IN, rising)
	show(flags.OUT, not rising)
end

-- Your arm -------------------------------------------------------------------------------------------------------------

local function wrist(): CFrame
	local step = Body.side * math.sin(math.pi * (Body.phase % 1)) * math.clamp(Body.speed / 6, 0, 1.6)
	local shake = 0.004 * math.max(0, Body.effort - 0.4) + 0.008 * math.max(0, Body.cold - 0.45) + 0.01 * math.max(0, 0.35 - Body.hp / 100)
	local at = AT
		+ Vector3.new(0.006 * step, 0.005 * math.sin(Body.breath - 0.6) - 0.004 * math.abs(step), 0)
		+ Vector3.new(Hash.wander(clock * 8, 61), Hash.wander(clock * 9, 62), 0) * shake
	return Body.cf * CFrame.fromMatrix(at, LIE:Cross(-FACE), LIE, -FACE)
end

-- Nothing else wants that arm, and there's air to read it in
function Watch.can(): boolean
	return Body.alive and not Body.fallen and not Body.bed and not Body.leash and Body.gripped <= 0 and Body.afloat < 0.3 and not Body.ladder and not Body.climb
		and Hands.swing == nil and Hands.shoving <= 0 and Hands.stomping == nil and Hands.flail <= 0.3 and not Hands.wanted("L", "watch")
end

function Watch.lower()
	if Watch.up then
		Watch.up = false
		Hands.letGo("watch")
		Ear.play("Cloth", nil, { vol = 0.35 })
	end
end

-- The button's gone down. If it's up already, that means put it away
function Watch.press()
	if Watch.up then
		Watch.lower()
		return
	elseif not Watch.can() then
		return
	end
	Watch.up, since, left, paint = true, 0, STAY, 0
	Hands.reach("L", "watch", wrist, "hook", 0.26, 60, FOLD)
	Ear.play("Cloth", nil, { vol = 0.5 })
	Body.noise("item", 32, 0)
	Haptics.play("tap", 0.5)
end

-- And it's come up again
function Watch.release()
	if since and since > HOLD then
		Watch.lower()
	end
	since = nil
end

-- Something about you has got to where it matters, and it says so: once, or twice if it's bad
function Watch.chirp(twice: boolean)
	if not strap or not Body.alive or clock - chirped < 1.5 then
		return
	end
	chirped = clock
	Ear.play(if twice then "WatchAlarm" else "WatchChirp", nil, { vol = 0.6 })
	Body.noise("item", 30, 0)
	Haptics.play("tap", if twice then 0.9 else 0.6)
end

function Watch.start()
	local props = ReplicatedStorage:WaitForChild("Kit"):WaitForChild("Props")
	local s = props:WaitForChild("watch"):Clone() :: BasePart
	s.Name = "watch"
	s.Anchored, s.CanCollide, s.CanQuery, s.CanTouch, s.CastShadow = true, false, false, false, false
	local d = Instance.new("Part")
	d.Name = "dial"
	d.Size = Vector3.new(0.25, 0.205, 0.004)
	d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
	d.Transparency = 1
	face(d)
	bulb = make("PointLight", make("Attachment", d, { Position = Vector3.new(0, 0.05, -0.2) }), { Range = 2, Brightness = 0, Color = Color3.fromRGB(214, 220, 158), Shadows = false })
	local home = workspace:WaitForChild("World"):WaitForChild("Bodies")
	s.Parent, d.Parent = home, home
	strap, dial = s, d
	read()
end

-- busy: both hands are wanted for something else
function Watch.step(dt: number, busy: boolean)
	clock += dt
	local s, d = strap, dial
	if not s or not d then
		return
	end
	if Watch.up then
		if since then
			since += dt
		else
			left -= dt
		end
		if left <= 0 or busy or not Watch.can() then
			Watch.lower()
		end
	end
	Touch.lit.watch = Watch.up
	local k = if Body.alive then Hands.reached("watch") else 0
	k = k * k * (3 - 2 * k)
	Watch.k = k
	Body.narrow, Body.narrowed = k, CLOSE
	local at = Hands.cuff("L")
	s.CFrame = at * Watch.WRIST
	d.CFrame = at * CFrame.new(0, 0, -0.2015)
	local away = if Hands.visible and Body.alive then 0 else 1
	s.LocalTransparencyModifier = away
	gui.Enabled = away == 0
	-- a bulb no bigger than a grain of rice, at one end, for as long as you're reading it by
	local want = if Hands.flare then 0 else k * math.clamp(math.max(Sky.dark, 0.35 * Sky.inside), 0, 1)
	if (want > 0.3) ~= pressed then
		pressed = not pressed
		if pressed then
			Ear.play("Click", nil, { vol = 0.3, pitch = 1.5 })
		end
	end
	lit += (want - lit) * math.min(1, dt * 9)
	gui.LightInfluence = 1 - 0.45 * k - 0.55 * lit
	if bulb then
		bulb.Brightness = 0.1 * lit
	end
	paint -= dt
	if paint <= 0 then
		paint = if k > 0.02 then 0.09 else 0.8
		back.BackgroundColor3 = PAPER:Lerp(GLOW, lit)
		shine.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(0.86, 0.87, 0.86):Lerp(Color3.new(0.5, 0.52, 0.44), lit))
		read()
	end
end

return Watch
