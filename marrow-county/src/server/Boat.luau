--!strict
-- The boat in the shed: what's been done to her, where she's got to, and who's in her. She's moved here, from what whoever
-- has the tiller's asking for, a few sums about depth, and whatever she's just run into; and everybody's own side of it draws
-- her there (src/client/Boat.luau). All there is of her on the server is what you'd bump into, and only while she's lying still.
local CollectionService = game:GetService("CollectionService")
local TextService = game:GetService("TextService")
local Shared = game:GetService("ReplicatedStorage").Shared
local County = require(Shared.County)
local Hull = require(Shared.Hull)
local Items = require(Shared.Items)
local Land = require(Shared.Land)
local Moves = require(Shared.Moves)
local Net = require(Shared.Net)
local Outfit = require(Shared.Outfit)
local Sea = require(Shared.Sea)
local Brain = require(script.Parent.Brain)
local Build = require(script.Parent.Build)
local Director = require(script.Parent.Director)
local Footing = require(script.Parent.Footing)
local Home = require(script.Parent.Home)
local Landing = require(script.Parent.Landing)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local Save = require(script.Parent.Save)

local UP, FLAT = Vector3.yAxis, Vector3.new(1, 0, 1)
local PI = math.pi
local clamp, max, min, abs = math.clamp, math.max, math.min, math.abs
local rng = Random.new()
local RIVER = County.land() == "ellery" -- (and not the bay)

-- a square of the hold: a tool, so many of something, or a thing to wear
type Square = { kind: string, name: string, count: number, tool: People.Tool?, wear: number? }
type Helm = { x: number, y: number, row: boolean, at: number }
-- side: 1's the right of her. was: 1, it's on its way; 2, it's holding on
type Grip = { side: number, z: number, was: number, t: number, seat: number }
-- something adrift: where it set out from and when, and which way it's going
type Log = { it: Instance, from: Vector3, way: Vector3, at: number, yaw: number, spin: number, long: number, till: number, free: number }
type Float = { part: BasePart, at: Vector3 }

local Boat = {
	phase = "stocks", fit = Hull.fresh(), name = "", cracks = 0, hold = {} :: { Square }, seats = {} :: { [number]: People.Person },
	x = Hull.SLIP, z = 0, yaw = PI, v = 0, w = 0, cf = Hull.STOCKS, sea = 0, gone = 0, aground = false, under = false, lost = 0,
	dogs = {} :: { [number]: number }, grips = {} :: { [number]: Grip }, logs = {} :: { Log }, finds = {} :: { Float }, model = nil :: Model?,
	off = nil :: any, onLost = nil :: (() -> (boolean, string?))?, why = nil :: string?, -- somebody else has somewhere for her to go, out there (Crossing)
	restored = false, away = false,
	held = false, -- she's stopped in the fog, till whoever that is has decided
	lent = nil :: any, -- what had really been done to her, if she's been lent them finished
	under_ = 0, -- how many there are in the river, going the same way she is (Queue)
	-- how somebody's come into the county: "home", if it's back out of the fog; "up", if it's into it; nil for anybody else. And
	-- whether they're only trying it out (Crossing)
	came = function(_player: Player): (string?, boolean)
		return nil, false
	end,
	allowUnfilteredForTest = false, calm = false, -- calm: nothing adrift, and nothing under it (for trying things out)
}

local clock, told, parkedFor, restless, adrift, washed = 0, 0, 0, 40, 6, -1
local knockAt, grindAt, wakeAt = -9, -9, 0
local helms: { [People.Person]: Helm } = {}
local due: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local blocks: { { part: BasePart, at: CFrame } } = {}
local lies: CFrame? = nil -- where what you'd bump into is just now, when it's anywhere
local free: (() -> ())? = nil
local flotsam: Folder

local function soon(p: People.Person, every: number): boolean
	local to = Moves.due(due[p.player] or 0, os.clock(), every)
	if to then
		due[p.player] = to
	end
	return to == nil
end

local function note(p: People.Person, text: string)
	Net.Tell:FireClient(p.player, "note", text)
end

local function say(key: string, v: any)
	local m = Boat.model
	if m and m:GetAttribute(key) ~= v then
		m:SetAttribute(key, v)
	end
end

local function able(p: People.Person): boolean
	return p.alive and not p.down and not p.caught and not p.bed
end

-- How far a place is from the side of her, on the flat; and how far it is above her floor
local function off(at: Vector3): (number, number)
	local l = Boat.cf:PointToObjectSpace(at)
	local x, z = max(0, abs(l.X) - 2.6), max(0, abs(l.Z) - 9)
	return math.sqrt(x * x + z * z), l.Y - Hull.FLOOR
end
Boat.off = off
function Boat.near(p: People.Person, far: number): boolean
	if p.aboard then
		return true
	end
	local d, y = off(p.pos)
	return d < far and y > -9 and y < 10
end

function Boat.aboard(): number
	local n = 0
	for _ in Boat.seats do
		n += 1
	end
	return n
end

local function show()
	say("Fit", Hull.pack(Boat.fit))
	say("Called", Boat.name)
	say("Cracks", Boat.cracks)
	say("Phase", Boat.phase)
	say("Hold", #Boat.hold)
	say("Gone", if Boat.phase == "going" then Boat.gone else nil)
	say("Lost", if Boat.lost > 0 then true else nil)
	for i = 1, #Hull.SEATS do
		local p = Boat.seats[i]
		say("Seat" .. i, if p then p.player.UserId else nil)
	end
	for i = 1, 2 do
		local g = Boat.grips[i]
		say("Grip" .. i, if g then Vector3.new(g.side, g.z, g.was) else nil)
	end
end

local function tell(now: boolean?)
	if now or clock - told > 0.08 then
		told = clock
		say("At", Vector3.new(Boat.x, Boat.yaw, Boat.z))
		say("Way", Vector3.new(Boat.v, Boat.w, 0))
	end
end

-- What you'd bump into ----------------------------------------------------------------------------------------------------------

local function raise()
	local m = Instance.new("Model")
	m.Name = "Boat"
	local function block(size: Vector3, at: CFrame)
		local p = Build.part(m, size, Hull.STOCKS * at, Enum.Material.Wood, Color3.fromRGB(90, 78, 60), { clear = 1, shadow = false, surface = "wood", name = "Hull" })
		table.insert(blocks, { part = p, at = at })
	end
	block(Vector3.new(3.7, 0.7, 13), CFrame.new(0, 0.6, 0.6))
	for s = -1, 1, 2 do
		block(Vector3.new(0.4, 1.75, 10.6), CFrame.new(s * 2.6, 1.6, 2.1))
		block(Vector3.new(0.4, 1.9, 6.6), CFrame.new(s * 1.45, 1.75, -5.6) * CFrame.Angles(0, s * -0.42, 0))
	end
	block(Vector3.new(4.6, 1.75, 0.4), CFrame.new(0, 1.75, 7.9))
	for _, z in { -5.3, -1.5, 1.7, 6.7 } do
		block(Vector3.new(if z < -4 then 2.2 else 4.6, 0.3, 1.1), CFrame.new(0, 1.57, z))
	end
	block(Vector3.new(2.4, 0.9, 1.6), CFrame.new(0, 1.4, 4.25))
	m.Parent = workspace
	Boat.model = m
	show()
	tell(true)
	CollectionService:AddTag(m, "Boat")
end

-- She's lying here; or she's on the move, and you can't be standing on that
local function park(cf: CFrame?)
	if cf == lies then
		return
	end
	local was = lies
	lies = cf
	for _, b in blocks do
		if cf then
			b.part.CFrame = cf * b.at
		end
		if (cf == nil) ~= (was == nil) then
			b.part.CanCollide, b.part.CanQuery = cf ~= nil, cf ~= nil
		end
	end
	if free then
		free()
		free = nil
	end
	if cf then
		free = Footing.block(cf * CFrame.new(0, 1.2, 0), Vector3.new(5.2, 2.4, 17))
	end
end

-- Finishing her -----------------------------------------------------------------------------------------------------------------

-- Whoever helped has it on a page of their own as well: there's a boat like her in their shed, and that much of it's done
local function credit(p: People.Person, key: string)
	local page = Save.pages[p.player]
	if not page or Home.owner() == p.player.UserId then
		return
	end
	local b = (Hull.tidy(page.boat) or Hull.tidy({})) :: Hull.Kept
	b.fit[key] = min(Hull.by[key].n, b.fit[key] + 1)
	page.boat = b
	Save.soon(p.player)
end

function Boat.work(p: People.Person, key: any)
	local job = if type(key) == "string" then Hull.by[key] else nil
	if not job or Boat.phase ~= "stocks" or not able(p) or not Boat.near(p, 7) or Hull.short(job, Boat.fit, p.counts, p.slots) or soon(p, job.secs * p.sk.secs * 0.7) then
		return
	end
	if job.tool then
		local i = Hull.carrying(p.slots, job.tool) :: number
		p.slots[i] = nil
	end
	for _, c in job.cost do
		Items.spend(p.counts, c.name, c.count)
	end
	Boat.fit[key] += 1
	credit(p, key)
	show()
	Noise.emit(Boat.cf.Position + UP * 2, if job.hammer then 72 else 50, if job.hammer then 0.6 else 0.25, p.player, "item")
	People.learn(p, "hands", 1.5 + job.secs)
	People.sendBag(p)
	local all = Hull.finished(Boat.fit)
	Net.Tell:FireAllClients("boat", "fit", key, Boat.fit[key], p.player, all)
	Recorder.note(p.player, "boat", string.format("%s %d of %d", key, Boat.fit[key], job.n))
	Save.soon()
end

function Boat.christen(p: People.Person, raw: any)
	if type(raw) ~= "string" or Boat.phase == "going" or not Hull.finished(Boat.fit) or not able(p) or not Boat.near(p, 9) or soon(p, 0.8) then
		return
	end
	local clean = string.match((string.gsub(raw, "[%c]", "")), "^%s*(.-)%s*$") or ""
	clean = Save.dogName(clean)
	if clean == "" then
		note(p, "She wants a name with something in it.")
		return
	end
	local ok, said = pcall(function(): any
		return TextService:FilterStringAsync(clean, p.player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	local name = if ok and type(said) == "string" then Save.dogName(said) elseif Boat.allowUnfilteredForTest then clean else ""
	if name == "" or string.find(name, "#", 1, true) then
		note(p, "You can't paint that on a boat. Try another.")
		return
	end
	Boat.name = string.upper(name)
	show()
	Net.Tell:FireAllClients("boat", "named", Boat.name)
	Recorder.note(p.player, "boat", "named")
	Save.soon()
end

-- Everything on the Slip with an ear to it wants to know
local function wake()
	local at = Boat.cf.Position
	Noise.emit(at, 104, 1, nil, "item")
	for w in Director.rouse("slip") do
		Brain.heed(w, at)
	end
	for _, w in Brain.all do
		if (w.pos - at).Magnitude < 260 then
			Brain.heed(w, at)
		end
	end
end

function Boat.launch(p: People.Person)
	if Boat.phase ~= "stocks" or not Hull.finished(Boat.fit) or not able(p) or not Boat.near(p, 7) or soon(p, 1) then
		return
	end
	Boat.phase, Boat.gone, Boat.sea = "going", workspace:GetServerTimeNow(), Sea.now()
	Boat.x, Boat.z, Boat.yaw, Boat.v, Boat.w = Hull.SLIP, Hull.STOCKS.Z, PI, 0, 0
	park(nil)
	show()
	wakeAt = clock + 1.6
	Noise.emit(Boat.cf.Position, 98, 1, p.player, "item")
	Recorder.note(p.player, "boat", string.format("launched, hour %.1f, sea %.1f", Director.hour, Boat.sea))
	People.learn(p, "hands", 20)
	Save.soon()
end

-- On the move down it: there's no standing in the way of that
local hitAt: { [Brain.Infected]: number } = setmetatable({}, { __mode = "k" }) :: any
local function sliding()
	local t = workspace:GetServerTimeNow() - Boat.gone
	local far, v = Hull.slid(t)
	Boat.cf = Hull.going(t, Boat.sea)
	Boat.z = Hull.STOCKS.Z + far
	for _, w in Brain.all do
		if not w.dead and not w.aloft and ((w.pos - Boat.cf.Position) * FLAT).Magnitude < 12 then
			local l = Boat.cf:PointToObjectSpace(w.pos + UP * 2)
			if abs(l.X) < 2.7 and abs(l.Z) < 9.4 and abs(l.Y - 1) < 4.5 and v > 3 and clock - (hitAt[w] or -9) > 0.5 then
				hitAt[w] = clock
				Brain.struck(w, "chest", 60, Vector3.new(rng:NextNumber(-3, 3), 2, v), 40, nil)
			end
		end
	end
	if clock > wakeAt then
		wakeAt = clock + 60
		wake()
	end
	if far >= Hull.DOWN then
		Boat.phase, Boat.v, Boat.yaw, Boat.under = "out", v, PI, false
		Recorder.note(nil, "boat", "off the slip")
		show()
		tell(true)
		Net.Tell:FireAllClients("boat", "in", Boat.cf.Position)
		Save.soon()
	end
end

-- Who's in her --------------------------------------------------------------------------------------------------------------------

-- The floor in front of a seat: where their feet are
function Boat.berth(seat: number): CFrame
	return Boat.cf * CFrame.new(Hull.SEATS[seat].at * Vector3.new(1, 0, 1) + UP * Hull.FLOOR)
end

local function leave(p: People.Person)
	local i = p.aboard
	if not i then
		return
	end
	p.aboard, p.overboard = nil, not p.alive
	helms[p] = nil
	if Boat.seats[i] == p then
		Boat.seats[i] = nil
	end
	if p.model.Parent then
		p.model:SetAttribute("Aboard", nil)
		p.model:SetAttribute("Rowing", nil)
	end
	show()
end
Boat.leave = leave

-- want: which seat; or whichever's going, the tiller first
function Boat.board(p: People.Person, want: any): boolean
	if Boat.phase == "stocks" or not able(p) or not Boat.near(p, 9) then
		return false
	end
	local seat = if type(want) == "number" and Hull.SEATS[want] and not Boat.seats[want] then want else nil
	for i = 1, #Hull.SEATS do
		if not seat and not p.aboard and not Boat.seats[i] then
			seat = i
		end
	end
	if not seat then
		return false
	end
	if p.aboard then
		Boat.seats[p.aboard] = nil
	else
		Noise.emit(Boat.cf.Position + UP, 52, 0.3, p.player, "item")
		Recorder.note(p.player, "boat", string.format("aboard at %.0f,%.0f, sea %.1f", Boat.x, Boat.z, Boat.sea))
	end
	helms[p] = nil
	p.aboard, Boat.seats[seat] = seat, p
	p.model:SetAttribute("Aboard", seat)
	park(nil)
	show()
	return true
end

-- Out of her, to somewhere beside her
function Boat.ashore(p: People.Person, at: any)
	if not p.aboard or typeof(at) ~= "Vector3" or at ~= at then
		return
	end
	local d, y = off(at)
	if d > 11 or y < -14 or y > 12 then
		return
	end
	Recorder.note(p.player, "boat", string.format("ashore at %.0f,%.0f", at.X, at.Z))
	leave(p)
end

function Boat.steer(p: People.Person, x: any, y: any, row: any)
	if p.aboard and type(x) == "number" and type(y) == "number" and x == x and y == y then
		helms[p] = { x = clamp(x, -1, 1), y = clamp(y, -1, 1), row = row == true, at = clock }
	end
end

-- The hold --------------------------------------------------------------------------------------------------------------------------

local function two(x: number): number
	return math.round(x * 100) / 100
end

-- As whoever's looking in it sees it
function Boat.open(p: People.Person)
	if Boat.phase == "stocks" or not Boat.near(p, 7) then
		return
	end
	local out = {}
	for i, s in Boat.hold do
		out[i] = { kind = s.kind, name = s.name, count = s.count, wear = if s.tool then s.tool.wear else s.wear, kit = if s.tool then s.tool.kit else nil, mate = if s.tool and s.tool.mate then s.tool.mate.name else nil }
	end
	Net.Tell:FireClient(p.player, "chest", { hold = out, squares = Hull.PLACES, called = Boat.name })
end

-- So many of something into it. How many went
local function fill(name: string, count: number): number
	local most = Items.limit(name, nil)
	local left = count
	for _, s in Boat.hold do
		if s.kind == "some" and s.name == name and left > 0 then
			local n = min(left, most - s.count)
			if n > 0 then
				s.count += n
				left -= n
			end
		end
	end
	while left > 0 and #Boat.hold < Hull.PLACES do
		local n = min(left, most)
		table.insert(Boat.hold, { kind = "some", name = name, count = n })
		left -= n
	end
	return count - left
end

local function stowed(p: People.Person)
	People.sendBag(p)
	show()
	Boat.open(p)
	Save.soon()
end

-- what: a slot, somewhere on them, "spare" and which, or the name of something and how many
function Boat.stow(p: People.Person, what: any, n: any)
	if Boat.phase == "stocks" or not able(p) or not Boat.near(p, 7) then
		return
	end
	local room = #Boat.hold < Hull.PLACES
	if type(what) == "number" then
		local t = p.slots[what]
		if t and room then
			table.insert(Boat.hold, { kind = "tool", name = t.name, count = 1, tool = t })
			p.slots[what] = nil
			if p.hand == what then
				for i = 1, Outfit.SLOTS do
					if p.slots[i] then
						p.hand = i
						break
					end
				end
			end
		end
	elseif type(what) == "string" and p.outfit[what] then
		local w = p.outfit[what]
		if room and People.bare(p, what) then
			table.insert(Boat.hold, { kind = "wear", name = w.name, count = 1, wear = w.wear })
			People.sendOutfit(p, "off", what, w.name)
		end
	elseif what == "spare" and type(n) == "number" and p.spare[n] then
		if room then
			local w = table.remove(p.spare, n) :: Outfit.Worn
			table.insert(Boat.hold, { kind = "wear", name = w.name, count = 1, wear = w.wear })
		end
	elseif type(what) == "string" and p.counts[what] and type(n) == "number" and n == n then
		p.counts[what] -= fill(what, clamp(n // 1, 0, p.counts[what]))
	end
	stowed(p)
end

-- And out of it: which square
function Boat.fetch(p: People.Person, i: any)
	local s = if type(i) == "number" then Boat.hold[i] else nil
	if not s or not able(p) or not Boat.near(p, 7) then
		return
	end
	local t = s.tool
	if t then
		local to = People.free(p, t.name)
		if to then
			p.slots[to] = t
			if not p.slots[p.hand] then
				p.hand = to
			end
			table.remove(Boat.hold, i)
		else
			Net.Tell:FireClient(p.player, "full", s.name)
		end
	elseif s.kind == "wear" then
		local took, old = People.give(p, s.name, 1, clamp(s.wear or 1, 0, 1))
		if took < 1 then
			Net.Tell:FireClient(p.player, "full", s.name)
		elseif old then
			Boat.hold[i] = { kind = if Outfit.all[old.name] then "wear" else "tool", name = old.name, count = 1, wear = old.wear, tool = if Outfit.all[old.name] then nil else old }
		else
			table.remove(Boat.hold, i)
		end
	else
		local n = min(s.count, Items.limit(s.name, p.counts) - (p.counts[s.name] or 0))
		if n > 0 then
			p.counts[s.name] = (p.counts[s.name] or 0) + n
			s.count -= n
			if s.count <= 0 then
				table.remove(Boat.hold, i)
			end
		else
			Net.Tell:FireClient(p.player, "full", s.name)
		end
	end
	stowed(p)
end

-- Something somebody's let go of in her, and there's nothing but water to put it down on. It's in the hold if there's room,
-- and if there isn't it comes in with the tide. Where it's to go, if that's somewhere else
function Boat.dropped(at: Vector3, name: string, count: number, wear: number?, load: number?, kit: any): (boolean, number, Vector3)
	if Boat.phase ~= "out" or Boat.aboard() == 0 or Boat.sea - Land.height(at.X, at.Z) < 1 then
		return false, count, at
	end
	local d = off(at)
	if d > 4 then
		return false, count, at
	end
	local item = Items.all[name]
	local left = count
	if item and item.kind == "tool" and #Boat.hold < Hull.PLACES then
		table.insert(Boat.hold, { kind = "tool", name = name, count = 1, tool = People.tool(name, wear, load, kit) })
		left = 0
	elseif item and item.kind == "wear" and #Boat.hold < Hull.PLACES then
		table.insert(Boat.hold, { kind = "wear", name = name, count = 1, wear = wear or 1 })
		left = 0
	elseif item and item.kind ~= "tool" and item.kind ~= "wear" then
		left -= fill(name, count)
	end
	show()
	return left <= 0, left, Land.ashore(at)
end

-- Something's had its arm in there. What it came away with
local function robbed(): string?
	local some: { number } = {}
	for i, s in Boat.hold do
		if s.kind == "some" then
			table.insert(some, i)
		end
	end
	if #Boat.hold == 0 then
		return nil
	end
	local i = if #some > 0 then some[rng:NextInteger(1, #some)] else rng:NextInteger(1, #Boat.hold)
	local s = Boat.hold[i]
	s.count -= math.ceil(s.count / 2)
	if s.count <= 0 then
		table.remove(Boat.hold, i)
	end
	return s.name
end

-- Knocks ------------------------------------------------------------------------------------------------------------------------------

local function grip(i: number, g: Grip?)
	Boat.grips[i] = g :: Grip
	show()
end

local function knock(how: string, hard: number)
	if clock - knockAt < 1.1 then
		return
	end
	knockAt = clock
	local cracked = hard > Hull.KNOCK and Boat.cracks < Hull.CRACKS
	if cracked then
		Boat.cracks += 1
		show()
		Save.soon()
	end
	Noise.emit(Boat.cf.Position + UP * 2, if cracked then 82 else 64, 0.7, nil, "item")
	Net.Tell:FireAllClients("boat", "knock", hard, cracked, how)
	if RIVER and cracked and rng:NextNumber() < 0.45 then
		-- (it's the river that gets that. There's no going back for it)
		local name = robbed()
		if name then
			Net.Tell:FireAllClients("boat", "spilt", name)
			Recorder.note(nil, "boat", "over the side: " .. name)
		end
	end
	Recorder.note(nil, "boat", string.format("%s at %.0f,%.0f, %.1f%s", how, Boat.x, Boat.z, hard, if cracked then ", cracked" else ""))
end

-- A plank and a couple of nails over the worst of it
function Boat.patch(p: People.Person)
	if Boat.phase == "stocks" or Boat.cracks < 1 or not able(p) or not Boat.near(p, 6) or Items.have(p.counts, "plank") < 1 or Items.have(p.counts, "nails") < 2 or soon(p, 2.4 * p.sk.secs * 0.7) then
		return
	end
	Items.spend(p.counts, "plank", 1)
	Items.spend(p.counts, "nails", 2)
	Boat.cracks -= 1
	show()
	Noise.emit(Boat.cf.Position + UP * 2, 68, 0.5, p.player, "item")
	People.learn(p, "hands", 3)
	People.sendBag(p)
	Net.Tell:FireAllClients("boat", "patched")
	Save.soon()
end

-- Both hands, and everything you've got, at whatever's alongside. True if there was anything
function Boat.fend(p: People.Person, way: Vector3): boolean
	local seat = p.aboard
	if not seat then
		return false
	end
	local eye = Boat.berth(seat).Position + UP * 3
	local best, least = nil :: number?, 1e9
	for i, g in Boat.grips do
		local d = (Boat.cf * Vector3.new(g.side * 2.5, 2.4, g.z) - eye) * FLAT
		local far = d.Magnitude - 2.4 * (if d.Magnitude > 0.1 then d.Unit:Dot(way) else 1)
		if d.Magnitude < 6.5 and far < least then
			best, least = i, far
		end
	end
	if best then
		local g = Boat.grips[best]
		grip(best, nil)
		Noise.emit(Boat.cf * Vector3.new(g.side * 3, 1, g.z), 58, 0.3, p.player, "swing")
		Net.Tell:FireAllClients("boat", "off", Boat.cf * Vector3.new(g.side * 3, 2, g.z))
		return true
	end
	for _, l in Boat.logs do
		local at = Boat.place(l)
		local d = (at - eye) * FLAT
		if d.Magnitude < 10 and d.Unit:Dot(way) > 0.1 then
			Boat.cast(l, at, (way + d.Unit) * 2.6)
			Net.Tell:FireAllClients("boat", "log", at)
			return true
		end
	end
	if Boat.phase == "out" and Boat.aground then
		-- off the mud, if it's only just on it
		local was = Hull.shoal(Boat.x, Boat.z, Boat.yaw, Boat.sea)
		if was > 0 and was < 0.5 then
			local to, far = nil :: Vector3?, was - 0.02
			for k = 0, 11 do
				local a = k * PI / 6
				local at = Vector3.new(Boat.x + math.cos(a) * 2.4, 0, Boat.z + math.sin(a) * 2.4)
				local s = Hull.shoal(at.X, at.Z, Boat.yaw, Boat.sea)
				if s < far then
					to, far = at, s
				end
			end
			if to then
				Boat.x, Boat.z = to.X, to.Z
				Noise.emit(Boat.cf.Position, 56, 0.3, p.player, "item")
				Net.Tell:FireAllClients("boat", "pushed")
				tell(true)
				return true
			end
		end
	end
	return false
end

-- Nobody can find her, and she's a long way off: there's a line on her, and there's a winch
function Boat.haul(p: People.Person)
	if RIVER or Boat.phase ~= "out" or Boat.aboard() > 0 or not able(p) or ((p.pos - Hull.STOCKS.Position) * FLAT).Magnitude > 22 or soon(p, 3) then
		return
	elseif (Vector3.new(Boat.x, 0, Boat.z) - Hull.STOCKS.Position * FLAT).Magnitude < Hull.AWAY then
		return
	end
	Boat.x, Boat.z, Boat.yaw, Boat.v, Boat.w = Hull.SLIP, Hull.STOCKS.Z + Hull.DOWN, PI, 0, 0
	Boat.sea = Sea.now()
	Boat.cf = Hull.ride(Boat.x, Boat.z, Boat.yaw, Boat.sea)
	say("Jump", workspace:GetServerTimeNow())
	park(Boat.cf)
	tell(true)
	Noise.emit(Hull.STOCKS.Position, 78, 0.8, p.player, "item")
	Net.Tell:FireAllClients("boat", "hauled")
	Recorder.note(p.player, "boat", "hauled home")
	Save.soon()
end

-- What's in the way -------------------------------------------------------------------------------------------------------------------------

type Box = { at: CFrame, half: Vector3 }
local BOXES: { Box } = {
	-- (as high as somebody sat in her: nobody's going in under a pier)
	{ at = CFrame.new(0, 3, 1.6), half = Vector3.new(2.7, 2.6, 6.5) }, { at = CFrame.new(0, 3.1, -6.6), half = Vector3.new(1.2, 2.5, 2) },
	{ at = CFrame.new(0, 7, -3.3), half = Vector3.new(0.3, 6, 0.3) },
}
local about = OverlapParams.new()
about.FilterType = Enum.RaycastFilterType.Exclude

-- How far into something one of those is, and which way's out of it (flat)
local function into(cf: CFrame, half: Vector3, p: BasePart): (number, Vector3)
	local b, s = p.CFrame, p.Size / 2
	local ax, ay, az = cf.XVector, cf.YVector, cf.ZVector
	local bx, by, bz = b.XVector, b.YVector, b.ZVector
	local d = cf.Position - b.Position
	local tall = abs(ax.Y) * half.X + abs(ay.Y) * half.Y + abs(az.Y) * half.Z + abs(bx.Y) * s.X + abs(by.Y) * s.Y + abs(bz.Y) * s.Z
	if abs(d.Y) >= tall then
		return 0, UP
	end
	local least, way = 1e9, UP
	for _, axis in { ax, az, bx, by, bz } do
		local n = axis * FLAT
		if n.Magnitude > 0.3 then
			n = n.Unit
			local far = d:Dot(n)
			local deep = abs(ax:Dot(n)) * half.X + abs(ay:Dot(n)) * half.Y + abs(az:Dot(n)) * half.Z + abs(bx:Dot(n)) * s.X + abs(by:Dot(n)) * s.Y + abs(bz:Dot(n)) * s.Z - abs(far)
			if deep <= 0 then
				return 0, UP
			elseif deep < least then
				least, way = deep, if far < 0 then -n else n
			end
		end
	end
	return least, way
end

local function solids(cf: CFrame): { BasePart }
	local skip: { Instance } = { Boat.model :: Instance }
	for _, p in People.list do
		table.insert(skip, p.model)
	end
	about.FilterDescendantsInstances = skip
	local out = {}
	for _, p in workspace:GetPartBoundsInBox(cf * CFrame.new(0, 6, 0), Vector3.new(8, 15, 20), about) do
		if p.CanCollide and p.Anchored and max(p.Size.X, p.Size.Y, p.Size.Z) >= 3.2 and not p:IsA("Terrain") then
			table.insert(out, p)
		end
	end
	return out
end

-- The worst of it. more: as if she was that much bigger all round
local function worst(cf: CFrame, list: { BasePart }, more: Vector3?): (number, Vector3)
	local most, way = 0, UP
	for _, p in list do
		for _, b in BOXES do
			local deep, out = into(cf * b.at, if more then b.half + more else b.half, p)
			if deep > most then
				most, way = deep, out
			end
		end
	end
	return most, way
end

-- Caught on something, or nosed up on to the mud, with somebody doing all they can about it: she works loose, a bit at a time,
-- towards wherever there's more water and less to be caught on. (Nobody's got to sit there till the next tide for it, or for good)
local ROOM = Vector3.new(1.1, 0, 1.1)
local stuck, loose = 0, nil :: { x: number, z: number, yaw: number, till: number }?
local function caught(x: number, z: number, yaw: number, sea: number, list: { BasePart }): number
	local cf = Hull.ride(x, z, yaw, sea)
	local tight = 0
	for _, p in list do
		tight += worst(cf, { p }, ROOM) -- (and by everything it's near, or the one side's as good as the other)
	end
	return max(0, Hull.shoal(x, z, yaw, sea) + 0.12) + 2 * worst(cf, list) + 0.3 * tight
end
local function working(dt: number, sea: number, asking: boolean, moved: number)
	local to = loose
	if to then
		local d = Vector3.new(to.x - Boat.x, 0, to.z - Boat.z)
		local k = min(1, 1.5 * dt / max(d.Magnitude, 0.01))
		Boat.x += d.X * k
		Boat.z += d.Z * k
		Boat.yaw += (to.yaw - Boat.yaw) * k
		Boat.cf = Hull.ride(Boat.x, Boat.z, Boat.yaw, sea)
		if k >= 1 or clock > to.till then
			loose = nil
		end
		return
	end
	stuck = if asking and moved < 0.35 * dt then stuck + dt elseif moved > 1.2 * dt or not asking then max(0, stuck - 2 * dt) else stuck
	if stuck < 1.6 then
		return
	end
	stuck = 0.9
	local shoal = Hull.shoal(Boat.x, Boat.z, Boat.yaw, sea)
	if not RIVER and shoal > 0.5 and shoal + sea < Sea.HIGH then
		return -- (high and dry: that's for the tide, if it'll ever get to her)
	end
	local list = solids(Boat.cf)
	local least = caught(Boat.x, Boat.z, Boat.yaw, sea, list) - 0.02
	local best = nil
	local function try(x: number, z: number, turn: number, far: number)
		if Hull.shoal(x, z, Boat.yaw + turn, sea) > max(0.03, shoal) then
			return -- (not further up than she is already)
		end
		local c = caught(x, z, Boat.yaw + turn, sea, list) + 0.01 * far
		if c < least then
			least, best = c, { x = x, z = z, yaw = Boat.yaw + turn, till = clock + far / 1.5 + 0.7 }
		end
	end
	for _, far in { 0.7, 2 } do
		for i = 0, 11 do
			for turn = -1, 1 do
				try(Boat.x + math.cos(i * PI / 6) * far, Boat.z + math.sin(i * PI / 6) * far, turn * 0.14, far)
			end
		end
	end
	if not best then
		-- (between two things: then it's straight out, one end or the other)
		local ahead = Hull.ahead(Boat.yaw)
		list = solids(Boat.cf * CFrame.new(0, 0, 9))
		for _, p in solids(Boat.cf * CFrame.new(0, 0, -9)) do
			table.insert(list, p)
		end
		for _, far in { -5, 5, -10, 10 } do
			for turn = -1, 1 do
				try(Boat.x + ahead.X * far, Boat.z + ahead.Z * far, turn * 0.14, abs(far))
			end
		end
	end
	loose = best
end

local function sail(dt: number)
	local sea = Sea.now()
	Boat.sea = sea
	-- who's asking for what
	local x, y, rows, hand = 0, 0, 0, false
	for i, p in Boat.seats do
		local h = helms[p]
		local rowing = false
		if h and clock - h.at < 0.7 and not p.down then
			if i == Hull.HELM then
				x, y, hand = h.x, h.y, true
				if h.row and Boat.aboard() == 1 and Boat.fit.oars > 0 then
					rows += 0.8
					rowing = true
				end
			elseif h.row and i < 4 then
				rows += 1
				rowing = true
			end
		end
		if (p.model:GetAttribute("Rowing") == true) ~= rowing then
			p.model:SetAttribute("Rowing", if rowing then true else nil) -- (everybody else sees you at it)
		end
	end
	rows = min(rows, 2)
	local ahead = Hull.ahead(Boat.yaw)
	if hand and y > 0.1 then
		Boat.under = true
	elseif hand and y < -0.3 or not Boat.seats[Hull.HELM] then
		Boat.under = false
	end
	local want = if y > 0.1 and hand then Hull.EASY + (Hull.FAST - Hull.EASY) * y elseif Boat.under then Hull.EASY else 0
	if rows > 0 and y > -0.3 then
		want += Hull.ROW * rows
	elseif hand and y < -0.3 and Boat.v < 0.6 then
		want = -Hull.BACK
	end
	local held = 0
	for _, g in Boat.grips do
		held += if g.was == 2 then 1 else 0
	end
	want *= (1 - Hull.EACH * Boat.cracks) * (1 - 0.3 * held)
	local quick = if want > Boat.v then 2.4 + 0.8 * rows elseif y < -0.3 then 5 else 2.6
	Boat.v += clamp(want - Boat.v, -quick * dt, quick * dt)
	local turn = -x * 0.55 * clamp(0.33 + abs(Boat.v) / 9, 0.33, 1)
	Boat.w += (turn - Boat.w) * min(1, dt * 3)

	local was = Hull.shoal(Boat.x, Boat.z, Boat.yaw, sea)
	Boat.aground = was > 0.03
	local asking = hand and (abs(x) > 0.3 or abs(y) > 0.1) or rows > 0
	if loose then
		working(dt, sea, asking, 0)
		Boat.v, Boat.w = clamp(Boat.v, -0.5, 0.5), 0
		return
	end
	local x0, z0, yaw0 = Boat.x, Boat.z, Boat.yaw
	if Boat.aground then
		-- on the bottom. She'll come off it the way she went on, if there's hardly anything in it
		Boat.v = if was > 0.4 then 0 else clamp(Boat.v, -1.4, 1.4)
		Boat.w = if was > 0.4 then 0 else Boat.w * 0.5
	end
	if abs(Boat.v) < 0.01 and abs(Boat.w) < 0.002 then
		Boat.v, Boat.w = 0, 0
		Boat.cf = Hull.ride(Boat.x, Boat.z, Boat.yaw, sea)
		working(dt, sea, asking, 0)
		return
	end
	-- round, and then along; and not either of them if there's less water that way
	local yaw = Boat.yaw + Boat.w * dt
	if Hull.shoal(Boat.x, Boat.z, yaw, sea) > max(0.03, was + 1e-4) then
		yaw, Boat.w = Boat.yaw, 0
	end
	local nx, nz = Boat.x + ahead.X * Boat.v * dt, Boat.z + ahead.Z * Boat.v * dt
	local now = Hull.shoal(nx, nz, yaw, sea)
	if now > max(0.03, was - 1e-4) then
		if abs(Boat.v) > 3 and clock - grindAt > 2 then
			grindAt = clock
			Noise.emit(Boat.cf.Position, 60, 0.5, nil, "item")
			Net.Tell:FireAllClients("boat", "aground", abs(Boat.v))
		end
		nx, nz, Boat.v = Boat.x, Boat.z, 0
		Boat.aground = true
	end
	-- anything that isn't water
	local cf = Hull.ride(nx, nz, yaw, sea)
	local list = solids(cf)
	local hit, out = 0, UP
	for _ = 1, 3 do
		local deep, way = worst(cf, list)
		if deep <= 0 then
			break
		end
		if hit == 0 then
			hit, out = deep, way
		end
		nx += way.X * (deep + 0.02)
		nz += way.Z * (deep + 0.02)
		cf = Hull.ride(nx, nz, yaw, sea)
	end
	if hit > 0 then
		local hard = -(ahead * Boat.v):Dot(out)
		if worst(cf, list) > 0.05 or Hull.shoal(nx, nz, yaw, sea) > max(0.05, was) then
			-- there's nowhere for her to go but back where she was
			nx, nz, yaw = Boat.x, Boat.z, Boat.yaw
			Boat.w = 0
		else
			-- and along it, if it's only a glance
			local round = yaw + clamp(ahead:Cross(out).Y, -1, 1) * 0.5 * dt * min(1, abs(Boat.v) / 3)
			if Hull.shoal(nx, nz, round, sea) <= max(0.03, was) then
				yaw = round
			end
		end
		if hard > 1.5 then
			knock("into something", hard)
		end
		Boat.v -= math.sign(Boat.v) * max(0, hard) * 0.9
	end
	Boat.x = clamp(nx, Land.MIN.X + 12, Land.MAX.X - 12)
	Boat.z = clamp(nz, Land.MIN.Z + 12, Land.MAX.Z - 12)
	Boat.yaw = (yaw + PI) % (2 * PI) - PI
	Boat.cf = Hull.ride(Boat.x, Boat.z, Boat.yaw, sea)
	working(dt, sea, asking, abs(Boat.x - x0) + abs(Boat.z - z0) + 4 * abs(yaw - yaw0))
end

-- What's adrift ---------------------------------------------------------------------------------------------------------------------------------

-- Off it goes, from there, that way
function Boat.cast(l: Log, at: Vector3, way: Vector3)
	l.from, l.way, l.at = at * FLAT, way * FLAT, workspace:GetServerTimeNow()
	l.it:SetAttribute("From", l.from)
	l.it:SetAttribute("Way", l.way)
	l.it:SetAttribute("At", l.at)
end

-- Where it's got to
function Boat.place(l: Log): Vector3
	return l.from + l.way * (workspace:GetServerTimeNow() - l.at)
end

-- A log, there, and going that way
function Boat.adrift(at: Vector3, way: Vector3): Log
	local it = Instance.new("Configuration")
	it.Name = "Log"
	local l: Log = { it = it, from = at, way = way, at = 0, yaw = rng:NextNumber(0, 2 * PI), spin = rng:NextNumber(-0.07, 0.07), long = rng:NextNumber(8.5, 12.5), till = clock + 95, free = 0 }
	it:SetAttribute("Yaw", l.yaw)
	it:SetAttribute("Spin", l.spin)
	it:SetAttribute("Long", l.long)
	Boat.cast(l, at, way)
	it.Parent = flotsam
	table.insert(Boat.logs, l)
	return l
end

local function launchLog()
	local ahead = Hull.ahead(Boat.yaw)
	local side = ahead:Cross(UP)
	local at = Vector3.new(Boat.x, 0, Boat.z) + ahead * rng:NextNumber(78, 104) + side * rng:NextNumber(-34, 34)
	if Boat.sea - Land.height(at.X, at.Z) < 1.3 or (if RIVER then at.Z < 150 or at.Z > 1060 else at.Z < 345) then
		return
	end
	-- it's making for where she'll be, near enough
	local secs = rng:NextNumber(9, 15)
	local to = Vector3.new(Boat.x, 0, Boat.z) + ahead * max(3, Boat.v) * secs + side * rng:NextNumber(-9, 9)
	local way = (to - at) / secs
	Boat.adrift(at, if way.Magnitude > 4.5 then way.Unit * 4.5 else way)
end

local function drifting(dt: number)
	local busy = Boat.aboard() > 0 and Boat.phase == "out" and not Boat.calm
	adrift -= if busy and abs(Boat.v) > 2 then dt else 0
	if adrift <= 0 then
		adrift = if RIVER then rng:NextNumber(6, 12) else rng:NextNumber(9, 17)
		if #Boat.logs < 5 then
			launchLog()
		end
	end
	local now = workspace:GetServerTimeNow()
	local vel = Hull.ahead(Boat.yaw) * Boat.v
	for i = #Boat.logs, 1, -1 do
		local l = Boat.logs[i]
		local t = now - l.at
		local at = l.from + l.way * t
		local d = at - Vector3.new(Boat.x, 0, Boat.z)
		if clock > l.till or d.Magnitude > 190 or not busy and d.Magnitude > 60 then
			l.it:Destroy()
			table.remove(Boat.logs, i)
		elseif d.Magnitude < 20 and clock > l.free then
			local yaw = l.yaw + l.spin * t
			local along = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
			for k = -2, 2 do
				local p = Boat.cf:PointToObjectSpace(at + along * (l.long * k / 4.4) + UP * (Boat.cf.Y + 1))
				local wide = 3.1 * clamp((p.Z + 9.8) / 4.5, 0.2, 1)
				if abs(p.X) < wide and abs(p.Z) < 9.6 then
					local out = Boat.cf:VectorToWorldSpace(Vector3.new(p.X / wide, 0, clamp(p.Z / 9, -1, 1) * 0.8)) * FLAT
					out = if out.Magnitude > 0.05 then out.Unit else Hull.ahead(Boat.yaw)
					local hard = (vel - l.way):Dot(out)
					l.free = clock + 1.2
					knock("a log", hard)
					Boat.v *= if hard > Hull.KNOCK then 0.4 else 0.75
					Boat.cast(l, at, out * (2.5 + 0.35 * max(0, hard)) + vel * 0.3)
					break
				end
			end
		end
	end
end

-- Things floating about in the deep part, at the top of the tide, that nobody on foot's going to get to
local FLOAT = { "crate2", "fishbox", "barrel", "suitcase", "creel" }
local function strewn()
	if RIVER then
		-- what's come down it, and been held up on the way: near one bank or the other, all the way along
		if washed ~= 0 then
			washed = 0
			for i = 1, 7 do
				local at = Landing.upriver(150 + (i - 1 + rng:NextNumber(0.1, 0.9)) * 122, (if i % 2 == 0 then 1 else -1) * rng:NextNumber(17, 30))
				local low = Land.height(at.X, at.Z)
				if low < -2.4 and #solids(CFrame.new(at)) == 0 then
					local p = Build.furnish(FLOAT[rng:NextInteger(1, #FLOAT)], CFrame.new(at.X, Boat.sea - 0.5, at.Z) * CFrame.Angles(0.12, rng:NextNumber(0, 6.28), 0.1), 1, false, "luggage")
					p.CanCollide = false
					p:SetAttribute("Rest", low + p.Size.Y * 0.4)
					p:SetAttribute("Draft", p.Size.Y * 0.12)
					p:SetAttribute("Much", 0.05)
					CollectionService:AddTag(p, "Floats")
					table.insert(Boat.finds, { part = p, at = at })
				end
			end
		end
		return
	end
	local tide = Sea.ebb()
	if Boat.phase == "out" and Boat.sea > 0.9 and tide ~= washed then
		washed = tide
		for _ = 1, 40 do
			if #Boat.finds >= 4 then
				break
			end
			local at = Vector3.new(rng:NextNumber(300, 640), 0, rng:NextNumber(395, 535))
			local low = Land.height(at.X, at.Z)
			local open = Boat.sea - low > 3.4 and low < -1.9 and People.clear(at) > 50
			for _, f in Boat.finds do
				open = open and (f.at - at).Magnitude > 46
			end
			if open and #solids(CFrame.new(at)) == 0 then
				local name = FLOAT[rng:NextInteger(1, #FLOAT)]
				local p = Build.furnish(name, CFrame.new(at.X, Boat.sea - 0.5, at.Z) * CFrame.Angles(0.12, rng:NextNumber(0, 6.28), 0.1), 1, false, "tide")
				p.CanCollide = false
				p:SetAttribute("Rest", low + p.Size.Y * 0.4)
				p:SetAttribute("Draft", p.Size.Y * 0.12)
				p:SetAttribute("Much", 0.09)
				CollectionService:AddTag(p, "Floats")
				table.insert(Boat.finds, { part = p, at = at })
			end
		end
	elseif #Boat.finds > 0 and Boat.sea < -0.5 then
		for i = #Boat.finds, 1, -1 do
			local f = Boat.finds[i]
			if People.clear(f.at) > 34 then
				CollectionService:RemoveTag(f.part, "Use")
				f.part:Destroy()
				table.remove(Boat.finds, i)
			end
		end
	end
end

-- And what's under it ------------------------------------------------------------------------------------------------------------------------------

-- A hand on the side of her, by somebody's seat
function Boat.reach(i: number, seat: number, side: number)
	grip(i, { side = side, z = clamp(Hull.SEATS[seat].at.Z + rng:NextNumber(-1.7, 0.3), -4.6, 6.2), was = 1, t = 0, seat = seat })
end

-- One of them's gone for her off the jetty, from there, and got a hand to her. False if there's nowhere left to hold on by
function Boat.clasp(from: Vector3): boolean
	local l = Boat.cf:PointToObjectSpace(from)
	for i = 1, 2 do
		if not Boat.grips[i] then
			local seat = 1
			for s in Boat.seats do
				seat = s
			end
			grip(i, { side = if l.X < 0 then -1 else 1, z = clamp(l.Z, -4.6, 6.2), was = 2, t = 2, seat = seat })
			Noise.emit(Boat.cf.Position, 66, 0.5, nil, "hit")
			return true
		end
	end
	return false
end

local function gripping(dt: number)
	for i = 1, 2 do
		local g = Boat.grips[i]
		if g then
			g.t += dt
			if Boat.aboard() == 0 then
				grip(i, nil)
			elseif g.was == 1 and g.t > 1.6 then
				g.was, g.t = 2, 0
				show()
			elseif g.was == 2 and g.t > 9 then
				local name = robbed()
				grip(i, nil)
				Net.Tell:FireAllClients("boat", "took", name, Boat.cf * Vector3.new(g.side * 3, 1, g.z))
				if name then
					Recorder.note(nil, "boat", "something took " .. name)
					Save.soon()
				end
			end
		end
	end
	local deep = Boat.sea - Land.height(Boat.x, Boat.z)
	if Boat.calm or Boat.phase ~= "out" or Boat.aboard() == 0 or deep < 3 or Boat.lost > 0 then
		return
	end
	-- (the ones from the landing walk along the bottom, and they can't be told from the others. And there's nothing down there
	-- but sees a light go over)
	local lit = false
	for _, p in Boat.seats do
		lit = lit or p.light
	end
	restless -= dt * (1 + 0.5 * People.dark) * (if RIVER and lit then 1.5 else 1) * (if Boat.under_ > 0 then 3.4 else 1)
	if restless <= 0 then
		restless = rng:NextNumber(38, 70) * (if RIVER then 0.8 else 1)
		Boat.under_ = max(0, Boat.under_ - 1)
		local who: { number } = {}
		for i in Boat.seats do
			table.insert(who, i)
		end
		for i = 1, if #who > 1 then 2 else 1 do
			if not Boat.grips[i] and (i == 1 or rng:NextNumber() < 0.45) then
				local seat = who[rng:NextInteger(1, #who)]
				Boat.reach(i, seat, if rng:NextNumber() < 0.5 then -1 else 1)
			end
		end
	end
end

-- Out past the buoy ------------------------------------------------------------------------------------------------------------------------------

local function foggy(dt: number)
	if Boat.held then
		Boat.v, Boat.w = 0, 0
		return
	elseif Boat.lost > 0 then
		Boat.lost += dt
		if Boat.lost > 1.7 and Boat.z ~= Hull.OUT.z then
			-- wherever it was she was pointing, this is the way she's pointing now
			Boat.x, Boat.z, Boat.yaw, Boat.v, Boat.w = Hull.OUT.x, Hull.OUT.z, Hull.OUT.yaw, 0, 0
			Boat.sea = Sea.now()
			Boat.cf = Hull.ride(Boat.x, Boat.z, Boat.yaw, Boat.sea)
			for _, l in Boat.logs do
				l.till = 0
			end
			say("Jump", workspace:GetServerTimeNow())
			tell(true)
		elseif Boat.lost > 3.2 then
			Boat.lost, Boat.v, Boat.under = 0, Hull.EASY, true
			show()
			Net.Tell:FireAllClients("boat", "round", RIVER, Boat.why)
		end
	elseif Hull.fog(Boat.x, Boat.z) >= Hull.LOST and Boat.aboard() > 0 then
		Boat.lost = dt
		show()
		if Boat.onLost then
			local gone, why = Boat.onLost()
			Boat.held, Boat.why = gone, why
			if gone then
				return
			end
		end
		Recorder.note(nil, "boat", "lost in the fog")
	end
end

-- All of it ----------------------------------------------------------------------------------------------------------------------------------------

function Boat.start()
	flotsam = Instance.new("Folder")
	flotsam.Name = "Flotsam"
	flotsam.Parent = workspace
	raise()
	park(Hull.STOCKS)
	People.berth = Boat.berth
	Home.stow = Boat.dropped;
	(People.died :: BindableEvent).Event:Connect(function(player: Player)
		local p = People.all[player]
		if p then
			leave(p)
		end
	end)
end

-- She's gone off through the fog, with whoever's she is. There's nothing of her here till they bring her back (arrive)
function Boat.vanish()
	for _, p in Boat.seats do
		leave(p)
	end
	table.clear(Boat.hold)
	Boat.restored, Boat.phase, Boat.v, Boat.w, Boat.lost, Boat.held = false, "out", 0, 0, 0, false
	Boat.x, Boat.z, Boat.yaw, Boat.away = Hull.OUT.x, 1400, 0, true
	Boat.cf = Hull.ride(Boat.x, Boat.z, Boat.yaw, Boat.sea)
	park(Boat.cf)
	show()
end

function Boat.step(dt: number)
	clock += dt
	if Boat.away then
		return
	end
	-- anybody who's gone, one way or another
	for _, p in Boat.seats do
		if not p.alive or not p.player.Parent or not p.model.Parent or People.all[p.player] ~= p or p.model:GetAttribute("Towed") then
			leave(p)
		end
	end
	if Boat.phase == "stocks" then
		return
	elseif Boat.phase == "going" then
		sliding()
		return
	end
	if Boat.lost == 0 then
		sail(dt)
	end
	foggy(dt)
	drifting(dt)
	gripping(dt)
	strewn()
	tell()
	-- lying still, with nobody in her, she's something you can lean on
	local still = Boat.aboard() == 0 and Boat.v == 0 and Boat.w == 0
	parkedFor = if still then parkedFor + dt else 0
	if not still then
		park(nil)
	elseif parkedFor > 0.6 and (not lies or abs(lies.Y - Boat.cf.Y) > 0.12 or (lies.Position - Boat.cf.Position).Magnitude > 0.3) then
		park(Boat.cf)
	end
end

-- Written down, and read back -----------------------------------------------------------------------------------------------------------------------

function Boat.describe(): any
	local hold = {}
	for i, s in Boat.hold do
		hold[i] = (if s.tool then { "t", People.row(0, s.tool) } elseif s.kind == "wear" then { "w", s.name, two(s.wear or 1) } else { "s", s.name, s.count }) :: { any }
	end
	local fit = Boat.lent or Boat.fit
	return {
		fit = table.clone(fit), name = Boat.name, cracks = Boat.cracks, hold = hold,
		-- (from up the river: wherever they've left her there, she's at the foot of the slip at home)
		at = if RIVER then (if Hull.finished(fit) then { Hull.SLACK.x, two(Hull.SLACK.z), two(Hull.SLACK.yaw) } else nil) elseif Boat.phase == "stocks" then nil elseif Boat.phase == "going" then { Hull.SLIP, two(Hull.STOCKS.Z + Hull.DOWN), two(PI) } else { two(Boat.x), two(Boat.z), two(Boat.yaw) },
	}
end

function Boat.restore(saved: any)
	local x = Hull.tidy(saved)
	if not x then
		return
	end
	Boat.fit, Boat.name, Boat.cracks = x.fit, x.name, x.cracks
	table.clear(Boat.hold)
	for _, s in x.hold do
		if type(s) ~= "table" or #Boat.hold >= Hull.PLACES then
			continue
		end
		local kind, name = s[1], s[2]
		if kind == "t" and type(name) == "table" and type(name[2]) == "string" and Items.all[name[2]] and type(name[3]) == "number" then
			local t = People.unrow(name)
			table.insert(Boat.hold, { kind = "tool", name = t.name, count = 1, tool = t })
		elseif type(name) == "string" and type(s[3]) == "number" and Items.all[name] then
			if kind == "w" and Outfit.all[name] then
				table.insert(Boat.hold, { kind = "wear", name = name, count = 1, wear = clamp(s[3], 0, 1) })
			elseif kind == "s" and s[3] >= 1 then
				table.insert(Boat.hold, { kind = "some", name = name, count = s[3] // 1 })
			end
		end
	end
	Boat.lent = nil
	if RIVER then
		-- out of the fog, and into the river
		x.at = { Hull.OUT.x, Hull.OUT.z, Hull.OUT.yaw }
		if not Hull.finished(Boat.fit) then
			Boat.lent, Boat.fit = Boat.fit, Hull.whole()
		end
	end
	if x.at then
		Boat.phase, Boat.sea = "out", Sea.now()
		Boat.x, Boat.z, Boat.yaw, Boat.v, Boat.w = x.at[1], x.at[2], x.at[3], 0, 0
		Boat.cf = Hull.ride(Boat.x, Boat.z, Boat.yaw, Boat.sea)
		park(Boat.cf)
	else
		Boat.phase, Boat.cf = "stocks", Hull.STOCKS
		park(Boat.cf)
	end
	show()
	tell(true)
end

-- Somebody who was in her when they left is in her when they're back, if she's theirs
function Boat.arrive(player: Player, page: Save.Page)
	local p = People.all[player]
	if Home.owner() == player.UserId and not Boat.restored then
		-- (the first of them in brings her with them. After that she's wherever she's got to)
		local back = Boat.away
		Boat.restored, Boat.away = true, false
		Boat.restore(page.boat or (if back or RIVER then {} else nil))
		if Boat.came(player) == "home" and Boat.phase == "out" then
			Boat.x, Boat.z, Boat.yaw, Boat.v, Boat.under = Hull.OUT.x, Hull.OUT.z, Hull.OUT.yaw, Hull.EASY, true
			Boat.cf = Hull.ride(Boat.x, Boat.z, Boat.yaw, Boat.sea)
			park(nil)
			tell(true)
		end
	end
	if p and Boat.phase == "out" and (RIVER or Boat.came(player) == "home" or page.boat and page.boat.on and Home.owner() == player.UserId) then
		Boat.aboard_(p)
	end
end

-- Into her, wherever they were
function Boat.aboard_(p: People.Person): boolean
	p.pos = Boat.cf.Position
	return Boat.board(p)
end

-- Up the river there's nowhere to come round but in the boat. If there's nobody else about, she's slipped her rope: you're out
-- in the middle of it, where nothing that's on the landing can get at you
function Boat.wakes(p: People.Person)
	if not RIVER or Boat.phase ~= "out" then
		return
	end
	local alone = true
	for _, q in People.list do
		alone = alone and (q == p or not q.alive or q.down)
	end
	if alone and Boat.aboard() == 0 then
		for _, w in Brain.all do
			if not w.dead and ((w.pos - Boat.cf.Position) * FLAT).Magnitude < 90 then
				local at = Landing.upriver(clamp(Boat.z, -60, 1040), 0)
				Boat.x, Boat.z, Boat.v, Boat.w = at.X, at.Z, 0, 0
				Boat.cf = Hull.ride(Boat.x, Boat.z, Boat.yaw, Boat.sea)
				say("Jump", workspace:GetServerTimeNow())
				break
			end
		end
	end
	if Boat.aboard_(p) then
		tell(true)
		Net.Tell:FireClient(p.player, "boat", "woke", alone)
	end
end

function Boat.fill(player: Player, page: Save.Page)
	local p = People.all[player]
	if Home.owner() == player.UserId then
		local was = page.boat
		local _, trying = Boat.came(player)
		page.boat = Boat.describe()
		if RIVER and trying then
			-- (it's only to see whether it works: she's wherever she was)
			page.boat.at, page.boat.on = if was then was.at else nil, if was then was.on else nil
		else
			page.boat.on = if not RIVER and p and p.alive and p.aboard then true else nil
		end
	end
end

return Boat
