--!strict
-- Sleep. There's somewhere to lie down in a house you've kept; and once everybody has, and it's dark, the night goes by in a
-- handful of blinks. Each time your eyes come open it's an hour or two on from where it was, and whatever's in there with
-- you, or outside, has had that long with nobody watching. You can always wake up. Any time you like: that's the whole of it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Abed = require(Shared.Abed)
local County = require(Shared.County)
local Acoustics = require(Shared.Acoustics)
local Day = require(Shared.Day)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Brain = require(script.Parent.Brain)
local Build = require(script.Parent.Build)
local Director = require(script.Parent.Director)
local Footing = require(script.Parent.Footing)
local Lodgers = require(script.Parent.Lodgers)
local Noise = require(script.Parent.Noise)
local Openings = require(script.Parent.Openings)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)

-- One night's sleep, or what's left of one. of: how many times your eyes will shut; shut: whether they are now, for how
-- long, and whether the clock's been moved on for it yet. trouble: what sort of a night it's going to be; at: which blink
type Night = { round: number, of: number, shut: boolean, t: number, secs: number, gone: boolean, house: number, guest: Lodgers.Guest?, prey: People.Person?, trouble: string, at: number, who: Brain.Infected?, from: number }

local Sleep = {
	night = nil :: Night?, had = {} :: { [number]: boolean }, -- had: nights that have had their trouble already
	luck = nil :: string?, -- (for the tests: what sort of a night it'll be)
	LATE = 18.6, LIGHT = 5.35, -- from when till when there's any sleeping to be done
}

local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis
local AWAY = County.here() ~= "coast" -- (there's no keeping a house up the river: any bed will do, in one that's shut up)
local WAKE = 36 -- what it takes, once it's got as far as the pillow
local rng = Random.new()
local clock = 0
local crates: { [number]: BasePart } = {} -- under which windows there's something to stand on now

local function flat(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

local function dark(): boolean
	return Director.hour > Sleep.LATE or Director.hour < Sleep.LIGHT - 0.35
end

-- Beside it, on whichever side there's room: where you'd have your feet if you sat up, and where something would stand to
-- look down at you
local function beside(part: BasePart, at: CFrame, cell: number): (Vector3?, Vector3?)
	local floor = part.Position.Y - part.Size.Y / 2
	local best: { Vector3 } = {}
	local least = 1e9
	local function free(p: Vector3): boolean
		return Nav.cell(p) == cell and flat(Footing.clear(p, Vector3.zero, cell, 0.8), p) < 0.4
	end
	for _, s in { 1, -1 } do
		local d = (at.RightVector * s * FLAT).Unit
		local edge = math.abs(d:Dot(part.CFrame.RightVector)) * part.Size.X / 2 + math.abs(d:Dot(part.CFrame.LookVector)) * part.Size.Z / 2 - (at.Position - part.Position):Dot(d)
		local feet = at.Position + at.LookVector * 2.4 + d * (edge + 1.3)
		local head = at.Position + at.LookVector * (if at.Position.Y - floor > 5 then 2 else 0.35) + d * (edge + 1.1)
		local a, b = Vector3.new(feet.X, floor, feet.Z), Vector3.new(head.X, floor, head.Z)
		if edge < least and free(a) then
			least = edge
			best = { a, if free(b) then b else a }
		end
	end
	return best[1], best[2]
end

local function taken(part: BasePart, n: number, but: People.Person): boolean
	for _, q in People.list do
		if q ~= but and q.bed and q.bed.part == part and q.bed.n == n then
			return true
		end
	end
	return false
end

-- A door to the outside that's open, or that isn't there any more
local function agape(house: number): boolean
	for _, s in Openings.all do
		if s.o.kind == "door" and s.o.house == house and (s.o.a == 0 or s.o.b == 0) and not Openings.shut(s) then
			return true
		end
	end
	return false
end

-- Down on to it. Nothing if they are; or why not
function Sleep.lie(p: People.Person, part: BasePart): string?
	local house = Nav.near(part.Position) // 100
	local h = Director.houses[house]
	if p.bed or p.down or p.caught then
		return ""
	elseif not part:GetAttribute("Bed") or not AWAY and (not h or h.state ~= "sealed") or not Abed.KINDS[part.Name] then
		return "Not here."
	elseif AWAY and agape(house) then
		return "Not with a door standing open."
	elseif Director.restless then
		return "Not tonight. They're all coming."
	elseif p.bleed > 0.02 then
		return "You're bleeding. See to that first."
	end
	for _, w in Brain.all do
		if not w.dead and not w.k.lives and w.state ~= "still" and w.state ~= "root" then
			if w.cell // 100 == house then
				return "Not with one of them in the house."
			elseif w.prey == p.player and w.seen < 5 and flat(w.pos, p.pos) < 60 then
				return "Not with one of them after you."
			end
		end
	end
	local best, least = 0, 1e9
	local places = Abed.places(part)
	for n, at in places do
		local d = flat(at.Position, p.pos) + math.abs(at.Position.Y - part.Position.Y) * 0.5
		if d < least and not taken(part, n, p) then
			best, least = n, d
		end
	end
	if best == 0 then
		return "There's somebody in it."
	end
	local at = places[best]
	local cell = Nav.near(part.Position)
	local by, stand = beside(part, at, cell)
	local spot = by or p.pos
	p.bed = { part = part, n = best, at = at, by = spot, stand = stand or spot, since = os.clock(), shut = false, eyes = true }
	p.model:SetAttribute("BedLong", Abed.long(part.Name, best) * part.Size.X / (Abed.SIZES[part.Name] or part.Size.X))
	p.model:SetAttribute("Bed", at)
	Net.Tell:FireClient(p.player, "bed", "in", at, p.model:GetAttribute("BedLong"), spot, dark())
	Recorder.note(p.player, "bed", string.format("%s in %d, hour %.1f, %.0f hp", part.Name, house, Director.hour, p.hp))
	return nil
end

-- Everybody's eyes open. why: whoever it was, or whatever
function Sleep.rouse(why: string, who: Player?)
	local n = Sleep.night
	if not n then
		return
	end
	Sleep.night, Director.asleep = nil, false
	for _, p in People.list do
		if p.bed then
			p.bed.shut, p.bed.eyes = false, true
			Recorder.note(p.player, "woke", string.format("%s, blink %d of %d, hour %.1f from %.1f", why, n.round, n.of, Director.hour, n.from))
		end
	end
	Net.Tell:FireAllClients("lids", "open", 0, why, if who then who.DisplayName else "", nil)
	if n.guest then
		Lodgers.roused(n.guest)
	end
	local w = n.who
	if w and Brain.all[w.id] and not w.dead and w.state == "still" and n.trouble == "window" then
		-- it's seen you see it. Or it can't see a thing, and it'll give up and go, if it doesn't feel you get out of bed
		local p = n.prey
		task.delay(if w.k.blind then rng:NextNumber(16, 26) else 0.7, function()
			if p and Brain.all[w.id] and not w.dead and w.state == "still" then
				if w.k.blind or not p.alive then
					Brain.become(w, "wander", "idle")
				else
					Brain.turn(w, p.player)
				end
			end
		end)
	end
end

-- Up off it again. how: up, by themselves; hurt or caught, not by themselves
function Sleep.rise(p: People.Person, how: string)
	if not p.bed then
		return
	end
	p.bed = nil
	p.model:SetAttribute("Bed", nil)
	Net.Tell:FireClient(p.player, "bed", "out", how)
	Sleep.rouse(if how == "up" then "stir" else how, p.player)
end

-- Eyes shut, and nothing on their mind; or something is
function Sleep.settle(p: People.Person, shut: boolean)
	if p.bed then
		p.bed.shut = shut
		if not shut then
			Sleep.rouse("stir", p.player)
		end
	end
end

-- A window they could see from where they're lying that nobody's boarded: where you'd stand to look in at it, which way
-- that is, and how high the sill is from there
type Sill = { at: Vector3, face: Vector3, high: number, id: number }
local function window(p: People.Person): Sill?
	local bed = p.bed :: People.Bed
	local house = p.cell // 100
	for _, s in Openings.all do
		local o = s.o
		if o.kind == "window" and o.house == house and o.width >= 2.4 and Openings.count(s) == 0 and (o.a == 0 or o.b == 0) then
			local out = o.normal * (if o.b == 0 then 1 else -1)
			local d = (o.pos - bed.at.Position) * FLAT
			if (if o.b == 0 then o.a else o.b) == p.cell and d.Unit:Dot(bed.at.LookVector * FLAT) > 0.32 then
				-- (in the middle of it, as they'd see it from the pillow)
				local along = Vector3.new(-out.Z, 0, out.X)
				local at = o.pos + out * 1.7 + along * math.clamp(d:Dot(along) / math.max(d:Dot(out), 0.5) * 1.7, 0.45 - o.width / 2, o.width / 2 - 0.45)
				at = Vector3.new(at.X, Footing.height(at), at.Z)
				local sill = o.cf.Y + o.sill - at.Y
				if sill < 5.4 and flat(Footing.clear(at, Vector3.zero, 0, 0.8), at) < 0.6 then
					return { at = at, face = -out, high = sill, id = o.id }
				end
			end
		end
	end
	return nil
end

-- What sort of a night it'll be, if there's nobody in the walls to see to that
local function fortune(p: People.Person, of: number): string
	local which = Director.night()
	if Sleep.had[which] or which < 2 then
		return ""
	end
	Sleep.had[which] = true
	local luck = Sleep.luck
	local r = rng:NextNumber()
	if luck == "window" or (not luck and r < 0.32) then
		return if window(p) then "window" else ""
	elseif luck == "knock" or (not luck and r < 0.66 and of >= 4) then
		return "knock"
	end
	return ""
end

local function shut(n: Night)
	n.round += 1
	n.shut, n.t, n.gone = true, 0, false
	n.secs = rng:NextNumber(3.2, 4.2)
	Net.Tell:FireAllClients("lids", "shut", n.secs, "", "", nil)
	local p, w = n.prey, n.who
	if n.guest and p then
		Lodgers.visit(n.guest, p, n.round, true, n.secs)
	elseif n.trouble == "window" then
		if w then
			-- and it's gone
			if Brain.all[w.id] and w.state == "still" then
				Brain.remove(w)
				n.who, n.trouble = nil, ""
			end
		elseif n.round >= n.at and p then
			local x = window(p)
			if x then
				-- one that can see you, or one that can't and is feeling round the edges of the glass
				local high = x.high > 4.1
				local sees = high or rng:NextNumber() < 0.6
				if high and not crates[x.id] then
					-- it's too high to look in at, from the ground. So it's fetched something to stand on. It'll still be there in the morning
					local c = Build.prop("crate", CFrame.lookAt(x.at, x.at + x.face) * CFrame.Angles(0, rng:NextNumber(-0.12, 0.12), 0), 1)
					c.CanQuery, c.CanCollide = true, true
					c:SetAttribute("Surface", "wood")
					crates[x.id] = c
				end
				local by = if sees then Brain.spawn("resident", if rng:NextNumber() < 0.5 then "resident_teacher" else "resident_logger", x.at, x.face, "still")
					else Brain.spawn("dowser", if rng:NextNumber() < 0.5 then "dowser_usher" else "dowser_piano", x.at, x.face, "still")
				Brain.become(by, "still", "loom")
				n.who = by
				Recorder.note(p.player, "sleep", by.kind .. " at the window")
			end
		end
	end
end

-- There's something at the door, or at a window, or it's in there with them. "knock", if it's the one that knocks
local function bother(house: number): string?
	for _, w in Brain.all do
		if not w.dead and not w.k.lives then
			if w.state == "bash" or w.state == "knock" then
				local s = w.way
				if (s and s.o.house == house) or (w.kind == "doorman" and w.post == house) then
					return if w.kind == "doorman" then "knock" else "noise"
				end
			end
			if w.cell // 100 == house and w.state ~= "still" and w.state ~= "root" and w.state ~= "down" then
				return "noise"
			end
		end
	end
	return nil
end

local function begin(list: { People.Person })
	local now = workspace:GetServerTimeNow() - Director.began
	local left = Day.untilHour(now, Sleep.LIGHT)
	if left < 24 or left > Day.CYCLE / 2 then
		return
	end
	-- one of them, anyway
	local p = list[rng:NextInteger(1, #list)]
	local house = p.cell // 100
	if bother(house) then
		return -- (they can shut their eyes as tight as they like)
	end
	local of = math.clamp(math.ceil(left / 80), 3, 7)
	local guest = if left > 120 then Lodgers.waiting(house) else nil
	if guest then
		of = math.max(of, 6)
	end
	local trouble = if guest then "guest" else fortune(p, of)
	Sleep.night = {
		round = 0, of = of, shut = false, t = 0, secs = 0, gone = false, house = house, guest = guest, prey = p, trouble = trouble, who = nil, from = Director.hour,
		at = if trouble == "window" then rng:NextInteger(2, math.max(2, of - 1)) else 3,
	}
	Director.asleep = true
	for _, q in list do
		if q.bed then
			q.bed.eyes = false
		end
		Recorder.note(q.player, "sleep", string.format("%d blinks from %.1f, %s", of, Director.hour, if trouble == "" then "quiet" else trouble))
	end
	shut(Sleep.night :: Night)
end

-- The hours, while nobody's looking
local function pass(n: Night)
	local now = workspace:GetServerTimeNow() - Director.began
	local left = Day.untilHour(now, Sleep.LIGHT)
	local secs = math.max(3, left / (n.of - n.round + 1))
	if left > Day.CYCLE / 2 then
		return -- (it's light already)
	end
	Director.skip(secs)
	for _, p in People.list do
		if p.alive then
			People.pass(p, secs)
		end
	end
	if n.trouble == "knock" and not n.who and n.round >= 2 and (Director.hour > 22 or Director.hour < 4) then
		n.who = Director.knock(n.house)
	end
end

function Sleep.start()
	local also = Noise.also
	Noise.also = function(at: Vector3, level: number, who: Player?)
		if also then
			also(at, level, who)
		end
		if Sleep.night and level > WAKE then
			for _, p in People.list do
				if p.bed and who ~= p.player and Acoustics.arrives(level, Acoustics.path(at, p.eye)) > WAKE then
					Sleep.rouse("noise", nil)
					return
				end
			end
		end
	end
	Lodgers.dragged = function(p: People.Person)
		Sleep.rise(p, "caught")
	end
end

function Sleep.step(dt: number)
	clock += dt
	local up, gone = 0, 0
	local abed: { People.Person } = {}
	for _, p in People.list do
		local b = p.bed
		if b then
			if not p.alive or p.down or p.caught or not b.part.Parent then
				Sleep.rise(p, "gone")
			elseif p.hurtAt > b.since then
				Sleep.rise(p, "hurt")
			end
		end
		if p.alive and p.bed then
			table.insert(abed, p)
			gone += if p.bed.shut then 1 else 0
		elseif p.alive then
			up += 1
		end
	end
	local n = Sleep.night
	if not n then
		if #abed > 0 and up == 0 and gone == #abed and dark() and Director.began ~= 0 and not Director.restless then
			begin(abed)
		end
		return
	end
	if up > 0 or #abed == 0 then
		Sleep.rouse("up", nil)
		return
	end
	local why = bother(n.house)
	if why then
		Sleep.rouse(why, nil)
		return
	end
	n.t += dt
	if n.shut then
		if not n.gone and n.t > n.secs * 0.5 then
			n.gone = true
			pass(n)
		end
		if n.t >= n.secs then
			if n.round >= n.of then
				Sleep.rouse("light", nil)
				return
			end
			n.shut, n.t, n.secs = false, 0, rng:NextNumber(1.6, 2.1)
			if n.guest and n.prey then
				Lodgers.visit(n.guest, n.prey, n.round, false, n.secs)
			end
			-- which way your head's rolled in the meantime is your own affair, unless there's something to see
			local g, w = n.guest, n.who
			local sight: Vector3? = nil
			if g and g.plan == "visit" then
				sight = if g.stage >= 5 and n.prey and n.prey.bed then n.prey.bed.at * Vector3.new(0, 0.5, -2) else g.w.pos + UP * (if g.stage == 4 then 5 else 1.2)
			elseif w and Brain.all[w.id] and n.trouble == "window" then
				sight = w.pos + UP * 5.6
			end
			Net.Tell:FireAllClients("lids", "half", n.secs, "", "", sight)
		end
	elseif n.t >= n.secs then
		shut(n)
	end
end

return Sleep
