--!strict
-- The inside of the pack, as it's drawn: on the left whoever's carrying it, what they've got on and what's the matter with
-- them; on the right what's in their hands, and what's in the pack, with the pockets they haven't got yet grayed out. Touch a
-- thing to be asked what to do with it, or drag it to where it goes. Pack opens it; what any of it does is the server's.
local UIS = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Guns = require(Shared.Guns)
local Icons = require(Shared.Icons)
local Grades = require(Shared.Grades)
local Items = require(Shared.Items)
local Net = require(Shared.Net)
local Outfit = require(Shared.Outfit)
local Rules = require(Shared.TheSet)
local Scrap = require(Shared.Scrap)
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Haptics = require(script.Parent.Haptics)
local Hud = require(script.Parent.Hud)
local Input = require(script.Parent.Input)
local Interact = require(script.Parent.Interact)
local Quiver = require(script.Parent.Quiver)
local Worn = require(script.Parent.Worn)

local Kitbag = {
	HIGH = 436, -- how tall a sheet it wants
	PANEL = Color3.fromRGB(16, 17, 17), LINE = Color3.fromRGB(74, 73, 66), WELL = Color3.fromRGB(25, 26, 26),
}
local kit = Hud.kit

export type Held = { kind: "gear" | "spare" | "tool" | "supply", key: any, name: string, wear: number?, count: number, mate: string?, kit: string? } -- (kit: how well it's made and what's on it; mate: what goes in your other hand, if it's a pair)
export type Cell = { b: TextButton, pic: ImageLabel, n: TextLabel, track: Frame, fill: Frame, edge: UIStroke, holds: Held?, bare: Color3, place: string?, shut: boolean, small: boolean? }
type Choice = { label: string, act: (() -> ())?, bright: boolean? }

local PANEL, LINE, WELL = Kitbag.PANEL, Kitbag.LINE, Kitbag.WELL
local GOOD, FAIR = Color3.fromRGB(104, 148, 84), Color3.fromRGB(196, 158, 82)
local TINT: { [string]: Color3 } = {
	tool = Color3.fromRGB(45, 40, 54), medicine = Color3.fromRGB(66, 34, 31), food = Color3.fromRGB(45, 52, 35),
	stuff = Color3.fromRGB(52, 45, 35), shot = Color3.fromRGB(36, 46, 55), wear = Color3.fromRGB(43, 50, 43),
}
local SORT: { [string]: string } = {
	rags = "medicine", medbox = "medicine", tape = "medicine", vinegar = "medicine", plantbandage = "medicine", splint = "medicine", poultice = "medicine", moss = "medicine",
	cooked = "food", food = "food", meat = "food", water = "food",
	round38 = "shot", shell12 = "shot", round762 = "shot", arrows = "shot", blunts = "shot", flare = "shot", firejar = "shot", nailbomb = "shot", crackers = "shot", pebbles = "shot", bottle = "shot", echotin = "shot", tripline = "shot",
}
local RANK: { [string]: number } = { medicine = 1, food = 2, shot = 3, stuff = 4 }
-- a word about what isn't for eating, drinking or tying round yourself
local SAYS: { [string]: string } = {
	cloth = "Makes bandages. Mends coats.", hide = "Mends hide and leather. Two and some cord make leggings.", tape = "Straps a bad arm or ankle. Mends hats and rubber.",
	metal = "Nails, plate, and mending both.", wood = "Splits into planks. Burns.", plank = "For a window or a door, with a hammer.", nails = "For boards, with a hammer. Or for a nail gun.",
	moss = "Cook up a poultice under CRAFT.", flare = "Hold the light button to strike one. Fits a flare pistol.", firejar = "Hold the light button to take it out.", nailbomb = "Hold the light button to take it out.",
	crackers = "Hold the light button to take them out.", bottle = "Throw it, or fill it with lamp oil.", pebbles = "Throw one and they'll look the other way.",
	tripline = "Look low at a window from inside.", lampoil = "With a bottle and cloth, a jar of fire.", tar = "Keeps the sea out of a boat. There's one in the shed on the Slip.", oar = "The boat in the shed on the Slip wants two.", sailcloth = "For the boat in the shed on the Slip.", fuel = "For the engine of the foghorn, out on Gannet Point.", ore = "Smelt it at a stove or a fire.",
	round38 = "For a revolver, a lever rifle or a pipe pistol.", shell12 = "For the shotgun.", round762 = "For the rifle.", mechanism = "Puts a dead gun right, at a repair tray.", headlamp = "Straps on to any hat. Both hands stay free.",
	quiver = "Quieter steps while you carry arrows.", wovenpack = "Five more slots, and deeper ones.", emptytin = "A line of these wakes you up.", reed = "Out of a Repeater. With a tin and some wire, it'll talk.", echotin = "Throw it: it says the last loud thing you did, three times.", clapper = "Out of the Bellwether's bell. With some scrap and a stick, it's a bell of your own.",
}
local WHERE = { head = "head", body = "body", arms = "arms", legs = "legs", feet = "feet" } :: { [string]: string }

local function picture(on: ImageLabel, name: string?)
	local sheet, at, size = nil :: string?, Vector2.zero, Vector2.zero
	if name then
		sheet, at, size = Icons.find(name)
	end
	on.Visible = sheet ~= nil
	if sheet then
		on.Image, on.ImageRectOffset, on.ImageRectSize = sheet, at, size
	end
end

Kitbag.picture = picture

function Kitbag.lined(o: Instance, color: Color3): UIStroke
	return kit.make("UIStroke", o, { Color = color, Thickness = 1, Transparency = 0.25, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

function Kitbag.label(parent: Instance, size: number, x: number, y: number, w: number, h: number, color: Color3?): TextLabel
	local t = kit.text(parent, size, kit.ROAD, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), TextXAlignment = Enum.TextXAlignment.Left, TextScaled = true, TextColor3 = color or kit.INK })
	kit.make("UITextSizeConstraint", t, { MinTextSize = 8, MaxTextSize = size })
	return t
end

local lined, label = Kitbag.lined, Kitbag.label

local function good(k: number): Color3
	return if k > 0.6 then GOOD elseif k > Outfit.WEARING then FAIR else kit.RUST
end

local function called(name: string): string
	local item = Items.all[name]
	return if item then item.label else string.upper(name)
end

-- One square of it
function Kitbag.cell(parent: Instance, name: string, x: number, y: number, w: number, h: number, bare: Color3): Cell
	local b = kit.button(parent, "", { Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = bare, ZIndex = 2 })
	local round = b:FindFirstChildOfClass("UICorner")
	if round then
		round.CornerRadius = UDim.new(0, 3)
	end
	local s = math.min(w, h) - 4
	local pic = kit.make("ImageLabel", b, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47), Size = UDim2.fromOffset(s, s), BackgroundTransparency = 1, Visible = false, ZIndex = 2 })
	local n = kit.text(b, 13, kit.ROAD, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -3, 0, 1), Size = UDim2.fromOffset(w - 6, 14), TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.2, ZIndex = 3 })
	local track = kit.make("Frame", b, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 3, 1, -3), Size = UDim2.new(1, -6, 0, 3), BackgroundColor3 = Color3.new(), BackgroundTransparency = 0.4, BorderSizePixel = 0, ZIndex = 3, Visible = false })
	local fill = kit.make("Frame", track, { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, ZIndex = 3 })
	return { b = b, pic = pic, n = n, track = track, fill = fill, edge = lined(b, LINE), bare = bare, shut = false }
end

-- what's in it, or that there's nothing
function Kitbag.fill(c: Cell, h: Held?, tint: Color3?)
	local slash = if c.shut then c.b:FindFirstChild("Slash") else nil
	if slash then
		(slash :: Frame).Visible = false
	end
	c.holds, c.shut = h, false
	c.b:SetAttribute("Holds", if h then h.name else nil)
	c.b.BackgroundColor3, c.b.BackgroundTransparency = if h then tint or c.bare else c.bare, 0
	c.edge.Transparency = 0.25
	c.pic.ImageTransparency, c.pic.ImageColor3 = 0, Color3.new(1, 1, 1)
	picture(c.pic, if h then h.name else nil)
	-- a pair of them: the one in your left hand's behind, and to the left
	local mate = if h then h.mate else nil
	local twin = c.b:FindFirstChild("Twin") :: ImageLabel?
	if mate and not twin then
		twin = kit.make("ImageLabel", c.b, { Name = "Twin", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 2 })
	end
	if twin then
		twin.Visible = false
	end
	if mate and twin then
		twin.Size, twin.Position = UDim2.fromOffset(c.pic.Size.X.Offset * 0.82, c.pic.Size.Y.Offset * 0.82), UDim2.fromScale(0.36, 0.42)
		picture(twin, mate)
	end
	c.pic.Position = if mate then UDim2.fromScale(0.62, 0.54) else UDim2.fromScale(0.5, 0.47)
	c.n.Text = if not h or c.small then "" elseif mate then "PAIR" elseif h.wear then math.round(h.wear * 100) .. "%" elseif h.count > 1 then tostring(h.count) else ""
	c.n.TextColor3 = if mate then kit.PAINT elseif h and h.wear and h.wear <= Outfit.WEARING then Color3.fromRGB(226, 142, 100) else kit.INK
	-- how good it is down the side of it, if it isn't only sound; and a stud for everything that's been bolted on
	local kind = if h and h.kind == "tool" then h.kit else nil
	local colour, studs = if kind then Grades.colour(kind) else nil, if kind then #Grades.fitted(kind) else 0
	local stripe = c.b:FindFirstChild("Grade") :: Frame?
	if colour and not stripe then
		stripe = kit.make("Frame", c.b, { Name = "Grade", Position = UDim2.fromOffset(0, 3), Size = UDim2.new(0, 3, 1, -6), BorderSizePixel = 0, ZIndex = 3 })
	end
	if stripe then
		stripe.Visible = colour ~= nil
		stripe.BackgroundColor3 = colour or kit.INK
	end
	for i = 1, 3 do
		local stud = c.b:FindFirstChild("Stud" .. i) :: Frame?
		if i <= studs and not stud then
			stud = kit.make("Frame", c.b, { Name = "Stud" .. i, Position = UDim2.new(0, 7 + (i - 1) * 8, 1, -13), Size = UDim2.fromOffset(5, 5), BackgroundColor3 = kit.PAINT, BorderSizePixel = 0, ZIndex = 3 })
			kit.make("UICorner", stud, { CornerRadius = UDim.new(0.5, 0) })
		end
		if stud then
			stud.Visible = i <= studs
		end
	end
	c.track.Visible = h ~= nil and h.wear ~= nil
	if h and h.wear then
		c.fill.Size, c.fill.BackgroundColor3 = UDim2.fromScale(math.clamp(h.wear, 0, 1), 1), good(h.wear)
	end
end

-- There, but no use to you yet
function Kitbag.lock(c: Cell)
	c.shut = true
	c.b.BackgroundColor3, c.b.BackgroundTransparency = Color3.fromRGB(84, 85, 80), 0.66
	c.edge.Transparency = 1
	local size = c.b.Size
	local slash = c.b:FindFirstChild("Slash") or kit.make("Frame", c.b, { Name = "Slash", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(math.sqrt(size.X.Offset ^ 2 + size.Y.Offset ^ 2) - 12, 1),
		Rotation = -math.deg(math.atan2(size.Y.Offset, size.X.Offset)), BackgroundColor3 = Color3.fromRGB(120, 120, 112), BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 2 });
	(slash :: Frame).Visible = true
end

-- What there's a number of, in the order it's wanted in
function Kitbag.sorted(counts: { [string]: number }): { string }
	local list: { string } = {}
	for name, n in counts do
		local item = Items.all[name]
		if n > 0 and item and not Items.WORN[name] and (item.kind == "supply" or item.kind == "plank") then
			table.insert(list, name)
		end
	end
	table.sort(list, function(a, b)
		local x, y = RANK[SORT[a] or "stuff"], RANK[SORT[b] or "stuff"]
		return if x ~= y then x < y else called(a) < called(b)
	end)
	return list
end
function Kitbag.tint(name: string): Color3
	return TINT[SORT[name] or "stuff"]
end

local cell, fill = Kitbag.cell, Kitbag.fill

-- What it all comes to, in a few words
local function words(on: Outfit.On): string
	local s, out = Outfit.sum(on, Body.cold), {}
	local function say(yes: boolean, word: string)
		if yes and #out < 3 then
			table.insert(out, word)
		end
	end
	local much = Outfit.armour(on)
	say(much >= 0.45, "ARMOURED")
	say(much >= 0.2 and much < 0.45, "PADDED")
	say(s.warm >= Outfit.ENOUGH, "WARM")
	say(s.dry >= 0.9, "DRY")
	say(s.loud >= 3, "LOUD")
	say(s.loud <= -2, "QUIET")
	say(s.weight >= 1.2, "HEAVY")
	return if #out > 0 then table.concat(out, "  ·  ") elseif next(on) then "BETTER THAN NOTHING" else "NOTHING ON"
end

-- What's the matter, worst first, and what in the pack would see to it. tend: the first of them that you've got
type Trouble = { said: string, with: { string }, verb: string, bad: boolean }
local function troubles(): { Trouble }
	local out: { Trouble } = {}
	local function add(yes: boolean, said: string, verb: string, bad: boolean, with: { string })
		if yes and #out < 3 then
			table.insert(out, { said = said, with = with, verb = verb, bad = bad })
		end
	end
	local cut = Body.gash and Outfit.CALLED[Body.gash]
	add(Body.bleed > 0.02, if cut then "BLEEDING · " .. cut else "BLEEDING", "BANDAGE", true, { "rags", "plantbandage", "press" })
	add(Body.raw, "OPEN WOUND", "VINEGAR", true, { "vinegar" })
	add(Body.hp < 65, "BADLY HURT", "FIRST AID", true, { "medbox", "poultice", "cooked" })
	add(Body.set >= Rules.FELT, if Body.stayed then "THE SET · HELD BACK" else "THE SET", "VINEGAR", true, if Body.stayed then {} else { "vinegar" })
	add(Body.ankle > 0.2, "TWISTED ANKLE", "TAPE", false, { "tape", "splint" })
	add(Body.arm > 0.2, "HURT ARM", "TAPE", false, { "tape", "splint" })
	add(Body.water_ < 0.4, "THIRSTY", "WATER", Body.water_ < 0.2, { "water" })
	add(Body.food < 0.4, "HUNGRY", "FOOD", Body.food < 0.2, { "cooked", "food", "meat" })
	add(Body.cold > 0.45, "COLD", if Body.cold > 0.7 then "GET INDOORS" else "GET WARM", Body.cold > 0.7, {})
	add(Body.hp < 95 and Body.hp >= 65, "BRUISED", "FIRST AID", false, { "medbox", "poultice" })
	return out
end

-- on: the frame it's drawn in, inside the sheet. inspect: what to do about a closer look at a gun. Gives back something to call
-- every frame, and the first thing on it for a controller to be on
function Kitbag.show(p: Frame, on: Frame, inspect: (number) -> ()): ((dt: number) -> (), TextButton)
	local clock = 0
	local chosen: Cell? = nil
	local menu: Frame? = nil
	local held: { io: InputObject, from: Cell, thing: Held, at: Vector3, ghost: ImageLabel? }? = nil
	local quiet = 0
	local heard = Hud.noted
	local paint: () -> ()
	local cells: { Cell } = {}
	local line: TextLabel

	-- a touch on nothing puts the question away
	local ground = kit.make("TextButton", on, { Name = "Ground", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, Selectable = false, Position = UDim2.fromOffset(0, 48), Size = UDim2.new(1, 0, 1, -48), ZIndex = 1 })
	local worn = kit.make("Frame", on, { Name = "WornGear", Position = UDim2.fromOffset(12, 52), Size = UDim2.fromOffset(182, Kitbag.HIGH - 64), BackgroundColor3 = PANEL, BackgroundTransparency = 0.1, BorderSizePixel = 0, ZIndex = 1 })
	local pack = kit.make("Frame", on, { Name = "Contents", Position = UDim2.fromOffset(200, 52), Size = UDim2.fromOffset(288, Kitbag.HIGH - 64), BackgroundColor3 = PANEL, BackgroundTransparency = 0.1, BorderSizePixel = 0, ZIndex = 1 })
	lined(worn, LINE)
	lined(pack, LINE)

	local function say(what: string)
		line.Text = what
	end

	local function shut()
		if menu then
			menu:Destroy()
			menu = nil
		end
		if chosen then
			chosen.edge.Color, chosen.edge.Thickness = LINE, 1
			chosen = nil
		end
	end

	-- Doing it -----------------------------------------------------------------------------------------------------------

	local function revision(): number
		return Interact.bag.revision
	end

	local function put(h: Held, much: number?)
		if h.kind == "gear" then
			if h.name == "wovenpack" or h.name == "quiver" then
				Net.Act:FireServer("discard", h.name, 1, revision())
			else
				Net.Act:FireServer("doff", h.key, true)
			end
		elseif h.kind == "spare" then
			Net.Act:FireServer("discard", "spare" .. h.key, 1, revision())
		else
			Net.Act:FireServer("discard", h.key, much or h.count, revision())
		end
	end

	-- a bandage, a drink, a wash: the pack's put down and you get on with it
	local function tend(name: string)
		local verb, _, why = Interact.tend(name)
		if not verb then
			say(why)
			return
		end
		Hud.shut("Pack")
		Interact.treat(name)
	end

	local function mend(h: Held)
		local x = Outfit.all[h.name]
		if Items.have(Interact.bag.counts, x.mend.name) < x.mend.count then
			say("It wants " .. string.lower(called(x.mend.name)) .. ".")
			return
		end
		Net.Act:FireServer("patch", h.key)
		Ear.play("Cloth", nil, { vol = 0.6 })
	end

	-- round a hat with the headlamp, or off with it. at: "head", or which one in the pack
	local function strap(at: any)
		Net.Act:FireServer("lamp", at, revision())
	end

	-- what's in j goes with what's in i
	local function couple(i: number, j: number)
		local tools = Interact.bag.tools
		Net.Act:FireServer("pair", i, j, tools[i].name, tools[j].name)
		Ear.play("GunUp", nil, { vol = 0.8, pitch = 1.06 })
		Haptics.play("tap", 0.8)
	end

	-- What can be done with it: the likeliest first
	local asking: ((title: string, said: string, list: { Choice }) -> ())? = nil
	local function parted(h: Held, out: { Choice })
		local name = h.name
		local t = if h.kind == "tool" then Interact.bag.tools[h.key] else nil
		local bits = if h.kind == "gear" or (t and t.mate) then nil else Scrap.of(name, if t then t.load else nil, if t then t.kit else nil)
		if not bits then
			return
		end
		table.insert(out, { label = "TAKE APART", act = function()
			-- (it's not something to do with a slip of the thumb)
			local ask = asking
			if ask then
				local away = Scrap.BENCH[name] and not Interact.atBench()
				ask(Grades.label(name, h.kit), "You'd get " .. string.lower(Scrap.words(bits)) .. "." .. (if away then " It wants a workbench." else ""), {
					{ label = "TAKE IT APART", bright = true, act = if away then nil else function()
						Net.Act:FireServer("apart", if h.kind == "spare" then "spare" .. h.key else h.key, revision())
						Ear.play("Cloth", nil, { vol = 0.6 })
						Ear.play("Rattle", nil, { vol = 0.4, pitch = 1.1 })
					end },
					{ label = "KEEP IT", act = function() end },
				})
			end
		end })
	end

	local function choices(h: Held): (string, { Choice })
		local out: { Choice } = {}
		local counts = Interact.bag.counts
		if h.kind == "gear" or h.kind == "spare" then
			local x = Outfit.all[h.name]
			if not x then
				return SAYS[h.name] or "", { { label = "DROP", act = function() put(h) end } }
			end
			local now = Worn.on[x.place]
			if h.kind == "spare" then
				table.insert(out, { label = if now then "EQUIP INSTEAD" else "EQUIP", bright = true, act = function()
					Net.Act:FireServer("dress", h.key, revision())
				end })
			else
				table.insert(out, { label = "TAKE OFF", bright = true, act = function()
					Net.Act:FireServer("doff", h.key, false)
				end })
			end
			if x.lamped and (counts.headlamp or 0) > 0 then
				table.insert(out, { label = "STRAP LAMP ON", bright = true, act = function() strap(h.key) end })
			elseif x.plain then
				table.insert(out, { label = "TAKE LAMP OFF", act = function() strap(h.key) end })
			end
			if (h.wear or 1) < 0.99 then
				local short = (counts[x.mend.name] or 0) < x.mend.count
				table.insert(out, { label = "MEND  ·  " .. x.mend.count .. " " .. called(x.mend.name) .. (if x.mend.bench then ", AT A BENCH" else ""), act = if short then nil else function() mend(h) end })
			end
			parted(h, out)
			table.insert(out, { label = "DROP", act = function() put(h) end })
			if h.kind == "gear" and x.place == "belt" and (counts.quiver or 0) > 0 then
				table.insert(out, { label = "DROP QUIVER", act = function() Net.Act:FireServer("discard", "quiver", 1, revision()) end })
			end
			if (h.wear or 1) <= 0 then
				return "In rags, and it won't stop anything until it's mended.", out
			end
			local much = Outfit.compare(h.name, if h.kind == "spare" then now else nil)
			return (if h.kind == "spare" and now then "Against what's on you: " else "") .. (if h.kind == "spare" and now then much else string.upper(string.sub(much, 1, 1)) .. string.sub(much, 2)) .. ".", out
		elseif h.kind == "tool" then
			local bag = Interact.bag
			local t, item = bag.tools[h.key], Items.all[h.name]
			if h.key ~= bag.hand then
				table.insert(out, { label = "HOLD", bright = true, act = function()
					Net.Act:FireServer("equip", h.key)
				end })
			end
			-- two small guns together, one for each hand; or each by itself again
			local mate = t.mate
			if mate then
				local room = Outfit.vacant(bag.tools, bag.more, mate.name)
				table.insert(out, { label = if room then "SPLIT THE PAIR" else "SPLIT  ·  NEEDS A FREE SLOT", act = if room then function()
					Net.Act:FireServer("split", h.key)
					Ear.play("GunUp", nil, { vol = 0.8, pitch = 0.94 })
				end else nil })
			else
				for n, i in Guns.partners(bag.tools, h.key) do
					if n <= 3 then
						table.insert(out, { label = "PAIR WITH " .. called(bag.tools[i].name) .. "  ·  " .. i, bright = true, act = function() couple(h.key, i) end })
					end
				end
			end
			if item.gun and not mate then
				table.insert(out, { label = "INSPECT", act = function() inspect(h.key) end })
			end
			-- off your hands and on to your back or your belt; or the other way about
			local to = nil :: number?
			for _, i in Outfit.ORDER do
				local free = bag.tools[i]
				if not to and (i > Outfit.HANDS) == (h.key <= Outfit.HANDS) and (not free or free.name == "") and Outfit.fits(Worn.on, i, h.name) then
					to = i
				end
			end
			if to then
				table.insert(out, { label = if to == Outfit.BACK then "ON YOUR BACK" elseif to > Outfit.HANDS then "PUT AWAY" else "TO HAND", act = function()
					Net.Act:FireServer("shift", h.key, to, revision())
				end })
			end
			parted(h, out)
			table.insert(out, { label = "DROP 1", act = function() put(h) end })
			local s = Grades.says(h.kit) .. math.round((h.wear or 1) * 100) .. "% condition."
			if mate then
				local function how(x: any): string
					return string.lower(called(x.name)) .. ", " .. math.round(x.wear * 100) .. "%, " .. Guns.read(x.load) .. " loaded. "
				end
				s = "Left: " .. how(mate) .. "Right: " .. how(t)
			elseif item.gun then
				s = if item.gun.fault == "parts" then "Past mending. Good for its mechanism." elseif item.gun.fault then "Won't fire. A repair tray would put it right." else s .. " " .. Guns.read(t.load) .. " loaded." .. (if t.suppressed then " Quiet." else "")
			elseif h.name == "backedbow" and (t.load or 0) > 0 then
				s ..= " Sling, " .. (t.load - 1) .. " uses."
			end
			return s, out
		end
		-- something there's a number of
		local s = SAYS[h.name] or ""
		local verb, what, why = Interact.tend(h.name)
		if verb then
			table.insert(out, { label = if verb == "VINEGAR" then what else verb, bright = true, act = function() tend(h.name) end })
			s = if h.name == "vinegar" then (if Body.raw then "Wash the wound before the Set gets in." else "It won't go. But it stops where it is for a while.") elseif s == "" then string.upper(string.sub(what, 1, 1)) .. string.lower(string.sub(what, 2)) .. "." else s
		elseif why ~= "" then
			s = why
		elseif h.name == "arrows" or h.name == "blunts" then
			local using = Quiver.pick(counts) == h.name
			table.insert(out, { label = if using then "IN USE" else "USE THESE", bright = true, act = if using then nil else function()
				Quiver.preferred = h.name
				Hud.bag(Interact.bag)
			end })
			s = if h.name == "blunts" then "Easy to get back. Poor against armour." else "Better against armour."
		end
		if h.name == "headlamp" then
			local on = Worn.on.head
			if on and Outfit.all[on.name].lamped then
				table.insert(out, { label = "STRAP TO YOUR " .. called(on.name), bright = true, act = function() strap("head") end })
			end
			for i, w in Interact.bag.spare or {} do
				if #out < 3 and Outfit.all[w.name].lamped then
					table.insert(out, { label = "STRAP TO " .. called(w.name), bright = true, act = function() strap(i) end })
				end
			end
			if #out == 0 then
				s = "It wants a hat to go round: wool, hard or hockey."
			end
		end
		parted(h, out)
		if h.count > 1 then
			table.insert(out, { label = "DROP 1", act = function() put(h, 1) end })
			table.insert(out, { label = "HALF", act = function() put(h, h.count // 2) end })
			table.insert(out, { label = "ALL", act = function() put(h, h.count) end })
		else
			table.insert(out, { label = "DROP 1", act = function() put(h, 1) end })
		end
		return s, out
	end

	-- The question, beside the thing it's about
	local WIDE = 190
	local function ask(c: Cell, title: string, said: string, list: { Choice })
		shut()
		chosen = c
		c.edge.Color, c.edge.Thickness = kit.PAINT, 2
		local m = kit.make("Frame", p, { Name = "Choices", BackgroundColor3 = Color3.fromRGB(12, 13, 13), BorderSizePixel = 0, ZIndex = 20, Active = true })
		menu = m
		kit.make("UICorner", m, { CornerRadius = UDim.new(0, 4) })
		lined(m, kit.DIM)
		label(m, 16, 10, 6, WIDE - 20, 18, kit.PAINT).Text = title
		local y = 26
		if said ~= "" then
			local tall = if #said > 34 then 32 else 17
			local t = label(m, 14, 10, y, WIDE - 20, tall)
			t.Text, t.TextWrapped = said, true
			t.TextYAlignment = Enum.TextYAlignment.Top
			y += tall + 4
		end
		y += 2
		local first: TextButton? = nil
		local i = 1
		while i <= #list do
			-- one to a row, but three ways to drop something share theirs
			local three = list[i].label == "DROP 1" and list[i + 1] ~= nil
			for k = 0, if three then 2 else 0 do
				local x = list[i + k]
				local w = if three then (WIDE - 16 - 8) / 3 else WIDE - 16
				local b = kit.button(m, x.label, { Position = UDim2.fromOffset(8 + k * (w + 4), y), Size = UDim2.fromOffset(w, 38), TextScaled = true, ZIndex = 21,
					BackgroundColor3 = if x.bright and x.act then kit.SIGN else Color3.fromRGB(34, 36, 36), TextColor3 = if not x.act then kit.DIM elseif x.bright then kit.PAINT else kit.INK, AutoButtonColor = x.act ~= nil })
				kit.make("UITextSizeConstraint", b, { MinTextSize = 8, MaxTextSize = 17 })
				kit.make("UIPadding", b, { PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5) })
				b.Activated:Connect(function()
					if x.act and menu == m then
						local back = c.b
						shut()
						x.act()
						if Input.device == "pad" and back.Parent then
							game:GetService("GuiService").SelectedObject = back
						end
					end
				end)
				first = first or b
			end
			y += 42
			i += if three then 3 else 1
		end
		local high = y + 4
		local s = p.AbsoluteSize.X / 500
		local at, size = (c.b.AbsolutePosition - p.AbsolutePosition) / s, c.b.AbsoluteSize / s
		local x = at.X + size.X + 6
		if x + WIDE > 494 then
			x = at.X - WIDE - 6
		end
		m.Size = UDim2.fromOffset(WIDE, high)
		m.Position = UDim2.fromOffset(math.clamp(x, 6, 494 - WIDE), math.clamp(at.Y - 6, 50, Kitbag.HIGH - high - 6))
		if first and Input.device == "pad" then
			game:GetService("GuiService").SelectedObject = first
		end
	end

	local function touched(c: Cell)
		say("")
		local h = c.holds
		asking = function(title, said, list)
			ask(c, title, said, list)
		end
		if chosen == c then
			shut()
		elseif h then
			local said, list = choices(h)
			ask(c, (if h.mate then Items.both(h.name, h.mate) else Grades.label(h.name, h.kit)) .. (if h.count > 1 then "  ×" .. h.count else ""), said, list)
		elseif c.shut then
			local tool = table.find(cells, c)
			if tool == Outfit.BACK then
				ask(c, "NOTHING TO HANG IT ON", "A sling holds one long thing across your back.", {})
			elseif tool and tool < Outfit.BACK then
				ask(c, "NOTHING TO PUT IT IN", "A tool belt holds two more tools. So does a rucksack.", {})
			else
				ask(c, "NOTHING TO PUT IT IN", "A rucksack, a woven pack or a coat with pockets holds more.", {})
			end
		elseif c.place then
			-- anything of yours that'd go on there
			local list: { Choice } = {}
			for i, w in Interact.bag.spare or {} do
				local x = Outfit.all[w.name]
				if x and x.place == c.place and #list < 4 then
					table.insert(list, { label = called(w.name), bright = true, act = function()
						Net.Act:FireServer("dress", i, revision())
					end })
				end
			end
			ask(c, Outfit.CALLED[c.place], if #list > 0 then "Put on:" elseif c.place == "belt" then "A tool belt goes here, or a quiver." elseif c.place == "strap" then "A sling goes here, for something long." else "Nothing on, and nothing in your pack to put there.", list)
		else
			shut()
		end
	end

	-- Dragging it ----------------------------------------------------------------------------------------------------------

	local function over(o: GuiObject, at: Vector3): boolean
		local a, z = o.AbsolutePosition, o.AbsoluteSize
		return at.X >= a.X and at.Y >= a.Y and at.X <= a.X + z.X and at.Y <= a.Y + z.Y
	end

	local function let(h: Held, at: Vector3)
		if not over(p, at) then
			put(h) -- over the side
		elseif h.kind == "spare" and over(worn, at) then
			Net.Act:FireServer("dress", h.key, revision())
		elseif h.kind == "gear" and over(pack, at) and Outfit.all[h.name] then
			Net.Act:FireServer("doff", h.key, false)
		elseif h.name == "headlamp" then
			-- on to a hat, wherever it is
			local on = Worn.on.head
			if over(worn, at) then
				if on and Outfit.all[on.name].lamped then
					strap("head")
				else
					say(if on then "There's one on it already." else "It wants a hat to go round.")
				end
				return
			end
			for _, c in cells do
				local to = c.holds
				if to and to.kind == "spare" and Outfit.all[to.name].lamped and over(c.b, at) then
					strap(to.key)
				end
			end
		elseif h.kind == "supply" and over(worn, at) then
			local verb, _, why = Interact.tend(h.name)
			if verb then
				tend(h.name)
			else
				say(if why ~= "" then why else "That's not for wearing.")
			end
		elseif h.kind == "tool" then
			for i, c in cells do
				if i <= Outfit.SLOTS and i ~= h.key and not c.shut and over(c.b, at) then
					if table.find(Guns.partners(Interact.bag.tools, i), h.key) then
						couple(i, h.key) -- (one small gun on to another)
						continue
					end
					Net.Act:FireServer("shift", h.key, i, revision())
				end
			end
		end
	end

	local function start(c: Cell)
		c.b.InputBegan:Connect(function(io)
			local t = io.UserInputType
			if (t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1) and c.holds and not held then
				held = { io = io, from = c, thing = c.holds, at = io.Position, ghost = nil }
			end
		end)
		c.b.Activated:Connect(function()
			if held and held.ghost or os.clock() < quiet then
				return
			end
			touched(c)
		end)
	end

	local moved = UIS.InputChanged:Connect(function(io)
		local h = held
		if not h or not (io == h.io or io.UserInputType == Enum.UserInputType.MouseMovement and h.io.UserInputType == Enum.UserInputType.MouseButton1) then
			return
		end
		local s = p.AbsoluteSize.X / 500
		if not h.ghost then
			if (io.Position - h.at).Magnitude < 9 * math.max(1, s) then
				return
			end
			shut()
			say(if h.thing.name == "headlamp" then "Drop it on a hat." elseif h.thing.kind == "spare" then "Drop it on yourself to put it on." elseif h.thing.kind == "gear" then "Drop it in the pack to take it off." elseif h.thing.kind == "supply" then "Let go of it off the edge to leave it here." elseif #Guns.partners(Interact.bag.tools, h.thing.key) > 0 then "Drop it on another small gun to pair them." else "")
			local g = kit.make("ImageLabel", p, { Name = "Dragged", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(62, 62), BackgroundTransparency = 1, ImageTransparency = 0.1, ZIndex = 30 })
			picture(g, h.thing.name)
			if h.thing.mate then
				picture(kit.make("ImageLabel", g, { Position = UDim2.fromOffset(-20, -8), Size = UDim2.fromOffset(52, 52), BackgroundTransparency = 1, ImageTransparency = 0.1, ZIndex = 29 }), h.thing.mate)
			end
			h.ghost = g
			h.from.pic.ImageTransparency = 0.7
		end
		local at = (Vector2.new(io.Position.X, io.Position.Y) - p.AbsolutePosition) / s;
		(h.ghost :: ImageLabel).Position = UDim2.fromOffset(at.X, at.Y - (if h.io.UserInputType == Enum.UserInputType.Touch then 18 else 0))
	end)
	local ended = UIS.InputEnded:Connect(function(io)
		local h = held
		if not h or not (io == h.io or io.UserInputType == Enum.UserInputType.MouseButton1 and h.io.UserInputType == Enum.UserInputType.MouseButton1) then
			return
		end
		held = nil
		if h.ghost then
			h.ghost:Destroy()
			quiet = os.clock() + 0.2
			say("")
			paint()
			let(h.thing, io.Position)
		end
	end)
	-- the phone's rung, or Roblox's menu's come up, with it still under their thumb: it goes back where it was
	local function forget()
		local h = held
		held = nil
		if h and h.ghost then
			h.ghost:Destroy()
			say("")
			paint()
		end
	end
	local rung = UIS.WindowFocusReleased:Connect(forget)
	local covered = game:GetService("GuiService").MenuOpened:Connect(forget)
	on.Destroying:Connect(function()
		moved:Disconnect()
		ended:Disconnect()
		rung:Disconnect()
		covered:Disconnect()
	end)
	ground.Activated:Connect(shut)

	-- You ------------------------------------------------------------------------------------------------------------------

	label(worn, 16, 10, 5, 100, 17, kit.PAINT).Text = "WORN GEAR"
	local state = label(worn, 12, 10, 22, 164, 13, kit.DIM)
	local FIGURE = Vector2.new(37, 40) -- where its corner is, and it's 108 by 216
	local parts: { [string]: ImageLabel } = {}
	for _, name in { "head", "body", "arms", "legs", "feet", "line" } do
		local at, size = Icons.part(name)
		parts[name] = kit.make("ImageLabel", worn, { Name = "Figure_" .. name, Position = UDim2.fromOffset(FIGURE.X, FIGURE.Y), Size = UDim2.fromOffset(108, 216), BackgroundTransparency = 1, Image = Icons.FIGURE, ImageRectOffset = at, ImageRectSize = size, ImageTransparency = if name == "line" then 0.1 else 1, ImageColor3 = if name == "line" then kit.PAINT else kit.RUST, ZIndex = 1 })
	end
	local gear: { [string]: Cell } = {}
	-- each of them, where it is, and what part of you it's a line from
	local SLOTS: { { any } } = {
		{ "head", 8, 40, 0.42, 0.09, "woolhat" }, { "body", 8, 97, 0.36, 0.25, "workcoat" }, { "arms", 8, 154, 0.12, 0.46, "gauntlets" }, { "belt", 8, 211, 0.40, 0.47, "toolbelt" },
		{ "back", 130, 40, 0.68, 0.2, "rucksack" }, { "strap", 130, 97, 0.58, 0.3, "sling" }, { "legs", 130, 154, 0.66, 0.66, "hideleggings" }, { "feet", 130, 211, 0.76, 0.96, "rubberboots" },
	}
	for _, s in SLOTS do
		local name, x, y = s[1] :: string, s[2] :: number, s[3] :: number
		local c = cell(worn, "Gear_" .. name, x, y, 44, 44, WELL)
		c.place = name
		gear[name] = c
		local t = kit.text(worn, 10, kit.ROAD, { Position = UDim2.fromOffset(x - 6, y + 44), Size = UDim2.fromOffset(56, 12), Text = Outfit.CALLED[name], TextColor3 = kit.DIM })
		t.Name = "Called"
		-- a thread from it to where it goes
		local from = Vector2.new(if x < 90 then x + 45 else x - 1, y + 22)
		local to = FIGURE + Vector2.new((s[4] :: number) * 108, (s[5] :: number) * 216)
		local d = to - from
		kit.make("Frame", worn, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((from.X + to.X) / 2, (from.Y + to.Y) / 2), Size = UDim2.fromOffset(d.Magnitude, 1), Rotation = math.deg(math.atan2(d.Y, d.X)), BackgroundColor3 = kit.DIM, BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 2 })
		kit.make("Frame", worn, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(to.X, to.Y), Size = UDim2.fromOffset(4, 4), Rotation = 45, BackgroundColor3 = kit.PAINT, BorderSizePixel = 0, ZIndex = 2 })
		start(c)
	end

	-- (a quiver hangs off the belt, if there's a belt)
	local hung = kit.make("ImageLabel", gear.belt.b, { Name = "Quiver", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, -5), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, Visible = false, ZIndex = 4 })

	-- and what's wrong with you
	local function gauge(y: number, called: string): (Frame, TextLabel)
		label(worn, 13, 10, y, 60, 14, kit.DIM).Text = called
		local track = kit.make("Frame", worn, { Name = called, Position = UDim2.fromOffset(66, y + 4), Size = UDim2.fromOffset(74, 6), BackgroundColor3 = Color3.fromRGB(48, 48, 44), BorderSizePixel = 0 })
		local n = label(worn, 13, 142, y, 32, 14)
		n.TextXAlignment = Enum.TextXAlignment.Right
		return kit.make("Frame", track, { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0 }), n
	end
	local health, much = gauge(268, "HEALTH")
	-- how much of everything that hits you stops in what you've got on
	local armour, stops = gauge(282, "ARMOUR")
	armour.BackgroundColor3 = Color3.fromRGB(138, 150, 158)
	local rows: { { b: TextButton, said: TextLabel, does: TextLabel, with: string? } } = {}
	for i = 1, 3 do
		local b = kit.button(worn, "", { Name = "Trouble" .. i, Position = UDim2.fromOffset(6, 298 + (i - 1) * 25), Size = UDim2.fromOffset(170, 23), BackgroundColor3 = WELL })
		local r = { b = b, said = label(b, 13, 7, 4, 98, 15), does = label(b, 13, 108, 4, 55, 15, kit.PAINT), with = nil :: string? }
		r.does.TextXAlignment = Enum.TextXAlignment.Right
		b.Activated:Connect(function()
			shut()
			if r.with then
				tend(r.with)
			elseif r.does.Text ~= "" then
				say("Nothing in your pack for that.")
			end
		end)
		rows[i] = r
	end
	local well = label(worn, 13, 10, 300, 164, 16, kit.DIM)

	-- Your hands, and the pack ----------------------------------------------------------------------------------------------

	label(pack, 13, 8, 4, 200, 14, kit.DIM).Text = "IN REACH"
	for i = 1, Outfit.SLOTS do
		-- the four that are to hand, and under them what a belt, a rucksack and a sling would hold
		local near = i <= Outfit.HANDS
		local c = cell(pack, "Tool" .. i, if near then 7 + (i - 1) * 69.5 else 7 + (i - 5) * 55.4, if near then 20 else 71, if near then 65.5 else 51.4, if near then 48 else 34, WELL)
		c.pic.Size = if near then UDim2.fromOffset(47, 47) else UDim2.fromOffset(36, 36)
		c.small = not near -- (there's no room for how good it is, only the line of it)
		local n = kit.text(c.b, 11, kit.ROAD, { Position = UDim2.fromOffset(4, 1), Size = UDim2.fromOffset(if i == Outfit.BACK then 30 else 12, 13), Text = if i == Outfit.BACK then "BACK" else tostring(i), TextColor3 = kit.DIM, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
		n.Name = "Number"
		cells[i] = c
		start(c)
	end
	label(pack, 16, 8, 108, 60, 17, kit.PAINT).Text = "PACK"
	local room = label(pack, 14, 60, 109, 90, 15)
	local grid = kit.make("ScrollingFrame", pack, { Name = "Grid", Position = UDim2.fromOffset(5, 126), Size = UDim2.fromOffset(281, 227), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 5, ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.fromOffset(0, 227), ScrollingEnabled = false })
	local function pocket(k: number): Cell
		local c = cells[Outfit.SLOTS + k]
		if not c then
			c = cell(grid, "Pocket" .. k, 2 + (k - 1) % 5 * 55.4, 1 + (k - 1) // 5 * 45, 51.4, 41, WELL)
			cells[Outfit.SLOTS + k] = c
			start(c)
		end
		return c
	end
	for k = 1, Outfit.MOST do
		pocket(k)
	end
	line = label(pack, 13, 8, 354, 272, 15, kit.PAINT)

	paint = function()
		local bag = Interact.bag
		local counts, spare = bag.counts, bag.spare or {}
		shut() -- (what it was asking about may not be there any more)
		for i = 1, Outfit.SLOTS do
			local t = bag.tools[i]
			local has = t and t.name ~= ""
			fill(cells[i], if has then { kind = "tool", key = i, name = t.name, wear = if t.mate then math.min(t.wear, t.mate.wear) else t.wear, count = 1, mate = if t.mate then t.mate.name else nil, kit = if t.mate then nil else t.kit } else nil, TINT.tool)
			cells[i].edge.Color = if i == bag.hand and has then kit.PAINT else LINE
			if not has and not Outfit.open(Worn.on, i) then
				Kitbag.lock(cells[i])
			end
		end
		local list = Kitbag.sorted(counts)
		local all = math.min(Outfit.MOST + 10, (if Items.rooms[counts] then Items.room(counts) else Outfit.POCKETS) + #spare)
		local used = #list + #spare
		for k = 1, math.max(Outfit.MOST, used, #cells - Outfit.SLOTS) do
			local c = pocket(k)
			local name, w = list[k], spare[k - #list]
			if name then
				fill(c, { kind = "supply", key = name, name = name, count = counts[name] }, Kitbag.tint(name))
			elseif w then
				fill(c, { kind = "spare", key = k - #list, name = w.name, wear = w.wear, count = 1 }, TINT.wear)
			else
				fill(c, nil)
			end
			c.b.Visible = k <= math.max(Outfit.MOST, used)
			if k > all and k > used then
				Kitbag.lock(c) -- nowhere to put it: no pack, or none big enough
			end
		end
		local tall = math.ceil(math.max(Outfit.MOST, used) / 5) * 45 + 2
		grid.CanvasSize, grid.ScrollingEnabled = UDim2.fromOffset(0, tall), used > Outfit.MOST
		room.Text = used .. " / " .. all
		room.TextColor3 = if used >= all then Color3.fromRGB(226, 142, 100) else kit.INK

		local on_ = Worn.on
		state.Text = words(on_)
		local share = Outfit.armour(on_)
		armour.Size, stops.Text = UDim2.fromScale(share, 1), math.round(share * 100) .. "%"
		stops.TextColor3 = if share > 0 then kit.INK else kit.DIM
		picture(hung, if on_.belt and (counts.quiver or 0) > 0 then "quiver" else nil)
		for name, c in gear do
			local w: Outfit.Worn? = on_[name]
			if name == "back" and not w and (counts.wovenpack or 0) > 0 then
				fill(c, { kind = "gear", key = "back", name = "wovenpack", count = 1 }, TINT.wear)
			elseif name == "belt" and not w and (counts.quiver or 0) > 0 then
				fill(c, { kind = "gear", key = "belt", name = "quiver", count = 1 }, TINT.wear)
			elseif w then
				fill(c, { kind = "gear", key = name, name = w.name, wear = w.wear, count = 1 }, TINT.wear)
			else
				fill(c, nil)
				-- the ghost of what might be there
				for _, s in SLOTS do
					if s[1] == name then
						picture(c.pic, s[6] :: string)
					end
				end
				c.pic.ImageTransparency, c.pic.ImageColor3 = 0.76, Color3.fromRGB(210, 206, 190)
			end
		end
	end

	-- how you are changes under your eyes; what's in the pack only when it does
	local sent, seen, dressed = "", nil :: any, nil :: any
	local list: { Trouble } = {}
	local function doctor()
		much.Text = tostring(math.ceil(Body.hp))
		health.Size = UDim2.fromScale(math.clamp(Body.hp / 100, 0, 1), 1)
		health.BackgroundColor3 = if Body.hp > 60 then GOOD elseif Body.hp > 30 then FAIR else kit.RUST
		list = troubles()
		for i, r in rows do
			local x = list[i]
			r.b.Visible = x ~= nil
			r.with = nil
			if x then
				for _, name in x.with do
					if not r.with and (name == "press" or (Interact.bag.counts[name] or 0) > 0) and Interact.tend(name) then
						r.with = name
					end
				end
				r.said.Text, r.said.TextColor3 = x.said, if x.bad then Color3.fromRGB(226, 142, 100) else kit.INK
				r.does.Text = if r.with == "press" then "PRESS" elseif r.with then (if r.with == "vinegar" or r.with == "rags" then x.verb else called(r.with :: string)) elseif #x.with > 0 then "NO " .. x.verb elseif x.said == "COLD" then x.verb else ""
				r.does.TextColor3 = if r.with then kit.PAINT else kit.DIM
				r.b.BackgroundTransparency = if r.with then 0 else 0.5
				r.b.AutoButtonColor = r.with ~= nil
			end
		end
		well.Visible = #list == 0
		well.Text = "Nothing the matter with you."
	end
	local function skin()
		local beat = 0.5 + 0.5 * math.sin(clock * 5)
		for name in WHERE do
			local sore = math.clamp((Body.hurts[name] or 0) / 45, 0, 1)
			if name == "arms" then
				sore = math.max(sore, if Body.arm > 0.2 then Body.arm * 0.8 else 0)
			elseif name == "feet" then
				sore = math.max(sore, if Body.ankle > 0.2 then Body.ankle * 0.9 else 0)
			end
			local open = Body.bleed > 0.02 and (Body.gash or "body") == name
			local o = parts[name]
			if sore > 0.03 or open then
				o.ImageColor3 = if open then Color3.fromRGB(176, 40, 30) else kit.RUST
				o.ImageTransparency = 1 - math.max(0.2 + 0.55 * sore, if open then 0.45 + 0.35 * beat else 0)
			elseif Worn.on[name] and Worn.on[name].wear > 0 then
				o.ImageColor3, o.ImageTransparency = GOOD, 0.8
			else
				o.ImageTransparency = 1
			end
		end
	end

	local function step(dt: number)
		clock += dt
		if Hud.noted ~= heard then
			heard = Hud.noted
			say(Hud.said)
		end
		if held then
			skin()
			return -- (not while it's in the air)
		end
		if seen ~= Interact.bag or dressed ~= Worn.changed then
			seen, dressed = Interact.bag, Worn.changed
			paint()
			sent = ""
		end
		local now = string.format("%d %.1f %s %s %.1f %.1f %.1f %.1f %.2f %.2f %s", Body.hp, Body.bleed, tostring(Body.raw), tostring(Body.stayed), Body.ankle, Body.arm, Body.food, Body.water_, Body.cold, Body.set, tostring(Body.gash))
		if now ~= sent then
			sent = now
			doctor()
		end
		skin()
	end
	step(0)
	return step, cells[1].b
end

return Kitbag
