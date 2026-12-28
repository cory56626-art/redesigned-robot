--!strict
-- The ones you've left at home. They live there: round the rooms at a walk, a look out of a window, a sniff along the bottom
-- of a door, a sit down, and on. They keep out of doorways and from under your feet, and when you're in bed there's one
-- lying outside the bedroom door. If something's trying a way in, they're stood waiting on the other side of it; and if it
-- gets in, they go for it. While you're away nothing happens to them at all.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Dog = require(ReplicatedStorage.Shared.Dog)
local Nav = require(ReplicatedStorage.Shared.Nav)
local Net = require(ReplicatedStorage.Shared.Net)
local Brain = require(script.Parent.Brain)
local DogSense = require(script.Parent.DogSense)
local Footing = require(script.Parent.Footing)
local Lunge = require(script.Parent.Lunge)
local Openings = require(script.Parent.Openings)
local People = require(script.Parent.People)

export type Guard = {
	house: number, doing: string, till: number, -- what it's about, and till when
	spot: Vector3?, look: Vector3?, next: string, -- where it's off to; and what for
	been: { [number]: number }, rounds: number, -- when it was last in each room
	foe: number?, wendigo: number?, eyes: number, alarm: number?, beaten: boolean, bark: number, hide: number,
	doorAt: number, pass: number?, -- when it'll next bother with a door that's shut; and the one it's bothering with
	no: number, held: number, -- how many times running it's not been able to get where it was going
	rest: boolean, wait: Way?, -- it's the other one's turn; and which way in it's stood at, if something's at one
}
type Way = { pos: Vector3, cell: number, stand: Vector3? }
type Post = {
	house: number, at: CFrame, ways: { Way }, quiet: number, told: string, turn: number, turnAt: number, waited: number,
	alert: Way?, alertTill: number, close: boolean,
}
-- What Dogs does for these. (It knows about this, so this can't know about it)
export type Kit = {
	spare: (player: Player) -> { any }, -- the ones that are at home, as they're saved
	out: (player: Player, uid: string) -> any?, -- the dog itself, if it's up and about
	bring: (player: Player, rec: any, at: Vector3, guard: Guard) -> any,
	away: (player: Player, d: any) -> (),
	clear: (player: Player) -> (), -- all of them, away
	go: (d: any, at: Vector3, speed: number, mood: string, every: number) -> (),
	pause: (d: any, mood: string, look: Vector3?) -> (),
	engage: (d: any, foe: Brain.Infected) -> (),
	say: (d: any, what: string, level: number, carry: number?) -> (),
	makeWay: (d: any) -> boolean,
	wound: (d: any, dt: number, calm: boolean) -> (),
	quit: (d: any) -> (), -- nothing's after it any more
	taken: (d: any) -> { Vector3 }, -- where everybody else is, or is going to be
}

local HouseDogs = { posts = {} :: { [Player]: Post }, kit = nil :: Kit? }

local FLAT, UP = Vector3.new(1, 0, 1), Vector3.yAxis
local NEAR, AWAY = 115, 135 -- how close you've got to be to home for them to be up and about
local rng = Random.new()

local function flat(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

function HouseDogs.new(house: number): Guard
	return {
		house = house, doing = "idle", till = 0, spot = nil, look = nil, next = "sit", been = {}, rounds = rng:NextInteger(0, 2),
		foe = nil, wendigo = nil, eyes = 0, alarm = nil, beaten = false, bark = -1, hide = 0, doorAt = -99, pass = nil, no = 0, held = 0, rest = false, wait = nil,
	}
end

-- Everywhere in a room that a dog can stand without being in a doorway
local places: { [number]: { Vector3 } } = {}
local function room(cell: number): { Vector3 }
	local list = places[cell]
	if list then
		return list
	end
	list = {}
	local wide: { Vector3 } = {} -- and well clear of one: they pull up a bit short of where they're going
	for _, h in Nav.houses do
		local r = if h.id == cell // 100 then h.plan.rooms[cell % 100] else nil
		if r then
			local nx, nz = math.max(1, math.floor((r.x1 - r.x0 - 2.4) / 1.3)), math.max(1, math.floor((r.z1 - r.z0 - 2.4) / 1.3))
			for i = 0, nx do
				for k = 0, nz do
					local at = h.cf * Vector3.new(r.x0 + 1.2 + (r.x1 - r.x0 - 2.4) * i / nx, 0, r.z0 + 1.2 + (r.z1 - r.z0 - 2.4) * k / nz)
					at = Vector3.new(at.X, Footing.height(at + UP * 0.5), at.Z)
					if DogSense.fits(at, cell) and not DogSense.doorway(at, cell) then
						table.insert(list, at)
						if not DogSense.doorway(at, cell, 0.9) then
							table.insert(wide, at)
						end
					end
				end
			end
			break
		end
	end
	if #wide >= 4 then
		list = wide
	end
	places[cell] = list
	return list
end

local function rooms(house: number): { number }
	local out = {}
	for _, h in Nav.houses do
		if h.id == house then
			for n in h.plan.rooms do
				if #room(house * 100 + n) > 0 then
					table.insert(out, house * 100 + n)
				end
			end
		end
	end
	return out
end

-- Fits the full length of a mastiff, without crowding the bed, the walls or the furniture
local function rug(id: number, bed: CFrame): CFrame?
	for radius = 4, 12, 2 do
		for k = 0, 11 do
			local at = bed * CFrame.Angles(0, k * math.pi / 6, 0) * CFrame.new(0, 0, radius)
			local cell = Nav.cell(at.Position)
			if cell // 100 ~= id then
				continue
			end
			for turn = 0, 1 do
				local cf = at * CFrame.Angles(0, turn * math.pi / 2, 0)
				local fits = true
				for z = -2, 2 do
					local p = cf.Position + cf.LookVector * z
					if (Footing.confine(p, cell, 1.15) - p).Magnitude > 0.01 or (Footing.clear(p, Vector3.zero, cell, 1.35) - p).Magnitude > 0.01 then
						fits = false
						break
					end
				end
				if fits then
					return cf
				end
			end
		end
	end
	return nil
end

-- Out of everybody's way. score: less is better, nil is no good at all
local function best(list: { Vector3 }, taken: { Vector3 }, score: (at: Vector3) -> number?): Vector3?
	local found, least = nil :: Vector3?, math.huge
	for _, at in list do
		local s = score(at)
		if not s or s >= least then
			continue
		end
		for _, o in taken do
			if flat(o, at) < 2.7 and math.abs(o.Y - at.Y) < 5 then
				s = nil
				break
			end
		end
		if s then
			found, least = at, s
		end
	end
	return found
end

local function anywhere(cell: number, taken: { Vector3 }): Vector3?
	return best(room(cell), taken, function()
		return rng:NextNumber()
	end)
end

-- One of them turns up at home: in from another room, never out of thin air
local function hidden(p: People.Person, post: Post, waited: number): Vector3?
	local shut = if p.bed then p else nil
	local list = rooms(post.house)
	rng:Shuffle(list)
	local taken = {}
	for _, o in People.list do
		table.insert(taken, o.pos)
	end
	for _, cell in list do
		local at = best(room(cell), taken, function(at: Vector3): number?
			return if flat(at, p.pos) > 3 and not DogSense.watched(at, shut) then rng:NextNumber() else nil
		end)
		if at then
			return at
		end
	end
	if waited < 7 then
		return nil
	end
	-- there's only the one room, and they're in it. Behind them, then
	for _, cell in list do
		local at = best(room(cell), taken, function(at: Vector3): number?
			local d = at - p.eye
			return if waited > 25 or d.Unit:Dot(p.root.CFrame.LookVector) < 0.1 then -flat(at, p.pos) else nil
		end)
		if at then
			return at
		end
	end
	return nil
end

local function forget(player: Player)
	local kit, post = HouseDogs.kit :: Kit, HouseDogs.posts[player]
	if post then
		HouseDogs.posts[player] = nil
		Net.Tell:FireClient(player, "kennel")
	end
	kit.clear(player)
end

local function settle(p: People.Person, house: number, bed: CFrame): Post?
	local at = rug(house, bed)
	if not at then
		return nil
	end
	at = CFrame.new(Vector3.new(at.Position.X, Footing.height(at.Position + UP * 0.5), at.Position.Z)) * at.Rotation
	local ways = {} :: { Way }
	for _, s in Openings.all do
		if s.o.house == house and (s.way.a == 0 or s.way.b == 0) then
			local cell = if s.way.a == 0 then s.way.b else s.way.a
			-- far enough back from it that there's room for whoever's holding it shut
			local stand = best(room(cell), {}, function(q: Vector3): number?
				local d = flat(q, s.o.pos)
				return if d > 4.5 then math.abs(d - 7) else nil
			end)
			table.insert(ways, { pos = s.o.pos, cell = cell, stand = stand })
		end
	end
	return {
		house = house, at = at, ways = ways, quiet = 0, told = "", turn = 1, turnAt = 0, waited = 0,
		alert = nil, alertTill = 0, close = false,
	}
end

-- By the door of this room, on the outside of it if there's a place there. near: or somewhere about here in it
local doorsides: { [number]: Vector3 | false } = {}
function HouseDogs.byDoor(cell: number, near: Vector3): Vector3?
	local had = doorsides[cell]
	if had ~= nil then
		return had or nil
	end
	local least: number = 7.5
	local found: Vector3? = nil
	for pass = 1, 2 do
		for _, way in Nav.ways do
			if way.kind == "window" or way.a == 0 or way.b == 0 or (way.a ~= cell and way.b ~= cell) then
				continue
			end
			local side = if pass == 2 then cell elseif way.a == cell then way.b else way.a
			local at = best(room(side), {}, function(q: Vector3): number?
				local d = flat(q, way.pos)
				if d < least then
					return d
				end
				return nil
			end)
			if at then
				found, least = at, flat(at, way.pos)
			end
		end
		if found then
			break
		end
	end
	found = found or best(room(cell), {}, function(q: Vector3): number?
		return if flat(q, near) > 4.5 then flat(q, near) else nil
	end)
	doorsides[cell] = found or false
	return found
end

-- Twice a second, for each of you
function HouseDogs.tick(p: People.Person, clock: number)
	local kit = HouseDogs.kit :: Kit
	local player, house = p.player, p.cell // 100
	local post = HouseDogs.posts[player]
	local spare = kit.spare(player)
	if not p.alive then
		return
	elseif #spare == 0 then
		if post then
			forget(player)
		end
		return
	end
	local bed = People.beds[house]
	if bed and (not post or post.house ~= house) then
		if post then
			forget(player)
		end
		post = settle(p, house, bed) :: any
		if not post then
			return
		end
		HouseDogs.posts[player] = post
	end
	if not post then
		return
	end
	local told, names = "", {}
	for _, rec in spare do
		told ..= rec.uid .. " " .. rec.name .. " "
		table.insert(names, rec.name)
	end
	if post.told ~= told then
		post.told = told
		Net.Tell:FireClient(player, "kennel", post.at, table.concat(names, " and "), #names)
	end
	-- up and about, if you're near enough for it to matter
	local far = flat(p.pos, post.at.Position)
	local about = {}
	for _, rec in spare do
		local d = kit.out(player, rec.uid)
		if d and far > AWAY then
			kit.away(player, d)
		elseif d then
			table.insert(about, d)
		elseif far < NEAR then
			local at = hidden(p, post, post.waited)
			if at then
				post.waited = 0
				local g = HouseDogs.new(post.house)
				table.insert(about, kit.bring(player, rec, at, g))
			else
				post.waited += 0.5
			end
		end
	end
	-- two of them take it in turns
	if clock >= post.turnAt then
		post.turnAt = clock + rng:NextNumber(55, 80)
		post.turn = post.turn % math.max(1, #about) + 1
	end
	for i, d in about do
		d.guard.rest = #about > 1 and i ~= post.turn
	end
	if house ~= post.house then
		post.alert = nil
		return
	end
	local nearest, least = nil :: Way?, 12
	for _, foe in Brain.all do
		if foe.dead or foe.k.tame or foe.cell ~= 0 or foe.leave or foe.state == "still" or foe.state == "root" or flat(foe.pos, post.at.Position) > 90 then
			continue
		end
		for _, way in post.ways do
			local d = flat(foe.pos, way.pos)
			if d <= least then
				nearest, least = way, d
			end
		end
	end
	if nearest then
		post.alert, post.alertTill, post.close = nearest, clock + 5, least < 5.5
		-- a private warning, not a lure. It won't again till the porch has been clear a while
		if clock >= post.quiet then
			local who, d_ = nil :: any, math.huge
			for _, d in about do
				if flat(d.w.pos, nearest.pos) < d_ then
					who, d_ = d, flat(d.w.pos, nearest.pos)
				end
			end
			if who then
				who.guard.bark = clock + 1.5
				Net.Tell:FireClient(player, "kennelBark", who.w.id)
			end
		end
		post.quiet = clock + 12
	elseif clock > post.alertTill then
		post.alert = nil
	end
end

function HouseDogs.leave(player: Player)
	HouseDogs.posts[player] = nil
end

-- Something that's got in
local function intruder(d: any): Brain.Infected?
	local g: Guard, w = d.guard, d.w
	local found, near = nil :: Brain.Infected?, math.huge
	for _, foe in Brain.all do
		if foe.dead or foe.k.tame or foe.cell // 100 ~= g.house or foe.kind == "wendigo" or foe.state == "still" or foe.state == "root" then
			continue
		end
		local far = flat(foe.pos, w.pos) + (if foe.cell == w.cell then 0 else 8)
		if foe.kind == "lodger" and (foe.cell ~= w.cell or far > 16 or not Brain.clear(w.pos + UP * 1.6, foe.pos + UP * 2)) then
			continue -- it's lived here longer than the dog has. It's got to be caught at it
		elseif far < near then
			found, near = foe, far
		end
	end
	return found
end

-- Off to somewhere in the house. False if there's no way there that a dog would take: it doesn't go outside for it, and it
-- doesn't get under anything you've nailed up or are leaning on, unless it's got to
local function walk(d: any, to: Vector3, speed: number, mood: string, every: number, must: boolean, clock: number): boolean
	local kit, g, w = HouseDogs.kit :: Kit, d.guard :: Guard, d.w :: Brain.Infected
	kit.go(d, to, speed, mood, every)
	for i = w.leg, #w.legs do
		local way = w.legs[i].way
		if way then
			local s = Openings.by[way.id]
			local out = way.a == 0 or way.b == 0 or way.kind == "window"
			local refuse = out
			if s and not out and not must and Openings.shut(s) and g.pass ~= way.id then
				if next(s.boards) or next(s.brace) or clock < g.doorAt then
					refuse = true
				else
					g.pass, g.doorAt = way.id, clock + 35 -- this one's all right; and then not for a while, or it'd be doors all night
				end
			end
			if refuse then
				w.target, w.legs, w.leg = nil, {}, 1
				return false
			end
		end
	end
	return true
end

-- As far from it as it can get, and flat to the floor
local function hide(d: any, from: Vector3, clock: number)
	local kit, g, w = HouseDogs.kit :: Kit, d.guard :: Guard, d.w :: Brain.Infected
	if clock >= g.hide then
		g.hide, g.spot = clock + 4, nil
		local most = flat(w.pos, from) + 3
		for _, cell in rooms(g.house) do
			local at = best(room(cell), kit.taken(d), function(q: Vector3): number?
				return -flat(q, from) + 0.35 * flat(q, w.pos)
			end)
			if at and flat(at, from) > most then
				g.spot, most = at, flat(at, from)
			end
		end
	end
	if g.spot and flat(g.spot, w.pos) > 1 and walk(d, g.spot, d.stats.runSpeed * 0.8, "cower", 0.6, true, clock) then
		return
	end
	kit.pause(d, "cower", from + UP * 2)
end

local function fight(d: any, foe: Brain.Infected, clock: number)
	local kit, g, w = HouseDogs.kit :: Kit, d.guard :: Guard, d.w :: Brain.Infected
	if g.alarm ~= foe.id then
		g.alarm = foe.id
		if clock >= d.nextBark then
			d.nextBark, d.noticedUntil = clock + 2.1, math.max(d.noticedUntil, clock + 14)
			kit.say(d, "Alert", 60, 0.5)
		end
	end
	local far = flat(foe.pos, w.pos)
	local big = foe.kind == "doorman" or foe.kind == "stander"
	if foe.cell == w.cell then
		if big and clock < (d.lungeAt or 0) and not Lunge.on[w.id] then
			-- not that one, not from the front, not till it's got its breath
			if far < 7 then
				if clock >= g.hide then
					g.hide = clock + 1
					g.spot = best(room(w.cell), kit.taken(d), function(q: Vector3): number?
						return math.abs(flat(q, foe.pos) - 9) + 0.2 * flat(q, w.pos)
					end)
				end
				if g.spot and flat(g.spot, w.pos) > 1 then
					kit.go(d, g.spot, d.stats.runSpeed, "hunt", 0.4)
					return
				end
			end
			kit.pause(d, "loom", foe.pos + UP * 3)
			return
		end
		kit.engage(d, foe)
	elseif not walk(d, foe.pos, d.stats.runSpeed, "hunt", 0.3, true, clock) then
		-- can't get at it from here
		kit.pause(d, "loom", foe.pos + UP * 2)
	end
end

local WALK = 0.62 -- of how fast it usually walks

-- What next? Somewhere it hasn't been for longest, and something to do when it gets there. here: no further than this room
local function choose(d: any, post: Post, clock: number, here: boolean)
	local kit, g, w = HouseDogs.kit :: Kit, d.guard :: Guard, d.w :: Brain.Infected
	local taken = kit.taken(d)
	g.rounds += 1
	g.look, g.pass = nil, nil
	if not here and (g.rest or g.rounds % 5 == 0) then
		local own = post.at.Position
		local at = best({ own }, taken, function()
			return 0
		end) or best(room(Nav.near(own)), taken, function(q: Vector3): number?
			return flat(q, own)
		end)
		if at and flat(at, w.pos) < 1.2 then
			g.doing, g.till = "sleep", clock + rng:NextNumber(16, 30)
			return
		elseif at then
			g.doing, g.spot, g.next, g.till = "go", at, "sleep", clock + 20
			return
		end
	end
	local list, cell, longest = rooms(g.house), w.cell, -1
	for _, c in if here then {} else list do
		local since = clock - (g.been[c] or -60) + rng:NextNumber(0, 25) - (if c == w.cell and #list > 1 then 30 else 0)
		if since > longest then
			cell, longest = c, since
		end
	end
	g.been[cell] = clock
	-- the windows and the doors out of it
	local looks: { Way } = {}
	for _, way in post.ways do
		if way.cell == cell then
			table.insert(looks, way)
		end
	end
	local way = if #looks > 0 and rng:NextNumber() < 0.7 then looks[rng:NextInteger(1, #looks)] else nil
	local at = if way then best(room(cell), taken, function(q: Vector3): number?
		local m = flat(q, (way :: Way).pos)
		return if m < 6.5 then m else nil
	end) else nil
	if at and way then
		g.next, g.look = if rng:NextNumber() < 0.5 then "listen" else "scent", way.pos
	else
		at = anywhere(cell, taken)
		g.next = if rng:NextNumber() < 0.45 then "sit" else "scent"
	end
	if not at then
		g.doing, g.till = "sit", clock + 3
		return
	end
	g.doing, g.spot, g.till = "go", at, clock + 6 + flat(at, w.pos) / 2.5
end

local LAST: { [string]: { number } } = { listen = { 3.5, 7 }, scent = { 2.5, 4.5 }, sit = { 6, 13 }, sleep = { 16, 30 }, wait = { 3, 5 } }
local MOOD = { listen = "curious", scent = "creep", sit = Dog.SIT, sleep = Dog.SLEEP, wait = Dog.SIT }

function HouseDogs.mind(d: any, dt: number, clock: number)
	local kit, g, w = HouseDogs.kit :: Kit, d.guard :: Guard, d.w :: Brain.Infected
	w.squeeze, w.soft = true, true
	if w.passing then
		return
	end
	local owner = d.owner and People.all[d.owner]
	local post = d.owner and HouseDogs.posts[d.owner]
	if clock >= g.eyes then
		g.eyes = clock + 0.25
		local foe = intruder(d)
		g.foe = if foe then foe.id else nil
		g.wendigo = nil
		for _, o in Brain.all do
			if o.kind == "wendigo" and not o.dead and flat(o.pos, w.pos) < 45 then
				g.wendigo = o.id
			end
		end
	end
	local fit = d.hp >= d.maxHp * (if g.beaten then 0.5 else 0.36)
	g.beaten = not fit
	local foe = if g.foe then Brain.all[g.foe] else nil
	local worse = if g.wendigo then Brain.all[g.wendigo] else nil
	if Lunge.on[w.id] then
		if foe and not worse and fit then
			return
		end
		Lunge.drop(w)
	end
	if worse or (foe and not foe.dead) then
		g.doing, d.yieldTo = "idle", nil
		if worse or not fit then
			if d.noticedUntil > clock then
				kit.quit(d)
			end
			hide(d, ((worse or foe) :: Brain.Infected).pos, clock)
		else
			fight(d, foe :: Brain.Infected, clock)
		end
		return
	end
	g.alarm, g.hide = nil, 0
	if clock - math.max(d.petAt, d.fedAt) < 3 then
		kit.pause(d, "clutch", if owner then owner.eye else nil)
		return
	elseif kit.makeWay(d) then
		if g.doing ~= "go" and g.doing ~= "idle" then
			g.doing, g.till = "idle", clock + 0.5
		end
		return
	end
	if g.bark > clock then
		kit.pause(d, "rear", if post and post.alert then post.alert.pos + UP * 1.5 else nil)
		g.doing, g.till = "idle", clock
		return
	end
	if not post then
		kit.pause(d, Dog.SIT, nil)
		return
	end

	-- something's at one of the ways in. It's there, on this side of it
	local alert = post.alert
	if alert and alert.stand then
		if g.wait ~= alert then
			g.wait, g.spot = alert, best(room(alert.cell), kit.taken(d), function(q: Vector3): number?
				local m = flat(q, alert.pos)
				return if m > 4.5 then math.abs(m - 7) else nil
			end)
		end
		g.doing, g.till = "idle", clock
		if g.spot and flat(g.spot, w.pos) > 1 and walk(d, g.spot, d.stats.walkSpeed, "stalk", 0.8, false, clock) then
			return
		end
		kit.pause(d, if post.close then "loom" else "curious", alert.pos + UP * 1.5)
		return
	end
	g.wait = nil

	-- somebody's in bed
	local asleep = nil :: People.Person?
	for _, p in People.list do
		if p.alive and p.bed and Nav.near(p.pos) // 100 == g.house then
			asleep = p
			break
		end
	end
	if asleep and asleep.bed then
		if not g.rest and g.next ~= "door" then
			local bed = asleep.bed.part.Position
			local at = HouseDogs.byDoor(Nav.near(bed), bed)
			g.next, g.spot, g.doing, g.till, g.doorAt, g.pass = "door", at or w.pos, "go", clock + 25, -99, nil
		elseif g.rest and g.doing ~= "sleep" and g.doing ~= "go" then
			g.till = 0
		end
	elseif g.next == "door" then
		g.next, g.doing, g.till = "sit", "idle", 0
	end

	if g.doing == "go" and g.spot then
		local far = flat(g.spot, w.pos)
		g.held = if w.real.Magnitude < 0.6 then g.held + dt else 0
		local held = g.held > 1.4 -- somebody's stood in the only way through, and it isn't going to lean on them till they move
		if far < 0.9 then
			w.target, w.legs, w.leg = nil, {}, 1
			local range = LAST[g.next] or LAST.sit
			g.doing, g.till, g.no = g.next, clock + rng:NextNumber(range[1], range[2]), 0
		elseif held or clock > g.till or not walk(d, g.spot, d.stats.walkSpeed * WALK, "stalk", 2.5, false, clock) then
			g.no += 1
			g.held = 0
			if g.next == "door" then
				g.doing, g.till = "door", clock -- as near as it can get
			elseif g.no <= (if held then 2 else 4) then
				choose(d, post, clock, held or g.no == 4)
			else
				g.doing, g.till, g.no = "wait", clock + rng:NextNumber(3, 5), 0
				kit.pause(d, Dog.SIT, nil)
			end
		end
		return
	end
	if g.doing == "door" then
		-- on the mat outside the bedroom: head up for a bit, and then not
		if asleep then
			kit.pause(d, if clock > g.till + 6 then Dog.SLEEP else Dog.SIT, nil)
			kit.wound(d, dt, true)
			return
		end
		g.doing = "idle"
	end
	if g.doing == "idle" or clock >= g.till then
		if clock >= g.till then
			choose(d, post, clock, false)
		end
		if g.doing == "idle" then
			kit.pause(d, Dog.SIT, nil)
		end
		return
	end
	local look = g.look
	if not look and owner and owner.alive and owner.cell == w.cell and g.doing ~= "sleep" then
		look = owner.eye
	end
	kit.pause(d, MOOD[g.doing] or Dog.SIT, look)
	kit.wound(d, dt, true)
end

return HouseDogs
