--!strict
-- The players: the plain body the engine moves, how they are, and what they carry. The server's word is final here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Crew = require(Shared.Crew)
local Guns = require(Shared.Guns)
local Craft = require(Shared.Craft)
local Grades = require(Shared.Grades)
local Items = require(Shared.Items)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Outfit = require(Shared.Outfit)
local Lessons = require(Shared.Lessons)
local Terms = require(Shared.Terms)
local Skills = require(Shared.Skills)
local Land = require(Shared.Land)
local Sea = require(Shared.Sea)
local Set = require(Shared.TheSet)
local Noise = require(script.Parent.Noise)
local World = require(script.Parent.World)

-- load, seed, rev, shot: only a gun has these. What's in it (Guns.load), what decides its luck, how many things have been
-- done to it since it was picked up, and when it last went off
export type Tool = { name: string, wear: number, load: number?, suppressed: boolean?, kit: string?, seed: number?, rev: number?, due: number?, mate: Tool? } -- (mate: the one that goes in your other hand, if there's two of them)
-- what they're lying on, and which of the places on it; where their eyes are, and what they'd see with them; where they'd
-- stand if they got up, and where something would stand to look at them. shut: they're trying to sleep. eyes: open, or not
export type Bed = { part: BasePart, n: number, at: CFrame, by: Vector3, stand: Vector3, since: number, shut: boolean, eyes: boolean }
export type Person = {
	player: Player, model: Model, root: BasePart, humanoid: Humanoid,
	alive: boolean, hp: number, bleed: number, food: number, water: number, ankle: number, arm: number,
	caught: number?, -- which of them's got its hand round their ankle
	hushed: number?, -- until when they've got their arms round one of them, and nobody'd know them from it
	cold: number, wet: number, deep: number, -- how cold, how wet, and how much of them's under water just now (studs)
	crouch: boolean, light: boolean, aiming: boolean, brace: number, flare: boolean, -- flare: holding one, lit
	pos: Vector3, eye: Vector3, vel: Vector3, cell: number, visible: number, was: Vector3,
	pitch: number, gaze: Vector3, -- how far up they're looking, and which way altogether
	slots: { [number]: Tool }, hand: number,
	bare: boolean?, -- there's to be nothing in their hands unless they say so (Paths)
	keeps: boolean?, -- they've died, and it's all still theirs
	counts: { [string]: number }, torch: boolean,
	bagRevision: number?, hitDue: number, bigDue: number, shoveDue: number, lastAct: number, sent: string, poultice: number?, hurtAt: number, bornAt: number, deaths: number, pressed: number,
	seat: number, look: string, -- which of the four they are, for as long as they stay
	-- on the floor with a friend still standing: how many seconds they've got, how many times it's happened since they came
	-- round, whether anybody has hold of them, and till when nothing can touch them once they're up
	down: boolean, left: number, falls: number, helped: boolean, graced: number, fellAt: number,
	lifting: Person?, liftAt: number, -- who they're pulling up, and since when
	guarding: boolean?, bigAt: number?, -- they've got something up in front of them (Guarding); and when they last put everything into one
	why: { [string]: any }?, -- what gave them away to the last thing that laid a hand on them
	ghost: boolean?, -- nothing out there knows they're about: they're only having a look round (Command)
	bed: Bed?,
	aboard: number?, overboard: boolean?, -- which place they've got in the boat; and whether that's where they were when they died
	-- the Set: how far it's got (0 to 1); how many hours it's being kept from getting further; how many times it's had the
	-- chance; and till when there's a wound open that could be washed out (TheSet)
	set: number, stayed: number, bitten: number, raw: number?,
	outfit: Outfit.On, -- what they've got on, by where it goes
	spare: { Outfit.Worn }, -- and what there is to wear folded up in their pack
	known: Skills.Known, sk: Skills.Sum, learnt: boolean?, taughtAt: number?, -- what they're good at, what it comes to, and whether they've been told
	hurts: { [string]: number }, cut: string?, -- where it's hurt, and how much of what's missing went from there; which of it bled last
	stopped: string?, -- what the last thing to hit them met, for whoever's writing it down
}

local People = { all = {} :: { [Player]: Person }, list = {} :: { Person }, dark = 0, night = 1, beds = {} :: { [number]: CFrame } }

People.died = Instance.new("BindableEvent")
People.fell = Instance.new("BindableEvent") -- gone down, but not gone
People.raised = Instance.new("BindableEvent")
People.spill = (function(_p: any, _t: any) end) :: any -- a tool with nowhere to go: Main puts it on the floor
People.rose = Instance.new("BindableEvent") -- somebody's got better at something: who, what at, and how good that makes them

People.LIFT = 3.2 -- how long it takes to get somebody up
local LEFT = { 30, 24, 18, 12 } -- how long they've got, the first time and each time after

-- how far the nearest infected is from a place; the main script fills this in
People.clearance = function(_at: Vector3): number
	return 1e9
end

-- and how far the worst of them is, that there's only ever one of
People.turned = function() end -- something somebody has on has stopped one of them (Coroner)
People.haunted = function(_at: Vector3): number
	return 1e9
end

-- Where somebody's feet are, in that place in the boat (Boat)
People.berth = function(_seat: number): CFrame?
	return nil
end

-- whether there's anything over your head out there: a porch, the pier. The main script fills this in as well
People.sheltered = function(_eye: Vector3): boolean
	return false
end

-- One of them's drawn blood; and a jug of vinegar's been asked for. TheSet fills these in
People.wounded = function(_p: Person, _kind: string) end
People.wash = function(_p: Person): string?
	return nil
end

-- how far the nearest of you is from a place
function People.clear(at: Vector3): number
	local least = 1e9
	for _, p in People.list do
		if p.alive then
			least = math.min(least, (p.pos - at).Magnitude)
		end
	end
	return least
end

-- The first place at the table nobody's sitting in. You keep yours when you die.
local seats: { [Player]: number } = {}
local function seat(player: Player): number
	local mine = seats[player]
	if mine then
		return mine
	end
	local taken = {}
	for _, n in seats do
		taken[n] = true
	end
	local n = 1
	while taken[n] do
		n += 1
	end
	seats[player] = n
	return n
end

-- For whoever had got further than the woods: along the road to Tallow, and down the one to the water
local FURTHER = { Vector3.new(96, 0, 84), Vector3.new(196, 0, 38), Vector3.new(290, 0, -14), Vector3.new(452, 0, 104), Vector3.new(434, 0, 160), Vector3.new(450, 0, 202) }

-- Somewhere on the road to come round: well away from anything that's walking about and from where you fell, and as near
-- as that allows to whoever's still standing, or else to your things
local function roadside(player: Player, fell: Vector3?): CFrame
	local best, score = World.start, -1e9
	local friend: Vector3? = nil
	for _, q in People.list do
		if q.player ~= player and q.alive and not q.down then
			friend = q.pos
		end
	end
	local spots: { Vector3 } = { World.start.Position }
	for _, z in { 312, 276, 236, 196, 160, 124 } do
		table.insert(spots, (World.onRoad(z)))
	end
	for _, p in FURTHER do
		table.insert(spots, Vector3.new(p.X, Land.height(p.X, p.Z), p.Z))
	end
	for _, at in spots do
		local s = math.min(People.clearance(at), 80) - math.max(0, 140 - People.haunted(at)) * 1.5
		local to = friend or fell
		if fell then
			s -= math.clamp(80 - (fell - at).Magnitude, 0, 80) * 0.6
		end
		if friend then
			s -= math.min((friend - at).Magnitude, 400) * 0.3
		elseif fell then
			s -= (fell - at).Magnitude * 0.05
		end
		if s > score then
			local way = if to then (to - at) * Vector3.new(1, 0, 1) else Vector3.zero
			best, score = if way.Magnitude > 1 then CFrame.lookAt(at, at + way) else CFrame.new(at) * World.start.Rotation, s
		end
	end
	return best
end

-- The nearest place you've slept before: to whoever's still up, or else to where you fell. Not one with a Wendigo stood
-- over it, though; you'd sooner wake up in a ditch
local function bedside(player: Player, fell: Vector3?): CFrame?
	local from = fell or World.start.Position
	for _, q in People.list do
		if q.player ~= player and q.alive and not q.down then
			from = q.pos
		end
	end
	local best: CFrame? = nil
	local far = 1e9
	for _, cf in People.beds do
		local d = (cf.Position - from).Magnitude
		if d < far and People.haunted(cf.Position) > 95 then
			best, far = cf, d
		end
	end
	return best
end

-- Where they're about to wake, if they've ever had a bed
function People.wakes(p: Person): CFrame?
	return bedside(p.player, p.pos)
end

local function build(at: CFrame): (Model, BasePart, Humanoid)
	local m = Instance.new("Model")
	m.Name = "Person"
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(1.6, 1.9, 1.2)
	root.Transparency = 1
	root.CFrame = at * CFrame.new(0, 3.2, 0)
	root.CanQuery = false
	root.AudioCanCollide = false
	root.CustomPhysicalProperties = PhysicalProperties.new(1.2, 0.1, 0, 100, 1)
	root.Parent = m
	-- from the shoulders up; stops being solid when you crouch
	local crown = Instance.new("Part")
	crown.Name = "Crown"
	crown.Size = Vector3.new(1.1, 1.5, 1.1)
	crown.Transparency = 1
	crown.CFrame = root.CFrame * CFrame.new(0, 1.7, 0)
	crown.Massless = true
	crown.CanQuery = false
	crown.AudioCanCollide = false
	crown.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 1)
	crown.Parent = m
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = root, crown
	weld.Parent = crown
	local h = Instance.new("Humanoid")
	h.RigType = Enum.HumanoidRigType.R15
	h.RequiresNeck = false
	h.BreakJointsOnDeath = false
	h.AutomaticScalingEnabled = false
	h.HipHeight = 2
	h.WalkSpeed = 0
	h.UseJumpPower = false
	h.JumpHeight = 0
	h.AutoRotate = false
	h.AutoJumpEnabled = false
	h.MaxSlopeAngle = 58
	h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	h.MaxHealth, h.Health = 100, 100
	h.Parent = m
	m.PrimaryPart = root
	return m, root, h
end

-- One of them, as it goes into somebody's hands
-- kit: how well it's made and what's on it, if that's anything out of the ordinary (Grades)
function People.tool(name: string, wear: number?, load: number?, kit: any): Tool
	local on = Grades.sane(name, kit)
	local g = Guns.all[name]
	if g then
		return { name = name, wear = if g.fault=="worn" then .23 elseif g.fault=="parts" then .07 else wear or 1, load = Guns.sane(g, load), suppressed = Grades.has(on, "quiet"), kit = on, seed = math.random(1, 1e6), rev = 0, shot = nil }
	end
	if name=="backedbow" then
		return {name=name,wear=wear or 1,load=math.clamp(math.floor(load or 0),0,Craft.SLING+1),kit=on}
	end
	local made = Items.all[name] and Items.all[name].made
	return { name = name, wear = wear or 1, load = if made then load or 2 else nil, kit = on } -- (how it's tied on, if it's something on the end of something else)
end

-- A pair of small guns is the one thing, and lives in the one place: the first of them's in your right hand, and it has the
-- other with it wherever it goes. This is the one in the left, if that's what they've got out
function People.left(p: Person): Tool?
	local t = p.slots[p.hand]
	return if t then t.mate else nil
end
-- What's in j goes with what's in i, and lives there. False if they won't go together
function People.match(p: Person, i: number, j: number): boolean
	local a, b = p.slots[i], p.slots[j]
	if i == j or not a or not b or a.mate or b.mate or not Guns.match(a, b) then
		return false
	end
	a.mate, p.slots[j] = b, nil
	p.hand = if p.hand == j then i else p.hand
	return true
end
-- And each by itself again. False if there's nowhere to put the other
function People.part(p: Person, i: number): boolean
	local t = p.slots[i]
	local b = if t then t.mate else nil
	local to = if b then People.free(p, b.name) else nil
	if not t or not b or not to then
		return false
	end
	t.mate, p.slots[to] = nil, b
	return true
end
-- Whatever's there is in bits. If it was one of two, there's still the other
function People.lose(p: Person, i: number)
	local t = p.slots[i]
	p.slots[i] = if t then t.mate else nil
end

-- One of them, or two, written down; and read back again
function People.row(i: number, t: Tool): { any }
	local function hundredths(x: number): number
		return math.round(x * 100) / 100
	end
	local b = t.mate
	-- (and no gaps in it: what comes after a gap's as good as lost)
	local gun = Guns.all[t.name] ~= nil
	return { i, t.name, hundredths(t.wear), t.load or (if t.kit or gun then 0 else nil), t.kit or (if gun then false else nil), if b then { b.name, hundredths(b.wear), b.load or 0, b.kit or false } else nil } :: { any }
end
function People.unrow(x: { any }): Tool
	local t = People.tool(x[2], math.clamp(x[3], 0.01, 1), x[4], x[5])
	local y = x[6]
	if type(y) == "table" and Guns.all[y[1]] and type(y[2]) == "number" then
		local b = People.tool(y[1], math.clamp(y[2], 0.01, 1), y[3], y[4])
		t.mate = if Guns.match(t, b) then b else nil
	end
	return t
end

local function told(t: Tool): any
	return { name = t.name, wear = t.wear, load = t.load, seed = t.seed, rev = t.rev, suppressed = t.suppressed, kit = t.kit, mate = if t.mate then told(t.mate) else nil }
end
local function bagOf(p: Person): any
	local tools, more = {}, {}
	for i = 1, Outfit.SLOTS do
		local t = p.slots[i]
		tools[i] = if t then told(t) else { name = "", wear = 0 }
		if i > Outfit.HANDS then
			more[i - Outfit.HANDS] = Outfit.open(p.outfit, i)
		end
	end
	return { more = more, revision = p.bagRevision, tools = tools, hand = p.hand, counts = p.counts, torch = p.torch, spare = p.spare, room = Items.rooms[p.counts] }
end

-- How much more they've got on them than there's room for. Nothing's ever taken off anybody for it: they've only to be
-- under it again before there's room for anything new
function People.over(p: Person): number
	Outfit.pockets(p.counts, p.outfit, p.spare, p.sk.slots)
	return Items.used(p.counts) - Items.room(p.counts)
end

function People.sendBag(p: Person)
	p.bagRevision = (p.bagRevision or 0) + 1
	Outfit.pockets(p.counts, p.outfit, p.spare, p.sk.slots)
	Net.Tell:FireClient(p.player, "bag", bagOf(p))
	local t = p.slots[p.hand]
	p.model:SetAttribute("WovenPack", if (p.counts.wovenpack or 0)>0 then true else nil)
	p.model:SetAttribute("Tied", if t and Items.all[t.name].made then (t.load or 2) + math.clamp(t.wear, 0, 0.99) // 0.05 * 0.05 else nil)
	p.model:SetAttribute("Kit", if t then t.kit else nil) -- (before they're told what it is, or they'd have it in their hand without)
	p.model:SetAttribute("Held", if t and not p.down then t.name else "")
	local other = People.left(p)
	p.model:SetAttribute("KitLeft", if other then other.kit else nil)
	p.model:SetAttribute("HeldLeft", if other and not p.down then other.name else nil)
	local over = p.slots[Outfit.BACK]
	p.model:SetAttribute("KitSlung", if over then over.kit else nil)
	p.model:SetAttribute("Slung", if over and p.hand ~= Outfit.BACK then over.name else nil)
end

-- Where it hurts, by how much of them's missing. As it gets better it gets better all over
local function marks(p: Person): { [string]: number }
	local gone, all = 100 - p.hp, 0
	for _, n in p.hurts do
		all += n
	end
	local out = {}
	for at, n in p.hurts do
		if all > gone then
			n *= math.max(0, gone) / all
			p.hurts[at] = n
		end
		out[at] = if n >= 1 then math.round(n) else nil
	end
	return out
end

function People.sendBody(p: Person, force: boolean?)
	local raw = p.raw ~= nil and os.clock() < p.raw and p.bleed <= 0.05
	local s = string.format("%d %.2f %.2f %.2f %.2f %.2f %.2f %.2f %s %s", p.hp, p.bleed, p.food, p.water, p.ankle, p.arm, p.cold, p.set, tostring(raw), tostring(p.stayed > 0))
	if s ~= p.sent or force then
		p.sent = s
		Net.Tell:FireClient(p.player, "body", { hp = p.hp, bleed = p.bleed, food = p.food, water = p.water, ankle = p.ankle, arm = p.arm, cold = p.cold, poultice = p.poultice ~= nil, set = p.set, raw = raw, stayed = p.stayed > 0, hurts = marks(p), cut = if p.bleed > 0.02 then p.cut or "body" else nil })
	end
end

-- What they've got on: to them, with what's just become of it; and small, on the model, for everyone else to see
function People.sendOutfit(p: Person, how: string?, at: string?, name: string?)
	p.model:SetAttribute("Worn", Outfit.write(p.outfit))
	Net.Tell:FireClient(p.player, "outfit", p.outfit, how, at, name)
	if how ~= "hit" and how ~= "thin" and how ~= "torn" and how ~= "mended" then
		People.tuck(p)
		People.sendBag(p) -- (there's more room in some of them than in others)
	end
end

-- On it goes, and what was there comes off
function People.wear(p: Person, name: string, wear: number?): Outfit.Worn?
	local x = Outfit.all[name]
	if not x then
		return nil
	end
	local old = p.outfit[x.place]
	if x.place == "back" and (p.counts.wovenpack or 0) > 0 then
		p.counts.wovenpack, old = 0, { name = "wovenpack", wear = 1 } -- there's only the one of your back
	end
	p.outfit[x.place] = { name = name, wear = wear or 1 }
	People.sendOutfit(p, "on", x.place, name)
	return old
end

-- And off it comes, as long as what it had in its pockets can go somewhere. False if it can't
function People.bare(p: Person, at: string): boolean
	local w = p.outfit[at]
	local x = if w then Outfit.all[w.name] else nil
	if not x then
		return false
	elseif x.holds > 0 and People.over(p) + x.holds > 0 then
		Net.Tell:FireClient(p.player, "note", "There's too much in it. Make some room first.")
		return false
	end
	p.outfit[at] = nil
	return true
end

-- Something to wear, come into their hands. If there's nothing where it goes, on it goes; or it's folded up in the pack,
-- if there's a place for it; or else it's one for the other, and what was there is handed back. Not if that leaves more
-- on them than they've pockets for
local function clothe(p: Person, x: Outfit.Piece, wear: number): (number, Outfit.Worn?)
	if not p.outfit[x.place] and not (x.place == "back" and (p.counts.wovenpack or 0) > 0) then
		People.wear(p, x.name, wear)
		return 1, nil
	elseif People.over(p) < 0 then
		table.insert(p.spare, { name = x.name, wear = wear })
		People.sendBag(p)
		return 1, nil
	end
	local lost = Outfit.all[if p.outfit[x.place] then p.outfit[x.place].name else ""]
	local fewer = (if lost then lost.holds else Items.WOVEN) - x.holds
	if fewer > 0 and People.over(p) + fewer > 0 then
		return 0, nil
	end
	return 1, People.wear(p, x.name, wear)
end

function People.held(p: Person): (Items.Item, Tool?)
	local t = p.slots[p.hand]
	if t then
		return Grades.item(t.name, t.kit), t
	end
	return Items.all.fists, nil
end

-- Somewhere for it to go, if there is one
function People.free(p: Person, name: string): number?
	return Outfit.free(p.slots, p.outfit, name)
end

-- What's in a place that isn't there any more (the belt's off) goes wherever there's room for it, or on to the floor
function People.tuck(p: Person)
	for i = Outfit.HANDS + 1, Outfit.SLOTS do
		local t = p.slots[i]
		if t and not Outfit.fits(p.outfit, i, t.name) then
			p.slots[i] = nil
			local to = People.free(p, t.name)
			if to then
				p.slots[to] = t
				p.hand = if p.hand == i then to else p.hand
			else
				People.spill(p, t)
			end
		end
	end
end

-- Puts something in the bag. Returns how many it took. A tool with no room swaps with the one in hand, which is returned.
function People.give(p: Person, name: string, count: number, wear: number?, load: number?, kit: any): (number, Tool?)
	local item = Items.all[name]
	if not item then
		return 0, nil
	end
	if item.kind == "wear" then
		local took, off = clothe(p, Outfit.all[name], wear or 1)
		return took, off :: any
	end
	Outfit.pockets(p.counts, p.outfit, p.spare, p.sk.slots)
	if item.kind == "tool" then
		local i = People.free(p, name)
		if i then
			p.slots[i] = People.tool(name, wear, load, kit)
			if not p.slots[p.hand] and not p.bare then
				p.hand = i
			end
			People.sendBag(p)
			return 1, nil
		end
		if not p.slots[p.hand] or not Outfit.fits(p.outfit, p.hand, name) then
			p.hand = 1
		end
		local out = p.slots[p.hand]
		p.slots[p.hand] = People.tool(name, wear, load, kit)
		p.hand = if p.bare then 0 else p.hand
		People.sendBag(p)
		return 1, out
	end
	local have = p.counts[name] or 0
	local most = Items.limit(name,p.counts)
	local take = math.min(count, most - have)
	if take > 0 then
		p.counts[name] = have + take
		People.sendBag(p)
	end
	return math.max(0, take), nil
end

-- chest: out of that as well, if they're by it
function People.use(p: Person, name: string, count: number, chest: boolean?): boolean
	if (if chest then Items.have(p.counts, name) else p.counts[name] or 0) < count then
		return false
	end
	Items.spend(p.counts, name, count)
	People.sendBag(p)
	return true
end

-- again: they've died. here: exactly where they were when they left; somewhere: they've been before, but not there
function People.spawn(player: Player, again: boolean?, here: CFrame?, before: boolean?)
	local old = People.all[player]
	local bed = if (again or before) and not here then bedside(player, if old then old.pos else nil) else nil
	local at = if here then here elseif bed then bed elseif again then roadside(player, if old then old.pos else nil) else World.start
	local n = seat(player)
	if not here then
		at *= CFrame.new(({ 0, 3, -3, 0 })[(n - 1) % 4 + 1], 0, if n % 4 == 0 then 3.5 else 0)
	end
	if not bed and not here then
		at = CFrame.new(at.X, Land.height(at.X, at.Z), at.Z) * at.Rotation
	end
	if old then
		old.model:Destroy()
	end
	local m, root, h = build(at)
	local look = Crew.LOOKS[(n - 1) % #Crew.LOOKS + 1]
	m:SetAttribute("Seat", n)
	m:SetAttribute("Look", look)
	local p: Person = {
		player = player, model = m, root = root, humanoid = h, alive = true, hp = 100, bleed = 0, food = if again then 0.6 else 0.72, water = if again then 0.6 else 0.66, ankle = 0, arm = 0, cold = 0, wet = 0, deep = 0, caught = nil,
		crouch = false, light = false, aiming = false, flare = false, brace = 0, pos = at.Position, eye = at.Position, vel = Vector3.zero, cell = 0, visible = 1, was = at.Position, pitch = 0, gaze = at.LookVector,
		slots = {}, hand = 1, counts = {}, torch = true, hitDue = 0, bigDue = 0, shoveDue = 0, lastAct = 0, sent = "", hurtAt = 0, bornAt = os.clock(), deaths = if old then old.deaths + 1 else 0, pressed = 0,
		seat = n, look = look, down = false, left = 0, falls = 0, helped = false, graced = 0, fellAt = 0, lifting = nil, liftAt = 0, bed = nil,
		set = 0, stayed = 0, bitten = if old then old.bitten else 0, raw = nil,
		outfit = {}, spare = {}, hurts = {}, cut = nil,
		known = if old then old.known else Skills.none(), sk = if old then old.sk else Skills.sum(nil), -- (what you know, you know)
	}
	for name in Items.all do
		if Items.all[name].kind == "supply" or Items.all[name].kind == "plank" then
			p.counts[name] = 0
		end
	end
	p.counts.rags = 2
	People.all[player] = p
	m.Parent = workspace
	player.Character = m
	pcall(function()
		root:SetNetworkOwner(player)
	end)
	People.sendBag(p)
	People.sendBody(p, true)
	People.sendOutfit(p)
	People.sendSkills(p)
	Net.Tell:FireClient(player, "born", m, at, again == true)
end

function People.gone(player: Player)
	local p = People.all[player]
	seats[player] = nil
	if p then
		p.model:Destroy()
		People.all[player] = nil
	end
end

-- For a little while after you come round there's hardly anything of you to notice: 0.2 at first, 1 when it's worn off
function People.fresh(p: Person): number
	return if p.deaths == 0 then 1 else math.clamp((os.clock() - p.bornAt - 14) / 10, 0.2, 1)
end

-- Is there anybody else on their feet?
local function standing(but: Person): boolean
	for _, q in People.list do
		if q ~= but and q.alive and not q.down then
			return true
		end
	end
	return false
end

-- everyone else sees them go down, and which way
local function topple(p: Person, from: Vector3, kind: string)
	if not p.model:GetAttribute("Fell") then
		local push = (p.pos - from) * Vector3.new(1, 0, 1)
		p.model:SetAttribute("Fell", if push.Magnitude > 0.1 then push.Unit * (if kind == "slab" or kind == "ram" or kind == "rake" then 16 else 8) else Vector3.new(0.01, 0, 0))
	end
end

-- That's the end of them
function People.die(p: Person, from: Vector3, kind: string)
	if not p.alive then
		return
	end
	p.alive, p.down, p.hp, p.lifting = false, false, 0, nil
	p.model:SetAttribute("Down", nil)
	p.model:SetAttribute("Helped", nil)
	People.sendBody(p, true)
	topple(p, from, kind)
	Net.Tell:FireClient(p.player, "died", kind, p.why);
	(People.died :: BindableEvent):Fire(p.player, kind)
end

-- Down, and not getting up without help
local function fall(p: Person, from: Vector3, kind: string)
	p.falls += 1
	p.fellAt = os.clock()
	p.down, p.left, p.helped = true, LEFT[math.min(p.falls, #LEFT)], false
	p.bleed, p.crouch, p.light, p.lifting = 0, true, false, nil
	p.model:SetAttribute("Down", p.left)
	topple(p, from, kind)
	People.sendBag(p)
	People.sendBody(p, true)
	Net.Tell:FireClient(p.player, "down", p.left, kind);
	(People.fell :: BindableEvent):Fire(p.player, kind)
end

-- Pulled back up, with everything they had
function People.raise(p: Person, by: Person)
	if not p.down then
		return
	end
	p.down, p.helped, p.hp, p.bleed, p.graced = false, false, 35, 0, os.clock() + 2
	p.model:SetAttribute("Down", nil)
	p.model:SetAttribute("Helped", nil)
	p.model:SetAttribute("Fell", nil)
	People.sendBag(p)
	People.sendBody(p, true)
	Net.Tell:FireClient(p.player, "up");
	(People.raised :: BindableEvent):Fire(p.player, by.player)
end

-- Takes hold of somebody who's down ("on"), lets go of them ("off"), or has them on their feet ("done")
function People.lift(p: Person, seat: number, stage: string)
	local q: Person? = nil
	for _, x in People.list do
		if x.seat == seat and x ~= p and x.down then
			q = x
		end
	end
	if stage == "on" and q and (q.pos - p.pos).Magnitude < 9 then
		p.lifting, p.liftAt = q, os.clock()
		q.helped = true
		q.model:SetAttribute("Quick", if p.sk.lift ~= 1 then p.sk.lift else nil)
		q.model:SetAttribute("Helped", p.seat)
	elseif stage == "done" and q and p.lifting == q and os.clock() - p.liftAt > People.LIFT * p.sk.lift - 0.5 then
		p.lifting = nil
		People.learn(p, "care", 25)
		People.raise(q, p)
	elseif stage == "off" then
		p.lifting = nil
	end
end

-- It's landed somewhere on them. If there's anything on, there: how much of it gets through, and how much of its chance of
-- opening them up it's still got. It has luck of its own, so that it's no business of anybody's who's wearing nothing
local luck, skill = Random.new(), Random.new()
local BLOWS: { [string]: boolean } = { claw = true, slab = true, ram = true, rake = true }
local where: string? = nil -- and where that was
local held: string? = nil -- what was in the way of it
local function met(p: Person, damage: number, kind: string, low: boolean?, looks: boolean?): (number, number)
	p.stopped, held = nil, nil
	local at = Outfit.where(kind, luck:NextNumber(), low)
	if looks and kind == "claw" and not low and next(p.outfit) and luck:NextNumber() < Lessons.PICKS then
		at = Outfit.barest(p.outfit, luck:NextNumber()) or at
	end
	local on = if at then p.outfit[at] else nil
	where = at or if kind == "fall" then "legs" else nil
	if not at or not on or on.wear <= 0 then
		p.stopped = if at and next(p.outfit) then at .. " bare" else nil
		return damage, 1
	end
	local takes, opens = Outfit.met(on, kind)
	local was = on.wear
	on.wear, held = Outfit.after(on, damage), on.name
	p.stopped = string.format("%s %s %.2f", at, on.name, on.wear)
	People.sendOutfit(p, if on.wear <= 0 then "torn" elseif was > Outfit.WEARING and on.wear <= Outfit.WEARING then "thin" else "hit", at, on.name)
	if kind == "claw" and Outfit.all[on.name].tough > 1 then
		People.turned() -- (nobody learns anything off a jumper)
	end
	return damage * (1 - takes), opens
end

-- low: whatever did it was down on the ground. looks: it's one of those that go for where you're bare
function People.hurt(p: Person, damage: number, from: Vector3, kind: string, low: boolean?, looks: boolean?)
	local now = os.clock()
	if not p.alive or now - p.bornAt < 4 or now < p.graced then
		return
	end
	local open
	local all = damage
	damage, open = met(p, damage, kind, low, looks)
	-- (and what they had on that met it, how much of it stopped there, and where on them)
	local stopped, name, on = all - damage, held, if BLOWS[kind] and next(p.outfit) then where else nil
	if p.sk.tough ~= 1 and p.hp < 40 and BLOWS[kind] then
		damage *= p.sk.tough
	end
	p.hurtAt = now
	p.poultice = nil
	Net.Tell:FireClient(p.player, "hurt", damage, from, kind, stopped, name, on)
	if kind == "claw" or kind == "slab" or kind == "ram" or kind == "rake" then
		for _, q in People.list do
			if q ~= p then
				Net.Crew:FireClient(q.player, p.seat, "hurt", from, damage)
			end
		end
	end
	if p.down then
		-- nothing left to hurt. It only brings the end nearer
		p.left -= damage * 0.5
		if p.left <= 0 then
			People.die(p, from, kind)
		end
		return
	end
	p.hp -= damage
	local at = where
	if at then
		p.hurts[at] = (p.hurts[at] or 0) + damage
	end
	if (kind == "slab" or kind == "rake") and at then
		p.cut = at
	end
	if kind == "claw" and math.random() < 0.4 * open then
		p.cut = at or p.cut
		p.bleed = math.min(1, p.bleed + 0.34)
		People.wounded(p, kind)
	elseif kind == "slab" then
		p.arm = math.min(1, p.arm + 0.5)
		p.bleed = math.min(1, p.bleed + 0.2 * open)
		if open >= 1 or luck:NextNumber() < open then
			People.wounded(p, kind)
		end
	elseif kind == "ram" then
		p.arm = math.min(1, p.arm + 0.3)
	elseif kind == "rake" then
		p.bleed = math.min(1, p.bleed + 0.45 * open) -- four of them, and every one goes in
	end
	if p.hp > 0 then
		People.sendBody(p)
		return
	end
	p.hp = 0
	if standing(p) then
		fall(p, from, kind)
	else
		People.die(p, from, kind)
	end
end

-- The seconds running out on whoever's on the floor
local function ebb(p: Person, dt: number)
	local held = false
	for _, q in People.list do
		if q.lifting == p then
			if q.alive and not q.down and (q.pos - p.pos).Magnitude < 10 and os.clock() - q.liftAt < People.LIFT + 2 then
				held = true
			else
				q.lifting = nil
			end
		end
	end
	if held ~= p.helped then
		p.helped = held
		if not held then
			p.model:SetAttribute("Helped", nil)
		end
	end
	if not held then
		p.left -= dt
	end
	local shown = math.max(0, math.ceil(p.left))
	if p.model:GetAttribute("Down") ~= shown then
		p.model:SetAttribute("Down", shown)
	end
	if p.left <= 0 then
		People.die(p, p.pos, "bled")
	elseif not standing(p) then
		People.die(p, p.pos, "alone")
	end
end

local slow = 0
function People.step(dt: number)
	slow += dt
	local tick = slow >= 0.5
	local list = {}
	Noise.sky()
	for player, p in People.all do
		if p.root.Parent and player.Parent then
			local at = p.root.Position
			local stand = if p.crouch then 1.55 else 2.95
			p.pos = at - Vector3.new(0, stand, 0)
			local berth = if p.aboard then People.berth(p.aboard) else nil
			if berth then
				p.pos = berth.Position -- (they're where the boat is, whatever they think)
			end
			p.vel = p.vel:Lerp((at - p.was) / math.max(dt, 1 / 240), math.min(1, dt * 8))
			p.was = at
			p.eye = if p.bed then p.bed.at.Position else p.pos + Vector3.new(0, if p.down then 1.2 elseif p.crouch then 3 elseif p.aboard then 3.55 else 5.3, 0)
			p.cell = Nav.cell(p.pos)
			local face = p.root.CFrame.LookVector * Vector3.new(1, 0, 1)
			if face.Magnitude > 0.01 then
				p.gaze = face.Unit * math.cos(p.pitch) + Vector3.new(0, math.sin(p.pitch), 0)
			end
			-- how easily an eye finds them
			local speed = (p.vel * Vector3.new(1, 0, 1)).Magnitude
			local v = 1 - 0.6 * People.dark
			if p.crouch then
				v *= 0.55
			end
			if speed > 9 then
				v *= 1.25
			elseif speed < 0.5 then
				v *= 0.8
			end
			if p.deep > 4.15 then
				v *= 0.6 -- your head's out of it, and not a lot else
			end
			if p.cell == 0 then
				-- it's hard to see through rain. And then for a moment it isn't
				v = v * (1 - 0.3 * Noise.drops) + 0.7 * People.dark * Noise.lit
			end
			if p.light then
				v += (if Outfit.lamp(p.outfit) then Outfit.SHOWS.lamp else Outfit.SHOWS.torch) * People.dark
			end
			if p.flare then
				v = math.max(v, 0.9) + 0.7 * People.dark
			end
			v *= People.fresh(p)
			if p.bed then
				v *= 0.3 -- there's a blanket, and a shape under it
			end
			if p.down then
				-- lie still and there's nothing to see; and you've only just stopped being thrown about
				v = if speed < 0.6 or os.clock() - p.fellAt < 1.5 then 0 else 0.4 * v
			end
			p.visible = v * p.sk.seen
			table.insert(list, p)
			p.deep = if p.aboard then -1 else Land.water(p.pos.X, p.pos.Z, Sea.now()) - p.pos.Y
			if tick and p.alive and not p.down then
				local s = slow
				if p.poultice then
					local dose = math.min(s,p.poultice)
					p.hp = math.min(100,p.hp+dose)
					p.poultice -= dose
					if p.poultice <= 0 or p.hp >= 100 then
						p.poultice = nil
						People.sendBody(p,true)
					end
				end
				local on = Outfit.sum(p.outfit, p.wet)
				local rain = 1 - on.dry
				local need = Terms.k("need") -- (how much of all this they've asked for)
				local chill = p.sk.cold * need
				if p.deep > 3.2 and on.wade < p.deep then
					-- late November. You've about a minute before it's got into your hands
					p.cold, p.wet = math.min(1, p.cold + s / 80 * chill), 1
				elseif p.deep > 1 and on.wade < p.deep then
					p.cold, p.wet = math.min(1, p.cold + s / 210 * chill), math.max(p.wet, 0.6)
				elseif p.cell == 0 and Noise.drops > 0.04 and rain > 0 and not People.sheltered(p.eye) then
					-- Through your coat in a minute or two, and after that it's only cold. It won't kill you by itself: you'll
					-- come in out of it with your teeth going, is all, into somewhere quiet
					p.wet = math.min(1, p.wet + s / 75 * Noise.drops * rain)
					if p.cold < 0.8 then
						p.cold = math.min(0.8, p.cold + s / 300 * Noise.drops * (1 + 0.6 * People.dark) * rain * (1 - 0.4 * math.min(1, on.warm)) * chill)
					end
				else
					p.wet = math.max(0, p.wet - s / 90)
					-- and from the third night there's the night itself, for whoever's out in it without a coat
					local fast, most = 0, 0
					if p.cell == 0 then
						fast, most = Outfit.night(People.night, People.dark, on.warm)
					end
					if p.cold < most then
						p.cold = math.min(most, p.cold + s * fast * chill)
					else
						p.cold = math.max(most, p.cold - s / (if p.cell > 0 then 40 else 130) * (1 - 0.6 * p.wet))
					end
				end
				if p.cold >= 1 then
					p.hp -= 2 * s
				end
				-- running's thirsty work
				local hard = if speed > 13 then 1.5 elseif speed > 8 then 1.2 else 1
				p.food = math.max(0, p.food - s / 2600 * p.sk.belly * need)
				p.water = math.max(0, p.water - s / 1700 * hard * p.sk.belly * need)
				p.ankle = math.max(0, p.ankle - s / 260 * (if speed < 7 then 1 else 0))
				p.arm = math.max(0, p.arm - s / 260)
				if p.bleed > 0.1 and math.random() < s / 1.3 then
					-- too small a sound for anyone to hear. It isn't for hearing
					Noise.emit(p.pos, 24 + 8 * p.bleed, if p.cell > 0 then 1 else 0.1, p.player, "drip")
				end
				if p.bleed > 0 then
					p.hp -= p.bleed * 1.5 * s * p.sk.bleed
					-- it stops by itself in the end, and a good deal sooner if you'll only keep still
					p.bleed = math.max(0, p.bleed - s * (if speed < 1 then 0.022 else 0.007))
				elseif need == 0 or (p.food > 0.2 and p.water > 0.2) then
					-- on your feet it comes back slowly, and never all of it. Keep still a while and it's quicker; quicker again
					-- with a roof over you; and in a house you've kept, it all comes back
					local kept = p.cell > 0 and People.beds[p.cell // 100] ~= nil
					local most = math.min(Set.most(p.set), if kept then 100 elseif p.cell > 0 then 80 else 70)
					local rest = speed < 1 and os.clock() - p.hurtAt > 5
					if p.hp < most then
						p.hp = math.min(most, p.hp + s * (if not rest then 0.4 elseif p.bed then 2.6 elseif kept then 1.6 elseif p.cell > 0 then 1.1 else 0.75))
					end
				end
				if need > 0 and (p.food <= 0 or p.water <= 0) then
					p.hp -= 0.22 * s
				end
				if p.hp <= 0 then
					local how = if p.bleed > 0 then "bled" elseif p.cold >= 1 then "cold" elseif p.set >= 1 then "set" else "starved"
					p.why = if how == "starved" then { what = if p.water <= 0 then "water" else "food", level = 0, far = 0, kind = "" } else nil
					People.hurt(p, 1, p.pos, how)
				end
				People.sendBody(p)
				if p.learnt and os.clock() - (p.taughtAt or 0) > 8 then
					People.sendSkills(p)
				end
			end
		end
	end
	People.list = list
	for _, p in list do
		if p.down then
			ebb(p, dt)
		end
	end
	if tick then
		slow = 0
	end
end

-- Better at it, for having done it. Nothing's ever unlearnt
function People.learn(p: Person, trade: string, much: number)
	local before = p.known.xp[trade] or 0
	local now = math.min(before + much, Skills.need(Skills.TOP))
	if now == before then
		return
	end
	p.known.xp[trade] = now
	p.learnt = true
	local rank = Skills.rank(now)
	if rank > Skills.rank(before) then
		p.sk = Skills.sum(p.known)
		Outfit.pockets(p.counts, p.outfit, p.spare, p.sk.slots)
		People.sendSkills(p, trade);
		(People.rose :: BindableEvent):Fire(p, trade, rank)
	end
end

-- (rose: what they've just got better at, if it's that)
function People.sendSkills(p: Person, rose: string?)
	p.learnt, p.taughtAt = false, os.clock()
	Net.Tell:FireClient(p.player, "skills", Skills.keep(p.known), rose)
end

-- Does that come off? It has luck of its own, and doesn't touch it for anybody who can't
function People.lucky(p: Person, chance: number): boolean
	return chance > 0 and skill:NextNumber() < chance
end

-- something out of what that took, that wasn't needed after all
function People.saved(p: Person, cost: { { name: string, count: number } })
	if #cost > 0 and People.lucky(p, p.sk.keep) then
		local c = cost[math.random(1, #cost)]
		p.counts[c.name] = (p.counts[c.name] or 0) + 1
	end
end

-- a bandage that'll do again
function People.spared(p: Person, name: string)
	if People.lucky(p, p.sk.spare) then
		People.give(p, name, 1)
	end
end

-- That much longer, asleep
function People.pass(p: Person, secs: number)
	local need = Terms.k("need")
	p.food, p.water = math.max(0.02, p.food - secs / 2600 * 0.6 * need), math.max(0.02, p.water - secs / 1700 * 0.6 * need)
	p.ankle, p.arm = math.max(0, p.ankle - secs / 260), math.max(0, p.arm - secs / 260)
	p.cold, p.wet = math.max(0, p.cold - secs / 60), math.max(0, p.wet - secs / 90)
	if need == 0 or (p.food > 0.1 and p.water > 0.1) then
		p.hp = math.max(p.hp, math.min(Set.most(p.set), p.hp + secs * 0.6))
	end
	People.sendBody(p, true)
end

-- Things a player did to their own body or bag
function People.mend(p: Person, requested: string?): string
	-- A stale prompt can fail. Never substitute a different supply.
	local function wants(key: string): boolean
		return requested == nil or requested == key
	end
	local good = p.sk.heal
	if wants("rags") and p.bleed > 0.02 and People.use(p, "rags", 1) then
		p.bleed = math.max(0, p.bleed - 0.7 * good)
		People.learn(p, "care", 8)
		People.spared(p, "rags")
		People.sendBody(p, true)
		return "rags"
	elseif wants("plantbandage") and p.bleed > .02 and People.use(p,"plantbandage",1) then
		p.bleed = math.max(0,p.bleed-.45*good)
		People.learn(p,"care",8)
		People.spared(p,"plantbandage")
		People.sendBody(p,true)
		return "plantbandage"
	elseif wants("press") and p.bleed > 0.02 then
		-- nothing to wrap it with: a hand pressed hard on it
		if os.clock() - p.pressed > 2.4 then
			p.pressed = os.clock()
			p.bleed = math.max(0, p.bleed - 0.24)
			People.sendBody(p, true)
		end
		return "press"
	elseif requested == "vinegar" then
		return People.wash(p) or ""
	elseif wants("medbox") and p.hp < 65 and (p.counts.medbox or 0) > 0 then
		People.use(p, "medbox", 1)
		p.hp = math.min(100, p.hp + 50 * good)
		People.learn(p, "care", 8)
		p.bleed = 0
		People.sendBody(p, true)
		return "medbox"
	elseif wants("tape") and (p.ankle > 0.2 or p.arm > 0.2) and People.use(p, "tape", 1) then
		p.ankle *= 0.3 / good
		p.arm *= 0.3 / good
		People.learn(p, "care", 6)
		People.sendBody(p, true)
		return "tape"
	elseif wants("splint") and (p.ankle > .2 or p.arm > .2) and People.use(p,"splint",1) then
		p.ankle *= .5/good
		p.arm *= .5/good
		People.learn(p,"care",6)
		People.sendBody(p,true)
		return "splint"
	elseif wants("poultice") and not p.poultice and p.hp < 100 and People.use(p,"poultice",1) then
		p.poultice = 20*good
		People.learn(p,"care",8)
		People.sendBody(p,true)
		return "poultice"
	elseif wants("cooked") and (p.hp < 88 or p.food < 0.72) and People.use(p, "cooked", 1) then
		p.food = math.min(1, p.food + 0.55)
		p.hp = math.min(100, p.hp + 28 * good)
		People.learn(p, "care", 2)
		p.cold = math.max(0, p.cold - 0.12)
		People.sendBody(p, true)
		return "cooked"
	elseif wants("water") and p.water < 0.7 and People.use(p, "water", 1) then
		p.water = math.min(1, p.water + 0.5)
		People.sendBody(p, true)
		return "water"
	elseif wants("food") and p.food < 0.72 and People.use(p, "food", 1) then
		People.give(p, "emptytin", 1)
		p.food = math.min(1, p.food + 0.45)
		p.water = math.max(0, p.water - 0.02)
		People.sendBody(p, true)
		return "food"
	elseif wants("medbox") and p.hp < 95 and People.use(p, "medbox", 1) then
		p.hp = math.min(100, p.hp + 50 * good)
		People.learn(p, "care", 8)
		p.bleed = 0
		People.sendBody(p, true)
		return "medbox"
	elseif wants("meat") and p.food < 0.30 and People.use(p, "meat", 1) then
		p.food = math.min(1, p.food + 0.18)
		if math.random() < 0.45 then
			p.water = math.max(0, p.water - 0.12)
			p.hp = math.max(5, p.hp - 6)
			Net.Tell:FireClient(p.player, "note", "Raw meat sits bad in you. Cook it.")
		end
		People.sendBody(p, true)
		return "meat"
	end
	return ""
end

function People.start()
	Noise.emit(World.start.Position, 0, 0, nil, "none")
end

return People
