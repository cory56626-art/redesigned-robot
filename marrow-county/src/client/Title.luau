--!strict
-- The way in. The county's sign, close to, while everything's got ready; it goes down out of the way, and there's the harbour
-- behind it with a fight going on (Overlook). Play or settings; on your own or with friends; what sort of county it's to be;
-- and in. One thing runs along the foot of all of it: a line that hears your thumb, and the guns.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Day = require(Shared:WaitForChild("Day"))
local Net = require(Shared:WaitForChild("Net"))
local Terms = require(Shared:WaitForChild("Terms"))
local Diagnostics = require(script.Parent.Diagnostics)
local Dials = require(script.Parent.Dials)
local Ear = require(script.Parent.Ear)
local Hud = require(script.Parent.Hud)
local Input = require(script.Parent.Input)
local Overlook = require(script.Parent.Overlook)
local Settings = require(script.Parent.Settings)
local Trace = require(script.Parent.Trace)

local kit = Hud.kit
local make, text = kit.make, kit.text
local ROAD, TYPED, CHALK = kit.ROAD, kit.TYPED, Hud.CHALK
local INK, DIM, PAINT, BLACK, RUST = kit.INK, kit.DIM, kit.PAINT, kit.BLACK, Color3.fromRGB(226, 138, 96)
local BOARD, PLATES = "rbxassetid://72010474091075", Dials.PLATES
local GROUND = Color3.fromRGB(6, 7, 8)
local SLOTS = 4
local PATIENCE = 45 -- how long everybody's to wait for whoever's county it is, before one of them can get on with it

type Someone = { id: number, name: string, at: string }
export type Room = { open: boolean, day: number, hour: number, host: number, idle: number, terms: string, list: { Someone } }
local Title = {
	up = false, -- it's all that there is to look at
	room = nil :: Room?, -- who's here (Lobby)
	keep = nil :: (() -> ())?, -- writes the settings down
	leaving = false, -- they've set their eyes, and it's straight off down the road
	asking = false, -- there's something on it to be answered
}

local me = Players.LocalPlayer
local front: Frame?, stage: Frame, ground: Frame, veil: Frame, shade: Frame, foot: Frame
local sign: Frame, gleam: UIGradient
local name: Frame, shine: UIGradient
local line: Trace.Trace
local loaded, drawn, lift, lifting = 0, 0, 0, false
local clock = 0
local running: { RBXScriptConnection } = {}
local hidden: { ScreenGui } = {}

-- Moving things ------------------------------------------------------------------------------------------------------------
type Slide = { on: GuiObject, from: UDim2, to: UDim2, t: number, secs: number, out: boolean }
local slides: { Slide } = {}
local function slide(on: GuiObject, from: UDim2, to: UDim2, wait: number, secs: number, out: boolean?)
	for i = #slides, 1, -1 do
		if slides[i].on == on then
			table.remove(slides, i)
		end
	end
	if Settings.motion <= 0 then
		on.Position = to
		if out then
			on:Destroy()
		end
		return
	end
	on.Position = from
	table.insert(slides, { on = on, from = from, to = to, t = -wait, secs = secs, out = out == true })
end
local function glide(dt: number)
	for i = #slides, 1, -1 do
		local s = slides[i]
		s.t += dt
		local u = math.clamp(s.t / s.secs, 0, 1)
		-- they come in fast and stop short, like something on a runner; and they go the way they came
		local k = if s.out then u * u else 1 - (1 - u) ^ 3
		if s.on.Parent then
			s.on.Position = s.from:Lerp(s.to, k)
		end
		if u >= 1 or not s.on.Parent then
			if s.out then
				s.on:Destroy()
			end
			table.remove(slides, i)
		end
	end
end

-- The sign -----------------------------------------------------------------------------------------------------------------
local function room(): (number, number, number)
	local over = Hud.over() :: ScreenGui
	local unit = Hud.unit()
	local size = over.AbsoluteSize / unit
	return size.X, size.Y, math.max(0, Hud.inset() / unit)
end

local function picture(on: Instance, image: string, rect: Rect?, set: { [string]: any }): ImageLabel
	local p = make("ImageLabel", on, { BackgroundTransparency = 1, BorderSizePixel = 0, Image = image, Size = UDim2.fromScale(1, 1) })
	if rect then
		p.ImageRectOffset, p.ImageRectSize = rect.Min, Vector2.new(rect.Width, rect.Height)
	end
	for k, v in set do
		p[k] = v
	end
	return p
end

-- a bright patch that goes across whatever it's on
local function band(on: Instance, rot: number): UIGradient
	local n = NumberSequenceKeypoint.new
	return make("UIGradient", on, { Rotation = rot, Offset = Vector2.new(-1, 0), Transparency = NumberSequence.new({ n(0, 1), n(0.28, 1), n(0.5, 0), n(0.72, 1), n(1, 1) }) })
end

local function raise(on: Frame): Frame
	local w, h = room()
	local wide = math.min(w * 0.8, 470, h * 1.05)
	local b = make("Frame", on, { Name = "Sign", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.17), Size = UDim2.fromOffset(wide, wide * 960 / 1024), Rotation = -1.2, BackgroundTransparency = 1, ZIndex = 5 })
	-- (it says what it is, whatever becomes of the picture)
	local plain = text(b, 40, kit.CARVED, { Position = UDim2.fromScale(0.08, 0.02), Size = UDim2.fromScale(0.84, 0.12), Text = "MARROW COUNTY", TextColor3 = PAINT, TextScaled = true, TextTransparency = 1, TextStrokeTransparency = 1, ZIndex = 5 })
	local base = picture(b, BOARD, nil, { Name = "Boards", ImageColor3 = Color3.fromRGB(150, 152, 158), ZIndex = 5 })
	local top = picture(b, BOARD, nil, { Name = "Lit", ZIndex = 6 })
	gleam = band(top, 12)
	-- comes up out of the dark when it's there to be seen; and if it's a long time coming, there's only the words
	local began = clock
	local there = 0
	base.ImageTransparency, top.ImageTransparency = 1, 1
	table.insert(running, RunService.PreRender:Connect(function(dt)
		if not b.Parent then
			return
		end
		local ok, yes = pcall(function()
			return base.IsLoaded
		end)
		if not ok or yes then
			there = math.min(1, there + dt / 0.5)
			base.ImageTransparency, top.ImageTransparency = 1 - there, 1 - there
			plain.TextTransparency = math.max(plain.TextTransparency, there)
		elseif clock - began > 1.2 then
			plain.TextTransparency = math.max(0, plain.TextTransparency - dt / 0.5)
		end
	end))
	return b
end

function Title.loading()
	Title.up = true
	local over = Hud.over() :: ScreenGui
	local t = make("Frame", over, { Name = "Title", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 3, Active = true })
	front = t
	veil = make("Frame", t, { Name = "Veil", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(), BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 1 })
	-- dark enough on the left, and along the foot, to be written on
	local n = NumberSequenceKeypoint.new
	shade = make("Frame", t, { Name = "Shade", Size = UDim2.fromScale(0.66, 1), BackgroundColor3 = GROUND, BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 2 })
	make("UIGradient", shade, { Transparency = NumberSequence.new({ n(0, 0.16), n(0.45, 0.42), n(1, 1) }) })
	foot = make("Frame", t, { Name = "Foot", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.3), BackgroundColor3 = GROUND, BorderSizePixel = 0, ZIndex = 2 })
	make("UIGradient", foot, { Rotation = 90, Transparency = NumberSequence.new({ n(0, 1), n(1, 0.2) }) })
	ground = make("Frame", t, { Name = "Ground", Size = UDim2.fromScale(1, 1), BackgroundColor3 = GROUND, BorderSizePixel = 0, ZIndex = 3 })
	stage = kit.page(t)
	stage.ZIndex = 4
	sign = raise(stage)
	local home = make("Frame", stage, { Name = "Line", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.9), Size = UDim2.new(1, 0, 0, 60), BackgroundTransparency = 1, ZIndex = 3 })
	line = Trace.new(home, 96, PAINT, 1.6)
	Overlook.heard = function(where: number, loud: number)
		line:poke(where, 7 + 17 * loud)
	end
	table.insert(running, UIS.InputBegan:Connect(function(io)
		local k = io.UserInputType
		if k == Enum.UserInputType.Touch or k == Enum.UserInputType.MouseButton1 then
			line:poke(math.clamp((io.Position.X - over.AbsolutePosition.X) / math.max(1, over.AbsoluteSize.X), 0, 1), 26)
		elseif k == Enum.UserInputType.Keyboard or k == Enum.UserInputType.Gamepad1 then
			line:poke(0.5, 18)
		end
	end))
	table.insert(running, RunService.PreRender:Connect(function(dt)
		dt = math.min(dt, 0.1)
		clock += dt
		drawn += math.min(loaded - drawn, dt * math.max(0.12, (loaded - drawn) * 3))
		line:ring(dt, 0.8 + 1.6 * drawn)
		line:draw(Hud.unit(), 1.6, drawn, if lift > 0 then 0.45 else 0.3)
		glide(dt)
		if sign.Parent then
			-- somebody's headlights, going by
			gleam.Offset = Vector2.new(-1 + 2.6 * ((clock * 0.2 + 0.25) % 1), 0)
		end
		if lifting then
			lift = math.min(1, lift + dt / 1.15)
			local k = math.clamp((lift - 0.18) / 0.82, 0, 1)
			-- it gives a bit, first; and then it's gone
			local fall = if Settings.motion > 0 then k * k * 1.25 - 0.014 * math.sin(math.min(1, lift / 0.3) * math.pi) else 0
			if sign.Parent then
				sign.Position = UDim2.fromScale(0.5, 0.17 + fall)
				sign.Rotation = -1.2 - 3 * k * math.min(1, Settings.motion)
				if lift >= 1 then
					sign:Destroy()
				end
			end
			ground.BackgroundTransparency = math.clamp((lift - 0.3) / 0.7, 0, 1)
		end
		veil.BackgroundTransparency = 1 - Overlook.dip
		if name and name.Parent then
			-- and in the harbour, the light off the Point
			shine.Offset = Vector2.new(math.clamp(Overlook.turn * 0.9, -1.2, 1.2), 0)
		end
	end))
	game:GetService("ReplicatedFirst"):RemoveDefaultLoadingScreen()
	task.spawn(pcall, function()
		game:GetService("ContentProvider"):PreloadAsync({ BOARD, PLATES })
	end)
end

function Title.progress(k: number)
	loaded = math.clamp(k, loaded, 1)
end

-- The pages ------------------------------------------------------------------------------------------------------------------
type Page = "main" | "mode" | "terms" | "eyes"
local on: Frame? = nil -- what's up
local parts: { GuiObject } = {} -- the bits of it that move, in the order they do
local at: Page = "main"
local mode = "" -- "solo" or "coop"
local page: any = nil -- what the county remembers of you
local over_ = false -- and that it's to forget it
local wanted: Terms.Set = table.clone(Terms.MARROW)
local settled = false -- going in
local onRoom: ((Room) -> ())? = nil
local tick_: ((number) -> ())? = nil
local first: GuiObject? = nil
local go: (to: Page, back: boolean?, still: boolean?) -> ()

local function words(on_: Instance, size: number, font: Font, x: number, y: number, w: number, h: number, said: string, color: Color3, set: { [string]: any }?): TextLabel
	local t = text(on_, size, font, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Text = said, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = color, ZIndex = 6 })
	for k, v in set or {} do
		(t :: any)[k] = v
	end
	return t
end

-- the county's name, where it stays: big to begin with, and out of the way once there's something to read
local function lettering(w: number)
	local x, _, inset = room()
	local left = math.max(24, inset + 14)
	if not name or not name.Parent then
		name = make("Frame", stage, { Name = "Name", BackgroundTransparency = 1, ZIndex = 5, Position = UDim2.fromOffset(-x, 18), Size = UDim2.fromOffset(w, w * 420 / 1024) })
		picture(name, PLATES, Rect.new(0, 0, 1024, 420), { ImageColor3 = Color3.fromRGB(196, 194, 188), ZIndex = 5 })
		shine = band(picture(name, PLATES, Rect.new(0, 0, 1024, 420), { ZIndex = 6 }), 18)
		slide(name, UDim2.fromOffset(-w - 40, 18), UDim2.fromOffset(left - 4, 18), 0, 0.6)
	else
		name.Size = UDim2.fromOffset(w, w * 420 / 1024)
		if #slides == 0 then
			name.Position = UDim2.fromOffset(left - 4, 18)
		end
	end
end

-- Everything on it in from one side, one after another. Not if it's only been laid out again
local function arrive(back: boolean?, still: boolean?)
	local w = room()
	for i, p in parts do
		local home = p.Position
		if not still then
			local side = if p:GetAttribute("Side") == "right" then 1 elseif back then -1 else -1
			slide(p, home + UDim2.fromOffset(side * (w * (if side > 0 then 0.7 else 0.5) + 40), 0), home, 0.05 + (i - 1) * 0.055, 0.42)
		end
	end
end
local function clear(still: boolean?)
	local w = room()
	onRoom, tick_, first = nil, nil, nil
	for i, p in parts do
		if still or not p.Parent then
			p:Destroy()
		else
			local side = if p:GetAttribute("Side") == "right" then 1 else -1
			p.ZIndex -= 1
			for _, b in p:GetDescendants() do
				if b:IsA("GuiButton") then
					b.Active, b.Selectable = false, false
				end
			end
			slide(p, p.Position, p.Position + UDim2.fromOffset(side * (w * (if side > 0 then 0.7 else 0.5) + 40), 0), (i - 1) * 0.02, 0.24, true)
		end
	end
	table.clear(parts)
	if on then
		local was = on
		on = nil
		task.delay(if still then 0 else 0.6, function()
			was:Destroy()
		end)
	end
end

local function sheet(): Frame
	local f = make("Frame", stage, { Name = "Way", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5 })
	on = f
	return f
end
local function part(x: any, side: string?): any
	x:SetAttribute("Side", side or "left")
	table.insert(parts, x)
	return x
end

-- a plate with a word or two under it
local function big(on_: Frame, label: string, under: string, kind: string, x: number, y: number, w: number, h: number): Dials.Plate
	local f = part(make("Frame", on_, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h + (if under ~= "" then 20 else 0)), BackgroundTransparency = 1, ZIndex = 6 }))
	local p = Dials.plate(f, label, kind, if h > 50 then 27 else 21, { Size = UDim2.fromOffset(w, h), ZIndex = 6 })
	if under ~= "" then
		words(f, 14, ROAD, 4, h + 2, w, 18, under, INK)
	end
	return p
end

local function back(on_: Frame, x: number, y: number, to: Page)
	local p = big(on_, "BACK", "", "plain", x, y, 104, 36)
	p.b.Activated:Connect(function()
		go(to, true)
	end)
	return p
end

-- One: play, or settings
local function main(on_: Frame)
	local w, h, inset = room()
	local left, wide = math.max(24, inset + 14), math.clamp(w * 0.36, 200, 300)
	lettering(wide)
	local y = 18 + wide * 420 / 1024 + math.max(16, (h - 330) * 0.28)
	local play = big(on_, "PLAY", "", "main", left, y, 232, 60)
	play.b.Activated:Connect(function()
		go(if mode == "solo" and page and page.solo then "terms" else "mode")
	end)
	first = play.b
	big(on_, "SETTINGS", "", "plain", left, y + 70, 232, 48).b.Activated:Connect(function()
		Title.settings()
	end)
	part(words(on_, 13, TYPED, left + 2, y + 130, 260, 18, "Headphones help. So does the dark.", DIM))
end

-- Two: who with
local function who(on_: Frame)
	local w, h, inset = room()
	local left, wide = math.max(24, inset + 14), math.clamp(w * 0.36, 200, 300)
	lettering(wide)
	local y = 18 + wide * 420 / 1024 + math.max(10, (h - 380) * 0.28)
	local solo = big(on_, "SOLO", "Your own private server.", "main", left, y, 232, 54)
	first = solo.b
	solo.b.Activated:Connect(function()
		mode = "solo"
		go("terms")
	end)
	big(on_, "CO-OP", "2 to 4 players.", "main", left, y + 82, 232, 54).b.Activated:Connect(function()
		mode = "coop"
		go("terms")
	end)
	back(on_, left, y + 168, "main")
end

-- Three: what sort of county. On the right what it's to be like, and the way in; on the left who's there
local sent, due = "", 0
local function tell(now: boolean?)
	-- (the others are watching: not every notch of it, though)
	local s = Terms.write(wanted)
	if s ~= sent and (now or clock >= due) then
		sent, due = s, clock + 0.2
		Net.Report:FireServer("terms", s)
	end
end
local function preview()
	Overlook.many, Overlook.quick, Overlook.tough, Overlook.hard = Terms.k("many", wanted), Terms.k("quick", wanted), Terms.k("tough", wanted), Terms.k("hard", wanted)
end

local tripped: string? = nil
function Title.failed(reason: string)
	tripped = reason
end

local function eyesOpen(): boolean
	-- they've set their eyes by the three doors, some time
	return type(page) == "table" and (page.state == "back" or (type(page.chosen) == "table" and page.chosen.bright ~= nil))
end

local function county(on_: Frame)
	local w, h, inset = room()
	local left = math.max(24, inset + 14)
	local wide = math.clamp(w * 0.56, 296, 430)
	local x = w - math.max(16, inset + 6) - wide
	local col = math.min(x - left - 14, 250)
	local small = math.min(col, 190)
	lettering(small)
	local saved = type(page) == "table" and page.state == "back"
	local coop = mode == "coop"
	local lost = not page or page.state == "none"

	-- the panel ---------------------------------------------------------------------------------------------
	local p = part(make("Frame", on_, { Name = "County", Position = UDim2.fromOffset(x, 14), Size = UDim2.fromOffset(wide, h - 28), BackgroundColor3 = BLACK, BackgroundTransparency = 0.2, BorderSizePixel = 0, ZIndex = 6 }), "right")
	make("UICorner", p, { CornerRadius = UDim.new(0, 6) })
	make("UIStroke", p, { Color = PAINT, Thickness = 1, Transparency = 0.78 })
	local head = words(p, 20, ROAD, 16, 11, wide - 32, 24, "", PAINT, { TextScaled = true, TextWrapped = false })
	make("UITextSizeConstraint", head, { MaxTextSize = 20, MinTextSize = 10 })
	local scroll = make("ScrollingFrame", p, { Name = "List", Position = UDim2.fromOffset(16, 42), Size = UDim2.new(1, -20, 1, -42 - 72), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = PAINT, ScrollBarImageTransparency = 0.4, ScrollingDirection = Enum.ScrollingDirection.Y, ClipsDescendants = true, ZIndex = 6 }) :: ScrollingFrame
	local inner = wide - 32 - 8
	local y = 0
	local start = Dials.plate(p, "START", "main", 25, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -12), Size = UDim2.new(1, -28, 0, 50), ZIndex = 6 })
	first = start.b
	-- (when the road's closed)
	local here = Dials.plate(p, "PLAY HERE", "plain", 19, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -12), Size = UDim2.new(0.5, -18, 0, 50), Visible = false, ZIndex = 6 })

	-- a county that's waiting for them, or a new one
	local keep: Dials.Plate?, anew: Dials.Plate? = nil, nil
	local card: Frame? = nil
	if saved then
		local c = make("Frame", scroll, { Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(inner, 70), BackgroundTransparency = 1, ZIndex = 7 })
		card = c
		local half = (inner - 6) / 2
		local a = Dials.plate(c, "DAY " .. page.day, "plain", 16, { Size = UDim2.fromOffset(half, 38), Position = UDim2.fromOffset(0, 2), ZIndex = 7 })
		local b = Dials.plate(c, "NEW COUNTY", "plain", 16, { Size = UDim2.fromOffset(half, 38), Position = UDim2.fromOffset(half + 6, 2), ZIndex = 7 })
		keep, anew = a, b
		words(c, 14, TYPED, 0, 47, inner, 18, "", INK, { Name = "Which" })
		y += 72
	end
	local list: Dials.Dials
	local mine, open, late = true, false, false -- (late: they've been kept waiting long enough)
	local sure = -1e9
	local waiting, since = false, 0
	local ready = false

	local function count(): (number, string, Someone?)
		local r = Title.room
		local host: Someone? = nil
		if r then
			for _, s in r.list do
				if s.id == r.host then
					host = s
				end
			end
		end
		return if r then #r.list else 1, if host then host.name else "", host
	end
	local function face()
		-- what it says at the top, and on the way in
		local r = Title.room
		local _, whose = count()
		if coop and r and r.open then
			head.Text = (if r.host == me.UserId or whose == "" then "The county's open" else whose .. "'s county") .. ". Day " .. r.day .. ", " .. Day.written(r.hour) .. "."
		elseif not mine then
			head.Text = whose .. " is choosing."
		else
			head.Text = "What sort of county?"
		end
		if waiting then
			return
		end
		if card and keep and anew then
			(card :: Frame).Visible = mine and not open;
			(keep :: Dials.Plate).lit(not over_);
			(anew :: Dials.Plate).lit(over_)
			local which = (card :: Frame):FindFirstChild("Which") :: TextLabel
			which.Text = if over_ then "The first evening. Day " .. page.day .. " is gone for good." else Day.written(page.hour) .. ", as you left it."
			which.TextColor3 = if over_ then RUST else INK
		end
		if open then
			start.say("JOIN")
			start.able(true)
		elseif not mine then
			late = r ~= nil and r.idle + (clock - since) > PATIENCE
			start.say(if late then "START WITHOUT THEM" else "WAITING FOR " .. string.upper(whose))
			start.able(late)
		elseif over_ and clock - sure < 5 then
			start.say("TAP AGAIN TO LOSE DAY " .. page.day)
		else
			start.say(if over_ then "START OVER" elseif saved then "CARRY ON" else "START")
			start.able(true)
		end
	end

	list = Dials.new(scroll, y, inner, wanted, false, function(set)
		wanted = set
		preview()
		face()
	end)
	scroll.CanvasSize = UDim2.fromOffset(0, y + list.high)

	-- the left of it ------------------------------------------------------------------------------------------
	local top = 18 + small * 420 / 1024 + 12
	local side = part(make("Frame", on_, { Name = "Side", Position = UDim2.fromOffset(left, top), Size = UDim2.fromOffset(col, h - top - 60), BackgroundTransparency = 1, ZIndex = 6 }))
	words(side, 24, CHALK, 0, 0, col, 28, if coop then "CO-OP" else "SOLO", PAINT)
	local notice = words(side, 14, ROAD, 0, 30, col, 60, "", INK)
	local slots: { { f: TextButton, pic: ImageLabel, label: TextLabel, state: TextLabel, who: number } } = {}
	if coop then
		local each = math.clamp((h - top - 60 - 34 - 24) / SLOTS, 30, 42)
		for i = 1, SLOTS do
			local f = make("TextButton", side, { Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(0, 32 + (i - 1) * each), Size = UDim2.fromOffset(col, each - 5), BackgroundColor3 = BLACK, BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 6 }) :: TextButton
			make("UICorner", f, { CornerRadius = UDim.new(0, 4) })
			make("UIStroke", f, { Color = PAINT, Thickness = 1, Transparency = 0.8, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
			local s = each - 5
			local pic = make("ImageLabel", f, { Size = UDim2.fromOffset(s - 6, s - 6), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = Dials.DARK, BorderSizePixel = 0, ZIndex = 7 })
			make("UICorner", pic, { CornerRadius = UDim.new(0, 3) })
			local label = words(f, 15, ROAD, s + 4, 0, col - s - 10, s * 0.56, "", INK, { TextScaled = true, TextWrapped = false, TextYAlignment = Enum.TextYAlignment.Bottom, ZIndex = 7, TextStrokeTransparency = 1 })
			make("UITextSizeConstraint", label, { MaxTextSize = 15, MinTextSize = 8 })
			local state = words(f, 11, ROAD, s + 4, s * 0.54, col - s - 10, s * 0.42, "", DIM, { TextScaled = true, TextWrapped = false, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 7, TextStrokeTransparency = 1 })
			make("UITextSizeConstraint", state, { MaxTextSize = 12, MinTextSize = 7 })
			slots[i] = { f = f, pic = pic, label = label, state = state, who = 0 }
			f.Activated:Connect(function()
				if slots[i].who == 0 then
					notice.Text = "" -- (it's said once, if it can't)
					Hud.invite(function(why)
						notice.Text = why
					end)
				end
			end)
		end
		notice.Position = UDim2.fromOffset(0, 32 + SLOTS * each + 2)
		notice.TextColor3 = RUST
	else
		notice.Text = "Nobody else can get in."
		if saved and page.kept and #page.kept > 0 and h - top - 60 > 96 then
			words(side, 12, ROAD, 0, 54, col, 16, "HOUSES YOU'VE KEPT", DIM)
			for i, k in page.kept do
				if 70 + i * 19 < h - top - 60 then
					words(side, 15, ROAD, 0, 52 + i * 19, col, 18, k, INK, { TextScaled = true, TextWrapped = false })
				end
			end
		end
	end
	if lost then
		notice.Text = "The county can't be saved just now. You can still go in, but nothing from this visit will be kept."
		notice.TextColor3 = RUST
	end
	back(on_, left, h - 50, if page and page.solo then "main" else "mode").b.Activated:Connect(function()
		over_ = false
	end)

	-- who's there, and what they've said ----------------------------------------------------------------------------
	local function seen(r: Room)
		since = clock
		open = r.open
		mine = not r.open and (r.host == me.UserId or r.host == 0)
		for i, s in slots do
			local x = r.list[i]
			s.who = if x then x.id else 0
			s.label.Text = if x then x.name else "Invite a friend"
			s.label.TextColor3 = if x then PAINT else INK
			s.state.Text = if not x then "Open"
				elseif x.id == r.host then (if r.open then "Playing. It's their county" else "Host")
				elseif x.at == "in" then "Playing" elseif x.at == "room" then "Ready" else "In the menus"
			s.pic.Image = if x and x.id > 0 then "rbxthumb://type=AvatarHeadShot&id=" .. x.id .. "&w=48&h=48" else ""
			s.f.BackgroundTransparency = if x then 0.35 else 0.62
		end
		if not mine then
			wanted = Terms.read(r.terms)
			preview()
		end
		list.show(wanted, not mine)
		if open and ready then
			settled = true
		end
		face()
	end
	if coop then
		onRoom = seen
		Net.Report:FireServer("room", true)
		if Title.room then
			seen(Title.room :: Room)
		end
	end
	if keep and anew then
		(keep :: Dials.Plate).b.Activated:Connect(function()
			if not waiting then
				over_ = false
				face()
			end
		end);
		(anew :: Dials.Plate).b.Activated:Connect(function()
			if not waiting then
				over_, sure = true, -1e9
				face()
			end
		end)
	end

	local function leave()
		if not eyesOpen() then
			go("eyes")
		else
			settled = true
		end
	end
	local function depart()
		-- on their own: it's another server, and what they've settled goes along with them
		waiting, since, tripped = true, clock, nil
		start.say("LEAVING…")
		start.able(false)
		here.b.Visible = false
		start.b.Size = UDim2.new(1, -28, 0, 50)
		notice.Text = "Finding a quiet road."
		notice.TextColor3 = INK
		if Title.keep then
			Title.keep()
		end
		Net.Report:FireServer("solo", { terms = Terms.write(wanted), over = over_ })
	end
	start.b.Activated:Connect(function()
		if waiting or settled or not (mine or open or late) then
			return
		elseif over_ and mine and clock - sure >= 5 then
			sure = clock -- one stray thumb mustn't cost anyone their county
			face()
		elseif mode == "solo" and not (page and page.solo) then
			if eyesOpen() then
				depart()
			else
				go("eyes")
			end
		else
			leave()
		end
	end)
	here.b.Activated:Connect(function()
		mode = "coop"
		leave()
	end)
	local was, every = false, 0
	tick_ = function(dt: number)
		if coop and mine and not open then
			tell()
		end
		if not mine and not open then
			-- they're as ready as they're going to be: in they go, the moment it's open
			ready = eyesOpen()
		end
		if waiting and (tripped or clock - since >= 22) then
			waiting = false
			start.say("TRY AGAIN")
			start.able(true)
			start.b.Size = UDim2.new(0.5, -18, 0, 50)
			here.b.Visible = true
			notice.Text = tripped or "The trip timed out. Try again, or play here."
			notice.TextColor3 = RUST
			return
		end
		every += dt
		if every > 0.5 and not waiting and not here.b.Visible then
			every = 0
			local now = clock - sure < 5
			if now ~= was or not mine then
				was = now
				face()
			end
		end
	end
	preview()
	face()
	if (mode == "solo" and Title.leaving) then
		Title.leaving = false
		depart()
	end
end

-- Four, and only ever once: the dark to set your eyes by, and sounds as words or not
local function eyes(on_: Frame)
	local w, h, inset = room()
	local left = math.max(24, inset + 14)
	lettering(math.clamp(w * 0.2, 120, 190))
	local stacked = w < 620
	local wide = math.min(660, w - 2 * left)
	local k = if stacked then 0.72 else 1
	local top = math.max(18 + math.clamp(w * 0.2, 120, 190) * 0.41 + 8, (h - 250) / 2)
	local f = part(make("Frame", on_, { Name = "Eyes", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, top), Size = UDim2.fromOffset(wide, 236), BackgroundColor3 = GROUND, BackgroundTransparency = 0.04, BorderSizePixel = 0, ZIndex = 6 }), "right")
	make("UICorner", f, { CornerRadius = UDim.new(0, 6) })
	make("UIStroke", f, { Color = PAINT, Thickness = 1, Transparency = 0.78 })
	local all = {}
	for i, dark in { 0.028, 0.062, 0.14 } do
		local d = make("Frame", f, { Position = UDim2.fromOffset(18 + (i - 1) * 84 * k, 24), Size = UDim2.fromOffset(70 * k, 188 * k), BorderSizePixel = 0, ZIndex = 7 })
		local insets = {}
		for _, r in { { 0.12, 0.06, 0.34, 0.36 }, { 0.54, 0.06, 0.34, 0.36 }, { 0.12, 0.5, 0.34, 0.42 }, { 0.54, 0.5, 0.34, 0.42 } } do
			table.insert(insets, make("Frame", d, { Position = UDim2.fromScale(r[1], r[2]), Size = UDim2.fromScale(r[3], r[4]), BorderSizePixel = 0, ZIndex = 8 }))
		end
		table.insert(all, { door = d, insets = insets, k = dark })
	end
	local function paint()
		for _, x in all do
			local v = math.clamp(x.k * 2 ^ (Settings.bright * 1.2), 0, 1)
			x.door.BackgroundColor3 = Color3.new(v, v, v * 0.94)
			for _, i in x.insets do
				i.BackgroundColor3 = Color3.new(v * 0.8, v * 0.8, v * 0.76)
			end
		end
	end
	paint()
	local x = 18 + 3 * 84 * k + 12
	local room_ = wide - x - 18
	words(f, 16, ROAD, x, 16, room_, 60, "Slide until the first door is lost in the dark and you can only just make out the second.", INK, { ZIndex = 7 })
	kit.slider(f, function()
		return (Settings.bright + 1) / 2
	end, function(v)
		Settings.bright = v * 2 - 1
		paint()
	end, { Position = UDim2.fromOffset(x, 80), Size = UDim2.fromOffset(room_, 34), ZIndex = 7 })
	words(f, 16, ROAD, x, 126, room_ - 86, 40, "Show sounds as words", INK, { ZIndex = 7 })
	local cap = Dials.plate(f, "", "plain", 16, { Position = UDim2.fromOffset(x + room_ - 76, 120), Size = UDim2.fromOffset(76, 32), ZIndex = 7 })
	local function label()
		cap.say(if Settings.captions then "ON" else "OFF")
		cap.lit(Settings.captions)
	end
	label()
	cap.b.Activated:Connect(function()
		Settings.captions = not Settings.captions
		label()
	end)
	local inn = Dials.plate(f, "GO IN", "main", 24, { Position = UDim2.fromOffset(x, 168), Size = UDim2.fromOffset(room_, 50), ZIndex = 7 })
	first = inn.b
	inn.b.Activated:Connect(function()
		if type(page) == "table" then
			page.chosen = page.chosen or {}
			page.chosen.bright = Settings.bright
		end
		if Title.keep then
			Title.keep()
		end
		if mode == "solo" and page and not page.solo then
			Title.leaving = true
			go("terms", true)
		else
			settled = true
		end
	end)
	back(on_, left, h - 50, "terms")
end

local PAGES: { [string]: (Frame) -> () } = { main = main, mode = who, terms = county, eyes = eyes }
go = function(to: Page, back_: boolean?, still: boolean?)
	if at == "terms" and to ~= "terms" and to ~= "eyes" and mode == "coop" then
		Net.Report:FireServer("room", false)
		sent = ""
	end
	clear(still)
	at = to
	local ok, why = pcall(PAGES[to], sheet())
	if not ok then
		-- there's no being left looking at half a page: whatever's wrong with it, they came to play
		Diagnostics.fault("title " .. to, tostring(why))
		settled = true
		return
	end
	arrive(back_, still)
	local w = room()
	Overlook.choosing = to == "terms" or to == "eyes"
	-- keep whatever it's looking at clear of the writing
	Overlook.side = if to == "terms" then -0.26 elseif to == "eyes" then 0 elseif w > 560 then 0.24 else 0.16
	shade.Size = if to == "terms" then UDim2.fromScale(0.46, 1) else UDim2.fromScale(0.66, 1)
	if not still then
		Ear.play("Cloth", nil, { vol = 0.35, pitch = 1.15, dry = true })
	end
	if Input.device == "pad" or (UIS.GamepadEnabled and not UIS.TouchEnabled) then
		pcall(function()
			GuiService.SelectedObject = first
		end)
	end
end

function Title.settings()
	clear()
	if name then
		name.Visible = false
	end
	Hud.settings(true, stage)
end

-- Who's here (Lobby)
function Title.lobby(r: Room)
	Title.room = r
	local f = onRoom
	if f then
		f(r)
	end
end

-- In -----------------------------------------------------------------------------------------------------------------------
local function pass(was: any, again: () -> any)
	page = was
	-- the line finishes its run, and the sign goes down out of the light
	Input.free = true
	loaded = 1
	local began = os.clock()
	while drawn < 0.99 and os.clock() - began < 8 do
		task.wait()
	end
	local straight = type(page) == "table" and page.go == true and eyesOpen()
	Title.asking = not straight
	if not straight then
		-- (it's a moment's work to get the harbour ready; and if it never is, it's dark out there)
		local from = os.clock()
		while not Overlook.ready and os.clock() - from < 6 do
			task.wait()
		end
		for _, g in me:WaitForChild("PlayerGui"):GetChildren() do
			if g:IsA("ScreenGui") and g ~= Hud.over() and g.Enabled then
				g.Enabled = false
				table.insert(hidden, g)
			end
		end
		Hud.shade(false)
		Ear.play("Creak", nil, { vol = 0.7, pitch = 0.8, dry = true })
		lifting, began = true, os.clock()
		while lift < 0.72 and os.clock() - began < 4 do
			task.wait()
		end
		local set = if type(page) == "table" and page.terms then Terms.read(page.terms) else Terms.MARROW
		wanted = table.clone(set)
		if type(page) == "table" and page.solo then
			-- somebody's own server, and they've come straight to it
			mode = "solo"
		end
		go("main")
		local shut = (Hud.closed :: BindableEvent).Event:Connect(function(which: string)
			if which == "Settings" and Title.up then
				Input.free = true
				if Title.keep then
					Title.keep()
				end
				if name then
					name.Visible = true
				end
				go("main", true)
			end
		end)
		local keys = UIS.InputBegan:Connect(function(io)
			if io.KeyCode == Enum.KeyCode.ButtonB and not Hud.menu then
				if at == "mode" then
					go("main", true)
				elseif at == "terms" then
					go(if page and page.solo then "main" else "mode", true)
				elseif at == "eyes" then
					go("terms", true)
				end
			end
		end)
		local over = Hud.over() :: ScreenGui
		local size = over.AbsoluteSize
		while not settled do
			local dt = task.wait()
			local f = tick_
			if f then
				Diagnostics.guard("title tick", f, dt)
			end
			if over.AbsoluteSize ~= size and on then
				size = over.AbsoluteSize
				go(at, false, true)
			end
		end
		shut:Disconnect()
		keys:Disconnect()
		-- it goes dark, and that's the last of the harbour
		Overlook.leave()
		clear()
		slide(name, name.Position, name.Position - UDim2.fromOffset(500, 0), 0, 0.3)
		if over_ and (mode ~= "coop" or not (Title.room and (Title.room :: Room).open)) then
			page = again()
		end
		tell(true)
		local from2 = os.clock()
		while Overlook.dip < 1 and os.clock() - from2 < 1 do
			task.wait()
		end
	end
end

-- was: what the county remembers of you, if it could be found. again: asks for a clean one, and waits for it
function Title.enter(was: any, again: () -> any)
	Diagnostics.guard("title", pass, was, again)
	-- and however that went, it's all put away
	Input.free = false
	pcall(function()
		GuiService.SelectedObject = nil
	end)
	for _, c in running do
		c:Disconnect()
	end
	table.clear(running)
	table.clear(slides)
	Overlook.heard = nil
	onRoom, tick_ = nil, nil
	for _, g in hidden do
		g.Enabled = true
	end
	table.clear(hidden)
	Hud.shade(true)
	Hud.public = mode == "coop"
	Title.up, Title.asking = false, false
	me:SetAttribute("In", true)
	if front then
		front:Destroy()
		front = nil
	end
end

-- And afterwards, from the settings: the same list. Whoever's county it is can change their mind; the rest can see what they're in
function Title.county()
	local r = Title.room
	local mine = r ~= nil and r.host == me.UserId
	local whose = ""
	for _, x in if r then r.list else {} do
		whose = if r and x.id == r.host then x.name else whose
	end
	local p = kit.sheet("Difficulty", if mine or whose == "" then "Difficulty" else whose .. "'s county", 440)
	local scroll = make("ScrollingFrame", p, { Name = "List", Position = UDim2.fromOffset(24, 56), Size = UDim2.new(1, -30, 1, -68), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = PAINT, ScrollBarImageTransparency = 0.4, ScrollingDirection = Enum.ScrollingDirection.Y, ClipsDescendants = true }) :: ScrollingFrame
	local asked: Terms.Set? = nil
	local list = Dials.new(scroll, 0, 446, Terms.now, not mine, function(set)
		asked = set
	end)
	scroll.CanvasSize = UDim2.fromOffset(0, list.high)
	-- it's settled when they've finished with it, not at every notch
	p.Destroying:Connect(function()
		if asked and not Terms.same(asked, Terms.now) then
			Net.Report:FireServer("terms", Terms.write(asked))
		end
	end)
end

return Title
