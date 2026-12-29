--!strict
-- What little there is to read. Nearly everything about how you are is in your hands, your breath and your step; this
-- is for names of things, sounds you might have missed, and the voice on the radio.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Day = require(Shared:WaitForChild("Day"))
local Quiver = require(script.Parent.Quiver)
local Guns = require(Shared:WaitForChild("Guns"))
local Net = require(Shared.Net)
local Items = require(Shared:WaitForChild("Items"))
local Body = require(script.Parent.Body)
local Breath = require(script.Parent.Breath)
local Ear = require(script.Parent.Ear)
local Motion = require(script.Parent.MenuMotion)
local Input = require(script.Parent.Input)
local Settings = require(script.Parent.Settings)
local Touch = require(script.Parent.Touch)
local Trace = require(script.Parent.Trace)
local Worn = require(script.Parent.Worn)

local Hud = {
	page = 0, -- which four of your tools are along the bottom
	chosen = Instance.new("BindableEvent"), used = Instance.new("BindableEvent"),
	closed = Instance.new("BindableEvent"), -- a panel's been put away, and which
	more = nil :: (() -> ())?, -- the test panel, for anybody who has one: there's a way to it from the settings
	pressing = false, reading = false, -- there's something to be said that won't wait; and there's something else up to be read first
	noted = 0, said = "", -- how many times something's been said in passing, and what the last of it was
	menu = false, busy = false, still = false, aside = false, -- busy: no time for tips; still: nothing to be written on the screen, and none of it lost; aside: there's something in the middle you're trying to look at
}

local INK, DIM, RUST, BLACK = Color3.fromRGB(230, 226, 214), Color3.fromRGB(150, 147, 138), Color3.fromRGB(196, 104, 66), Color3.fromRGB(9, 10, 11)
local PAINT, SIGN = Color3.fromRGB(206, 198, 172), Color3.fromRGB(44, 60, 49)
-- every face here is something you could find in the county: a road sign, a typed dispatch, the county board, chalk
local ROAD = Font.new("rbxasset://fonts/families/HighwayGothic.json")
local TYPED = Font.new("rbxasset://fonts/families/SpecialElite.json")
local CARVED = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
local CHALK = Font.new("rbxasset://fonts/families/PermanentMarker.json")

local screen: ScreenGui, over: ScreenGui
local gui: Frame -- laid out for a phone and magnified to fit whatever this is
local root: Frame
local unit = 1
local clock = 0

local prompt: Frame, key: TextLabel, verb: TextLabel, what: TextLabel, bar: Frame, barBack: Frame
local promptAlpha, secondAlpha = 0, 0
local key2: TextLabel, verb2: TextLabel -- and the other thing you could do about it
local beneath = false -- it's down at the bottom, out of the way of what there is to see
local nameTag: TextLabel
type Chip = { frame: TextButton, text: TextLabel, wear: Frame, line: Frame, pips: { Frame }, shows: { number }, twins: { Frame }, others: { number }, left: TextLabel, gun: boolean, two: boolean, wide: number, holds: number }
local chips: { Chip } = {}
local places: { number } = { 1, 2, 3, 4 } -- the places there are for a tool, in order; the four to hand are shown, or else all the rest
local flip: TextButton
local pagedFor = -1 -- which hand it was last turned to
-- which of them this chip's for, just now. (0: there isn't one)
local function shows(i: number): number
	return if Hud.page == 0 and i > 4 then 0 else places[Hud.page * 4 + i] or 0
end
local roundsAre = "" -- what the marks under the one in your hand say
local chipRow: Frame, pockets: TextLabel
local chipAlpha, chipUntil, middle = 0, 0, 0
local radio: TextLabel
local radioText, radioAt, radioUntil = "", 0, 0
local hint: TextLabel, hintBack: Frame
local hintUntil, hintAlpha, hintFrom = 0, 0, 0
local hintWaits = false -- what's up now is only a tip: it goes the moment there's no time for one
local hints: { { text: string, secs: number, at: number, now: boolean, lost: (() -> ())?, head: string? } } = {}
local hintHead: TextLabel, tally: TextLabel
local beacon: Frame, beaconName: TextLabel, beaconTime: TextLabel, beaconArrow: TextLabel
local beaconAt: Vector3?, beaconAlpha = nil, 0
local STALE = 11 -- a hint that's waited this long is about something else by now
local note: TextLabel
local noteUntil, noteAlpha = 0, 0
local edges: { [string]: Frame } = {}
local hurtSide: { [string]: number } = { L = 0, R = 0, T = 0, B = 0 }
local RED = "rbxassetid://136686340477174" -- one corner's worth
local corners: { ImageLabel } = {}
local red, sore = 0, 0 -- how far in from the corners it's come; how lately something hit you
local strip: Frame, pen: Trace.Trace
local penIn, penLoud, penShown = 0, 0, 0
local black: Frame
local blackTo, blackRate = 0, 1
-- what's said when there's nothing else left to see
local last: TextLabel, after: TextLabel
local lastAt, lastUntil = 0, -10
local captions: { { row: Frame, arrow: TextLabel, text: TextLabel, at: any, until_: number, live: boolean, said: string, alpha: number } } = {}
local bag: any = nil
local showing = "" -- which panel is up, if one is
local board: Frame? = nil -- the county's sign, while there's nothing else to look at
local off = 0 -- how far to one side what's offered to you is written
local laidFor, laidBy, laidCover = "", false, false -- which kind of controls the middle column was last set out around, whether it was in the way, and cover-screen mode
local panelHeight = 0
local panel: Frame?
local gear: TextButton? = nil

local function make(class: string, parent: Instance, set: { [string]: any }): any
	local x = Instance.new(class)
	for k, v in set do
		(x :: any)[k] = v
	end
	x.Parent = parent
	return x
end

local function text(parent: Instance, size: number, font: Font, set: { [string]: any }): TextLabel
	local t = make("TextLabel", parent, { BackgroundTransparency = 1, FontFace = font, TextColor3 = INK, TextSize = size, Text = "", BorderSizePixel = 0, TextStrokeColor3 = BLACK, TextStrokeTransparency = 0.72 })
	for k, v in set do
		t[k] = v
	end
	return t
end

local function fade(t: TextLabel, alpha: number)
	t.TextTransparency = 1 - alpha
	t.TextStrokeTransparency = 1 - 0.28 * alpha
	t.Visible = alpha > 0.02
end

local function edge(side: string): Frame
	local f = make("Frame", root, { BorderSizePixel = 0, BackgroundColor3 = BLACK, BackgroundTransparency = 0, ZIndex = 0 })
	local g = Instance.new("UIGradient")
	if side == "L" or side == "R" then
		f.Size = UDim2.new(0.26, 0, 1.2, 0)
		f.Position = if side == "L" then UDim2.fromScale(-0.02, -0.1) else UDim2.fromScale(0.76, -0.1)
		g.Rotation = if side == "L" then 0 else 180
	else
		f.Size = UDim2.new(1.2, 0, 0.32, 0)
		f.Position = if side == "T" then UDim2.fromScale(-0.1, -0.02) else UDim2.fromScale(-0.1, 0.7)
		g.Rotation = if side == "T" then 90 else 270
	end
	g.Transparency = NumberSequence.new(0, 1)
	g.Parent = f
	return f
end

local pages: { UIScale } = {}

-- Give the font a bounded box before Roblox wraps it. TextBounds on an
-- already clipped label can only report the visible lines.
local function fitHint()
	local cover = Settings.coverScreen
	local head = if hintHead.Text ~= "" then 32 else 0
	local w = hintBack.Size.X.Offset
	local pad = if cover then 16 else 6
	local fill = if cover then .79 else .82
	hint.AnchorPoint = Vector2.new(.5, 0)
	hint.Position = UDim2.new(.5, 0, 0, pad + head)
	hint.LineHeight = if cover then 1.24 else 1
	hint.TextScaled = cover
	hint.TextSize = if cover then 16 else 18
	hint.TextYAlignment = Enum.TextYAlignment.Center
	hint.Size = UDim2.new(fill, 0, 1, -2*pad-head)
	hintHead.Position = UDim2.new(.5,0,0,pad-3)
	hintHead.Size = UDim2.new(fill,0,0,26)
	local lines = 0
	local across = math.max(12, math.floor(w*fill / (if cover then 8 else 8.3)))
	for line in (hint.Text .. "\n"):gmatch("(.-)\n") do
		local used = 0
		lines += 1
		for word in line:gmatch("%S+") do
			if used > 0 and used + #word > across then lines += 1 used = 0 end
			used += #word + 1
		end
	end
	local need = math.max(1,lines)*(if cover then 25 else 20) + 2*pad + head + 6
	if cover then need = math.min(need, math.max(110, screen.AbsoluteSize.Y/unit*.29)) end
	hintBack.Size = UDim2.fromOffset(w, need)
end

-- Where the marks go under what it's called. A pair's are at either end of it, the way round they are in your hands, with how
-- many more you've got in the middle, if there's the room to say so
local PAIR = 1.5 -- how much wider a pair is
local function spread(c: Chip)
	local gap = if c.two then math.min(6, (c.wide - 10) / 12.6) else 7
	local size = UDim2.fromOffset(math.min(4, gap - 1.4), 6)
	for n, p in c.pips do
		p.Position = UDim2.fromOffset(if c.two then c.wide - 4 - (c.holds - n + 1) * gap else 6 + (n - 1) * gap, 17)
		p.Size = size
		c.twins[n].Position, c.twins[n].Size = UDim2.fromOffset(5 + (n - 1) * gap, 17), size
	end
	c.left.AnchorPoint = Vector2.new(if c.two then 0.5 else 1, 0)
	c.left.Position = if c.two then UDim2.new(0.5, 0, 0, 14) else UDim2.new(1, -5, 0, 14)
	c.left.Size = UDim2.fromOffset(if c.two then math.max(0, c.wide - 10 - 12 * gap) else 26, 12)
	c.left.TextXAlignment = if c.two then Enum.TextXAlignment.Center else Enum.TextXAlignment.Right
	c.left.Visible = if c.two then c.wide >= 98 else c.gun or c.left.Visible
end

-- Keeps what's in the middle clear of the thumb buttons, however narrow the screen
local function column()
	local size = screen.AbsoluteSize
	local w = size.X / unit
	if w < 1 then
		return
	end
	local sized = if board then board:FindFirstChildOfClass("UIScale") else nil
	if sized then
		sized.Scale = math.min(1, (w - 20) / 516)
	end
	laidFor, laidBy = Input.device, Hud.aside
	local cover = Settings.coverScreen
	local pad = 14
	if gear then
		gear.Position = if cover then UDim2.new(1, -14, 0, 12) else UDim2.new(1, -10, 0, 8)
	end
	local mid, talk, wide = w / 2, w / 2, 0.62 * w
	local n, sum = 0, 0 -- (how many of them, and how many wide: a pair's wider)
	for _, c in chips do
		if c.text.Text ~= "" then
			n += 1
			sum += if c.two then PAIR else 1
		end
	end
	sum = math.max(sum, 1)
	local turn = if #places > 4 then 50 else 0
	local chip, pocket, heard = 78, 0.9 * w, 152
	local leftPad = if cover and laidFor == "touch" then math.ceil((0.19 * Touch.span + math.max(8, size.X * 0.025)) / unit) + 12 else pad
	if laidFor == "touch" then
		local s = Touch.span / unit
		if cover then
			local free = math.max(160, w - 0.70 * s - pad)
			chip = math.clamp((free - 8 - turn - n * 6) / sum, 40, 72)
			local half = math.min(math.max((sum * chip + n * 6 + turn) / 2, #pockets.Text * 3.3, 72), (free - pad) / 2)
			mid = math.clamp(math.min(free - half, w / 2), pad + half, math.max(pad + half, w - pad - half))
			pocket = math.max(120, 2 * math.min(mid - pad, free - mid) - 4)
			local edge = math.max(leftPad + 160, w - 0.66 * s - pad)
			local spanW = math.max(160, edge - leftPad)
			wide = math.min(spanW, 0.68 * w)
			talk = math.clamp(w / 2, leftPad + wide / 2, math.max(leftPad + wide / 2, edge - wide / 2))
			heard = talk
		else
			local free = w - 0.715 * s -- to the left of the small button
			chip = math.clamp((free - 8 - turn - n * 6) / sum, 46, 78)
			local half = math.min(math.max((sum * chip + n * 6 + turn) / 2, #pockets.Text * 3.3, 80), free / 2)
			mid = math.min(free - half, w / 2)
			pocket = 2 * math.min(mid, free - mid) - 4
			-- the radio stays left of the shove button: narrower first, then over to one side
			local edge = w - 0.66 * s
			wide = math.min(math.max(2 * (edge - w / 2), 270), 0.62 * w)
			talk = math.min(w / 2, math.max(edge - wide / 2, wide / 2 + 6))
			heard = talk
		end
	elseif cover then
		wide = math.min(0.68 * w, w - 2 * pad)
		talk = w / 2
		heard = talk
	end
	for _, c in chips do
		c.wide = math.floor(chip * (if c.two then PAIR else 1))
		c.frame.Size = UDim2.fromOffset(c.wide, 30)
		spread(c)
	end
	chipRow.Position = UDim2.new(0, mid, 1, -24)
	middle = mid
	pockets.Size = UDim2.fromOffset(pocket, if cover then 48 else 36)
	strip.Position = UDim2.new(0, mid, 1, -3)
	-- with your wrist up there's a watch in the middle: the words go to one side of it, or over the top where there's no room
	local low, top = 0.66, if cover then 0.125 else 0.085
	off = 0
	if Hud.aside then
		off = math.min(0.5 * size.Y / unit, w / 2 - 165)
		local room = w / 2 - 0.45 * size.Y / unit
		heard = math.max(134, room / 2 + 8)
		if room > 190 then
			talk, wide = room / 2 + 4, room - 12
		else
			low, top = if cover then .57 else .27, if cover then .11 else .015
		end
	end
	local capW = 260
	if cover then
		local capEdge = if laidFor == "touch" then math.max(leftPad + 150, w - 0.66 * (Touch.span / unit) - pad) else w - pad
		capW = math.min(260, math.max(150, capEdge - leftPad))
		heard = math.clamp(talk, leftPad + capW / 2, math.max(leftPad + capW / 2, capEdge - capW / 2))
	end
	for i, c in captions do
		c.row.Size = UDim2.fromOffset(capW, 20)
		c.row.Position = if cover then UDim2.new(0, heard, 1, -112 - (i - 1) * 20) else UDim2.new(0, heard, 0.9, -i * 20)
	end
	radio.TextScaled, pockets.TextScaled = cover, cover
	radio.LineHeight = if cover then 1.18 else 1
	radio.TextSize = if cover then 15 else 19
	radio.Position, radio.Size = UDim2.new(0, talk, low, 0), UDim2.new(0, wide, 0, if cover then math.min(150, size.Y/unit*.2) else 110)
	last.Size = UDim2.new(if cover then 0.84 else 0.78, 0, 0, if cover then 160 else 120)
	after.Size = UDim2.new(if cover then 0.8 else 0.7, 0, 0, if cover then 80 else 60)
	local over_ = if cover then math.min(w - 2 * pad, 650, .84*w) else math.min(0.95 * w, math.max(0.66 * w, 430))
	hintBack.Size = UDim2.new(0, over_, 0, hintBack.Size.Y.Offset)
	hintBack.Position = UDim2.fromScale(0.5, top)
	fitHint()
	prompt.Position = UDim2.new(0.5, off, prompt.Position.Y.Scale, 0)
end

-- Everything's measured for a phone held sideways, about 390 points tall, then magnified to suit the screen it's on
-- Compact the surrounding HUD independently of the menu's touch targets.
local function sheetScale(sz: Vector2, height: number): number
	local room = if Settings.coverScreen then sz.Y*.92 else sz.Y
	local normal = math.clamp((math.min(sz.Y,sz.X*.75)/390)^.75,.85,2.1)
	return math.max(.1,math.min(normal,(room-12)/height,(sz.X-24)/500))/unit
end

local function fit()
	laidCover = Settings.coverScreen
	local sz = screen.AbsoluteSize
	local h = math.min(sz.Y, sz.X * 0.75) -- and a tall narrow window is measured across
	if Settings.coverScreen then
		local want = math.min((h / 390) ^ 0.75 * 0.64, sz.X / 680, sz.Y / 520)
		unit = math.clamp(want, 0.45, 1.15)
	else
		unit = math.clamp((h / 390) ^ 0.75, 0.85, 2.1)
	end
	for _, u in pages do
		if u.Parent then
			u.Scale = unit;
			(u.Parent :: Frame).Size = UDim2.fromScale(1 / unit, 1 / unit)
		end
	end
	if panel and panelHeight > 0 then
		panel.Position = UDim2.fromScale(0.5, if Settings.coverScreen then 0.54 else 0.5)
		local ps = panel:FindFirstChildOfClass("UIScale")
		if ps then
			ps.Scale = sheetScale(sz,panelHeight)
		end
	end
	column()
end

local function page(on: GuiBase2d): Frame
	local f = make("Frame", on, { Name = "Page", Size = UDim2.fromScale(1 / unit, 1 / unit), BackgroundTransparency = 1 })
	table.insert(pages, make("UIScale", f, { Scale = unit }))
	return f
end

-- These marks live on the camera viewport, outside the safe-area
-- margins of the buttons. The point of aim stays put on a notched phone.
local reticle: Frame
local strokes: {Frame} = {}
local function buildSight()
	reticle = make("Frame",root,{Name="Crosshair",Size=UDim2.fromOffset(0,0),BackgroundTransparency=1,Visible=false,ZIndex=3})
	for i=1,5 do
		local mark = make("Frame",reticle,{AnchorPoint=Vector2.new(.5,.5),BorderSizePixel=0,BackgroundColor3=INK})
		make("UIStroke",mark,{Thickness=1,Transparency=.24,Color=BLACK})
		strokes[i] = mark
	end
end

function Hud.sight(direction: Vector3?, spread: number)
	reticle.Visible = Settings.crosshair and direction ~= nil and not Hud.menu and not Hud.still and not Hud.aside
	if not reticle.Visible or not direction then return end
	local camera = workspace.CurrentCamera
	local view = camera.ViewportSize
	local center = camera:WorldToViewportPoint(camera.CFrame * (direction * 20))
	reticle.Position = UDim2.fromOffset(math.round(center.X),math.round(center.Y))
	local scale = math.clamp(view.Y/650,.85,1.6)
	local line = math.round(5*scale)
	local radius = math.round((7 + 7*spread)*scale)
	local width = math.max(1,math.round(scale))
	for i,mark in strokes do
		local x = if i == 1 then -1 elseif i == 2 then 1 else 0
		local y = if i == 3 then -1 elseif i == 4 then 1 else 0
		mark.Size = if i==5 then UDim2.fromOffset(width+1,width+1) elseif x==0 then UDim2.fromOffset(width,line) else UDim2.fromOffset(line,width)
		mark.Position = UDim2.fromOffset(x*radius,y*radius)
		mark.BackgroundTransparency = if i==5 then 0 else .1+.3*spread
	end
end

function Hud.start()
	local home = Players.LocalPlayer:WaitForChild("PlayerGui")
	screen = make("ScreenGui", home, { Name = "Hud", ResetOnSpawn = false, DisplayOrder = 3, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	over = make("ScreenGui", home, { Name = "Over", ResetOnSpawn = false, DisplayOrder = 20, ScreenInsets = Enum.ScreenInsets.None, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local wide = make("ScreenGui", home, { Name = "Edges", ResetOnSpawn = false, DisplayOrder = 1, ScreenInsets = Enum.ScreenInsets.None, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	gui = page(screen)
	root = make("Frame", wide, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true })
	buildSight()
	for _, s in { "L", "R", "T", "B" } do
		edges[s] = edge(s)
	end
	for i, at in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(1, 1), Vector2.new(0, 1) } do
		corners[i] = make("ImageLabel", root, { AnchorPoint = at, Position = UDim2.fromScale(at.X, at.Y), Rotation = (i - 1) * 90, BackgroundTransparency = 1, BorderSizePixel = 0, Image = RED, ImageTransparency = 1, Visible = false, ZIndex = 2 })
	end
	black = make("Frame", over, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(), BorderSizePixel = 0, BackgroundTransparency = 0 })
	local night = page(over)
	night.ZIndex = 2
	last = text(night, 25, TYPED, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.new(0.78, 0, 0, 120), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Bottom, TextColor3 = Color3.fromRGB(214, 206, 180), Visible = false })
	after = text(night, 16, ROAD, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.52, 14), Size = UDim2.new(0.7, 0, 0, 60), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = DIM, Visible = false })

	prompt = make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.7), Size = UDim2.fromOffset(260, 44), BackgroundTransparency = 1 })
	key = text(prompt, 18, ROAD, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0.5, -8, 0.5, 0), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = BLACK, BackgroundTransparency = 0.35 })
	make("UICorner", key, { CornerRadius = UDim.new(0, 5) })
	make("UIStroke", key, { Color = INK, Thickness = 1.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Transparency = 0.4 })
	verb = text(prompt, 20, ROAD, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.5, 2, 0.5, 0), Size = UDim2.fromOffset(200, 28), TextXAlignment = Enum.TextXAlignment.Left })
	key2 = text(prompt, 13, ROAD, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0.5, -8, 0.5, 38), Size = UDim2.fromOffset(30, 22), BackgroundColor3 = BLACK, BackgroundTransparency = 0.35, Text = "" })
	make("UICorner", key2, { CornerRadius = UDim.new(0, 4) })
	verb2 = text(prompt, 15, ROAD, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.5, 2, 0.5, 38), Size = UDim2.fromOffset(200, 22), TextXAlignment = Enum.TextXAlignment.Left, Text = "" })
	what = text(prompt, 13, ROAD, { AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0.5, 2, 0.5, 11), Size = UDim2.fromOffset(200, 18), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = DIM })
	barBack = make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.785), Size = UDim2.fromOffset(120, 3), BackgroundColor3 = BLACK, BackgroundTransparency = 0.4, BorderSizePixel = 0, Visible = false })
	bar = make("Frame", barBack, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = INK, BorderSizePixel = 0 })
	nameTag = text(gui, 15, ROAD, { AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(240, 20) })

	strip = make("Frame", gui, { Name = "Strip", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -3), Size = UDim2.fromOffset(150, 20), BackgroundTransparency = 1 })
	pen = Trace.new(strip, 30, INK, 1.4)

	chipRow = make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.fromOffset(480, 30), BackgroundTransparency = 1 })
	make("UIListLayout", chipRow, { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	for i = 1, 5 do
		local b = make("TextButton", chipRow, { Size = UDim2.fromOffset(78, 30), BackgroundColor3 = BLACK, BackgroundTransparency = 0.5, BorderSizePixel = 0, Text = "", AutoButtonColor = false, LayoutOrder = i })
		make("UICorner", b, { CornerRadius = UDim.new(0, 4) })
		local t = text(b, 14, ROAD, { Size = UDim2.new(1, -8, 1, -6), Position = UDim2.fromOffset(4, 1), TextScaled = true })
		make("UITextSizeConstraint", t, { MaxTextSize = 14, MinTextSize = 8 })
		local line = make("Frame", b, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 4, 1, -3), Size = UDim2.new(1, -8, 0, 2), BackgroundColor3 = DIM, BorderSizePixel = 0, BackgroundTransparency = 0.7 })
		local wear = make("Frame", line, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK, BorderSizePixel = 0 })
		b.Name = "ToolChip"..i
		local finger: InputObject? = nil
		local began, heldName = 0, ""
		local function inside(io: InputObject): boolean
			local at = Vector2.new(io.Position.X,io.Position.Y)-b.AbsolutePosition
			return at.X >= 0 and at.Y >= 0 and at.X <= b.AbsoluteSize.X and at.Y <= b.AbsoluteSize.Y
		end
		b.InputBegan:Connect(function(io: InputObject)
			if io.UserInputType ~= Enum.UserInputType.Touch or finger or Hud.menu then return end
			local slot = bag and bag.tools[shows(i)]
			if not slot or slot.name == "" then return end
			finger, began, heldName = io, os.clock(), slot.name
			task.delay(.75,function()
				if finger == io and inside(io) and not Hud.menu then
					Hud.note("Let go to drop "..Items.all[heldName].label..". Slide away to keep.",1.8)
				end
			end)
		end)
		UIS.InputEnded:Connect(function(io)
			if io ~= finger then return end
			finger = nil
			local slot = bag and bag.tools[shows(i)]
			if Hud.menu or not Body.alive or Body.fallen or not b.Visible or not slot or slot.name ~= heldName
				or io.UserInputState == Enum.UserInputState.Cancel or not inside(io) then return end
			if os.clock()-began >= .75 then
				Net.Act:FireServer("drop",shows(i),heldName)
			else
				(Hud.chosen :: BindableEvent):Fire(shows(i))
			end
		end)
		b.Activated:Connect(function(io)
			if io and io.UserInputType == Enum.UserInputType.Touch then return end
			(Hud.chosen :: BindableEvent):Fire(shows(i))
		end)
		-- what's in it, if it's that sort of thing: a mark for every one that'll go off, and fainter ones for those that won't
		-- (and if it's two of them, the one in your left hand's are at that end of it)
		local pips, twins = {}, {}
		for n = 1, 6 do
			pips[n] = make("Frame", b, { Position = UDim2.fromOffset(6 + (n - 1) * 7, 17), Size = UDim2.fromOffset(4, 6), BackgroundColor3 = INK, BorderSizePixel = 0, Visible = false })
			twins[n] = make("Frame", b, { Position = UDim2.fromOffset(6 + (n - 1) * 6, 17), Size = UDim2.fromOffset(4, 6), BackgroundColor3 = INK, BorderSizePixel = 0, Visible = false })
		end
		local left = text(b, 11, ROAD, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -5, 0, 14), Size = UDim2.fromOffset(26, 12), TextXAlignment = Enum.TextXAlignment.Right, Visible = false })
		chips[i] = { frame = b, text = t, wear = wear, line = line, pips = pips, shows = { 0, 0, 0, 0, 0, 0 }, twins = twins, others = { 0, 0, 0, 0, 0, 0 }, left = left, gun = false, two = false, wide = 78, holds = 6 }
	end
	-- the rest of them, if you've a belt or a pack for them
	flip = make("TextButton", chipRow, { Name = "ToolFlip", Size = UDim2.fromOffset(44, 30), BackgroundColor3 = BLACK, BackgroundTransparency = 0.4, BorderSizePixel = 0, Text = "", FontFace = ROAD, TextSize = 13, TextColor3 = INK, AutoButtonColor = false, LayoutOrder = 9, Visible = false })
	make("UICorner", flip, { CornerRadius = UDim.new(0, 4) })
	flip.Activated:Connect(function()
		if bag and not Hud.menu then
			Hud.page = if #places > 4 then 1 - Hud.page else 0
			Hud.bag(bag)
			chipUntil = math.max(chipUntil, clock + 4)
		end
	end)
	pockets = text(gui, 14, ROAD, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -58), Size = UDim2.new(0.9, 0, 0, 36), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Bottom })

	radio = text(gui, 19, TYPED, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.new(0.62, 0, 0, 60), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Bottom, TextColor3 = Color3.fromRGB(214, 206, 180) })
	hintBack = make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.085), Size = UDim2.new(0.66, 0, 0, 56), BackgroundColor3 = BLACK, BorderSizePixel = 0 })
	-- darkest behind the words, gone by the ends
	make("UIGradient", hintBack, { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.22, 0.25), NumberSequenceKeypoint.new(0.78, 0.25), NumberSequenceKeypoint.new(1, 1) }) })
	hint = text(hintBack, 18, ROAD, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(0.82, 0, 1, -8), TextWrapped = true })
	hintHead = text(hintBack, 26, CHALK, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 5), Size = UDim2.new(0.94, 0, 0, 30), TextColor3 = PAINT, TextScaled = true })
	make("UITextSizeConstraint", hint, { MaxTextSize = 16, MinTextSize = 8 })
	make("UITextSizeConstraint", radio, { MaxTextSize = 15, MinTextSize = 8 })
	make("UITextSizeConstraint", pockets, { MaxTextSize = 14, MinTextSize = 8 })
	make("UITextSizeConstraint", hintHead, { MaxTextSize = 26, MinTextSize = 14 })
	tally = text(gui, 22, CHALK, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 5), Size = UDim2.fromOffset(240, 26), TextColor3 = PAINT })
	note = text(gui, 16, ROAD, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.485), Size = UDim2.new(0.6, 0, 0, 40), TextWrapped = true })
	beacon = make("Frame", gui, { Name = "Beacon", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(150, 40), BackgroundTransparency = 1, Visible = false })
	beaconName = text(beacon, 17, CHALK, { Size = UDim2.new(1, 0, 0, 20), TextColor3 = PAINT, TextTruncate = Enum.TextTruncate.AtEnd })
	beaconTime = text(beacon, 16, ROAD, { Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 18), TextColor3 = Color3.fromRGB(232, 128, 84) })
	beaconArrow = text(beacon, 17, ROAD, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(20, 20), Text = "▲", TextColor3 = Color3.fromRGB(232, 128, 84) })

	for i = 1, 3 do
		local row = make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.9, -i * 20), Size = UDim2.fromOffset(260, 20), BackgroundTransparency = 1, Visible = false })
		local arrow = text(row, 14, ROAD, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 14, 0.5, 0), Size = UDim2.fromOffset(20, 20), Text = "▲" })
		local t = text(row, 15, ROAD, { Position = UDim2.fromOffset(30, 0), Size = UDim2.new(1, -30, 1, 0), TextXAlignment = Enum.TextXAlignment.Left })
		captions[i] = { row = row, arrow = arrow, text = t, at = nil, until_ = 0, live = false, said = "", alpha = 0 }
	end

	gear = make("TextButton", gui, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 8), Size = UDim2.fromOffset(40, 32), BackgroundTransparency = 1, Text = "≡", TextSize = 26, FontFace = ROAD, TextColor3 = INK, TextTransparency = 0.55 });
	(gear :: TextButton).Activated:Connect(function()
		Hud.settings(not Hud.menu)
	end);

	(Ear.heard :: BindableEvent).Event:Connect(Hud.caption)
	fit()
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
end

-- What everything's written on, for whatever else has something to put there: laid out for a phone, and sized to suit
function Hud.paper(): Frame
	return gui
end

-- and how much bigger than on a phone it all is
function Hud.tipVisible(): boolean
	return hintAlpha > .02 or clock < hintUntil
end

function Hud.unit(): number
	return unit
end

-- Sounds, for anyone who can't hear them. The arrow keeps pointing at where it came from as you turn.
function Hud.caption(said: string, at: any, vol: number)
	if not Settings.captions then
		return
	end
	local where: Vector3? = nil
	if typeof(at) == "Vector3" then
		where = at
	elseif typeof(at) == "Instance" and (at :: Instance):IsA("BasePart") then
		where = (at :: BasePart).Position
	end
	local slot = nil
	for _, c in captions do
		if c.live and c.said == said then
			slot = c
			break
		end
	end
	if not slot then
		local oldest = 1e9
		for _, c in captions do
			if not c.live then
				slot = c
				break
			elseif c.until_ < oldest then
				slot, oldest = c, c.until_
			end
		end
	end
	local s = slot :: any
	s.said, s.at, s.live, s.until_ = said, where, true, clock + 1.8 + math.min(1, vol)
	s.text.Text = said
end

function Hud.say(line: string, secs: number?)
	radioText, radioAt, radioUntil = line, clock, clock + (secs or 2 + #line * 0.055)
end

-- Something worth knowing, once. What matters this second goes ahead of what doesn't; `lost` is told if it went stale
-- waiting, so it can be said another time.
function Hud.hint(line: string, secs: number?, now: boolean?, lost: (() -> ())?)
	for _, h in hints do
		if h.text == line then
			return
		end
	end
	local h = { text = line, secs = secs or 6, at = clock, now = now or false, lost = lost, head = nil :: string? }
	if now then
		local i = 1
		while hints[i] and hints[i].now do
			i += 1
		end
		table.insert(hints, i, h)
		-- it cuts in, once there's been time to read what's there
		hintUntil = math.min(hintUntil, math.max(clock, hintFrom + (if hintHead.Text ~= "" then 5 else 2.6)))
	else
		table.insert(hints, h)
	end
end

-- The next thing to do, in chalk, and a line under it that says how. It goes ahead of the tips, takes the place of the
-- last thing there was to do, and if it won't wait, it doesn't.
function Hud.goal(head: string, line: string, secs: number, now: boolean?)
	for i = #hints, 1, -1 do
		if hints[i].head then
			table.remove(hints, i)
		end
	end
	local i = 1
	while hints[i] and hints[i].now do
		i += 1
	end
	table.insert(hints, i, { text = line, secs = secs, at = clock, now = now or false, lost = nil, head = head })
	if now or (hintHead.Text ~= "" and hintHead.Text ~= head) then
		hintUntil = math.min(hintUntil, clock)
	end
end

-- The same thing to do, but it's moved, or you have: whatever's up there says so
function Hud.reword(head: string, line: string)
	if hintHead.Text == head and hint.Text ~= line then
		hint.Text = line
	end
	for _, h in hints do
		if h.head == head then
			h.text = line
		end
	end
end

-- That's no longer what there is to do
function Hud.unsay()
	for i = #hints, 1, -1 do
		if hints[i].head then
			table.remove(hints, i)
		end
	end
	if hintHead.Text ~= "" then
		hintUntil = math.min(hintUntil, clock)
	end
end

-- You've died: whatever was waiting to be said was about somewhere else. What's worth knowing anyway can be said another time
function Hud.hush()
	for _, h in hints do
		if h.lost then
			h.lost()
		end
	end
	table.clear(hints)
	hintUntil = math.min(hintUntil, clock)
end

-- Where a friend's lying, for as long as they are: just over them, or at whichever edge of the screen is nearest to them
function Hud.beacon(at: Vector3?, who: string?, secs: number?)
	beaconAt = at
	if at then
		beaconName.Text = who or ""
		beaconTime.Text = string.format("DOWN  %d:%02d", (secs or 0) // 60, math.floor(secs or 0) % 60)
	end
end

local function point()
	beaconAlpha += ((if beaconAt and not Hud.menu then 1 else 0) - beaconAlpha) * 0.2
	beacon.Visible = beaconAlpha > 0.03
	for _, t in { beaconName, beaconTime, beaconArrow } do
		fade(t, beaconAlpha)
	end
	local spot = beaconAt
	if not spot then
		return
	end
	local w, h = screen.AbsoluteSize.X / unit, screen.AbsoluteSize.Y / unit
	local lo, hi = Vector2.new(82, 92), Vector2.new(w - 82, h - 104)
	local p = workspace.CurrentCamera:WorldToScreenPoint(spot)
	local at = (Vector2.new(p.X, p.Y) - screen.AbsolutePosition) / unit
	local d = Body.cf:PointToObjectSpace(spot)
	local turn = 180
	if d.Z > -0.5 or at.X < lo.X or at.X > hi.X or at.Y < lo.Y or at.Y > hi.Y then
		-- out along the way to them, as far as the edge
		local way = Vector2.new(d.X, -d.Y + math.max(0, d.Z) * 0.6)
		way = if way.Magnitude > 0.01 then way.Unit else Vector2.new(0, 1)
		local mid = (lo + hi) / 2
		local k = math.min((hi.X - lo.X) / 2 / math.max(math.abs(way.X), 1e-3), (hi.Y - lo.Y) / 2 / math.max(math.abs(way.Y), 1e-3))
		at = mid + way * k
		turn = math.deg(math.atan2(way.X, -way.Y))
	end
	if Input.device == "touch" and at.X > w - 0.78 * Touch.span / unit then
		at = Vector2.new(at.X, math.min(at.Y, h * 0.3)) -- clear of the buttons
	end
	if clock < radioUntil and at.Y > 0.66 * h - 96 and at.Y < 0.66 * h + 30 and math.abs(at.X - radio.Position.X.Offset) < radio.Size.X.Offset / 2 + 40 then
		at = Vector2.new(at.X, 0.66 * h - 96) -- and over what the radio's saying
	end
	beacon.Position = UDim2.fromOffset(at.X, at.Y)
	beaconArrow.Rotation = turn
	-- the arrow on whichever side of the words it's pointing out of
	local r = math.rad(turn)
	beaconArrow.Position = UDim2.fromOffset(75 + 72 * math.sin(r), 20 - 30 * math.cos(r))
end

-- Something being counted down, at the top of the screen for as long as it lasts
function Hud.tally(line: string)
	tally.Text = line
end

function Hud.stamp(line: string)
	Hud.note("MADE    "..line, 1.8)
	Ear.play("Stamp",nil,{vol=.55,dry=true})
	Motion.play(note,.24,function(t)
		local lift=if Settings.motion>0 then (1-t)^3 else 0
		note.Position=UDim2.new(.5,0,.485,-13*lift)
		note.Rotation=-5*lift
		note.TextColor3=PAINT:Lerp(INK,t)
	end)
end

function Hud.note(line: string, secs: number?)
	Hud.noted, Hud.said = Hud.noted + 1, line -- (for a sheet that's over the top of it)
	Motion.stop(note)
	note.Text = line
	noteUntil = clock + (secs or 2.4)
end

function Hud.hurt(from: Vector3)
	local d = Body.cf:PointToObjectSpace(from)
	local a = math.atan2(d.X, -d.Z)
	hurtSide.L = math.max(hurtSide.L, math.clamp(-math.sin(a) + 0.2, 0, 1))
	hurtSide.R = math.max(hurtSide.R, math.clamp(math.sin(a) + 0.2, 0, 1))
	hurtSide.T = math.max(hurtSide.T, math.clamp(math.cos(a), 0.15, 0.8))
	hurtSide.B = math.max(hurtSide.B, math.clamp(-math.cos(a) + 0.2, 0.1, 1))
	sore = 1
end

local POCKET = { "plank", "wood", "stone", "ore", "metal", "nails", "rags", "tape", "medbox", "cooked", "food", "meat", "water", "vinegar", "flare", "round38", "shell12", "round762", "arrows", "wire", "cord", "stick", "fibre", "moss", "plantbandage", "splint", "poultice", "wovenpack", "firejar", "nailbomb", "crackers", "bottle", "lampoil", "emptytin", "tripline", "pebbles", "weight", "saw", "knife", "cloth", "hide", "blunts", "mechanism" }
local SHORT: { [string]: string } = { plank = "PLANKS", wood = "WOOD", ore = "ORE", metal = "METAL", stone = "STONE", nails = "NAILS", rags = "BANDAGES", tape = "TAPE", medbox = "FIRST AID", cooked = "COOKED MEAT", food = "FOOD", meat = "RAW MEAT", water = "WATER", vinegar = "VINEGAR", flare = "FLARES", round38 = ".38 ROUNDS", shell12 = "SHELLS", round762 = "RIFLE AMMO", arrows = "ARROWS", wire = "WIRE", cord = "CORD", stick = "STICKS", fibre = "FIBRE", moss = "MOSS", plantbandage = "PLANT BANDAGE", splint = "SPLINT", poultice = "POULTICE", wovenpack = "WOVEN PACK", firejar = "JARS OF FIRE", nailbomb = "NAIL BOMBS", crackers = "CRACKERS", bottle = "BOTTLES", lampoil = "LAMP OIL", emptytin = "TINS", tripline = "LINES", pebbles = "PEBBLES", weight = "WEIGHTS", saw = "SAW BLADES", knife = "KNIVES", cloth = "CLOTH", hide = "HIDES", blunts = "BLUNT ARROWS", mechanism = "MECHANISMS" }

-- the marks under a gun's name. other: it's the one in your left hand
local function pip(c: Chip, other: boolean, holds: number, live: number, spent: number, jam: number)
	local pips, shows = if other then c.twins else c.pips, if other then c.others else c.shows
	if holds > #pips then
		-- more than there's room to count
		live = math.ceil(live * #pips / holds)
		holds = #pips
	end
	for n, p in pips do
		p.Visible = n <= holds
		shows[n] = if n <= live then 1 elseif n > holds - spent then 0.5 else 0.2
		p.BackgroundColor3 = if jam > 0 then RUST elseif n > holds - spent then DIM else INK
	end
	if not other and c.holds ~= holds then
		c.holds = holds
		spread(c)
	end
end
-- how many more there are to go in it; or in the one and in the other, if they don't take the same
local function more(c: Chip, right: number, left: number?)
	c.left.Text = if left then left .. " / " .. right else tostring(right)
	c.left.TextColor3 = if right == 0 and (left or 0) == 0 then DIM else INK
end

-- The one in your hand, or the two of them, as your hands know it
function Hud.rounds(right: any, left: any)
	local now, sets = "", {}
	local c = if bag then chips[(table.find(places, bag.hand) or 0) - Hud.page * 4] else nil
	for i, r in { right or false, left or false } do
		if r and c and c.gun then
			now ..= r.live .. "," .. r.spent .. "," .. r.jam .. "," .. r.pocket .. "," .. bag.hand .. ";"
			table.insert(sets, { i == 2, r } :: { any })
		end
	end
	if now ~= roundsAre then
		roundsAre = now
		for _, x in sets do
			local r = x[2]
			pip(c :: Chip, x[1], r.g.holds, r.live, r.spent, r.jam)
		end
		if #sets > 0 then
			more(c :: Chip, right.pocket, if left and left.g.ammo ~= right.g.ammo then left.pocket else nil)
		end
	end
end

function Hud.bag(b: any)
	local other = pagedFor ~= b.hand
	bag, pagedFor = b, b.hand
	places = Worn.places()
	if other then
		-- (whatever's in your hand is on the row you can see)
		Hud.page = if (table.find(places, b.hand) or 1) > 4 then 1 else 0
	end
	if #places <= 4 then
		Hud.page = 0
	end
	for i, c in chips do
		local t = b.tools[shows(i)]
		local has = t ~= nil and t.name ~= ""
		local mate = if has then t.mate else nil
		local wear = if mate then math.min(t.wear, mate.wear) elseif has then t.wear else 0
		c.text.Text = if has then Items.both(t.name, if mate then mate.name else nil) else ""
		c.wear.Size = UDim2.fromScale(math.clamp(wear, 0, 1), 1)
		c.wear.BackgroundColor3 = if has and wear < 0.3 then RUST else INK
		if c.two ~= (mate ~= nil) then
			c.two = mate ~= nil
			for _, p in c.twins do
				p.Visible = false
			end
		end
		local g = if has then Guns.all[t.name] else nil
		local isBow = has and Items.all[t.name].bow == true
		if c.gun ~= (g ~= nil) then
			c.gun = g ~= nil
			c.text.Size = UDim2.new(1, -8, if g then 0 else 1, if g then 15 else -6)
			c.left.Visible = c.gun or isBow
			for _, p in c.pips do
				p.Visible = c.gun
			end
		end
		if not g then
			c.text.Size = UDim2.new(1,-8,if isBow then 0 else 1,if isBow then 15 else -6)
		end
		if isBow then
			local bundle = Quiver.pick(b.counts)
			local n = b.counts[bundle] or 0
			c.left.Visible = true
			c.left.Text = tostring(n)
			c.left.TextColor3 = if n==0 then DIM elseif bundle=="blunts" then PAINT else INK
		elseif not c.gun then
			c.left.Visible = false
		end
		if g and shows(i) ~= b.hand then
			local live, spent, jam = Guns.read(t.load)
			pip(c, false, g.holds, live, spent, jam)
			local h = if mate then Guns.all[mate.name] else nil
			if h then
				local l, s, j = Guns.read(mate.load)
				pip(c, true, h.holds, l, s, j)
			end
			more(c, b.counts[if g.power then Quiver.pick(b.counts) else g.ammo] or 0, if h and h.ammo ~= g.ammo then b.counts[h.ammo] or 0 else nil)
		end
	end
	roundsAre = ""
	local out = {}
	for _, k in POCKET do
		local n = b.counts[k] or 0
		if n > 0 then
			table.insert(out, SHORT[k] .. " " .. n)
		end
	end
	pockets.Text = table.concat(out, "    ")
	chipUntil = math.max(chipUntil, clock + 3.2)
	column()
end
function Hud.showBag(secs: number)
	chipUntil = math.max(chipUntil, clock + secs)
end

-- Said on the black, over everything: one line to read, and a smaller one under it
function Hud.epitaph(line: string, under: string, secs: number)
	last.Text, after.Text = line, under
	lastAt, lastUntil = clock, clock + secs
end

function Hud.fade(to: number, secs: number)
	blackTo, blackRate = to, 1 / math.max(secs, 0.01)
end

local function keyName(): string
	return if Input.device == "pad" then "X" else "E"
end

function Hud.step(dt: number, view: { choice: any, progress: number, active: boolean, also: { button: string, verb: string }? })
	Motion.step(dt)
	clock += dt
	if laidCover ~= Settings.coverScreen then
		Touch.refresh()
		fit()
	elseif laidFor ~= Input.device or laidBy ~= Hud.aside then
		column()
	end
	-- the thing in front of you
	local c = view.choice
	local touch = Input.device == "touch"
	local show = c ~= nil and not Hud.menu
	promptAlpha += ((if show and not touch then 1 else 0) - promptAlpha) * math.min(1, dt * 14)
	if c then
		local k = c.button or keyName()
		key.Text = k
		key.Size = UDim2.fromOffset(math.max(28, #k * 10 + 12), 28)
		verb.Text = c.verb
		what.Text = if c.label ~= "" and not touch then c.label else ""
	end
	local second = if c and show and not touch then view.also else nil
	if second then
		key2.Text, verb2.Text = second.button, second.verb
		key2.Size = UDim2.fromOffset(math.max(30, #second.button * 8 + 10), 22)
	end
	secondAlpha += ((if second then 1 else 0) - secondAlpha) * math.min(1, dt * 14)
	key2.BackgroundTransparency = 1 - 0.65 * secondAlpha
	fade(key2, secondAlpha)
	fade(verb2, secondAlpha * 0.9)
	prompt.Visible = promptAlpha > 0.03
	local under = c ~= nil and c.under == true
	if c and under ~= beneath then
		beneath = under
		prompt.Position = UDim2.new(0.5, off, if under then 0.88 else 0.7, 0)
	end
	key.BackgroundTransparency = 1 - 0.65 * promptAlpha
	fade(key, promptAlpha)
	fade(verb, promptAlpha)
	fade(what, promptAlpha * 0.9);
	(key:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency = 1 - 0.6 * promptAlpha
	local named = false
	if c and touch and not Hud.menu and c.label ~= "" and not c.low then
		local cam = workspace.CurrentCamera
		local p, on = cam:WorldToScreenPoint(c.at)
		if on then
			named = true
			-- over the thing itself, but never on top of the radio
			local low = cam.ViewportSize.Y * (if clock < radioUntil then 0.5 else 0.62)
			local mx = math.min(130, cam.ViewportSize.X * 0.4)
			local at = Vector2.new(math.clamp(p.X, mx, cam.ViewportSize.X - mx), math.clamp(p.Y, 60, low)) - screen.AbsolutePosition
			nameTag.Position = UDim2.fromOffset(at.X / unit, at.Y / unit - 14)
			nameTag.Text = c.label
			nameTag.Size = UDim2.fromOffset(240, if string.find(c.label, "\n", 1, true) then 38 else 20)
		end
	end
	fade(nameTag, if named then 0.9 else 0)
	barBack.Visible = view.active and view.progress > 0.01 and view.progress < 1
	bar.Size = UDim2.fromScale(view.progress, 1)

	-- tools
	local wantChips = if showing == "Chest" or showing == "Pack" then 0 elseif clock < chipUntil or Hud.menu then 1 else (if touch then 0.42 else 0)
	chipAlpha += (wantChips - chipAlpha) * math.min(1, dt * 7)
	chipRow.Visible = chipAlpha > 0.03
	flip.Visible = #places > 4
	flip.Text = if Hud.page == 0 then "MORE" else "1-4"
	flip.BackgroundTransparency, flip.TextTransparency = 1 - chipAlpha * 0.6, 1 - chipAlpha
	for i, x in chips do
		local slot = shows(i)
		local mine = bag and bag.hand == slot
		local has = bag and bag.tools[slot] and bag.tools[slot].name ~= ""
		x.frame.Visible = has or false
		x.frame.BackgroundTransparency = 1 - chipAlpha * (if mine then 0.62 else 0.36)
		x.text.TextTransparency = 1 - chipAlpha * (if mine then 1 else 0.62)
		x.text.TextStrokeTransparency = 1
		x.line.BackgroundTransparency = 1 - 0.3 * chipAlpha
		x.wear.BackgroundTransparency = 1 - chipAlpha * (if mine then 0.95 else 0.5)
		if x.gun then
			for n, p in x.pips do
				p.BackgroundTransparency = 1 - chipAlpha * x.shows[n] * (if mine then 0.95 else 0.55)
				x.twins[n].BackgroundTransparency = 1 - chipAlpha * x.others[n] * (if mine then 0.95 else 0.55)
			end
			x.left.TextTransparency = 1 - chipAlpha * (if mine then 0.8 else 0.5)
		end
	end
	pockets.Position = UDim2.new(0, middle, 1, -58)
	fade(pockets, if clock < chipUntil and not Hud.menu then chipAlpha * 0.9 else 0)

	-- the radio, typed as it's spoken
	if clock < radioUntil + 0.7 then
		radio.Text = radioText
		radio.MaxVisibleGraphemes = math.floor((clock - radioAt) * 26)
		fade(radio, if clock > radioUntil then 1 - (clock - radioUntil) / 0.7 else 1)
	else
		fade(radio, 0)
	end
	-- (nobody reads with their eyes shut: what's on the screen has been read by then, and the rest can wait)
	if Hud.still then
		hintUntil = math.min(hintUntil, clock)
		for _, h in hints do
			h.at += dt
		end
	end
	-- hints wait their turn, but not for ever
	if Hud.busy and hintWaits then
		hintUntil = math.min(hintUntil, clock)
	end
	local first = hints[1]
	-- (nobody can read two things at once)
	Hud.pressing = first ~= nil and first.now
	if Hud.reading then
		hintUntil = math.min(hintUntil, clock)
	end
	if clock > hintUntil and not Hud.reading and hintAlpha < 0.05 and not Hud.still and not (Hud.busy and first and not first.now and not first.head) then
		local h = table.remove(hints, 1)
		while h and h.lost and clock - h.at > STALE do
			h.lost()
			h = table.remove(hints, 1)
		end
		if h then
			hint.Text, hintHead.Text = h.text, h.head or ""
			hintFrom, hintUntil = clock, clock + h.secs
			hintWaits = not h.now and not h.head
			fitHint()
		end
	end
	hintAlpha += ((if clock < hintUntil and not Hud.menu then 1 else 0) - hintAlpha) * math.min(1, dt * 5)
	fade(hint, hintAlpha)
	fade(hintHead, if hintHead.Text ~= "" then hintAlpha else 0)
	fade(tally, if tally.Text ~= "" and not Hud.menu then 0.9 else 0)
	hintBack.BackgroundTransparency = 1 - 0.62 * hintAlpha
	hintBack.Visible = hintAlpha > 0.02
	noteAlpha += ((if clock < noteUntil then 1 else 0) - noteAlpha) * math.min(1, dt * 9)
	fade(note, noteAlpha)
	if beaconAt or beaconAlpha > 0.03 then
		point()
	end

	-- what was heard
	for i, s in captions do
		s.alpha += ((if s.live and clock < s.until_ then 1 else 0) - s.alpha) * math.min(1, dt * 8)
		if s.live and clock > s.until_ + 0.5 then
			s.live = false
		end
		s.row.Visible = s.alpha > 0.03
		if s.row.Visible then
			fade(s.text, s.alpha * 0.85)
			if s.at then
				local d = Body.cf:PointToObjectSpace(s.at)
				s.arrow.Rotation = math.deg(math.atan2(d.X, -d.Z))
				fade(s.arrow, s.alpha * 0.9)
			else
				fade(s.arrow, 0)
			end
			if Settings.coverScreen then
				s.row.Position = UDim2.new(s.row.Position.X.Scale, s.row.Position.X.Offset, 1, -112 - (i - 1) * 20)
			else
				s.row.Position = UDim2.new(s.row.Position.X.Scale, s.row.Position.X.Offset, if touch then 0.93 else 0.9, -34 - i * 19)
			end
		end
	end

	-- what the county hears of you
	penLoud = math.max(penLoud, math.clamp((Body.loudness() - 26) / 58, 0, 1))
	penIn += dt
	if penIn > 0.055 then
		penIn = 0
		pen:record(penLoud, 20)
		penShown = math.max(penLoud, penShown - 0.028)
		penLoud = 0
		strip.Visible = Settings.captions and not Hud.menu
		if strip.Visible then
			pen:draw(unit, 1.6, 1, 1 - math.clamp(0.16 + penShown * 1.5, 0, 0.92), INK:Lerp(RUST, math.clamp(penShown * 1.8 - 0.75, 0, 1)))
		end
	end

	-- the edges of sight: closing in when you're failing, dark red where the blow came from
	local low = math.clamp((45 - Body.hp) / 45, 0, 1)
	local base = 0.16 + 0.2 * low + 0.25 * math.max(0, Body.effort - 0.7) + 0.5 * Body.dying + 0.4 * Body.leaning + 0.3 * Body.daze + (if Body.held then 0.12 else 0)
	for k, f in edges do
		hurtSide[k] = math.max(0, hurtSide[k] - dt * 0.9)
		local h = hurtSide[k]
		f.BackgroundColor3 = Color3.new(0.02, 0.02, 0.022):Lerp(Color3.fromRGB(70, 6, 8), math.clamp(h * 1.6 + low, 0, 1))
		f.BackgroundTransparency = 1 - math.clamp(base + h * 0.6, 0, 0.94)
	end
	-- and how hurt you are: it grows in from the corners, and beats once there's a lot of it
	local want = math.clamp(1 - Body.hp / 100, 0, 1)
	sore = math.max(0, sore - dt * 1.4)
	red += (want - red) * math.min(1, dt * (if want > red then 7 else 1.1))
	local much = math.min(1, red + 0.16 * sore * sore * math.min(1, want * 6))
	local ebb = low * math.min(1, Breath.beat * 1.8)
	local seen = math.min(1, 0.3 + 0.75 * much) * math.min(1, much / 0.08) * (1 - 0.18 * ebb)
	local across = math.min(root.AbsoluteSize.Y, root.AbsoluteSize.X * 0.62) * (0.42 + 0.8 * much ^ 0.8 - 0.07 * ebb)
	for _, c in corners do
		c.Visible = seen > 0.02
		if c.Visible then
			c.Size = UDim2.fromOffset(across, across)
			c.ImageTransparency = 1 - seen
			c.ImageColor3 = Color3.fromRGB(118, 10, 12):Lerp(Color3.fromRGB(150, 5, 9), much)
		end
	end
	black.BackgroundTransparency += math.clamp((1 - blackTo) - black.BackgroundTransparency, -dt * blackRate, dt * blackRate)
	black.Visible = black.BackgroundTransparency < 0.995
	local left = math.clamp((lastUntil - clock) / 0.5, 0, 1)
	last.MaxVisibleGraphemes = math.floor((clock - lastAt) * 34)
	fade(last, left)
	fade(after, left * math.clamp(clock - lastAt - #last.Text / 34, 0, 1))
end

-- Panels --------------------------------------------------------------------------------------------------------------

local function shade(c: Color3, k: number): Color3
	return Color3.new(math.clamp(c.R * k, 0, 1), math.clamp(c.G * k, 0, 1), math.clamp(c.B * k, 0, 1))
end

local function button(parent: Instance, label: string, set: { [string]: any }): TextButton
	local b = make("TextButton", parent, { BackgroundColor3 = Color3.fromRGB(30, 32, 32), BorderSizePixel = 0, Text = label, FontFace = ROAD, TextColor3 = INK, TextSize = 18, AutoButtonColor = true })
	make("UICorner", b, { CornerRadius = UDim.new(0, 4) })
	for k, v in set do
		b[k] = v
	end
	Motion.button(b)
	return b
end

local function slider(parent: Instance, get: () -> number, put: (number) -> (), set: { [string]: any }): Frame
	-- 0..1, by tap or drag, or left and right with a controller
	local f = make("TextButton", parent, { Text = "", BackgroundTransparency = 1, AutoButtonColor = false })
	for k, v in set do
		f[k] = v
	end
	local groove = make("Frame", f, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = Color3.fromRGB(58, 60, 58), BorderSizePixel = 0, ZIndex = f.ZIndex })
	local fill = make("Frame", groove, { Size = UDim2.fromScale(get(), 1), BackgroundColor3 = PAINT, BorderSizePixel = 0, ZIndex = f.ZIndex })
	local knob = make("Frame", f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(get(), 0.5), Size = UDim2.fromOffset(12, 22), BackgroundColor3 = PAINT, BorderSizePixel = 0, ZIndex = f.ZIndex + 1 })
	make("UICorner", knob, { CornerRadius = UDim.new(0, 3) })
	local function show(v: number)
		put(v)
		fill.Size = UDim2.fromScale(v, 1)
		knob.Position = UDim2.fromScale(v, 0.5)
	end
	local held: InputObject? = nil
	local function at(x: number)
		show(math.clamp((x - f.AbsolutePosition.X) / math.max(1, f.AbsoluteSize.X), 0, 1))
	end
	f.InputBegan:Connect(function(io)
		local t = io.UserInputType
		if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 then
			held = io
			at(io.Position.X)
		elseif io.KeyCode == Enum.KeyCode.DPadLeft or io.KeyCode == Enum.KeyCode.DPadRight then
			show(math.clamp(get() + (if io.KeyCode == Enum.KeyCode.DPadRight then 0.1 else -0.1), 0, 1))
		end
	end)
	local moved = UIS.InputChanged:Connect(function(io)
		if held and (io == held or io.UserInputType == Enum.UserInputType.MouseMovement) then
			at(io.Position.X)
		end
	end)
	local ended = UIS.InputEnded:Connect(function(io)
		if io == held or io.UserInputType == Enum.UserInputType.MouseButton1 then
			held = nil
		end
	end)
	f.Destroying:Connect(function()
		moved:Disconnect()
		ended:Disconnect()
	end)
	return f
end


-- Puts away whatever's up; or only if it's this one
function Hud.shut(only: string?)
	if not panel or (only and only ~= showing) then
		return
	end
	pcall(function()
		game:GetService("GuiService").SelectedObject = nil
	end);
	(panel :: Frame):Destroy()
	panel = nil
	Hud.menu, Input.free, Input.enabled = false, false, true;
	(Hud.closed :: BindableEvent):Fire(showing)
	showing = ""
end

-- Something to read or to choose from, in the middle of the screen, and the way out of it
local function sheet(name: string, label: string, height: number): (Frame, TextButton)
	Hud.shut()
	Hud.menu, Input.free, Input.enabled = true, true, false
	showing = name
	panelHeight = height
	local p = make("Frame", gui, { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, if Settings.coverScreen then 0.54 else 0.5), Size = UDim2.fromOffset(500, height), BackgroundColor3 = BLACK, BackgroundTransparency = 0.08, BorderSizePixel = 0, ZIndex = 5 })
	panel = p
	make("UICorner", p, { CornerRadius = UDim.new(0, 6) })
	make("UIScale", p, { Scale = sheetScale(screen.AbsoluteSize,height) })
	text(p, 24, ROAD, { Position = UDim2.fromOffset(24, 14), Size = UDim2.fromOffset(300, 30), Text = label, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = PAINT })
	local close = button(p, "BACK", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 12), Size = UDim2.fromOffset(110, 34), TextSize = 18, BackgroundColor3 = SIGN, TextColor3 = PAINT })
	close.Activated:Connect(function()
		Hud.shut(name)
	end)
	return p, close
end

local public = false
local function invite()
	local ok, allowed = pcall(function()
		local social = game:GetService("SocialService")
		if not social:CanSendGameInviteAsync(Players.LocalPlayer) then return false end
		social:PromptGameInvite(Players.LocalPlayer)
		return true
	end)
	if not ok or not allowed then Hud.note("Invites aren't available right now.",3) end
end

function Hud.settings(open: boolean)
	if not open then
		Hud.shut()
		return
	end
	local p, close = sheet("Settings", "Settings", (if Hud.more then 497 else 461) + (if public then 44 else 0))
	local y = 58
	local function row(label: string): number
		local l = text(p, 17, ROAD, { Position = UDim2.fromOffset(24, y + 2), Size = UDim2.fromOffset(224, 24), Text = label, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = true })
		make("UITextSizeConstraint", l, { MaxTextSize = 17, MinTextSize = 9 })
		y += 33
		return y - 33
	end
	local function slide(label: string, get: () -> number, put: (number) -> ())
		local at = row(label)
		slider(p, get, put, { Position = UDim2.fromOffset(256, at), Size = UDim2.fromOffset(220, 28) })
	end
	local function choice(label: string, names: { string }, get: () -> number, put: (number) -> ())
		local at = row(label)
		local b = button(p, names[get()], { Position = UDim2.fromOffset(256, at + 1), Size = UDim2.fromOffset(220, 26), TextSize = 16 })
		b.Activated:Connect(function()
			local i = get() % #names + 1
			put(i)
			b.Text = names[i]
		end)
	end
	local S = Settings
	slide("Brightness", function()
		return (S.bright + 1) / 2
	end, function(v)
		S.bright = v * 2 - 1
	end)
	slide("Look speed", function()
		return (S.look - 0.3) / 1.9
	end, function(v)
		S.look = 0.3 + v * 1.9
	end)
	slide("Camera movement", function()
		return S.motion
	end, function(v)
		S.motion = v
	end)
	choice("Crosshair", {"On","Off"}, function()
		return if S.crosshair then 1 else 2
	end, function(i)
		S.crosshair = i == 1
	end)
	choice("Aim assist", {"On","Off"}, function()
		return if S.aimAssist then 1 else 2
	end, function(i)
		S.aimAssist = i == 1
	end)
	local function strengthLabel()
		return "Assist strength   " .. math.round(S.aimStrength*100) .. "%"
	end
	local label = text(p,17,ROAD,{Position=UDim2.fromOffset(24,y+2),Size=UDim2.fromOffset(224,24),
		Text=strengthLabel(),TextScaled=true,TextXAlignment=Enum.TextXAlignment.Left})
	make("UITextSizeConstraint",label,{MaxTextSize=17,MinTextSize=9})
	slider(p,function() return S.aimStrength end,function(v)
		S.aimStrength = v
		label.Text = strengthLabel()
	end,{Name="AssistStrength",Position=UDim2.fromOffset(256,y),Size=UDim2.fromOffset(220,28)})
	y += 33
	choice("Blood", { "Full", "Less", "Off" }, function()
		return if S.blood >= 1 then 1 elseif S.blood > 0 then 2 else 3
	end, function(i)
		S.blood = if i == 1 then 1 elseif i == 2 then 0.5 else 0
	end)
	choice("Show sounds as words", { "On", "Off" }, function()
		return if S.captions then 1 else 2
	end, function(i)
		S.captions = i == 1
	end)
	choice("Vibration", { "On", "Off" }, function()
		return if S.haptics then 1 else 2
	end, function(i)
		S.haptics = i == 1
	end)
	choice("Look up and down", { "Normal", "Inverted" }, function()
		return if S.lookY < 0 then 2 else 1
	end, function(i)
		S.lookY = if i == 2 then -1 else 1
	end)
	make("Frame", p, { Position = UDim2.fromOffset(24, y + 2), Size = UDim2.fromOffset(452, 1), BackgroundColor3 = DIM, BackgroundTransparency = 0.72, BorderSizePixel = 0 })
	text(p, 13, ROAD, { Position = UDim2.fromOffset(24, y + 8), Size = UDim2.fromOffset(220, 16), Text = "MISC", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = DIM })
	y += 26
	choice("Cover screen (948×1048)", { "Off", "On" }, function()
		return if S.coverScreen then 2 else 1
	end, function(i)
		S.coverScreen = i == 2
		Touch.refresh()
		fit()
	end)
	if public then
		button(p,"INVITE FRIENDS",{Position=UDim2.fromOffset(24,y+2),Size=UDim2.fromOffset(452,38),TextSize=18,BackgroundColor3=SIGN,TextColor3=PAINT}).Activated:Connect(invite)
		y += 44
	end
	if Hud.more then
		button(p, "TEST PANEL", { Position = UDim2.fromOffset(24, y + 3), Size = UDim2.fromOffset(452, 28), TextSize = 16, BackgroundColor3 = SIGN, TextColor3 = PAINT }).Activated:Connect(function()
			Hud.shut()
			if Hud.more then
				Hud.more()
			end
		end)
	end
	if Input.device == "pad" then
		game:GetService("GuiService").SelectedObject = close
	end
end

-- The way in -------------------------------------------------------------------------------------------------------------
-- The county board, close to, the same one that stands beside the road; and a line under it that hears your thumb.

local title: Frame?, stage: Frame
local line: Trace.Trace
local loaded, drawn, lift = 0, 0, 0
local lifting = false
local running: { RBXScriptConnection } = {}

local function countyBoard(on: Frame): Frame
	local b = make("Frame", on, { Name = "Board", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(500, 204), Rotation = -2, BackgroundTransparency = 1, ZIndex = 2 })
	make("UIScale", b, { Scale = 1 })
	for x = -1, 1, 2 do
		make("Frame", b, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5 + x * 0.36, 0, 0.1, 0), Size = UDim2.fromOffset(20, 460), BackgroundColor3 = Color3.fromRGB(22, 21, 19), BorderSizePixel = 0, ZIndex = 1 })
	end
	-- three planks, none of them cut quite the same, lit from the road
	for i, o in { { 0, 0, 1 }, { 4, -7, 0.86 }, { -3, 5, 0.95 } } do
		local plank = make("Frame", b, { Position = UDim2.new(0, o[1], (i - 1) / 3, 1), Size = UDim2.new(1, o[2], 1 / 3, -2), BackgroundColor3 = shade(SIGN, 1.25 * o[3]), BorderSizePixel = 0, ZIndex = 2 })
		make("UICorner", plank, { CornerRadius = UDim.new(0, 2) })
		make("UIGradient", plank, { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(0.42, 0.42, 0.42)), ColorSequenceKeypoint.new(0.45, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(1, Color3.new(0.3, 0.3, 0.3)) }) })
	end
	text(b, 52, CARVED, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.05), Size = UDim2.fromScale(0.94, 0.36), Text = "MARROW COUNTY", TextColor3 = PAINT, TextScaled = true, TextStrokeTransparency = 1, ZIndex = 3 })
	text(b, 15, CARVED, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.8, 0.12), Text = "EST. 1871   ·   POP. 4,212", TextColor3 = shade(PAINT, 0.8), TextStrokeTransparency = 1, ZIndex = 3 })
	text(b, 60, CHALK, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.52, 0.53), Size = UDim2.fromScale(0.8, 0.46), Rotation = -4, Text = "IT LISTENS", TextColor3 = Color3.fromRGB(222, 218, 204), TextTransparency = 0.08, TextStrokeTransparency = 1, ZIndex = 4 })
	return b
end

function Hud.loading()
	local t = make("Frame", over, { Name = "Title", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(6, 7, 8), BorderSizePixel = 0, ZIndex = 3, Active = true })
	title = t
	stage = page(t)
	board = countyBoard(stage)
	column()
	local home = make("Frame", stage, { Name = "Line", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.88), Size = UDim2.new(1, 0, 0, 60), BackgroundTransparency = 1, ZIndex = 3 })
	line = Trace.new(home, 96, PAINT, 1.6)
	table.insert(running, UIS.InputBegan:Connect(function(io)
		local k = io.UserInputType
		if k == Enum.UserInputType.Touch or k == Enum.UserInputType.MouseButton1 then
			line:poke(math.clamp((io.Position.X - over.AbsolutePosition.X) / math.max(1, over.AbsoluteSize.X), 0, 1), 26)
		elseif k == Enum.UserInputType.Keyboard or k == Enum.UserInputType.Gamepad1 then
			line:poke(0.5, 18)
		end
	end))
	table.insert(running, game:GetService("RunService").PreRender:Connect(function(dt)
		drawn += math.min(loaded - drawn, dt * math.max(0.12, (loaded - drawn) * 3))
		line:ring(math.min(dt, 0.1), 0.8 + 1.6 * drawn)
		line:draw(unit, 1.6, drawn, 0.3)
		if lifting and lift < 1 then
			lift = math.min(1, lift + dt * 1.5)
			local k = lift * lift * (3 - 2 * lift)
			if board then
				board.Position = UDim2.fromScale(0.5, 0.42 - 2.3 * k)
			end
		end
	end))
	game:GetService("ReplicatedFirst"):RemoveDefaultLoadingScreen()
end

function Hud.progress(k: number)
	loaded = math.clamp(k, loaded, 1)
end

-- Three doors in the dark, and how much of them you can see
local function doors(on: Frame): () -> ()
	local all = {}
	for i, k in { 0.028, 0.062, 0.14 } do
		local d = make("Frame", on, { Position = UDim2.fromOffset((i - 1) * 104, 6), Size = UDim2.fromOffset(84, 178), BorderSizePixel = 0, ZIndex = 4 })
		local insets = {}
		for _, r in { { 0.12, 0.06, 0.34, 0.36 }, { 0.54, 0.06, 0.34, 0.36 }, { 0.12, 0.5, 0.34, 0.42 }, { 0.54, 0.5, 0.34, 0.42 } } do
			table.insert(insets, make("Frame", d, { Position = UDim2.fromScale(r[1], r[2]), Size = UDim2.fromScale(r[3], r[4]), BorderSizePixel = 0, ZIndex = 5 }))
		end
		make("Frame", d, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.94, 0.47), Size = UDim2.fromOffset(5, 5), BackgroundColor3 = Color3.fromRGB(6, 7, 8), BorderSizePixel = 0, ZIndex = 6 })
		table.insert(all, { door = d, insets = insets, k = k })
	end
	return function()
		for _, x in all do
			local v = math.clamp(x.k * 2 ^ (Settings.bright * 1.2), 0, 1)
			x.door.BackgroundColor3 = Color3.new(v, v, v * 0.94)
			for _, f in x.insets do
				f.BackgroundColor3 = Color3.new(v * 0.8, v * 0.8, v * 0.76)
			end
		end
	end
end

-- Two halves side by side; or, on a screen that's too narrow for that, one on top of the other. wide and high: how big the
-- first half is; k: how much of its size it keeps when it's on top
local function sill(name: string, wide: number, high: number, k: number): (Frame, Frame, Frame)
	local w, h = over.AbsoluteSize.X / unit, over.AbsoluteSize.Y / unit
	local stacked = w < 620
	local down = high * k + 12
	local size = if stacked then Vector2.new(368, down + 250) else Vector2.new(720, 250)
	local p = make("Frame", stage, { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, if stacked then 0.45 else 0.42), Size = UDim2.fromOffset(size.X, size.Y), BackgroundTransparency = 1, ZIndex = 4 })
	make("UIScale", p, { Scale = math.min(1, (w - 50) / size.X, (h * 0.86 - 20) / size.Y) })
	local first = make("Frame", p, { Position = UDim2.fromOffset(if stacked then (368 - wide * k) / 2 else 0, 0), Size = UDim2.fromOffset(wide, high), BackgroundTransparency = 1, ZIndex = 4 })
	if stacked then
		make("UIScale", first, { Scale = k })
	end
	local second = make("Frame", p, { Position = if stacked then UDim2.fromOffset(0, down) else UDim2.fromOffset(352, 0), Size = UDim2.fromOffset(368, 250), BackgroundTransparency = 1, ZIndex = 4 })
	return p, first, second
end

-- the way in, whichever page it's on
local function goIn(on: Frame, label: string, y: number, h: number): TextButton
	local start = button(on, label, { Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(368, h), TextSize = 26, ZIndex = 4, BackgroundColor3 = shade(SIGN, 1.2), TextColor3 = PAINT })
	make("UIStroke", start, { Color = PAINT, Thickness = 1.5, Transparency = 0.35, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	if UIS.GamepadEnabled then
		pcall(function()
			game:GetService("GuiService").SelectedObject = start
		end)
	end
	return start
end

local tripError: string? = nil
function Hud.tripFailed(reason: string)
	tripError = reason
end

local function chooseMode()
	local p,left,right = sill("Road",320,126,.8)
	text(left,48,CHALK,{Size=UDim2.fromOffset(320,68),Text="MARROW",TextColor3=PAINT,ZIndex=4})
	text(left,19,TYPED,{Position=UDim2.fromOffset(0,76),Size=UDim2.fromOffset(320,50),Text="Same county. Same save.",TextWrapped=true,ZIndex=4})
	local coop = goIn(right,"CO-OP",108,70)
	local solo = goIn(right,"SOLO",4,70)
	local detail = text(right,17,ROAD,{Position=UDim2.fromOffset(0,184),Size=UDim2.fromOffset(368,54),Text="2 to 4 players",TextWrapped=true,ZIndex=4})
	local sub = text(right,16,ROAD,{Position=UDim2.fromOffset(0,76),Size=UDim2.fromOffset(368,26),Text="Your own private server",TextColor3=DIM,ZIndex=4})
	local done, waiting, started = false,false,0
	coop.Activated:Connect(function()
		if not waiting then done = true end
	end)
	solo.Activated:Connect(function()
		if waiting or done then return end
		waiting, started, tripError = true, os.clock(), nil
		solo.Text, coop.Visible, sub.Visible, detail.Text = "LEAVING…",false,false,"Finding a quiet road."
		Net.Report:FireServer("solo")
	end)
	while not done do
		task.wait()
		if waiting and (tripError or os.clock()-started >= 22) then
			waiting = false
			solo.Text, coop.Text, coop.Visible = "TRY AGAIN","PLAY HERE",true
			detail.Text = tripError or "The trip timed out. Try again or play here."
		end
	end
	public = true
	p:Destroy()
end

local function inviteButton(right: Frame, y: number)
	if public then
		button(right,"INVITE FRIENDS",{Position=UDim2.fromOffset(0,y),Size=UDim2.fromOffset(368,42),TextSize=19,ZIndex=4,TextColor3=PAINT}).Activated:Connect(invite)
	end
end

-- Somebody who's been here before: what day it is, what's theirs, and straight back in. False if they'd rather start over
local function welcome(page: any): boolean
	local go = Instance.new("BindableEvent")
	local p, left, right = sill("Welcome", 330, 112 + 24 * math.max(#page.kept, 2), 1)
	local function words(on: Frame, size: number, font: Font, x: number, y: number, w: number, h: number, said: string, color: Color3): TextLabel
		return text(on, size, font, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Text = said, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = color, ZIndex = 4 })
	end
	words(left, 60, CHALK, 0, 0, 330, 64, "DAY " .. page.day, PAINT)
	words(left, 20, TYPED, 4, 68, 320, 24, Day.written(page.hour), INK)
	if #page.kept > 0 then
		words(left, 14, ROAD, 4, 112, 320, 18, "HOUSES YOU'VE KEPT", DIM)
		for i, name in page.kept do
			words(left, 18, ROAD, 4, 110 + i * 23, 320, 22, name, INK)
		end
	else
		words(left, 16, ROAD, 4, 112, 300, 60, "Nowhere's yours yet. Break a knot, hold the house, and you'll wake there from then on.", DIM)
	end
	goIn(right, "GO BACK IN", 14, 64).Activated:Connect(function()
		go:Fire(true)
	end)
	local over_ = button(right, "START OVER FROM THE FIRST EVENING", { Position = UDim2.fromOffset(0, 94), Size = UDim2.fromOffset(368, 40), TextSize = 16, ZIndex = 4, BackgroundTransparency = 0.5, TextColor3 = DIM })
	local sure = -1e9
	over_.Activated:Connect(function()
		if os.clock() - sure < 5 then
			go:Fire(false)
			return
		end
		-- one stray thumb mustn't cost anyone their county
		sure = os.clock()
		over_.Text, over_.TextColor3 = "TAP AGAIN TO LOSE ALL OF THIS", RUST
		task.delay(5, function()
			if over_.Parent and os.clock() - sure >= 5 then
				over_.Text, over_.TextColor3 = "START OVER FROM THE FIRST EVENING", DIM
			end
		end)
	end)
	words(right, 14, ROAD, 0, 150, 368, 18, "Headphones help. So does the dark.", DIM)
	inviteButton(right,180)
	local yes = go.Event:Wait()
	p:Destroy()
	go:Destroy()
	return yes
end

-- And somebody who hasn't: the dark to set your eyes by, and sounds as words or not
local function wayIn(lost: boolean)
	local go = Instance.new("BindableEvent")
	local p, left, right = sill("WayIn", 292, 184, 0.62)
	local paint = doors(left)
	paint()
	local function words(size: number, y: number, h: number, said: string, dim: boolean, w: number?): TextLabel
		return text(right, size, ROAD, { Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(w or 368, h), Text = said, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = if dim then DIM else INK, ZIndex = 4 })
	end
	words(18, 4, 46, "Slide until the first door is lost in the dark and you can only just make out the second.", false)
	slider(right, function()
		return (Settings.bright + 1) / 2
	end, function(v)
		Settings.bright = v * 2 - 1
		paint()
	end, { Position = UDim2.fromOffset(0, 54), Size = UDim2.fromOffset(368, 34), ZIndex = 4 })
	words(18, 104, 22, "Show sounds as words", false, 260)
	words(14, 127, 18, "With an arrow to where each one came from.", true, 268)
	local cap = button(right, "", { Position = UDim2.fromOffset(278, 106), Size = UDim2.fromOffset(90, 34), TextSize = 18, ZIndex = 4 })
	local function label()
		cap.Text = if Settings.captions then "ON" else "OFF"
		cap.TextColor3 = if Settings.captions then PAINT else DIM
	end
	label()
	cap.Activated:Connect(function()
		Settings.captions = not Settings.captions
		label()
	end)
	goIn(right, "GO IN", 166, 54).Activated:Connect(function()
		go:Fire()
	end)
	if lost then
		words(14, 228, 36, "The county can't be saved just now. You can still go in, but nothing from this visit will be kept.", false).TextColor3 = Color3.fromRGB(226, 138, 96)
	elseif public then
		inviteButton(right,228)
	else
		words(14, 230, 18, "Headphones help. So does the dark.", true)
	end
	go.Event:Wait()
	p:Destroy()
	go:Destroy()
end

-- page: what the county remembers of you, if it could be found. again: asks for a clean one, and waits for it
function Hud.enter(page: any, again: () -> any)
	-- the line finishes its run and the board goes up out of the light
	Input.free = true
	loaded = 1
	while drawn < 0.99 do
		task.wait()
	end
	lifting = true
	while lift < 0.8 do
		task.wait()
	end
	if not (page and page.solo) then chooseMode() end
	local inside = false
	while not inside and page and page.state == "back" do
		inside = welcome(page)
		if not inside then
			page = again()
		end
	end
	if not inside then
		wayIn(not page or page.state == "none")
	end
	Input.free = false
	pcall(function()
		game:GetService("GuiService").SelectedObject = nil
	end)
	for _, c in running do
		c:Disconnect()
	end
	table.clear(running)
	if title then
		title:Destroy()
		title, board = nil, nil
	end
end

Hud.CHALK = CHALK

-- What all of it's made with, for anything else that has to match (Command)
Hud.kit = { sheet = sheet, make = make, text = text, button = button, slider = slider, ROAD = ROAD, INK = INK, DIM = DIM, RUST = RUST, BLACK = BLACK, PAINT = PAINT, SIGN = SIGN }

return Hud
