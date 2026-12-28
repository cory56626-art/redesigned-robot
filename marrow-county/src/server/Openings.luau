--!strict
-- Doors, windows and the boards across them. The server keeps the truth: how far open, how many nails, what's left.
-- Clients animate it from the attributes. Every change also changes how sound and the infected get through.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Acoustics = require(Shared.Acoustics)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Hash = require(Shared.Hash)
local Build = require(script.Parent.Build)
local Noise = require(script.Parent.Noise)

export type Board = { part: BasePart, slot: number, nails: number, blows: number, health: number, inside: number, hung: boolean, by: Player? } -- by: who's holding it up
export type State = {
	o: Build.Opening, way: Nav.Way, sound: Acoustics.Opening, open: number, health: number, glass: boolean, boards: { [number]: Board }, slots: number,
	line: Model?, brace: { [Player]: number }, broken: boolean, crowd: number,
}

local Openings = { all = {} :: { State }, by = {} :: { [number]: State } }

-- One string across the inside sill. It never contributes to board strength
-- or blocks a route. The first infected to start climbing pulls it down.
function Openings.line(s: State, side: number)
	if s.line then s.line:Destroy() end
	s.line = nil
	local o = s.o
	o.model:SetAttribute("TinSide", if side ~= 0 then side else nil)
	if side == 0 then return end
	local line = Instance.new("Model")
	line.Name = "WarningLine"
	local at = o.cf * CFrame.new(0, o.sill + .85, side * .46)
	local cord = Instance.new("Part")
	cord.Name, cord.Size, cord.CFrame = "Twine", Vector3.new(o.width+.1,.038,.038), at
	cord.Color, cord.Material = Color3.fromRGB(145,117,77), Enum.Material.Fabric
	cord.Parent = line
	local tin = Build.prop("tripline", at * CFrame.new(.15,-.55,0) * CFrame.Angles(0,.25,-.1), 1, line)
	for _, part in {cord, tin} do
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	end
	s.line, line.Parent = line, o.model
end

function Openings.trip(s: State)
	if not s.line then return end
	local at = s.o.pos
	Openings.line(s, 0)
	Net.Tell:FireAllClients("tinAlarm", at)
	Noise.emit(at, 88, .85, nil, "item")
end

local function count(s: State): number
	local n = 0
	for _ in s.boards do
		n += 1
	end
	return n
end
Openings.count = count

-- Anything solid in the way?
function Openings.shut(s: State): boolean
	if s.o.kind == "arch" then
		return false
	elseif s.o.kind == "bars" then
		return true
	end
	if next(s.boards) then
		return true
	end
	if s.o.kind == "door" then
		return not s.broken and s.open < 0.3
	end
	return s.glass
end

function Openings.refresh(s: State)
	local n = count(s)
	local o = s.o
	local shut = Openings.shut(s)
	local loss, cost = 1, 2
	if o.kind == "door" then
		if not s.broken then
			loss = if s.open < 0.08 then 15 elseif s.open < 0.4 then 7 else 2
			cost = if s.open < 0.3 then 16 + s.health * 0.12 else 2
		end
		if next(s.brace) then
			cost += 6
		end
	elseif o.kind == "bars" then
		loss, cost = 0.5, 999
	elseif o.kind == "window" then
		loss = if s.glass then 9 else 1.5
		cost = if o.width < 2.4 then 999 else (if s.glass then 12 else 7)
	end
	loss += n * 4.5
	cost += n * 13
	s.way.cost, s.way.shut = cost, shut
	s.sound.loss = loss
	local m = o.model
	m:SetAttribute("Open", s.open)
	m:SetAttribute("Boards", n)
	m:SetAttribute("Glass", s.glass)
	m:SetAttribute("Broken", s.broken)
	m:SetAttribute("Loss", loss)
	m:SetAttribute("Health", s.health)
	if o.leaf then
		-- an open door is out of the way of everything
		o.leaf.CanCollide = s.open < 0.3
		o.leaf.CanQuery = s.open < 0.3
	end
end

function Openings.start(list: { Build.Opening })
	for _, o in list do
		local way: Nav.Way = { id = o.id, house = o.house, kind = o.kind, pos = o.cf.Position, normal = o.normal, a = o.a, b = o.b, width = o.width, sill = o.sill, cost = 2, shut = false }
		local sound: Acoustics.Opening = { pos = o.pos, normal = o.normal, house = o.house, loss = 1, width = o.width }
		local s: State = { o = o, way = way, sound = sound, open = o.ajar, health = if o.kind == "door" then 100 else 0, glass = o.glass ~= nil, boards = {}, slots = if o.kind == "door" then 5 elseif o.kind == "window" then (if o.head - o.sill < 3 then 2 else 4) else 0, brace = {}, broken = false, crowd = 0 }
		table.insert(Openings.all, s)
		Openings.by[o.id] = s
		table.insert(Nav.ways, way)
		if o.a == 0 or o.b == 0 then
			table.insert(Acoustics.openings, sound)
		end
		o.model:SetAttribute("Slots", s.slots)
		Openings.refresh(s)
	end
end

-- where a board in this slot goes; side is +1 or -1, the side of the wall the person is on
local function slotAt(s: State, slot: number, side: number): CFrame
	local o = s.o
	local h = o.head - o.sill
	local y = o.sill + h * ((slot - 0.5) / s.slots)
	local lean = (Hash.at(o.id, slot, 7) - 0.5) * 0.2
	return o.cf * CFrame.new((Hash.at(o.id, slot, 8) - 0.5) * 0.4, y, side * 0.58) * CFrame.Angles(0, if side > 0 then math.pi else 0, lean)
end

local function sideOf(s: State, from: Vector3): number
	return if (s.o.cf:PointToObjectSpace(from)).Z > 0 then 1 else -1
end

-- the next empty place, starting at the height of a chest
function Openings.free(s: State): number?
	for _, k in (if s.slots >= 4 then { 3, 2, 4, 1, 5 } else { 1, 2 }) do
		if k <= s.slots and not s.boards[k] then
			return k
		end
	end
	return nil
end

-- A board on this side that's hanging by one nail, and nobody seeing to it
function Openings.loose(s: State, from: Vector3): Board?
	local side = sideOf(s, from)
	for _, b in s.boards do
		if b.hung and b.nails == 1 and b.inside == side then
			return b
		end
	end
	return nil
end

-- Lifts it back into place, ready for its other nail; or lets it swing down again
function Openings.lift(b: Board, up: boolean)
	b.hung = not up
	b.part:SetAttribute("Hung", if up then 0 else (if (b.part:GetAttribute("Slot") :: number) % 2 == 0 then 1 else -1))
end

-- Somebody put this up and never got to the second nail
function Openings.half(s: State, from: Vector3)
	local slot = Openings.hold(s, from)
	local b = slot and s.boards[slot]
	if b then
		b.nails, b.health = 1, 55
		b.part:SetAttribute("Nails", 1)
		Openings.lift(b, false)
		Openings.refresh(s)
	end
end

-- Somebody boarded this up properly, before you came
function Openings.nailed(s: State, from: Vector3, count: number)
	for _ = 1, count do
		local slot = Openings.hold(s, from)
		local b = slot and s.boards[slot]
		if b then
			b.nails, b.health = 2, 125
			b.part:SetAttribute("Nails", 2)
		end
	end
	Openings.refresh(s)
end

-- A plank across a place, on one side or the other
local function across(s: State, slot: number, side: number, by: Player?): Board
	-- finished before it's put in the world, so it arrives everywhere in one piece
	local p = Build.prop(if Hash.at(s.o.id, slot, 9) > 0.5 then "plank1" else "plank2", CFrame.identity, 1, Build.nowhere)
	p.Size = Vector3.new(s.o.width + 1.7, p.Size.Y, p.Size.Z)
	p.CFrame = slotAt(s, slot, side)
	p.Name = "Board"
	p.CanCollide, p.CanQuery = true, true
	p:SetAttribute("Loss", 4)
	p:SetAttribute("Surface", "wood")
	p:SetAttribute("Slot", slot)
	p:SetAttribute("Nails", 0)
	p:SetAttribute("Side", side)
	p.Parent = s.o.model
	local b: Board = { part = p, slot = slot, nails = 0, blows = 0, health = 60, inside = side, hung = false, by = by }
	s.boards[slot] = b
	return b
end

-- Holds a plank up in the next free place. It isn't fixed until it's been nailed.
function Openings.hold(s: State, from: Vector3, by: Player?): number?
	local slot = Openings.free(s)
	if not slot or s.o.kind == "arch" then
		return nil
	end
	if s.o.kind == "door" and not s.broken and s.open > 0 then
		return nil -- shut it first
	end
	across(s, slot, sideOf(s, from), by)
	Openings.refresh(s)
	return slot
end

-- Whoever it is, they've let go of whatever they were holding up. Returns how many planks that leaves them with in their hands.
function Openings.release(by: Player): number
	local n = 0
	for _, s in Openings.all do
		for k, b in s.boards do
			if b.by == by then
				b.by = nil
				if b.nails == 0 then
					Openings.drop(s, k, false)
					n += 1
				elseif b.nails == 1 then
					Openings.lift(b, false)
				end
			end
		end
	end
	return n
end

local BLOWS = 2 -- good ones, to sink a nail, with a hammer

-- One blow. good: how well what you're using drives a nail, a hammer being 1. Returns how the nail went: "in" when it's
-- home, "more" if it needs another, nil if there's nothing to hit.
-- firm: how much better than most they are at putting one up. hush: how much of the noise of it there is
function Openings.blow(s: State, slot: number, power: number, good: number, firm: number?, hush: number?): string?
	local b = s.boards[slot]
	if not b or b.nails >= 2 then
		return nil
	end
	b.blows += math.clamp(power, 0.35, 1.3) * good
	Noise.emit(b.part.Position, 66 + 19 * math.clamp(power, 0, 1.2) + (if hush and hush < 1 then 24 * (hush - 1) else 0), 1, nil, "hammer")
	if b.blows >= BLOWS - 0.1 then
		b.blows = 0
		b.nails += 1
		b.hung = false
		b.part:SetAttribute("Hung", 0)
		b.part:SetAttribute("Nails", b.nails)
		b.health = (45 + 40 * b.nails) * (firm or 1)
		b.part.CFrame = slotAt(s, slot, b.inside)
		Openings.refresh(s)
		return "in"
	end
	return "more"
end

-- Takes a board away. broken: it splits; otherwise it can be used again. eased: by hand, a nail at a time, and into your arms
function Openings.drop(s: State, slot: number, broken: boolean, push: Vector3?, eased: boolean?)
	local b = s.boards[slot]
	if not b then
		return
	end
	s.boards[slot] = nil
	Net.Tell:FireAllClients("board", if broken then "break" elseif eased then "eased" else "off", s.o.id, b.part.CFrame, push or Vector3.zero)
	b.part:Destroy()
	Openings.refresh(s)
end

-- Taking one down on purpose: one on your side of it if there is one, and one on the far side only if there's something to get
-- behind it with (through: there is). It's a lot quieter than breaking it. Returns how many nails were in it, nil for no board.
function Openings.pry(s: State, from: Vector3, through: boolean, loud: number): number?
	local side = sideOf(s, from)
	for _, far in { false, true } do
		if far and not through then
			break
		end
		for _, k in { 5, 1, 4, 2, 3 } do
			local b = s.boards[k]
			if b and (b.inside ~= side) == far and not (b.by and b.nails == 0) then
				local at, nails = b.part.Position, b.nails
				Openings.drop(s, k, false, nil, true)
				Noise.emit(at, loud, 0.8, nil, "pry")
				return nails
			end
		end
	end
	return nil
end

-- how: 0 eased, 1 ordinary, 2 thrown; -1 nosed open by a dog, and nothing outside will ever hear it
function Openings.swing(s: State, open: number, how: number)
	if s.o.kind ~= "door" or s.broken or next(s.boards) then
		return
	end
	s.open = math.clamp(open, 0, 1)
	Openings.refresh(s)
	if how >= 0 then
		Noise.emit(s.o.pos, if how >= 2 then 80 elseif how >= 1 then 56 else 37, 0.6, nil, "door")
	end
	Net.Tell:FireAllClients("door", "swing", s.o.id, Vector3.new(open, how, 0))
end

-- Off its hinges
local function unhang(s: State)
	s.broken, s.open, s.health = true, 1, 0
	for _, d in s.o.model:GetChildren() do
		if d:IsA("BasePart") then
			d:Destroy()
		end
	end
	s.o.leaf = nil
end

-- Out of its frame
local function shatter(s: State)
	s.glass = false
	if s.o.glass then
		(s.o.glass :: BasePart):Destroy()
		s.o.glass = nil
	end
	Build.shards(s.o.model, s.o.cf, s.o.width, s.o.sill, s.o.head)
end

-- Something hits it from outside. Returns true once there's nothing left in the way.
function Openings.bash(s: State, force: number, from: Vector3): boolean
	local o = s.o
	local push = (o.pos - from) * Vector3.new(1, 0, 1)
	push = if push.Magnitude > 0.01 then push.Unit else o.normal
	-- somebody's weight against it takes most of the blow, and somebody else's most of what's left
	local through = force
	for p, strength in s.brace do
		local root = p.Character and p.Character.PrimaryPart
		if p.Parent and root and (root.Position - o.pos).Magnitude < 9 then
			through *= 1 - 0.8 * strength
			Net.Tell:FireClient(p, "slam", o.id, force)
		else
			s.brace[p] = nil
		end
	end
	-- the boards on the near side of the blow go first
	local best: Board? = nil
	for _, b in s.boards do
		if not best or b.health < best.health then
			best = b
		end
	end
	if best then
		local b = best :: Board
		b.health -= through * (if b.nails == 0 then 3 else 1)
		b.part:SetAttribute("Shook", (b.part:GetAttribute("Shook") or 0) :: number + 1)
		Net.Tell:FireAllClients("board", "bash", o.id, b.part.CFrame, push * math.min(1, force / 60))
		if b.health <= 0 then
			Openings.drop(s, b.slot, math.random() < 0.6, push * force * 0.4)
		elseif b.nails == 2 and b.health < 55 then
			-- one end lets go and it swings down on the other nail
			b.nails = 1
			b.part:SetAttribute("Nails", 1)
			Openings.lift(b, false)
			Net.Tell:FireAllClients("board", "slip", o.id, b.part.CFrame, push)
		end
		Noise.emit(o.pos, 76, 0.9, nil, "bash")
		Openings.refresh(s)
		return not Openings.shut(s)
	end
	if s.glass then
		Openings.smash(s, push)
		return not Openings.shut(s)
	end
	if o.kind == "door" and not s.broken and s.open < 0.3 then
		s.health -= through
		Noise.emit(o.pos, 78, 0.9, nil, "bash")
		if s.health <= 0 then
			Net.Tell:FireAllClients("door", "burst", o.id, push)
			unhang(s)
			for p in s.brace do
				s.brace[p] = nil
			end
		else
			Net.Tell:FireAllClients("door", "bash", o.id, push)
		end
		Openings.refresh(s)
	end
	return not Openings.shut(s)
end

function Openings.smash(s: State, push: Vector3)
	if not s.glass then
		return
	end
	local g = s.o.glass
	if g then
		Net.Tell:FireAllClients("glass", s.o.id, g.CFrame, g.Size, push)
	end
	shatter(s)
	Noise.emit(s.o.pos, 86, 0.6, nil, "glass")
	Openings.refresh(s)
end

-- How every way in and out of a building stands, to be written down: which, how far open, what's left of it, whether it has
-- its glass, whether it's off its hinges, and the boards across it
function Openings.describe(house: number): { any }
	local out = {}
	for _, s in Openings.all do
		if s.o.house == house and s.o.kind ~= "arch" then
			local boards = {}
			for k, b in s.boards do
				if b.nails > 0 then
					table.insert(boards, { k, b.nails, math.round(b.health), b.inside })
				end
			end
			table.insert(out, { s.o.id % 100, math.round(s.open * 100) / 100, math.round(s.health), if s.glass then 1 else 0, if s.broken then 1 else 0, boards, s.o.model:GetAttribute("TinSide") or 0 } :: { any })
		end
	end
	return out
end

-- and put back that way, without a sound. Unless it's whole, somebody else has been living here in the meantime: their
-- doors and boards stay as they are, and these are added to them
function Openings.restore(house: number, list: { any }, whole: boolean)
	for _, x in list do
		local s = Openings.by[house * 100 + x[1]]
		if s and s.o.kind ~= "arch" then
			if whole then
				for _, b in s.boards do
					b.part:Destroy()
				end
				table.clear(s.boards)
				if s.glass and x[4] == 0 then
					shatter(s)
				end
				if s.o.kind == "door" and not s.broken then
					if x[5] == 1 then
						unhang(s)
					else
						s.open, s.health = math.clamp(x[2], 0, 1), math.clamp(x[3], 1, 100)
					end
				end
			end
			if s.o.kind == "window" and (whole or not s.line) then
				local side = if x[7] == 1 or x[7] == -1 then x[7] else 0
				if side ~= 0 or s.line then Openings.line(s, side) end
			end
			for _, y in x[6] do
				if y[1] >= 1 and y[1] <= s.slots and not s.boards[y[1]] then
					local b = across(s, y[1], if y[4] == 1 then 1 else -1, nil)
					b.nails, b.health = math.clamp(y[2], 1, 2), math.clamp(y[3], 1, 125)
					b.part:SetAttribute("Nails", b.nails)
					if b.nails == 1 then
						Openings.lift(b, false)
					end
				end
			end
			Openings.refresh(s)
		end
	end
end

function Openings.nearest(at: Vector3, range: number): State?
	local best: State?, d = nil, range
	for _, s in Openings.all do
		local m = (s.o.pos - at).Magnitude
		if m < d then
			best, d = s, m
		end
	end
	return best
end

Openings.sideOf = sideOf

return Openings
