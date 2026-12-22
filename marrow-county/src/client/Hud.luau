--!strict
-- What little there is to read. Nearly everything about how you are is in your hands, your breath and your step; this
-- is for names of things, sounds you might have missed, and the voice on the radio.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared:WaitForChild("Items"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Input = require(script.Parent.Input)
local Settings = require(script.Parent.Settings)

local Hud = { chosen = Instance.new("BindableEvent"), used = Instance.new("BindableEvent"), menu = false }

local INK, DIM, RUST, BLACK = Color3.fromRGB(230, 226, 214), Color3.fromRGB(150, 147, 138), Color3.fromRGB(196, 104, 66), Color3.fromRGB(9, 10, 11)
local PLAIN = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Medium)
local LIGHT = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Light)
local TYPED = Font.new("rbxasset://fonts/families/SpecialElite.json")
local CARVED = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
local CHALK = Font.new("rbxasset://fonts/families/PermanentMarker.json")

local gui: ScreenGui, over: ScreenGui
local root: Frame
local unit = 1
local clock = 0

local prompt: Frame, key: TextLabel, verb: TextLabel, what: TextLabel, bar: Frame, barBack: Frame
local promptAlpha = 0
local nameTag: TextLabel
local chips: { { frame: TextButton, text: TextLabel, wear: Frame, line: Frame } } = {}
local chipRow: Frame, pockets: TextLabel
local chipAlpha, chipUntil = 0, 0
local radio: TextLabel
local radioText, radioAt, radioUntil = "", 0, 0
local hint: TextLabel
local hintUntil, hintAlpha = 0, 0
local hints: { { text: string, secs: number } } = {}
local note: TextLabel
local noteUntil, noteAlpha = 0, 0
local edges: { [string]: Frame } = {}
local hurtSide: { [string]: number } = { L = 0, R = 0, T = 0, B = 0 }
local loudLine: Frame
local loudWidth = 0
local black: Frame
local blackTo, blackRate = 0, 1
local captions: { { row: Frame, arrow: TextLabel, text: TextLabel, at: any, until_: number, live: boolean, said: string, alpha: number } } = {}
local bars: { [string]: Frame } = {}
local barsRow: Frame
local bag: any = nil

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

function Hud.start()
	local home = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = make("ScreenGui", home, { Name = "Hud", ResetOnSpawn = false, DisplayOrder = 3, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	over = make("ScreenGui", home, { Name = "Over", ResetOnSpawn = false, DisplayOrder = 20, ScreenInsets = Enum.ScreenInsets.None, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local wide = make("ScreenGui", home, { Name = "Edges", ResetOnSpawn = false, DisplayOrder = 1, ScreenInsets = Enum.ScreenInsets.None, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	root = make("Frame", wide, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true })
	for _, s in { "L", "R", "T", "B" } do
		edges[s] = edge(s)
	end
	black = make("Frame", over, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(), BorderSizePixel = 0, BackgroundTransparency = 0 })

	prompt = make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.7), Size = UDim2.fromOffset(260, 44), BackgroundTransparency = 1 })
	key = text(prompt, 18, PLAIN, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0.5, -8, 0.5, 0), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = BLACK, BackgroundTransparency = 0.35 })
	make("UICorner", key, { CornerRadius = UDim.new(0, 5) })
	make("UIStroke", key, { Color = INK, Thickness = 1.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Transparency = 0.4 })
	verb = text(prompt, 20, PLAIN, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.5, 2, 0.5, 0), Size = UDim2.fromOffset(200, 28), TextXAlignment = Enum.TextXAlignment.Left })
	what = text(prompt, 13, LIGHT, { AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0.5, 2, 0.5, 11), Size = UDim2.fromOffset(200, 18), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = DIM })
	barBack = make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.785), Size = UDim2.fromOffset(120, 3), BackgroundColor3 = BLACK, BackgroundTransparency = 0.4, BorderSizePixel = 0, Visible = false })
	bar = make("Frame", barBack, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = INK, BorderSizePixel = 0 })
	nameTag = text(gui, 15, PLAIN, { AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(240, 20) })

	loudLine = make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.fromOffset(0, 2), BackgroundColor3 = INK, BorderSizePixel = 0, BackgroundTransparency = 0.4 })

	chipRow = make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.fromOffset(340, 32), BackgroundTransparency = 1 })
	make("UIListLayout", chipRow, { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	for i = 1, 4 do
		local b = make("TextButton", chipRow, { Size = UDim2.fromOffset(78, 32), BackgroundColor3 = BLACK, BackgroundTransparency = 0.5, BorderSizePixel = 0, Text = "", AutoButtonColor = false, LayoutOrder = i })
		make("UICorner", b, { CornerRadius = UDim.new(0, 4) })
		local t = text(b, 14, PLAIN, { Size = UDim2.new(1, -8, 1, -6), Position = UDim2.fromOffset(4, 1), TextScaled = true })
		make("UITextSizeConstraint", t, { MaxTextSize = 14, MinTextSize = 8 })
		local line = make("Frame", b, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 4, 1, -3), Size = UDim2.new(1, -8, 0, 2), BackgroundColor3 = DIM, BorderSizePixel = 0, BackgroundTransparency = 0.7 })
		local wear = make("Frame", line, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK, BorderSizePixel = 0 })
		b.Activated:Connect(function()
			(Hud.chosen :: BindableEvent):Fire(i)
		end)
		chips[i] = { frame = b, text = t, wear = wear, line = line }
	end
	pockets = text(gui, 14, LIGHT, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -48), Size = UDim2.new(0.9, 0, 0, 18) })

	radio = text(gui, 19, TYPED, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.new(0.62, 0, 0, 60), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Bottom, TextColor3 = Color3.fromRGB(214, 206, 180) })
	hint = text(gui, 17, LIGHT, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.12), Size = UDim2.new(0.6, 0, 0, 44), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	note = text(gui, 16, PLAIN, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.58), Size = UDim2.new(0.6, 0, 0, 40), TextWrapped = true })

	for i = 1, 4 do
		local row = make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.9, -i * 20), Size = UDim2.fromOffset(260, 20), BackgroundTransparency = 1, Visible = false })
		local arrow = text(row, 14, PLAIN, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 14, 0.5, 0), Size = UDim2.fromOffset(20, 20), Text = "▲" })
		local t = text(row, 15, LIGHT, { Position = UDim2.fromOffset(30, 0), Size = UDim2.new(1, -30, 1, 0), TextXAlignment = Enum.TextXAlignment.Left })
		captions[i] = { row = row, arrow = arrow, text = t, at = nil, until_ = 0, live = false, said = "", alpha = 0 }
	end

	barsRow = make("Frame", gui, { Position = UDim2.new(0, 12, 0, 12), Size = UDim2.fromOffset(120, 60), BackgroundTransparency = 1, Visible = false })
	for i, n in { "blood", "wind", "food", "water" } do
		local l = text(barsRow, 11, LIGHT, { Position = UDim2.fromOffset(0, (i - 1) * 14), Size = UDim2.fromOffset(40, 12), Text = string.upper(n), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = DIM })
		l.TextStrokeTransparency = 1
		local back = make("Frame", barsRow, { Position = UDim2.fromOffset(42, (i - 1) * 14 + 5), Size = UDim2.fromOffset(70, 3), BackgroundColor3 = BLACK, BackgroundTransparency = 0.5, BorderSizePixel = 0 })
		bars[n] = make("Frame", back, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK, BorderSizePixel = 0 })
	end

	local gear = make("TextButton", gui, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 8), Size = UDim2.fromOffset(40, 32), BackgroundTransparency = 1, Text = "≡", TextSize = 26, FontFace = PLAIN, TextColor3 = INK, TextTransparency = 0.55 })
	gear.Activated:Connect(function()
		Hud.settings(not Hud.menu)
	end);

	(Ear.heard :: BindableEvent).Event:Connect(Hud.caption)
	local function size()
		unit = math.clamp(gui.AbsoluteSize.Y / 400, 0.8, 2.4)
	end
	size()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(size)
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

-- Something worth knowing, once
function Hud.hint(line: string, secs: number?)
	for _, h in hints do
		if h.text == line then
			return
		end
	end
	table.insert(hints, { text = line, secs = secs or 6 })
end
function Hud.clearHints()
	table.clear(hints)
	hintUntil = 0
end

function Hud.note(line: string, secs: number?)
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
end

local POCKET = { "plank", "nails", "rags", "tape", "medbox", "food", "water", "vinegar" }
local SHORT: { [string]: string } = { plank = "PLANKS", nails = "NAILS", rags = "BANDAGES", tape = "TAPE", medbox = "FIRST AID", food = "FOOD", water = "WATER", vinegar = "VINEGAR" }

function Hud.bag(b: any)
	bag = b
	for i, c in chips do
		local t = b.tools[i]
		local has = t and t.name ~= ""
		c.text.Text = if has then Items.all[t.name].label else ""
		c.wear.Size = UDim2.fromScale(if has then math.clamp(t.wear, 0, 1) else 0, 1)
		c.wear.BackgroundColor3 = if has and t.wear < 0.3 then RUST else INK
	end
	local out = {}
	for _, k in POCKET do
		local n = b.counts[k] or 0
		if n > 0 then
			table.insert(out, SHORT[k] .. " " .. n)
		end
	end
	pockets.Text = table.concat(out, "    ")
	chipUntil = math.max(chipUntil, clock + 3.2)
end
function Hud.showBag(secs: number)
	chipUntil = math.max(chipUntil, clock + secs)
end

function Hud.fade(to: number, secs: number)
	blackTo, blackRate = to, 1 / math.max(secs, 0.01)
end

local function keyName(): string
	return if Input.device == "pad" then "X" else "E"
end

function Hud.step(dt: number, view: { choice: any, progress: number, active: boolean })
	clock += dt
	-- the thing in front of you
	local c = view.choice
	local touch = Input.device == "touch"
	local show = c ~= nil and not Hud.menu
	promptAlpha += ((if show and not touch then 1 else 0) - promptAlpha) * math.min(1, dt * 14)
	if c then
		key.Text = keyName()
		verb.Text = c.verb
		what.Text = if c.label ~= "" and not touch then c.label else ""
	end
	prompt.Visible = promptAlpha > 0.03
	key.BackgroundTransparency = 1 - 0.65 * promptAlpha
	fade(key, promptAlpha)
	fade(verb, promptAlpha)
	fade(what, promptAlpha * 0.9);
	(key:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency = 1 - 0.6 * promptAlpha
	local named = false
	if c and touch and not Hud.menu and c.label ~= "" and not c.low then
		local cam = workspace.CurrentCamera
		local p, on = cam:WorldToViewportPoint(c.at)
		if on then
			named = true
			nameTag.Position = UDim2.fromOffset(math.clamp(p.X, 130, cam.ViewportSize.X - 130) - gui.AbsolutePosition.X, math.clamp(p.Y, 60, cam.ViewportSize.Y * 0.62) - gui.AbsolutePosition.Y - 14)
			nameTag.Text = c.label
		end
	end
	fade(nameTag, if named then 0.9 else 0)
	barBack.Visible = view.active and view.progress > 0.01 and view.progress < 1
	bar.Size = UDim2.fromScale(view.progress, 1)

	-- tools
	local wantChips = if clock < chipUntil or Hud.menu then 1 else (if touch then 0.42 else 0)
	chipAlpha += (wantChips - chipAlpha) * math.min(1, dt * 7)
	chipRow.Visible = chipAlpha > 0.03
	for i, x in chips do
		local mine = bag and bag.hand == i
		local has = bag and bag.tools[i] and bag.tools[i].name ~= ""
		x.frame.Visible = has or mine or false
		x.frame.BackgroundTransparency = 1 - chipAlpha * (if mine then 0.62 else 0.36)
		x.text.TextTransparency = 1 - chipAlpha * (if mine then 1 else 0.62)
		x.text.TextStrokeTransparency = 1
		x.line.BackgroundTransparency = 1 - 0.3 * chipAlpha
		x.wear.BackgroundTransparency = 1 - chipAlpha * (if mine then 0.95 else 0.5)
	end
	fade(pockets, if clock < chipUntil then chipAlpha * 0.9 else 0)

	-- the radio, typed as it's spoken
	if clock < radioUntil + 0.7 then
		radio.Text = string.sub(radioText, 1, math.floor((clock - radioAt) * 26))
		fade(radio, if clock > radioUntil then 1 - (clock - radioUntil) / 0.7 else 1)
	else
		fade(radio, 0)
	end
	-- hints wait their turn
	if clock > hintUntil and hintAlpha < 0.05 then
		local h = table.remove(hints, 1)
		if h then
			hint.Text = h.text
			hintUntil = clock + h.secs
		end
	end
	hintAlpha += ((if clock < hintUntil and not Hud.menu then 1 else 0) - hintAlpha) * math.min(1, dt * 5)
	fade(hint, hintAlpha)
	noteAlpha += ((if clock < noteUntil then 1 else 0) - noteAlpha) * math.min(1, dt * 9)
	fade(note, noteAlpha)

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
			s.row.Position = UDim2.new(0.5, 0, if touch then 0.93 else 0.9, -34 - i * 19)
		end
	end

	-- how loud you're being
	local loud = if Settings.captions then math.clamp((Body.loudness() - 26) / 58, 0, 1) else 0
	loudWidth += (loud - loudWidth) * math.min(1, dt * (if loud > loudWidth then 30 else 5))
	loudLine.Size = UDim2.fromOffset(loudWidth * 260 * unit, 2)
	loudLine.BackgroundTransparency = 1 - math.min(0.75, loudWidth * 2)
	loudLine.BackgroundColor3 = INK:Lerp(RUST, math.clamp(loudWidth * 1.7 - 0.7, 0, 1))

	-- the edges of sight: black when you're failing, dark red where the blow came from
	local low = math.clamp((45 - Body.hp) / 45, 0, 1)
	local base = 0.16 + 0.5 * low + 0.25 * math.max(0, Body.effort - 0.7) + 0.5 * Body.dying + 0.4 * Body.leaning + 0.3 * Body.daze + (if Body.held then 0.12 else 0)
	for k, f in edges do
		hurtSide[k] = math.max(0, hurtSide[k] - dt * 0.9)
		local h = hurtSide[k]
		f.BackgroundColor3 = Color3.new(0.02, 0.02, 0.022):Lerp(Color3.fromRGB(70, 6, 8), math.clamp(h * 1.6, 0, 1))
		f.BackgroundTransparency = 1 - math.clamp(base + h * 0.6, 0, 0.94)
	end
	black.BackgroundTransparency += math.clamp((1 - blackTo) - black.BackgroundTransparency, -dt * blackRate, dt * blackRate)
	black.Visible = black.BackgroundTransparency < 0.995

	barsRow.Visible = Settings.hud
	if Settings.hud then
		bars.blood.Size = UDim2.fromScale(math.clamp(Body.hp / 100, 0, 1), 1)
		bars.wind.Size = UDim2.fromScale(math.clamp(1 - Body.effort, 0, 1), 1)
		bars.food.Size = UDim2.fromScale(math.clamp(Body.food, 0, 1), 1)
		bars.water.Size = UDim2.fromScale(math.clamp(Body.water_, 0, 1), 1)
	end
end

-- Panels --------------------------------------------------------------------------------------------------------------

local function button(parent: Instance, label: string, set: { [string]: any }): TextButton
	local b = make("TextButton", parent, { BackgroundColor3 = Color3.fromRGB(24, 25, 26), BackgroundTransparency = 0.15, BorderSizePixel = 0, Text = label, FontFace = PLAIN, TextColor3 = INK, TextSize = 18, AutoButtonColor = true })
	make("UICorner", b, { CornerRadius = UDim.new(0, 5) })
	for k, v in set do
		b[k] = v
	end
	return b
end

local function slider(parent: Instance, get: () -> number, put: (number) -> (), set: { [string]: any }): Frame
	-- 0..1, by tap or drag, or left and right with a controller
	local f = make("TextButton", parent, { Text = "", BackgroundColor3 = Color3.fromRGB(34, 35, 36), BorderSizePixel = 0, AutoButtonColor = false })
	make("UICorner", f, { CornerRadius = UDim.new(0, 4) })
	for k, v in set do
		f[k] = v
	end
	local fill = make("Frame", f, { Size = UDim2.fromScale(get(), 1), BackgroundColor3 = Color3.fromRGB(150, 146, 134), BorderSizePixel = 0 })
	make("UICorner", fill, { CornerRadius = UDim.new(0, 4) })
	local drag = false
	local function at(x: number)
		local v = math.clamp((x - f.AbsolutePosition.X) / math.max(1, f.AbsoluteSize.X), 0, 1)
		put(v)
		fill.Size = UDim2.fromScale(v, 1)
	end
	f.InputBegan:Connect(function(io)
		local t = io.UserInputType
		if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 then
			drag = true
			at(io.Position.X)
		elseif io.KeyCode == Enum.KeyCode.DPadLeft or io.KeyCode == Enum.KeyCode.DPadRight then
			local v = math.clamp(get() + (if io.KeyCode == Enum.KeyCode.DPadRight then 0.1 else -0.1), 0, 1)
			put(v)
			fill.Size = UDim2.fromScale(v, 1)
		end
	end)
	UIS.InputChanged:Connect(function(io)
		if drag and (io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseMovement) then
			at(io.Position.X)
		end
	end)
	UIS.InputEnded:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			drag = false
		end
	end)
	return f
end

local panel: Frame?

function Hud.settings(open: boolean)
	Hud.menu = open
	Input.free = open
	Input.enabled = not open
	if panel then
		panel:Destroy()
		panel = nil
	end
	if not open then
		return
	end
	local p = make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(460, 318), BackgroundColor3 = BLACK, BackgroundTransparency = 0.12, BorderSizePixel = 0, ZIndex = 5 })
	panel = p
	make("UICorner", p, { CornerRadius = UDim.new(0, 8) })
	make("UIScale", p, { Scale = math.clamp(gui.AbsoluteSize.Y / 350, 0.7, 1.6) })
	text(p, 20, CARVED, { Position = UDim2.fromOffset(20, 12), Size = UDim2.fromOffset(300, 26), Text = "Settings", TextXAlignment = Enum.TextXAlignment.Left })
	local y = 48
	local function row(label: string): number
		text(p, 15, LIGHT, { Position = UDim2.fromOffset(20, y), Size = UDim2.fromOffset(190, 24), Text = label, TextXAlignment = Enum.TextXAlignment.Left })
		y += 27
		return y - 27
	end
	local function slide(label: string, get: () -> number, put: (number) -> ())
		local at = row(label)
		slider(p, get, put, { Position = UDim2.fromOffset(220, at + 3), Size = UDim2.fromOffset(220, 18) })
	end
	local function choice(label: string, names: { string }, get: () -> number, put: (number) -> ())
		local at = row(label)
		local b = button(p, names[get()], { Position = UDim2.fromOffset(220, at + 1), Size = UDim2.fromOffset(220, 22), TextSize = 14 })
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
	choice("Blood", { "Full", "Less", "Off" }, function()
		return if S.blood >= 1 then 1 elseif S.blood > 0 then 2 else 3
	end, function(i)
		S.blood = if i == 1 then 1 elseif i == 2 then 0.5 else 0
	end)
	choice("Sound captions and loudness line", { "On", "Off" }, function()
		return if S.captions then 1 else 2
	end, function(i)
		S.captions = i == 1
	end)
	choice("Vibration", { "On", "Off" }, function()
		return if S.haptics then 1 else 2
	end, function(i)
		S.haptics = i == 1
	end)
	choice("Condition bars", { "Off", "On" }, function()
		return if S.hud then 2 else 1
	end, function(i)
		S.hud = i == 2
	end)
	choice("Look up and down", { "Normal", "Inverted" }, function()
		return if S.lookY < 0 then 2 else 1
	end, function(i)
		S.lookY = if i == 2 then -1 else 1
	end)
	local close = button(p, "BACK", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 12), Size = UDim2.fromOffset(90, 26), TextSize = 15 })
	close.Activated:Connect(function()
		Hud.settings(false)
	end)
	if Input.device == "pad" then
		game:GetService("GuiService").SelectedObject = close
	end
end

-- The first thing anyone sees. Returns once they've chosen to go in.
local title: Frame, titleBar: Frame

function Hud.loading()
	title = make("Frame", over, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(6, 7, 8), BorderSizePixel = 0, ZIndex = 2 })
	text(title, 46, CARVED, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromScale(0.9, 0.16), Text = "MARROW COUNTY", TextScaled = true, ZIndex = 3 })
	text(title, 17, TYPED, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.8, 0.08), Text = "everything here is listening", TextColor3 = DIM, ZIndex = 3 })
	local back = make("Frame", title, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.64), Size = UDim2.new(0.3, 0, 0, 2), BackgroundColor3 = Color3.fromRGB(40, 40, 40), BorderSizePixel = 0, ZIndex = 3 })
	titleBar = make("Frame", back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 3 })
	game:GetService("ReplicatedFirst"):RemoveDefaultLoadingScreen()
end

function Hud.progress(k: number)
	if titleBar then
		titleBar.Size = UDim2.fromScale(math.clamp(k, 0, 1), 1)
	end
end

function Hud.enter()
	local go = Instance.new("BindableEvent")
	for _, c in title:GetChildren() do
		c:Destroy()
	end
	Input.free = true
	local p = make("Frame", title, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(560, 330), BackgroundTransparency = 1, ZIndex = 3 })
	make("UIScale", p, { Scale = math.clamp(over.AbsoluteSize.Y / 350, 0.7, 2) })
	text(p, 30, CARVED, { Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(560, 40), Text = "MARROW COUNTY", ZIndex = 3 })
	text(p, 15, LIGHT, { Position = UDim2.fromOffset(0, 46), Size = UDim2.fromOffset(560, 22), Text = "Slide until the left door is lost in the dark and the middle one is only just there.", TextColor3 = DIM, ZIndex = 3 })
	local doors = {}
	for i, k in { 0.028, 0.062, 0.14 } do
		local f = make("Frame", p, { Position = UDim2.fromOffset(150 + (i - 1) * 100, 78), Size = UDim2.fromOffset(60, 92), BorderSizePixel = 0, ZIndex = 3 })
		make("Frame", f, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.52, 0), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = Color3.fromRGB(6, 7, 8), BorderSizePixel = 0, ZIndex = 4 })
		doors[i] = { f = f, k = k }
	end
	local function paint()
		for _, d in doors do
			local v = math.clamp(d.k * 2 ^ (Settings.bright * 1.2), 0, 1)
			d.f.BackgroundColor3 = Color3.new(v, v, v * 0.94)
		end
	end
	paint()
	slider(p, function()
		return (Settings.bright + 1) / 2
	end, function(v)
		Settings.bright = v * 2 - 1
		paint()
	end, { Position = UDim2.fromOffset(150, 184), Size = UDim2.fromOffset(260, 20), ZIndex = 4 })
	local cap = button(p, "", { Position = UDim2.fromOffset(110, 220), Size = UDim2.fromOffset(340, 30), TextSize = 15, ZIndex = 4 })
	local function label()
		cap.Text = "Sound captions:  " .. (if Settings.captions then "ON" else "OFF")
	end
	label()
	cap.Activated:Connect(function()
		Settings.captions = not Settings.captions
		label()
	end)
	local start = button(p, "GO IN", { Position = UDim2.fromOffset(180, 264), Size = UDim2.fromOffset(200, 42), TextSize = 22, ZIndex = 4, BackgroundColor3 = Color3.fromRGB(58, 42, 34) })
	text(p, 13, LIGHT, { Position = UDim2.fromOffset(0, 312), Size = UDim2.fromOffset(560, 18), Text = "Headphones help. So does the dark.", TextColor3 = DIM, ZIndex = 3 })
	start.Activated:Connect(function()
		go:Fire()
	end)
	if UIS.GamepadEnabled then
		pcall(function()
			game:GetService("GuiService").SelectedObject = start
		end)
	end
	go.Event:Wait()
	Input.free = false
	pcall(function()
		game:GetService("GuiService").SelectedObject = nil
	end)
	title:Destroy()
	go:Destroy()
end

Hud.CHALK = CHALK

return Hud
