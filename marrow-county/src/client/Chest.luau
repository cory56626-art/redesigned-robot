--!strict
-- The chest at home, open: what's on you to the left of it, what's put away to the right, and a touch sends a thing across.
-- What's in one is in every house you keep.
local Shared = game:GetService("ReplicatedStorage").Shared
local Grades = require(Shared.Grades)
local Items = require(Shared.Items)
local Net = require(Shared.Net)
local Outfit = require(Shared.Outfit)
local Ear = require(script.Parent.Ear)
local Haptics = require(script.Parent.Haptics)
local Hud = require(script.Parent.Hud)
local Input = require(script.Parent.Input)
local Interact = require(script.Parent.Interact)
local Kitbag = require(script.Parent.Kitbag)
local Worn = require(script.Parent.Worn)

local Chest = {}
local kit = Hud.kit
type Cell = Kitbag.Cell

local HIGH = 436
local TOOL = Color3.fromRGB(45, 40, 54)
local WEAR = Color3.fromRGB(43, 50, 43)
local TOOLS = 8 -- as many as it takes
local away: any = nil -- what's in it, as the server last said
local seen: any = nil -- the bag it was last drawn for
local paint: (() -> ())? = nil
local heard = 0
local line: TextLabel

-- One side of it: a row or two of tools, and under them as many squares as it takes
type Side = { tools: { Cell }, cells: { Cell }, grid: ScrollingFrame, room: TextLabel }
local function side(p: Frame, x: number, name: string, tools: number, touched: (Cell, boolean) -> ()): Side
	local f = kit.make("Frame", p, { Name = name, Position = UDim2.fromOffset(x, 52), Size = UDim2.fromOffset(234, HIGH - 82), BackgroundColor3 = Kitbag.PANEL, BackgroundTransparency = 0.1, BorderSizePixel = 0 })
	Kitbag.lined(f, Kitbag.LINE)
	Kitbag.label(f, 16, 10, 5, 130, 17, kit.PAINT).Text = name
	local room = Kitbag.label(f, 13, 150, 6, 74, 15)
	room.TextXAlignment = Enum.TextXAlignment.Right
	local s: Side = { tools = {}, cells = {}, room = room } :: any
	for i = 1, tools do
		local c = Kitbag.cell(f, "Tool" .. i, 8 + (i - 1) % 4 * 55, 27 + (i - 1) // 4 * 44, 51, 40, Kitbag.WELL)
		s.tools[i] = c
		c.b.Activated:Connect(function() touched(c, x < 200) end)
	end
	local top = 27 + math.ceil(tools / 4) * 44 + 4
	s.grid = kit.make("ScrollingFrame", f, { Name = "Grid", Position = UDim2.fromOffset(5, top), Size = UDim2.fromOffset(227, HIGH - 82 - top - 4), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 5, ScrollingDirection = Enum.ScrollingDirection.Y })
	return s
end

local function square(s: Side, k: number, touched: (Cell, boolean) -> (), mine: boolean): Cell
	local had = s.cells[k]
	if had then
		return had
	end
	local c = Kitbag.cell(s.grid, "Pocket" .. k, 3 + (k - 1) % 5 * 44, 2 + (k - 1) // 5 * 44, 40, 40, Kitbag.WELL)
	s.cells[k] = c
	c.b.Activated:Connect(function() touched(c, mine) end)
	return c
end

local function touched(c: Cell, mine: boolean)
	local h = c.holds
	if not h then
		return
	end
	if h.kind == "spare" then
		Net.Act:FireServer(if mine then "put" else "fetch", if mine then "spare" else "clothes", h.key)
	else
		Net.Act:FireServer(if mine then "put" else "fetch", h.key, 1000)
	end
	local item = Items.all[h.name]
	line.Text = (if not item then h.name elseif h.mate then Items.both(h.name, h.mate) else Grades.label(h.name, h.kit)) .. (if h.count > 1 then " ×" .. h.count else "") .. (if mine then "  ·  put away" else "  ·  taken out")
	Ear.play("Pickup", nil, { vol = 0.8, pitch = if mine then 0.85 else 1 })
	Haptics.play("tap", 0.8)
end

local function lay(s: Side, tools: { any }, places: { number }?, spare: { any }, counts: { [string]: number }, least: number, mine: boolean): number
	for i, c in s.tools do
		local t = tools[i]
		local name = if not t then "" elseif mine then t.name else t[2]
		local mate, worse = nil :: string?, 1
		if name ~= "" and mine and t.mate then
			mate, worse = t.mate.name, t.mate.wear
		elseif name ~= "" and not mine and t[6] then
			mate, worse = t[6][1], t[6][2]
		end
		Kitbag.fill(c, if name ~= "" then { kind = "tool", key = if places then places[i] else i, name = name, wear = math.min(worse, if mine then t.wear else t[3]), count = 1, mate = mate, kit = if mate then nil elseif mine then t.kit else Grades.sane(name, t[5]) } else nil, TOOL)
	end
	local list = Kitbag.sorted(counts)
	local used = #list + #spare
	local most = math.ceil(math.max(least, used) / 5) * 5
	for k = 1, math.max(most, #s.cells) do
		local c = square(s, k, touched, mine)
		local name, w = list[k], spare[k - #list]
		if name then
			Kitbag.fill(c, { kind = "supply", key = name, name = name, count = counts[name] }, Kitbag.tint(name))
		elseif w then
			local called: string, wear: number = if mine then w.name else w[1], if mine then w.wear else w[2]
			Kitbag.fill(c, { kind = "spare", key = k - #list, name = called, wear = wear, count = 1 }, WEAR)
		else
			Kitbag.fill(c, nil)
		end
		c.b.Visible = k <= most
	end
	s.grid.CanvasSize = UDim2.fromOffset(0, most / 5 * 44 + 2)
	s.grid.ScrollingEnabled = most / 5 * 44 + 2 > s.grid.Size.Y.Offset + 2
	return used
end

-- c: what's in it. The first time it opens the panel; after that it only puts right what's changed
function Chest.show(c: any)
	away = c
	if not paint then
		local p, close = kit.sheet("Chest", "Your chest", HIGH)
		p.BackgroundTransparency = 0.05
		close.Position, close.Size = UDim2.new(1, -12, 0, 8), UDim2.fromOffset(100, 36)
		local places = Worn.places()
		local mine = side(p, 12, "ON YOU", #places, touched)
		local theirs = side(p, 254, "PUT AWAY", TOOLS, touched)
		line = Kitbag.label(p, 14, 20, HIGH - 24, 460, 17, kit.DIM)
		line.Text = (if Input.device == "touch" then "Tap" elseif Input.device == "pad" then "Press A on" else "Click") .. " something to move it across. What's in here is in every house you keep."
		heard = Hud.noted
		paint = function()
			local bag = Interact.bag
			seen = bag
			local spare = bag.spare or {}
			local all = (if Items.rooms[bag.counts] then Items.room(bag.counts) else Outfit.POCKETS) + #spare
			local tools = {}
			for i, at in places do
				tools[i] = bag.tools[at]
			end
			local used = lay(mine, tools, places, spare, bag.counts, math.max(10, math.min(all, Outfit.MOST)), true)
			for k, x in mine.cells do
				if k > all and k > used then
					Kitbag.lock(x)
				end
			end
			mine.room.Text = used .. " / " .. all
			mine.room.TextColor3 = if used >= all then Color3.fromRGB(226, 142, 100) else kit.INK
			lay(theirs, away.tools, nil, away.clothes or {}, away.counts, 25, false)
			theirs.room.Text = #(away.clothes or {}) .. " / " .. Outfit.CHEST .. " worn"
		end
		if Input.device == "pad" then
			game:GetService("GuiService").SelectedObject = mine.tools[1].b
		end
	end
	(paint :: () -> ())()
end

function Chest.start()
	(Hud.closed :: BindableEvent).Event:Connect(function(which: string)
		if which == "Chest" then
			paint, seen = nil, nil
		end
	end)
end

function Chest.step()
	if paint then
		if seen ~= Interact.bag then
			paint()
		end
		if Hud.noted ~= heard then
			heard = Hud.noted
			line.Text = Hud.said
		end
	end
end

return Chest
