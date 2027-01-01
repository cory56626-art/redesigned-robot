--!strict
-- Taking things apart (what comes of it is Scrap's business). What you're carrying, on your knee; and the furniture, with
-- something heavy enough in your hand. A chair that's been taken apart isn't there any more: not to be seen, not to be
-- walked round, and not to get behind. What was standing on it's on the floor.
-- It's written down, the way drawers are. Somebody else drags another one in after a few days, if the house isn't yours.
local Shared = game:GetService("ReplicatedStorage").Shared
local Abed = require(Shared.Abed)
local Craft = require(Shared.Craft)
local Items = require(Shared.Items)
local Moves = require(Shared.Moves)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Scrap = require(Shared.Scrap)
local Bench = require(script.Parent.Bench)
local Build = require(script.Parent.Build)
local Director = require(script.Parent.Director)
local Footing = require(script.Parent.Footing)
local Home = require(script.Parent.Home)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local World = require(script.Parent.World)
local Workshop = require(script.Parent.Workshop)

local UP = Vector3.yAxis
local RETURN = 4 -- days before there might be another where it was

-- block: the box that does the bumping. over: what's written on it, that goes where it goes. off: the day it went. fell:
-- what was standing on it, and how far down that is now
type Piece = { part: BasePart, name: string, block: BasePart?, house: number, over: { BasePart }, off: number?, fell: { { part: BasePart, down: Vector3 } } }

local Stripping = { pieces = {} :: { [BasePart]: Piece } }
local byName: { [string]: Piece } = {}
local folders = Build.folders

-- What each thing takes up, from side to side, whichever way it's been turned
local function reach(p: BasePart): Vector3
	local s, cf = p.Size / 2, p.CFrame
	local x, y, z = cf.XVector * s.X, cf.YVector * s.Y, cf.ZVector * s.Z
	return Vector3.new(math.abs(x.X) + math.abs(y.X) + math.abs(z.X), math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y), math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z))
end

-- Everything in the county small enough to be standing on something, by the square of ground it's over
local CELL = 12
local lying: { [number]: { BasePart } } = {}
local function square(x: number, z: number): number
	return math.floor(x / CELL) * 4096 + math.floor(z / CELL)
end
local function note(p: Instance)
	if p:IsA("BasePart") and p.Name ~= "Block" and math.max(p.Size.X, p.Size.Y, p.Size.Z) < 9 then
		local k = square(p.Position.X, p.Position.Z)
		lying[k] = lying[k] or {}
		table.insert(lying[k], p)
	end
end

-- What's on it, or on a shelf of it
local function onto(p: BasePart): { BasePart }
	local out: { BasePart } = {}
	local s, inv = p.Size / 2, p.CFrame:Inverse()
	local function look(x: BasePart)
		if x == p then
			return
		end
		local l = inv * x.Position
		if math.abs(l.X) < s.X + 0.12 and math.abs(l.Z) < s.Z + 0.12 then
			local foot = inv * (x.Position - UP * reach(x).Y)
			if foot.Y > -s.Y * 0.8 and foot.Y < s.Y + 0.3 then
				table.insert(out, x)
			end
		end
	end
	local at = p.Position
	for i = -1, 1 do
		for k = -1, 1 do
			for _, x in lying[square(at.X + i * CELL, at.Z + k * CELL)] or {} do
				look(x)
			end
		end
	end
	return out
end

-- Something that stays where it is, and so whatever it's standing on does too: anything that's lit, or that somebody works
local function fixed(x: BasePart): boolean
	local use = x:GetAttribute("Use")
	return x.Name == "Flame" or x.Name == "Bulb" or x.Name == "lantern" or x.Name == "oillamp" or x.Name == "candles" or x.Name == "vise" or x.Name == "walllamp" or x:FindFirstChildWhichIsA("Light", true) ~= nil
		or (use ~= nil and use ~= "take" and use ~= "search")
end

function Stripping.start()
	for _, p in folders.Dress:GetChildren() do
		note(p)
	end
	for _, p in folders.Dress:GetChildren() do
		if not p:IsA("BasePart") or not Scrap.standing[p.Name] then
			continue
		end
		local use = p:GetAttribute("Use")
		local house = Nav.near(p.Position) // 100
		if use ~= nil and use ~= "search" then
			continue
		elseif World.knots[house] and (Abed.KINDS[p.Name] or p.Name == "toolchest") then
			continue -- (somebody's going to want to live there)
		end
		local over, stays = {}, false
		for _, x in onto(p) do
			if fixed(x) then
				stays = true
			elseif x.Name == "Words" then
				table.insert(over, x)
			end
		end
		if stays then
			continue
		end
		local at = p.Position * 2
		local name = string.format("%d,%d,%d", math.round(at.X), math.round(at.Y), math.round(at.Z))
		local it: Piece = { part = p, name = name, block = Build.bumps[p], house = house, over = over, fell = {} }
		Stripping.pieces[p], byName[name] = it, it
		p:SetAttribute("Apart", true)
	end
	Home.stripped = Stripping.restore
	Home.strips = Stripping.describe;
	(Director.dawn :: BindableEvent).Event:Connect(Stripping.refill)
end

local function shift(x: BasePart, by: Vector3)
	x.CFrame += by
	local block = Build.bumps[x]
	if block then
		block.CFrame += by
	end
end

-- It goes, and what was on it comes down
local function away(it: Piece, day: number)
	local p = it.part
	local floor = p.Position.Y - reach(p).Y
	-- (the loot's lying about in a folder of its own)
	for _, list in { onto(p), folders.Items:GetChildren() :: { any } } do
		for _, x in list do
			if x:IsA("BasePart") and not table.find(it.over, x) then
				local l, s = p.CFrame:PointToObjectSpace(x.Position), p.Size / 2
				local low = x.Position.Y - reach(x).Y
				if math.abs(l.X) < s.X + 0.12 and math.abs(l.Z) < s.Z + 0.12 and low > floor + 0.2 and low < p.Position.Y + reach(p).Y + 0.3 then
					shift(x, Vector3.new(0, floor - low + 0.02, 0))
					table.insert(it.fell, { part = x, down = Vector3.new(0, floor - low + 0.02, 0) })
				end
			end
		end
	end
	it.off = day
	p.Parent = nil
	if it.block then
		it.block.Parent = nil
	end
	for _, x in it.over do
		x.Parent = nil
	end
	local way = World.ways[p]
	if way and way.free then
		way.free()
		way.free = nil
	end
end

local function back(it: Piece)
	it.off = nil
	it.part.Parent = folders.Dress
	if it.block then
		it.block.Parent = folders.Dress
	end
	for _, x in it.over do
		x.Parent = folders.Dress
	end
	for _, x in it.fell do
		shift(x.part, -x.down)
	end
	table.clear(it.fell)
	local way = World.ways[it.part]
	if way then
		way.free = Footing.block(way.cf, way.size)
	end
end

local due: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local function soon(p: People.Person, every: number): boolean
	local to = Moves.due(due[p.player] or 0, os.clock(), every)
	if to then
		due[p.player] = to
	end
	return to == nil
end

-- What it came to: into your pockets, and what won't go in at your feet
local function hand(p: People.Person, bits: { Scrap.Bit }, wear: number?)
	local got = {}
	for _, b in bits do
		local took, out = People.give(p, b.name, b.count, wear)
		if took < b.count then
			Home.lay(b.name, p.pos + p.root.CFrame.LookVector * 1.4 + UP * 0.05, b.count - took, wear, nil, nil, p.player)
		end
		if out then
			People.spill(p, out)
		end
		table.insert(got, { name = b.name, count = b.count })
	end
	return got
end

-- The furniture. They've been at it for as long as it takes
function Stripping.take(p: People.Person, what: any)
	local it = if typeof(what) == "Instance" then Stripping.pieces[what :: any] else nil
	local item, tool = People.held(p)
	local secs = if it then Scrap.secs(it.part.Name, item.name) else nil
	if not it or it.off or not secs or not tool or not p.alive or p.down or p.caught or p.bed then
		return
	end
	local on = it.part
	local l = on.CFrame:PointToObjectSpace(p.pos + UP * 3)
	local s = on.Size / 2
	local gap = Vector3.new(math.max(0, math.abs(l.X) - s.X), math.max(0, math.abs(l.Y) - s.Y), math.max(0, math.abs(l.Z) - s.Z)).Magnitude
	if gap > 8 or (on:GetAttribute("Use") == "search" and not on:GetAttribute("Searched")) or soon(p, secs * p.sk.secs * 0.7) then
		return
	end
	local bits = Scrap.standing[on.Name]
	local metal = Scrap.metal(on.Name)
	Net.Tell:FireAllClients("stripped", on.CFrame, on.Size, on:GetAttribute("Surface") or "wood")
	away(it, Director.day)
	-- (ninety square yards of it, in a room built to carry a whisper)
	Noise.emit(on.Position, if Scrap.ONCE[on.Name] then 84 elseif metal then 64 else 58, if Scrap.ONCE[on.Name] then 0.9 else 0.45, p.player, "item")
	local got = hand(p, bits)
	People.learn(p, "hands", 2 + secs)
	-- it's hard on whatever you did it with, if not very
	tool.wear -= 1.5 / (item.break_ or 200) * p.sk.wear
	if tool.wear <= 0 then
		if item.made then
			Bench.off(p, item, p.root.CFrame.LookVector)
		else
			p.slots[p.hand] = nil
			Net.Tell:FireClient(p.player, "broke", item.name)
		end
	end
	People.sendBag(p)
	Net.Tell:FireClient(p.player, "apart", got)
	Recorder.note(p.player, "strip", on.Name)
end

-- Something you've got on you. key: a slot, "spare" and which, or what it is
function Stripping.carried(p: People.Person, key: any, revision: any)
	if not p.alive or p.down or p.caught or p.bed or type(revision) ~= "number" or revision ~= p.bagRevision then
		return
	end
	local n = if type(key) == "string" then tonumber(string.match(key, "^spare(%d+)$")) else nil
	local w = if n then p.spare[n] else nil
	local t = if type(key) == "number" then p.slots[key] else nil
	local name = if w then w.name elseif t then t.name elseif type(key) == "string" and (p.counts[key] or 0) > 0 then key else nil
	local bits = if name then Scrap.of(name, if t then t.load else nil, if t then t.kit else nil) else nil
	if not name or not bits or (t and t.mate) then
		return
	elseif name == "wovenpack" and People.over(p) + Items.WOVEN > 0 then
		Net.Tell:FireClient(p.player, "note", "There's too much in it. Make some room first.")
		return
	elseif Scrap.BENCH[name] and not Workshop.near(p) then
		Net.Tell:FireClient(p.player, "note", "That wants a workbench.")
		return
	elseif soon(p, 0.8) then
		return
	end
	if w and n then
		table.remove(p.spare, n)
	elseif t then
		local handle = Craft.of(name)
		-- (what's left of something that was tied together's still in your hand)
		p.slots[key] = if handle then People.tool(handle, 0.6, nil, t.kit) else nil
		if handle then
			table.remove(bits, 1)
		end
	else
		p.counts[name] -= 1
	end
	local got = hand(p, bits, if w then w.wear else nil)
	People.learn(p, "hands", 1.5)
	Noise.emit(p.pos, 46, 0.2, p.player, "item")
	People.sendBag(p)
	Net.Tell:FireClient(p.player, "apart", got)
	Recorder.note(p.player, "apart", name)
end

-- A few days on, there's another one there
function Stripping.refill(day: number)
	for _, it in Stripping.pieces do
		if it.off and not Scrap.ONCE[it.part.Name] and day - it.off >= RETURN and math.random() < 0.34 and People.clear(it.part.Position) > 60 then
			local h = Director.houses[it.house]
			if not h or h.state ~= "sealed" then
				back(it)
			end
		end
	end
end

-- Written down, and read back
function Stripping.describe(): { [string]: number }
	local out = {}
	for name, it in byName do
		out[name] = it.off
	end
	return out
end
function Stripping.restore(saved: { [string]: any }?)
	for name, day in saved or {} do
		local it = byName[name]
		if it and not it.off and type(day) == "number" then
			away(it, day)
		end
	end
end

return Stripping
