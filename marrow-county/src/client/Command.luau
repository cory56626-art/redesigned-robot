--!strict
-- The test panel: everything there is for trying the game out with. It stands at the right of the screen, so there's still a
-- thumb left to walk with, and folds away to a tab. Nobody has one unless the server says they may; and whatever's on it
-- that isn't only a matter of what you can see is asked for, not done (Command, on the server, looks at who's asking).
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stats = game:GetService("Stats")
local UIS = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local County = require(Shared:WaitForChild("County"))
local Day = require(Shared:WaitForChild("Day"))
local Finish = require(Shared:WaitForChild("Finish"))
local Items = require(Shared:WaitForChild("Items"))
local Lessons = require(Shared:WaitForChild("Lessons"))
local Net = require(Shared:WaitForChild("Net"))
local Ways = require(Shared:WaitForChild("Paths"))
local Body = require(script.Parent.Body)
local Breath = require(script.Parent.Breath)
local Ear = require(script.Parent.Ear)
local Hands = require(script.Parent.Hands)
local Herd = require(script.Parent.Herd)
local Hud = require(script.Parent.Hud)
local Input = require(script.Parent.Input)
local Paths = require(script.Parent.Paths)
local Quality = require(script.Parent.Quality)
local Sky = require(script.Parent.Sky)
local Trees = require(script.Parent.Trees)
local Hides = require(script.Parent.Hides)
local Mist = require(script.Parent.Mist)
local Loose = require(script.Parent.Loose)

local make, text, button, slider = Hud.kit.make, Hud.kit.text, Hud.kit.button, Hud.kit.slider
local ROAD, INK, DIM, RUST, BLACK, PAINT, SIGN = Hud.kit.ROAD, Hud.kit.INK, Hud.kit.DIM, Hud.kit.RUST, Hud.kit.BLACK, Hud.kit.PAINT, Hud.kit.SIGN
local AMBER, GREEN = Color3.fromRGB(226, 176, 92), Color3.fromRGB(150, 188, 132)

local Command = {
	rank = nil :: string?, -- owner or tester; or nothing, for nearly everybody
	open = false,
	state = {} :: any, -- how things stand, as far as the server's concerned
}

-- what's been turned on that's nobody's business but yours
local mine = { tireless = false, bright = false, walls = false, stats = false, clear = false }
local fast, many, after = 40, 1, false
local tab = "SPAWN"

local WIDE, EDGE = 300, 8 -- how wide the panel is, and what's in it from the sides
local HIGH: { [string]: number } = { wendigo = 14.4, goat = 4.4, doorman = 8.6, stander = 8.2, wrack = 2.4, lodger = 6, climber = 6 }
local FLAT, UP = Vector3.new(1, 0, 1), Vector3.yAxis

local gui: ScreenGui?, over: ScreenGui
local page: Frame, scale: UIScale, panel: TextButton, stub: TextButton, info: TextLabel, foot: TextLabel, dot: Frame
local tabs: { [string]: TextButton } = {}
local sheets: { [string]: ScrollingFrame } = {}
local fresh: { () -> () } = {} -- whatever has to be put right when something's been turned on or off
local lifts: Frame, readout: TextLabel
local footUntil, clock = 0, 0
local looking: TextLabel

local function ask(what: string, ...: any)
	Net.Command:FireServer(what, ...)
end

local function say(line: string)
	foot.Text, footUntil = line, clock + 6
end

local function refresh()
	for _, f in fresh do
		f()
	end
end

-- What you're looking at ------------------------------------------------------------------------------------------------------

-- where your eyes meet the ground; or a little way off, if they don't meet anything while it's still near enough to see
local function ahead(): Vector3
	local from, way = Body.cf.Position, Body.cf.LookVector
	local hit = Body.cast(from, way * (if Body.aloft then 200 else 60))
	local at: Vector3
	if hit then
		at = hit.Position + hit.Normal * (if hit.Normal.Y > 0.6 then 0.4 else 1.8) -- (at the foot of a wall, not in it)
	else
		local f = way * FLAT
		at = from + (if f.Magnitude > 0.05 then f.Unit else Body.heading(Body.yaw)) * 26 + UP * 12
	end
	local floor = Body.cast(at + UP * 0.2, -UP * 300)
	return if floor then floor.Position else at
end

-- the one nearest the middle of the screen, if any of them's near it
local function looked(): any
	local from, way = Body.cf.Position, Body.cf.LookVector
	local best: any, least = nil, 0.05
	for _, o in Herd.all do
		local high = if o.down or o.dead then 1.5 else HIGH[o.kind] or 6
		local d = o.pos + UP * (high / 2) - from
		if d.Magnitude < 160 then
			local off = math.acos(math.clamp(d.Unit:Dot(way), -1, 1)) - (0.4 * high + 0.6) / math.max(d.Magnitude, 1)
			if off < least then
				best, least = o, off
			end
		end
	end
	return best
end

local MOODS: { [string]: string } = {
	idle = "hasn't noticed", curious = "listening", hunt = "hunting", attack = "attacking", bash = "breaking in", charge = "charging", work = "working", root = "standing", stalk = "coming",
	creep = "creeping", froze = "froze", rear = "rearing up", clutch = "reaching", loom = "over somebody", cower = "keeping its head down",
}
local TAME: { [string]: string } = { idle = "calm", work = "grazing", curious = "heard something", rear = "at a tree", hunt = "running", clutch = "caught" }

local function health(o: any): (number, number)
	local s = o.snaps[#o.snaps]
	return if s then s.hp else 1, if s then s.limp else 0
end

local function described(o: any): (string, Color3)
	local hp, limp = health(o)
	if o.kind == "goat" then
		return if limp > 0 then string.format("bitten, %d%% stone", limp * 100) else TAME[o.mood] or "calm", if limp > 0 then RUST else GREEN
	elseif o.down then
		return "down", DIM
	end
	local hot = o.mood == "hunt" or o.mood == "attack" or o.mood == "bash" or o.mood == "charge" or o.mood == "stalk" or o.mood == "loom"
	return MOODS[o.mood] or o.mood, if hot then RUST elseif o.mood == "curious" or hp < 0.35 then AMBER else PAINT
end

-- Marks on the world: who's where, and what's been heard ------------------------------------------------------------------------

type Mark = { frame: Frame, name: TextLabel, line: TextLabel, bar: Frame }
local marks: { Mark } = {}
local spots: { { x: number, y: number } } = {} -- where there's one already, this time round
local sounds: { { at: Vector3, label: TextLabel, born: number } } = {}
local lit: { [number]: Highlight } = {}

local function mark(i: number): Mark
	local m = marks[i]
	if not m then
		local f = make("Frame", over, { AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(170, 40), BackgroundTransparency = 1, Visible = false })
		local name = text(f, 15, ROAD, { Size = UDim2.new(1, 0, 0, 17), TextStrokeTransparency = 0.35 })
		local line = text(f, 13, ROAD, { Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 14), TextStrokeTransparency = 0.35 })
		local back = make("Frame", f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 33), Size = UDim2.fromOffset(54, 3), BackgroundColor3 = BLACK, BackgroundTransparency = 0.3, BorderSizePixel = 0 })
		local bar = make("Frame", back, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK, BorderSizePixel = 0 })
		m = { frame = f, name = name, line = line, bar = bar }
		marks[i] = m
	end
	return m
end

-- Several of them stood together: each name goes above the last, and not on top of it. Never off the top, however tall it
-- is or however near
local function clear(x: number, y: number): number
	y = math.max(y, 92)
	for _ = 1, 8 do
		local moved = false
		for _, s in spots do
			if math.abs(s.x - x) < 78 and math.abs(s.y - y) < 36 then
				y, moved = s.y - 37, true
			end
		end
		if not moved then
			break
		end
	end
	table.insert(spots, { x = x, y = y })
	return y
end

local function heard(at: Vector3, level: number, kind: string, ears: number)
	local label = text(over, 14, ROAD, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(180, 18), TextStrokeTransparency = 0.35, Text = string.format("%s %d%s", kind, level, if ears > 0 then " · heard by " .. ears else ""), TextColor3 = if ears > 0 then RUST else PAINT })
	table.insert(sounds, { at = at, label = label, born = clock })
	if #sounds > 24 then
		(table.remove(sounds, 1) :: any).label:Destroy()
	end
end

local function overlay()
	local cam = workspace.CurrentCamera
	local n = 0
	table.clear(spots)
	if mine.walls then
		local from = Body.cf.Position
		for id, o in Herd.all do
			local far = (o.pos - from).Magnitude
			local h = lit[id]
			if o.dead or far > 420 then
				if h then
					h:Destroy()
					lit[id] = nil
				end
				continue
			end
			local said, color = described(o)
			-- the shape of it, through whatever's in the way
			if far < 260 and not h and o.mesh then
				pcall(function()
					h = make("Highlight", over, { Adornee = o.mesh, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, FillTransparency = 0.8, OutlineTransparency = 0.25 })
					lit[id] = h :: Highlight
				end)
			end
			if h then
				h.FillColor, h.OutlineColor, h.Enabled = color, color, far < 280
			end
			local p, on = cam:WorldToViewportPoint(o.pos + UP * (if o.down then 2.4 else (HIGH[o.kind] or 6.2) + 0.8))
			if on and n < 40 then
				n += 1
				local m = mark(n)
				local hp = health(o)
				m.frame.Visible, m.frame.Position, m.frame.ZIndex = true, UDim2.fromOffset(p.X, clear(p.X, p.Y)), 1000 - math.floor(far)
				m.name.Text, m.name.TextColor3 = string.upper(o.kind) .. string.format("  %d", far), color
				m.line.Text, m.line.TextColor3 = said, INK
				m.bar.Size, m.bar.BackgroundColor3 = UDim2.fromScale(math.clamp(hp, 0, 1), 1), color
			end
		end
	end
	for id, h in lit do
		if not mine.walls or not Herd.all[id] then
			h:Destroy()
			lit[id] = nil
		end
	end
	for i = n + 1, #marks do
		marks[i].frame.Visible = false
	end
	for i = #sounds, 1, -1 do
		local s = sounds[i]
		local age = clock - s.born
		if age > 1.6 then
			s.label:Destroy()
			table.remove(sounds, i)
		else
			local p, on = cam:WorldToViewportPoint(s.at + UP * (0.6 + age * 1.6))
			s.label.Visible, s.label.Position = on, UDim2.fromOffset(p.X, p.Y)
			local gone = math.clamp((age - 0.8) / 0.8, 0, 1)
			s.label.TextTransparency, s.label.TextStrokeTransparency = gone, 0.35 + 0.65 * gone
		end
	end
end

-- Daylight, or what passes for it ---------------------------------------------------------------------------------------------

local shadows: boolean? = nil -- whether there were any, before
local GREY = Color3.new(0.74, 0.74, 0.74)

local function light()
	if mine.bright then
		if shadows == nil then
			shadows = Lighting.GlobalShadows
		end
		Lighting.GlobalShadows = false
		Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.Brightness, Lighting.ExposureCompensation = GREY, GREY, 1.7, 0.1 + Sky.lift
		local air, grade = Lighting:FindFirstChild("Air") :: any, Lighting:FindFirstChild("Grade") :: any
		if air then
			air.Density, air.Haze, air.Glare = 0, 0, 0
		end
		if grade then
			grade.Saturation, grade.Contrast, grade.Brightness, grade.TintColor = 0, 0, 0, Color3.new(1, 1, 1)
		end
	elseif shadows ~= nil then
		-- (Sky puts the rest of it back by itself)
		Lighting.GlobalShadows, shadows = shadows :: boolean, nil
	end
end

-- The panel itself --------------------------------------------------------------------------------------------------------------

local function press(b: TextButton, f: () -> ())
	b.Activated:Connect(function()
		Ear.play("Switch", nil, { vol = 0.3 })
		f()
	end)
end

local function fitText(obj: TextLabel | TextButton, maxSz: number, minSz: number?, padL: number?, padR: number?)
	obj.TextScaled = true
	make("UITextSizeConstraint", obj, { MaxTextSize = maxSz, MinTextSize = minSz or 8 })
	if padL or padR then
		make("UIPadding", obj, { PaddingLeft = UDim.new(0, padL or 0), PaddingRight = UDim.new(0, padR or 0) })
	end
end

type Flow = { on: ScrollingFrame, y: number }
local ACROSS = WIDE - 2 * EDGE - 6 -- (and room for the bar at the side)

-- on or off comes two to a row, and this is which of them's next. Anything else starts on a row of its own
local side = 0
local function clear(f: Flow)
	if side == 1 then
		side = 0
		f.y += 37
	end
end

local function head(f: Flow, label: string): TextLabel
	clear(f)
	f.y += 4
	local t = text(f.on, 13, ROAD, { Position = UDim2.fromOffset(2, f.y), Size = UDim2.fromOffset(ACROSS, 15), Text = label, TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
	f.y += 18
	return t
end

-- so many to a row
local function grid(f: Flow, across: number, list: { { label: string, go: () -> () } })
	clear(f)
	local wide = (ACROSS - 5 * (across - 1)) / across
	for i, x in list do
		local b = button(f.on, x.label, { Position = UDim2.fromOffset((i - 1) % across * (wide + 5), f.y + (i - 1) // across * 37), Size = UDim2.fromOffset(wide, 32), TextSize = 14, TextWrapped = false })
		fitText(b, 14, 7, 4, 4)
		press(b, x.go)
	end
	f.y += math.ceil(#list / across) * 37
end

-- on or off, two to a row. more: there's another to go beside it
local function switch(f: Flow, label: string, get: () -> boolean, put: (boolean) -> (), more: boolean?)
	local wide = (ACROSS - 5) / 2
	local b = button(f.on, label, { Position = UDim2.fromOffset(side * (wide + 5), f.y), Size = UDim2.fromOffset(if more or side == 1 then wide else ACROSS, 32), TextSize = 14 })
	fitText(b, 14, 8, 20, 6)
	local lamp = make("Frame", b, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(7, 7), BorderSizePixel = 0 })
	make("UICorner", lamp, { CornerRadius = UDim.new(0.5, 0) })
	local function show()
		local on = get()
		b.BackgroundColor3, b.TextColor3 = if on then SIGN else Color3.fromRGB(30, 32, 32), if on then PAINT else INK
		lamp.BackgroundColor3 = if on then Color3.fromRGB(150, 220, 130) else Color3.fromRGB(70, 72, 70)
	end
	press(b, function()
		put(not get())
		refresh()
	end)
	table.insert(fresh, show)
	show()
	if more then
		side = 1
	else
		side = 0
		f.y += 37
	end
end

local function slide(f: Flow, label: string, get: () -> number, put: (number) -> (), shown: () -> string)
	clear(f)
	local name = text(f.on, 15, ROAD, { Position = UDim2.fromOffset(2, f.y), Size = UDim2.fromOffset(112, 30), Text = label, TextXAlignment = Enum.TextXAlignment.Left })
	local function show()
		name.Text = label .. "  " .. shown()
	end
	slider(f.on, get, function(v: number)
		put(v)
		show()
	end, { Position = UDim2.fromOffset(124, f.y), Size = UDim2.fromOffset(ACROSS - 134, 30) })
	show()
	f.y += 35
end

-- something that's on or off on the server
local function theirs(what: string): (() -> boolean, (boolean) -> ())
	return function()
		return Command.state[what] == true
	end, function(on: boolean)
		Command.state[what] = on
		ask(what, on)
	end
end

local function own(what: string): (() -> boolean, (boolean) -> ())
	return function()
		return (mine :: any)[what]
	end, function(on: boolean)
		(mine :: any)[what] = on
	end
end

local PAGES: { [string]: (f: Flow) -> () } = {}

function PAGES.SPAWN(f: Flow)
	-- how many
	fitText(text(f.on, 14, ROAD, { Position = UDim2.fromOffset(2, f.y), Size = UDim2.fromOffset(74, 32), Text = "HOW MANY", TextXAlignment = Enum.TextXAlignment.Left }), 14, 8)
	local count = text(f.on, 18, ROAD, { Position = UDim2.fromOffset(116, f.y), Size = UDim2.fromOffset(26, 32), Text = "1", TextColor3 = PAINT })
	for i, by in { -1, 1 } do
		press(button(f.on, if by < 0 then "–" else "+", { Position = UDim2.fromOffset(if i == 1 then 82 else 144, f.y), Size = UDim2.fromOffset(32, 32), TextSize = 20 }), function()
			many = math.clamp(many + by, 1, 10)
			count.Text = tostring(many)
		end)
	end
	local b = button(f.on, "", { Position = UDim2.fromOffset(182, f.y), Size = UDim2.fromOffset(ACROSS - 182, 32), TextSize = 14 })
	fitText(b, 14, 8, 4, 4)
	local function show()
		b.Text = if after then "AFTER ME" else "JUST THERE"
		b.BackgroundColor3 = if after then RUST else Color3.fromRGB(30, 32, 32)
	end
	press(b, function()
		after = not after
		show()
	end)
	show()
	f.y += 37
	local list = {}
	for _, x in {
		{ "FRESH", "fresh" }, { "RESIDENT", "resident" }, { "CRUSTED", "crusted" }, { "DOWSER", "dowser" }, { "STANDER", "stander" }, { "CLIMBER", "climber" }, { "LODGER", "lodger" }, { "DOORMAN", "doorman" }, { "WRACK", "wrack" }, { "WENDIGO", "wendigo" }, { "SEARCHER", "searcher" }, { "REPEATER", "repeater" }, { "BELLWETHER", "bellwether" },
		{ "GOATS", "goats" }, { "BITTEN GOAT", "bitten" }, { "GOAT TURNS", "turning" },
	} do
		table.insert(list, {
			label = x[1], go = function()
				ask("spawn", x[2], many, ahead(), after)
			end,
		})
	end
	grid(f, 3, list)
	looking = head(f, "LOOK STRAIGHT AT ONE")
	local function one(how: string): () -> ()
		return function()
			local o = looked()
			ask("one", how, if o then o.id else 0)
		end
	end
	grid(f, 2, { { label = "KILL IT", go = one("kill") }, { label = "REMOVE IT", go = one("gone") } })
	grid(f, 1, { { label = "MAKE THE REPEATER SAY IT", go = function()
		ask("say")
	end } })
	head(f, "ALL OF THEM")
	grid(f, 2, {
		{ label = "KILL ALL", go = function()
			ask("all", "kill")
		end }, { label = "REMOVE ALL", go = function()
			ask("all", "gone")
		end },
	})
	local get, put = theirs("still")
	switch(f, "FREEZE", get, put, true)
	get, put = theirs("calm")
	switch(f, "NO NEW ONES", get, put)
end

function PAGES.YOU(f: Flow)
	switch(f, "FLY", function()
		return Body.aloft ~= nil
	end, function(on: boolean)
		Body.soar(if on then fast else nil)
	end, true)
	local get, put = theirs("god")
	switch(f, "NO DAMAGE", get, put)
	get, put = theirs("ghost")
	switch(f, "UNNOTICED", get, put, true)
	get, put = own("tireless")
	switch(f, "NEVER TIRED", get, put)
	slide(f, "FLY SPEED", function()
		return (fast - 8) / 132
	end, function(v)
		fast = 8 + v * 132
		if Body.aloft then
			Body.soar(fast)
		end
	end, function()
		return tostring(math.round(fast))
	end)
	grid(f, 1, { { label = "HEAL ME", go = function()
		ask("heal")
	end } })
	head(f, "THE SET")
	local how = {}
	for _, x in { { "NONE", "none" }, { "JUST CAUGHT", "bitten" }, { "EARLY", "early" }, { "HALFWAY", "half" }, { "LATE", "late" } } do
		table.insert(how, { label = x[1], go = function()
			ask("set", x[2])
		end })
	end
	table.insert(how, { label = "+ VINEGAR", go = function()
		ask("give", "vinegar")
	end })
	grid(f, 3, how)
	for _, way in Ways.all do
		head(f, way.label)
		-- (a row to itself: the buttons under it start wherever this one leaves off)
		switch(f, "PLAY AS " .. way.label, function()
			return Paths.on and Paths.known ~= nil and (Paths.known :: Ways.Known).id == way.id
		end, function(on: boolean)
			ask("path", if on then "on" else "off", way.id)
		end)
		local them = {}
		for _, x in { { "+1 POINT", "point" }, { "COLD AND READY", "ready" }, { "LEARN IT ALL", "all" }, { "START AGAIN", "again" } } do
			table.insert(them, { label = x[1], go = function()
				ask("path", x[2], way.id)
			end })
		end
		grid(f, 2, them)
	end
	head(f, "GO TO")
	local list = {}
	local away = County.land() == "ellery"
	for _, x in if away then { "JETTY", "WAITING ROOM", "LOCK", "CAMP", "GATE", "RIVER" } else { "START", "BRIDGE", "FARM", "TOWN", "HARBOUR", "POINT" } do
		table.insert(list, { label = x, go = function()
			ask("go", string.lower(x))
		end })
	end
	grid(f, 3, list)
	list = { { label = "WHERE I'M LOOKING", go = function()
		ask("go", ahead())
	end } }
	if Command.rank == "owner" then
		table.insert(list, { label = "BRING EVERYONE", go = function()
			ask("bring")
		end })
	end
	grid(f, #list, list)
	head(f, "GIVE ME")
	list = {}
	for _, x in { "hammer", "crowbar", "wrench", "hatchet", "machete", "bat", "axe", "spade", "sledge", "boathook", "flare", "fuel", "bottle", "crackers", "firejar", "nailbomb", "echotin", "handbell", "clapper", "nails", "plank", "rags", "medbox", "food", "water", "tape", "vinegar", "headlamp", "hardhatlamp", "gun38", "pipe38", "nailgun", "flaregun", "gun12", "rifle", "lever", "crossbow", "arrows", "blunts", "round38", "shell12", "round762", "pipe", "leg", "haft", "pole", "weight", "saw", "knife", "wire", "pipe_weight", "haft_saw", "pole_knife", "bat_spikes", "cord", "lampoil", "oar", "tar", "sailcloth" } do
		local item = Items.all[x]
		table.insert(list, { label = if x == "sledge" then "SLEDGE" elseif x == "wrench" then "WRENCH" elseif item then item.label else string.upper(x), go = function()
			ask("give", x)
		end })
	end
	grid(f, 3, list)
end

function PAGES.WORLD(f: Flow)
	local get, put = own("bright")
	switch(f, "FULL BRIGHT", get, put)
	slide(f, "BRIGHTER", function()
		return Sky.lift / 4
	end, function(v)
		Sky.lift = v * 4
	end, function()
		return "+" .. string.format("%.1f", Sky.lift)
	end)
	head(f, "TIME")
	local list = {}
	for _, x in { { "MORNING", "morning" }, { "NOON", "noon" }, { "DUSK", "dusk" }, { "NIGHT", "night" }, { "+1 HOUR", "more" }, { "+1 DAY", "day" } } do
		table.insert(list, { label = x[1], go = function()
			ask("hour", x[2])
		end })
	end
	grid(f, 3, list)
	get, put = theirs("held")
	switch(f, "STOP THE CLOCK", get, function(on: boolean)
		Command.state.held = on
		ask("hold", on)
	end)
	head(f, "THE SEVENTH NIGHT")
	grid(f, 3, { { label = "GO TO IT", go = function()
		ask("swell", "go")
	end }, { label = "NEXT LOT", go = function()
		ask("swell", "more")
	end }, { label = "END IT", go = function()
		ask("swell", "stop")
	end } })
	head(f, "THE FOGHORN")
	grid(f, 3, { { label = "SOUND IT", go = function()
		ask("horn", "go")
	end }, { label = "STOP IT", go = function()
		ask("horn", "stop")
	end }, { label = "MORE AIR", go = function()
		ask("horn", "air")
	end } })
	head(f, "THE BOAT")
	grid(f, 2, { { label = "FINISH HER", go = function()
		ask("boat", "finish")
	end }, { label = "SAIL HER", go = function()
		ask("boat", "sail")
	end } })
	grid(f, 1, { { label = if County.land() == "ellery" then "GO HOME TO THE COAST" else "GO TO ELLERY", go = function()
		ask("boat", "up")
	end } })
	grid(f, 1, { { label = "TEST THE CROSSING (2 MINUTES)", go = function()
		ask("boat", "cross")
	end } })
	head(f, "WEATHER")
	list = {}
	for _, x in { { "RAIN", "rain" }, { "STORM", "storm" }, { "DRY", "dry" }, { "NORMAL", "" } } do
		table.insert(list, { label = x[1], go = function()
			ask("sky", x[2])
		end })
	end
	grid(f, 4, list)
	head(f, "THE HOUSE YOU'RE AT")
	grid(f, 1, { { label = "BREAK THE KNOT (START A SIEGE)", go = function()
		ask("siege")
	end } })
	head(f, "WHAT THEY'VE LEARNT (TAP: 0 TO 3)")
	for i, l in Lessons.LIST do
		local b = button(f.on, l.name, { Position = UDim2.fromOffset((i - 1) % 2 * ((ACROSS - 5) / 2 + 5), f.y + (i - 1) // 2 * 37), Size = UDim2.fromOffset((ACROSS - 5) / 2, 32), TextSize = 14, TextWrapped = false })
		local function show()
			local n = (Command.state.lessons or {})[l.id] or 0
			b.Text = l.name .. (if n > 0 then "  " .. n else "")
			b.BackgroundColor3, b.TextColor3 = if n > 0 then SIGN else Color3.fromRGB(30, 32, 32), if n > 0 then PAINT else INK
		end
		press(b, function()
			local n = (Command.state.lessons or {})[l.id] or 0
			ask("lesson", l.id, (n + 1) % 4)
		end)
		table.insert(fresh, show)
		show()
	end
	f.y += math.ceil(#Lessons.LIST / 2) * 37
	grid(f, 2, { { label = "FORGET ALL", go = function()
		ask("lesson", "", 0)
	end }, { label = "REPORT NOW", go = function()
		ask("report")
	end } })
end

function PAGES.SEE(f: Flow)
	local get, put = own("walls")
	switch(f, "THROUGH WALLS", get, put, true)
	get, put = theirs("noises")
	switch(f, "EVERY NOISE", get, put)
	get, put = own("stats")
	switch(f, "FPS, PING", get, put, true)
	get, put = own("clear")
	switch(f, "HIDE SCREEN", get, put)
	switch(f, "NEW SURFACES", function()
		return Finish.new
	end, Finish.wear, true)
	switch(f, "NEW TREES", function()
		return Trees.new
	end, function(on: boolean)
		Trees.wear(on, true)
	end)
	switch(f, "NEW BODIES", function()
		return Hides.new
	end, function(on: boolean)
		Hides.wear(on, true)
	end)
	switch(f, "NEW WEATHER", function()
		return Mist.new
	end, Mist.wear)
	switch(f, "LOOSE THINGS", function()
		return Loose.new
	end, Loose.wear)
	local t = text(f.on, 14, ROAD, {
		Position = UDim2.fromOffset(2, f.y + 4), Size = UDim2.fromOffset(ACROSS, 176), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = DIM, LineHeight = 1.08,
		Text = "NEW SURFACES, NEW TREES, NEW BODIES, NEW WEATHER, LOOSE THINGS: as they are now, or as they were before. Only on your screen.\nTHROUGH WALLS: who's where, how hurt they are, and whether they've noticed anybody.\nEVERY NOISE: how loud each sound is where it's made. Red ones were heard, and by how many.\nHIDE SCREEN: no words and no hands, for pictures and videos. The TEST tab stays, very faintly, where it always is.",
	})
	f.y += 4 + t.Size.Y.Offset
end

-- The list, for whoever's game it is. Put together again whenever it's changed
local roll: Flow?
local function people()
	local f = roll
	if not f then
		return
	end
	f.on:ClearAllChildren()
	f.y = 0
	local box = make("TextBox", f.on, {
		Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(ACROSS - 75, 32), BackgroundColor3 = Color3.fromRGB(20, 21, 22), BorderSizePixel = 0, FontFace = ROAD, TextSize = 16, TextColor3 = INK, PlaceholderText = "their username", PlaceholderColor3 = DIM,
		Text = "", ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left,
	})
	make("UICorner", box, { CornerRadius = UDim.new(0, 4) })
	make("UIPadding", box, { PaddingLeft = UDim.new(0, 8) })
	local function add()
		if string.match(box.Text, "%S") then
			say("Looking them up...")
			ask("add", box.Text)
		end
	end
	press(button(f.on, "ADD", { Position = UDim2.fromOffset(ACROSS - 70, 0), Size = UDim2.fromOffset(70, 32), TextSize = 16, BackgroundColor3 = SIGN, TextColor3 = PAINT }), add)
	box.FocusLost:Connect(function(entered: boolean)
		if entered then
			add()
		end
	end)
	f.y = 37
	local function row(name: string, label: string, go: () -> ())
		text(f.on, 16, ROAD, { Position = UDim2.fromOffset(6, f.y), Size = UDim2.fromOffset(ACROSS - 96, 32), Text = name, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
		press(button(f.on, label, { Position = UDim2.fromOffset(ACROSS - 86, f.y), Size = UDim2.fromOffset(86, 32), TextSize = 15 }), go)
		f.y += 37
	end
	local listed: { [string]: boolean } = {}
	for _, x in Command.state.testers or {} do
		listed[x.id] = true
	end
	local first = true
	for _, x in Command.state.here or {} do
		if not listed[x.id] then
			if first then
				first = false
				head(f, "IN HERE NOW")
			end
			row(x.name, "ADD", function()
				ask("add", x.name)
			end)
		end
	end
	head(f, if next(listed) then "PLAY TESTERS" else "NO PLAY TESTERS YET. ANYONE YOU ADD CAN TYPE /command")
	for _, x in Command.state.testers or {} do
		row(x.name, "REMOVE", function()
			ask("drop", x.id)
		end)
	end
	f.on.CanvasSize = UDim2.fromOffset(0, f.y + 4)
end

function PAGES.TESTERS(f: Flow)
	roll = f
	people()
end

local function choose(name: string)
	tab = name
	for k, b in tabs do
		b.BackgroundColor3, b.TextColor3 = if k == name then SIGN else Color3.fromRGB(22, 24, 24), if k == name then PAINT else DIM
		sheets[k].Visible = k == name
	end
end

local tallest = 390
local lastUnit = 0
local function fit()
	local g = gui
	if not g then
		return
	end
	local u = Hud.unit()
	lastUnit = u
	local k = math.min(1, (g.AbsoluteSize.X / u - 16) / WIDE)
	local s = u * k
	scale.Scale = s
	page.Size = UDim2.fromScale(1 / s, 1 / s)
	tallest = math.min(g.AbsoluteSize.Y / s - 24, 400)
	panel.Size = UDim2.fromOffset(WIDE, tallest)
	for _, sh in sheets do
		sh.Size = UDim2.fromOffset(WIDE - 2 * EDGE, tallest - 72 - 22)
	end
end

-- Up, or away to its tab; or, if it isn't wanted at all, not even that
local function show(open: boolean, gone: boolean?)
	if not gui then
		return
	end
	Command.open = open
	panel.Visible, dot.Visible = open, open
	stub.Visible = not open and not gone
	if Input.device == "pad" then
		-- there's nothing to press it with but the buttons you'd be walking with
		Hud.menu, Input.enabled = open, not open
		GuiService.SelectedObject = if open then tabs[tab] else nil
	elseif not open then
		Input.free = Hud.menu
	end
	if open then
		refresh()
		people()
	end
	ask(if open then "open" else "shut")
end
Command.show = show

local function build()
	local home = Players.LocalPlayer:WaitForChild("PlayerGui")
	over = make("ScreenGui", home, { Name = "Marks", ResetOnSpawn = false, DisplayOrder = 2, ScreenInsets = Enum.ScreenInsets.None, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local g = make("ScreenGui", home, { Name = "Command", ResetOnSpawn = false, DisplayOrder = 12, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	gui = g
	page = make("Frame", g, { Name = "Page", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	scale = make("UIScale", page, { Scale = 1 })
	-- (a button, so that a thumb on it isn't a thumb on the world behind)
	panel = make("TextButton", page, { Name = "Panel", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), BackgroundColor3 = BLACK, BackgroundTransparency = 0.05, BorderSizePixel = 0, Visible = false })
	make("UICorner", panel, { CornerRadius = UDim.new(0, 6) })
	fitText(text(panel, 18, ROAD, { Position = UDim2.fromOffset(EDGE + 3, 6), Size = UDim2.fromOffset(100, 22), Text = "TEST PANEL", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = PAINT }), 18, 10)
	info = text(panel, 12, ROAD, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -78, 0, 8), Size = UDim2.fromOffset(112, 20), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = DIM })
	fitText(info, 12, 7)
	press(button(panel, ">", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -40, 0, 5), Size = UDim2.fromOffset(32, 26), TextSize = 20 }), function()
		show(false)
	end)
	press(button(panel, "×", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -5, 0, 5), Size = UDim2.fromOffset(32, 26), TextSize = 20 }), function()
		show(false, true)
	end)
	local names = { "SPAWN", "YOU", "WORLD", "SEE" }
	if Command.rank == "owner" then
		table.insert(names, "TESTERS")
	end
	local wide = (WIDE - 2 * EDGE - 4 * (#names - 1)) / #names
	for i, name in names do
		local b = button(panel, name, { Position = UDim2.fromOffset(EDGE + (i - 1) * (wide + 4), 36), Size = UDim2.fromOffset(wide, 28), TextSize = 13 })
		fitText(b, 13, 8, 2, 2)
		tabs[name] = b
		press(b, function()
			choose(name)
		end)
		local s = make("ScrollingFrame", panel, {
			Name = name, Position = UDim2.fromOffset(EDGE, 72), Size = UDim2.fromOffset(WIDE - 2 * EDGE, 280), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = DIM,
			ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.fromOffset(0, 0), Visible = false,
		})
		sheets[name] = s
		local f: Flow = { on = s, y = 0 }
		PAGES[name](f)
		s.CanvasSize = UDim2.fromOffset(0, f.y + 4)
	end
	foot = text(panel, 14, ROAD, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, EDGE + 2, 1, -3), Size = UDim2.new(1, -2 * EDGE - 4, 0, 18), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = PAINT, TextTruncate = Enum.TextTruncate.AtEnd })
	stub = button(page, "TEST", { Name = "Stub", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -56, 0, 9), Size = UDim2.fromOffset(54, 28), TextSize = 14, BackgroundColor3 = SIGN, BackgroundTransparency = 0.25, TextColor3 = PAINT, Visible = false })
	press(stub, function()
		show(true)
	end)
	-- the middle of the screen: where whatever you ask for will be put
	dot = make("Frame", over, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = PAINT, BackgroundTransparency = 0.25, BorderSizePixel = 0, Visible = false })
	make("UICorner", dot, { CornerRadius = UDim.new(0.5, 0) })
	make("UIStroke", dot, { Color = BLACK, Thickness = 1, Transparency = 0.4 })
	-- (between Roblox's own buttons and ours, and above where the tips go)
	readout = text(page, 12, ROAD, { Position = UDim2.fromOffset(154, 2), Size = UDim2.fromOffset(380, 30), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextStrokeTransparency = 0.3, Visible = false })
	-- a thumb's way up and down, while you're off the ground
	lifts = make("Frame", page, { Name = "Lifts", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 22, 1, -128), Size = UDim2.fromOffset(58, 126), BackgroundTransparency = 1, Visible = false })
	for i, x in { { "UP", "rise" }, { "DOWN", "sink" } } do
		local b = button(lifts, x[1], { Position = UDim2.fromOffset(0, (i - 1) * 66), Size = UDim2.fromOffset(58, 58), TextSize = 15, BackgroundTransparency = 0.45, AutoButtonColor = false })
		make("UICorner", b, { CornerRadius = UDim.new(0.5, 0) })
		make("UIStroke", b, { Color = INK, Thickness = 1.4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Transparency = 0.45 })
		b.InputBegan:Connect(function(io)
			if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
				Input.press(x[2])
			end
		end)
		b.InputEnded:Connect(function(io)
			if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
				Input.release(x[2])
			end
		end)
	end
	choose(tab)
	fit()
	g:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		task.defer(fit) -- (after Hud's worked out how big everything is)
	end)
end

-- They may; or they may not any more
local function told(state: any, toggle: boolean)
	local rank = if state then state.rank else nil
	if not rank then
		if gui then
			gui:Destroy()
			over:Destroy()
			gui, Command.open = nil, false
			table.clear(fresh)
			table.clear(marks)
			table.clear(sounds)
			table.clear(lit)
			table.clear(tabs)
			table.clear(sheets)
			roll = nil
			for k in mine :: any do
				(mine :: any)[k] = false
			end
			Sky.lift = 0
			light()
			Body.soar(nil)
			Hands.visible = true
			Input.free = Hud.menu
		end
		Command.rank, Hud.more = nil, nil
		return
	end
	Command.state = state
	if Command.rank ~= rank then
		Command.rank = rank
		if gui then
			local open = Command.open
			told(nil, false)
			Command.rank, Command.state = rank, state
			build()
			show(open)
		else
			build()
		end
		Hud.more = function()
			show(true)
		end
	end
	if toggle then
		show(not Command.open, Command.open)
	else
		refresh()
		people()
	end
end

function Command.start()
	Net.listen(function(what: string, kind: any, ...: any)
		if what ~= "test" then
			return
		end
		if kind == "state" then
			local state, toggle = ...
			told(state, toggle == true)
		elseif kind == "said" then
			if gui then
				say((...) :: string)
			end
		elseif kind == "go" then
			Body.put((...) :: CFrame)
		elseif kind == "noise" then
			local at, level, sort, ears = ...
			if gui then
				heard(at, level, sort, ears)
			end
		elseif kind == "made" then
			Hud.hint("You're a play tester now. Type /command, or look in the settings.", 9)
		end
	end)
	UIS.InputBegan:Connect(function(io: InputObject, taken: boolean)
		if gui and not taken and io.KeyCode == Enum.KeyCode.F2 then
			show(not Command.open)
		elseif gui and Command.open and Input.device == "pad" and io.KeyCode == Enum.KeyCode.ButtonB then
			show(false)
		end
	end)
end

local smooth, worst, worstAt, slow = 1 / 60, 0, 0, 0

-- after everything else has had its say about the light and the screen, and the camera's where it's going to be
function Command.step(dt: number)
	local g = gui
	if not g then
		return
	end
	if math.abs(lastUnit - Hud.unit()) > 1e-3 then
		fit()
	end
	clock += dt
	smooth += (dt - smooth) * math.min(1, dt * 3)
	if dt > worst or clock - worstAt > 4 then
		worst, worstAt = dt, clock
	end
	if mine.tireless then
		Body.effort, Breath.air = 0, 1
	end
	if Command.open and not Hud.menu then
		Input.free = Input.device == "keys"
	end
	local aloft = Body.aloft ~= nil
	Hands.visible = not mine.clear and not aloft
	lifts.Visible = aloft and Input.device == "touch"
	local home = g.Parent :: Instance
	for _, name in { "Hud", "Edges", "Touch" } do
		local s = home:FindFirstChild(name) :: ScreenGui?
		if s and (mine.clear or name ~= "Touch") then
			s.Enabled = not mine.clear
		end
	end
	stub.BackgroundTransparency, stub.TextTransparency = if mine.clear then 0.94 else 0.25, if mine.clear then 0.86 else 0
	-- (up and down are still there for a thumb that knows where they were)
	for _, b in lifts:GetChildren() do
		local s = b:FindFirstChildOfClass("UIStroke")
		if b:IsA("TextButton") and s then
			b.BackgroundTransparency, b.TextTransparency, s.Transparency = if mine.clear then 1 else 0.45, if mine.clear then 1 else 0, if mine.clear then 1 else 0.45
		end
	end
	light()
	overlay()
	foot.Visible = clock < footUntil
	slow -= dt
	if slow > 0 then
		return
	end
	slow = 0.2
	local about = 0
	for _, o in Herd.all do
		about += if o.dead then 0 else 1
	end
	info.Text = string.format("%s · day %d · %d about", string.match(Day.written(Sky.hour), "^%S+") :: string, Sky.day, about)
	if Command.open and tab == "SPAWN" then
		local o = looked()
		looking.Text = if o then string.format("LOOKING AT A %s, %d%% WELL", string.upper(o.kind), (if o.dead then 0 else health(o)) * 100) else "LOOK STRAIGHT AT ONE"
	end
	readout.Visible = mine.stats
	if mine.stats then
		local ping, held = 0, 0
		pcall(function()
			ping, held = Players.LocalPlayer:GetNetworkPing() * 2000, Stats:GetTotalMemoryUsageMb()
		end)
		readout.Text = string.format(
			"%.0f fps · %.1f ms · worst %.0f ms · ping %.0f · %.0f MB · detail %d/5\n%d about, %d drawn · at %.0f, %.0f, %.0f · going %.0f", 1 / smooth, smooth * 1000, worst * 1000, ping, held, Quality.index, about, Herd.shown, Body.feet.X, Body.feet.Y,
			Body.feet.Z, if aloft then (Body.aloft :: any).v.Magnitude else Body.speed
		)
	end
end

return Command
