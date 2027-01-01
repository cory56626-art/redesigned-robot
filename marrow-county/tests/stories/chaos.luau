-- somebody poking at everything there is, in no sort of order: beds, stoves, fires, doors, dogs, benches and guns, at the wrong
-- moment and with the wrong thing said about it, while a friend goes down, dies, walks out and comes back. Nothing on the
-- server's to go wrong for it, and nothing's to be left in a state it couldn't have got into. SEED; ACTS: how many; TRACE=1
local process = require("@lune/process")
return function(P)
	local e, V = P.e, P.V
	local People, Brain, Director, Home, Save, Packs, World, Openings = P.server("People"), P.server("Brain"), P.server("Director"), P.server("Home"), P.server("Save"), P.server("Packs"), P.server("World"), P.server("Openings")
	local Dogs, Campfires, Recorder, Sleep = P.server("Dogs"), P.server("Campfires"), P.server("FlightRecorder"), P.server("Sleep")
	local Shared = e.game:GetService("ReplicatedStorage").Shared
	local function shared(n) return e:require(Shared[n], "server") end
	local Items, Outfit, Net, Craft, Fittings, Kinds, Guns = shared("Items"), shared("Outfit"), shared("Net"), shared("Craft"), shared("Fittings"), shared("Toss"), shared("Guns")
	local Collection = e.game:GetService("CollectionService")
	local SEED, ACTS = tonumber(process.env.SEED) or 1, tonumber(process.env.ACTS) or 600
	local s = SEED * 6131 + 29
	local function rnd() s = (s * 48271) % 2147483647 return s / 2147483647 end
	local function int(a, b) return a + math.floor(rnd() * (b - a + 1)) % (b - a + 1) end
	local function pick(t) return t[int(1, #t)] end
	local bad, did, seen = 0, {}, {}
	local function wrong(what)
		if seen[what] then return end
		seen[what] = true
		bad += 1
		if bad > 15 then return end
		P.say("WRONG:", what)
		for i = math.max(1, #did - 5), #did do print("         " .. did[i]) end
	end
	-- whatever the server would have written down as having gone wrong
	local function fault(x) wrong("the server: " .. string.sub(tostring(x), 1, 500)) end
	Recorder.fault, Brain.fault = fault, fault
	-- (and what came of it all: what the server wrote down as having been done)
	local came, note = {}, Recorder.note
	Recorder.note = function(who, what, more) came[what] = (came[what] or 0) + 1 return note(who, what, more) end

	Director.calm = true
	local UP = process.env.COUNTY == "ellery" -- (up the river, where there's no keeping a house)
	if not UP then
		Director.strike(1, 500, World.houses[1].Position)
		Director.houses[1].state = "open"
		Director.seal(1)
	end
	P.run(0.5)
	e.toMate = function() end
	local function arrive()
		e:join2("Friend") P.run(0.2) e:say2(Net.Report, "ready")
		for _ = 1, 40 do P.run(0.3) if People.all[e.mate] then return end end
		wrong("your friend never came in")
	end
	arrive()

	local mate = false
	local function me() return People.all[if mate then e.mate else e.player] end
	local uses, all = {}, {}
	local function gather()
		uses, all = {}, {}
		for _, x in Collection:GetTagged("Use") do
			if x:IsA("BasePart") and x.Parent and pcall(function() return x.Position end) then -- (which can't be read until it's been set)
				local u = x:GetAttribute("Use") or "none"
				uses[u] = uses[u] or {}
				table.insert(uses[u], x) table.insert(all, x)
			end
		end
	end
	gather()
	for _, x in uses.stove or {} do x:SetAttribute("Gas", 12) end
	local beds = {}
	for _, x in e.workspace:GetDescendants() do if x:IsA("BasePart") and x:GetAttribute("Bed") and pcall(function() return x.Position end) then table.insert(beds, x) end end
	local things = {}
	for name in Items.all do table.insert(things, name) end
	table.sort(things)
	local jobs = {}
	for _, f in Fittings.all do table.insert(jobs, f.id) end

	-- what they're standing at, and what there is to be said about it
	local at = { part = nil, way = nil }
	local function stand(x, y, z)
		local p = me()
		if p then
			if process.env.TRACE then P.say(string.format("(%s, %.0f off to %.0f,%.0f)", p.player.Name, (p.root.Position - V.new(x, y, z)).Magnitude, x, z)) end
			if p.player == e.player and (p.root.Position - V.new(x, y, z)).Magnitude > 60 then P.jumped = e.now end
			p.root.CFrame = P.CF.new(x, y, z)
		end
	end
	local function go()
		local p = me()
		if not p then return end
		local r = rnd()
		at = { part = nil, way = nil }
		if r < 0.24 and #beds > 0 then
			at.part = pick(beds)
			if rnd() < 0.7 then for _, b in beds do if UP or (b.Position - World.houses[1].Position).Magnitude < 60 then at.part = b break end end end
		elseif r < 0.7 then
			local kinds = {}
			for k in uses do table.insert(kinds, k) end
			table.sort(kinds)
			at.part = pick(uses[if rnd() < 0.25 then pick({ "stove", "bench" }) else pick(kinds)])
		elseif r < 0.95 then
			at.way = pick(Openings.all)
		end
		if at.part and at.part.Parent then stand(at.part.Position.X + 2, at.part.Position.Y + 1.5, at.part.Position.Z + 1)
		elseif at.way then local o = at.way.o local q = o.pos + o.normal * (if rnd() < 0.5 then 3 else -3) stand(q.X, o.cf.Y + 2.95, q.Z)
		else local o = People.all[if mate then e.player else e.mate] if o then stand(o.pos.X + 2, o.root.Position.Y, o.pos.Z) end end
		-- and enough on them to do something with it
		for _ = 1, 5 do
			local n = pick(things)
			local it = Items.all[n]
			if (it.kind == "supply" or it.kind == "plank") and p.counts[n] ~= nil then p.counts[n] = int(0, math.max(1, math.min(12, Items.limit(n, p.counts)))) end
		end
		if rnd() < 0.4 then
			local i, n = int(1, 9), pick(things)
			local x = Items.all[n]
			if x.kind == "tool" and n ~= "fists" and Outfit.open(p.outfit, i) and Outfit.fits(p.outfit, i, n) then
				p.slots[i] = People.tool(n, int(2, 100) / 100, if x.gun then int(0, x.gun.holds) else nil)
				if rnd() < 0.6 then p.hand = i end
			end
		end
		People.sendBag(p)
		P.run(0.05)
	end
		local JUNK = { 0, -1, 0.5, 1e18, -1e18, 0 / 0, 1 / 0, "", "nails", "nil", true, false, {}, { 1, 2, 3 }, V.new(0, 0, 0), V.new(0 / 0, 1, 2), V.new(1e9, 1e9, 1e9), P.CF.new() }
	local function junk() local k = int(0, #JUNK) if k == 0 then return nil end return JUNK[k] end
	local function part(kind) if at.part and rnd() < 0.8 then return at.part end return if uses[kind] then pick(uses[kind]) else pick(all) end
	local function way() return if at.way and rnd() < 0.9 then at.way.o.id else pick(Openings.all).o.id end
	local function look() return V.new(rnd() * 2 - 1, rnd() - 0.5, rnd() * 2 - 1) end
	local function beast()
		local out = {}
		for id in Brain.all do table.insert(out, id) end
		table.sort(out)
		return if #out > 0 then pick(out) else 1
	end
	local function dog() local out = {} for id in Dogs.all or {} do table.insert(out, id) end table.sort(out) return if #out > 0 then pick(out) else beast() end
	local WHERE = { "head", "chest", "belly", "armL", "armR", "legL", "legR" }
	local ticket = 0
	local held = {} -- (what they've started on, so that it can be let go of, or finished late, or never)
	local DO = {
		me = function() return rnd() < 0.5, rnd() < 0.5, rnd() < 0.5 end,
		equip = function() return int(0, 9) end,
		door = function() return way(), pick({ 0, 1, 0.5 }), int(0, 3), rnd() end,
		search = function() return part("search") end, take = function() return part("take") end, loot = function() return part("loot") end,
		chest = function() return end, put = function() return pick(things), 1 end, fetch = function() return pick(things), 1 end,
		bed = function() return if at.part and at.part:GetAttribute("Bed") then at.part elseif #beds > 0 then pick(beds) else nil end,
		settle = function() return rnd() < 0.8 end, rise = function() return end,
		drop = function() return end,
		dress = function() return 1, me().bagRevision end, doff = function() return pick({ "head", "body", "legs", "feet", "hands", "back", "face" }), rnd() < 0.5 end,
		shift = function() return int(1, 9), int(1, 9), me().bagRevision end,
		habit = function() return pick({ "fight", "hands", "woods", "care", "quiet" }), int(1, 3), pick({ "a", "b" }) end, was = function() return pick({ "nurse", "logger", "none" }) end,
		patch = function() return pick({ "head", "body", "legs", "feet" }) end, mend = function() return pick({ "rags", "press", "medbox", "tape", "splint", "vinegar", "cooked", "food", "water" }) end,
		work = function() local j = Craft.jobs(me().slots[me().hand], me().counts, 1) return part("bench"), me().hand, if #j > 0 then pick(j).id else "tape", int(1, 3) end,
		workshop = function()
			if held.ticket and rnd() < 0.6 then return pick({ "stop", "finish", "finish" }), held.ticket end
			ticket += 1 held.ticket = ticket
			return pick({ "fit", "make" }), ticket, part("bench"), pick(jobs)
		end,
		service = function() ticket += 1 held.ticket = ticket local j = Craft.jobs(me().slots[me().hand], me().counts, 1) return ticket, part("bench"), me().hand, if #j > 0 then pick(j).id else "clean", me().bagRevision end,
		tape = function() return end,
		fire = function() return part("campfire"), pick({ "feed", "out", "x" }) end,
		stove = function() return part(pick({ "stove", "campfire" })), rnd() < 0.7, rnd() < 0.4 end, cook = function() return part("stove") end,
		butcher = function() return part("butcher") end, salvage = function() return part("salvage") end, gather = function() return part("gather") end,
		hangLine = way, hand = function() local ids = {} for _, j in Craft.HAND do table.insert(ids, j.id) end return pick(ids) end,
		bow = function() return me().eye, look(), rnd(), beast(), pick(WHERE), me().pos + look() * 20, pick({ "arrows", "blunts" }) end,
		dogOffer = dog, dogAside = function() return me().pos + look() end, dogPet = dog, dogHeal = dog, dogName = function() return dog(), "Rex" end,
		dogChange = function() return dog(), pick({ "swap", "release" }) end, dogOrder = function() return pick({ "stay", "come", "fetch", "guard", "attack", "home" }), me().pos + look() * 10 end,
		drink = function() return if rnd() < 0.8 then part("drink") else me().pos, rnd() < 0.5 end,
		board = way, blow = function() return way(), int(1, 5), rnd() * 1.3 end, unhold = function() return way(), int(1, 5) end, pry = way, brace = function() return way(), rnd() end,
		shoot = function() return look(), {}, {}, {}, rnd() < 0.3 end, snap = function() return rnd() < 0.3 end, rack = function() return rnd() < 0.3 end, tip = function() return rnd() < 0.3 end,
		feed = function() return rnd() < 0.3, pick({ "shell12", "slug12", "round38" }) end, loose = function() return me().eye, look(), beast(), pick(WHERE), me().pos end,
		hit = function() return beast(), pick(WHERE), rnd() * 1.2, look(), pick({ 1, 2, false }) end, shove = function() return { beast(), beast() }, look(), rnd() end,
		guard = function() return rnd() < 0.6 end, turn = function() return { beast() }, look() end, neck = beast, finish = function() return beast(), rnd() < 0.5 end,
		boot = function() return me().pos end, stomp = function() return beast(), pick(WHERE), rnd(), look() end,
		strike = function() local x = if at.part and rnd() < 0.6 then at.part else pick(all) return x, me().pos + look(), rnd() * 1.2, rnd() < 0.3 end,
		lift = function() return int(1, 4), pick({ "on", "on", "done", "off" }) end, yield = function() return end, seal = function() return end,
		ring = function() return part("ring") end, chime = function() return end, wrench = function() return rnd() end, flare = function() return if rnd() < 0.5 then look() else nil end,
		toss = function() local out = {} for k in Kinds.by do table.insert(out, k) end table.sort(out) return pick(out), look() end,
		pull = function() return part("pull") end, fall = function() return rnd() * 40 end,
	}
	-- SAWYER=1: on and off a path the whole time (shared/Paths), and everything there is to do on it, true or not
	if process.env.SAWYER then
		local Ways, Rules = P.server("Paths"), shared("Paths")
		Ways.may = function() return true end
		local nodes = {}
		for _, n in Rules.by.sawyer.nodes do table.insert(nodes, n.id) end
		local function met() local out = {} for _ = 1, int(0, 4) do table.insert(out, pick({ { beast(), pick(WHERE) }, { beast(), 7 }, { "x" }, 3 })) end return out end
		DO.path = function()
			local r, who = rnd(), me().player
			if r < 0.12 then Ways.turn(who, "sawyer", rnd() < 0.7) elseif r < 0.18 then Ways.given(who, pick({ "point", "all", "again", "ready" })) end
			local near = Brain.all[beast()]
			local way = if near and rnd() < 0.8 and (near.pos - me().pos).Magnitude > 1 then (near.pos + V.new(0, 3, 0) - me().eye).Unit else look()
			local what = pick({ "rip", "rip", "rip", "cross", "cross", "draw", "draw", "throw", "throw", "drop", "learn", "nothing" })
			if what == "rip" then return what, way, met(), pick({ false, pick(all) }), me().pos + look() * 30, rnd() * 60, rnd() * 9
			elseif what == "cross" then return what, way, met(), pick({ false, pick(all) }), me().pos + look() * 8, rnd() * 9
			elseif what == "throw" then return what, way, me().eye + way * rnd() * 90 end
			return what, pick(nodes)
		end
		DO.learn = function() return pick(nodes) end
	end
	local ORDER = {}
	for name in DO do table.insert(ORDER, name) end
	table.sort(ORDER)
	for _, n in { "stove", "cook", "bed", "settle", "chime", "board", "blow", "workshop", "workshop", "hand", "fire", "flare", "toss", "lift" } do table.insert(ORDER, n) end
	if DO.path then for _ = 1, 24 do table.insert(ORDER, "path") end end

	-- (what there is to do with whatever they're standing at)
	local FITS = {
		bench = { "work", "workshop", "workshop", "service" }, stove = { "stove", "stove", "cook" }, campfire = { "fire", "stove", "cook" }, search = { "search" }, take = { "take" },
		drink = { "drink" }, butcher = { "butcher" }, gather = { "gather" }, salvage = { "salvage" }, chest = { "chest", "put", "fetch" }, ring = { "ring" }, pull = { "pull" }, loot = { "loot" },
		dog = { "dogOffer", "dogPet", "dogHeal", "dogName", "dogOrder", "dogChange" },
	}
	local function fits()
		if at.way then return pick({ "door", "door", "board", "board", "board", "blow", "unhold", "pry", "brace", "hangLine" })
		elseif not at.part then return "lift"
		elseif at.part:GetAttribute("Bed") then return pick({ "bed", "bed", "settle", "rise" }) end
		local u = FITS[at.part:GetAttribute("Use") or ""]
		return if u then pick(u) else pick(ORDER)
	end

	local function fine(x) return type(x) == "number" and x == x and math.abs(x) < 1e6 end
	local function check()
		for player, p in People.all do
			local who = player.Name
			for _, k in { "hp", "food", "water", "cold", "wet", "bleed", "ankle", "arm", "deep" } do
				if not fine(p[k]) then wrong(`{who}'s {k} is {p[k]}`) elseif k ~= "hp" and k ~= "deep" and (p[k] < 0 or p[k] > 1.0001) then wrong(`{who}'s {k} is out of range: {string.format("%.1f", p[k])}`) end
			end
			if p.hp > 100.001 then wrong(`{who} has more than all their health: {p.hp}`) end
			for k, n in p.counts do
				if not fine(n) or n < 0 or n % 1 ~= 0 then wrong(`{who} has {n} of {k}`) end
				if not Items.all[k] then wrong(`{who} has some {k}, whatever that is`) end
			end
			for i, t in p.slots do
				local x = Items.all[t.name]
				if not x or x.kind ~= "tool" then wrong(`{who} has a {t.name} for a tool`) continue end
				if not Outfit.fits(p.outfit, i, t.name) then wrong(`{who} has a {t.name} in place {i}, which isn't there`) end
				if not fine(t.wear) or t.wear > 1.0001 then wrong(`{who}'s {t.name} is worn {t.wear}`) end
				if x.gun and t.load and Guns.sane(x.gun, t.load) ~= t.load then wrong(`{who}'s {t.name} has {t.load} in it, and it can't (see Guns.load)`) end
			end
			if not fine(p.pos.X) or not fine(p.pos.Y) then wrong(`{who} is nowhere`) end
			if p.bed and (not p.alive or p.down) then wrong(`{who} is in bed, and {if p.alive then "down" else "dead"}`) end
			if p.lifting and (not p.lifting.alive or not p.lifting.down or not p.alive) then wrong(`{who} is still pulling up somebody who isn't there to be`) end
		end
		for _, st in Openings.all do
			for k, b in st.boards do
				if b.by then
					local p = People.all[b.by]
					if b.nails == 0 and (not p or not p.alive or p.down) then wrong(`a plank held up by nobody`) end
				elseif b.nails == 0 then wrong("a plank with no nails in it, and nobody holding it") end
				if not b.part.Parent then wrong("a board that isn't there") end
			end
			for player in st.brace do
				local p = People.all[player]
				if not p or not p.alive or p.down then wrong("a door held shut by nobody") end
			end
		end
		for player, r in Campfires.owned do if not People.all[player] then wrong("a fire that belongs to nobody") end end
	end
	local function lit(gone) -- a burner left on by somebody who isn't at it
		for _, k in { "stove", "campfire" } do
			for _, x in uses[k] or {} do
				if x.Parent and x:GetAttribute("Cooking") then
					local by = false
					for _, p in People.all do if p.alive and not p.down and (p.pos - x.Position).Magnitude < 12 then by = true end end
					if not by then wrong("a burner left on by nobody: " .. gone) end
				end
			end
		end
	end

	local tally = {}
	local function act(name, ...)
		local args = table.pack(...)
		local said = {}
		for i = 1, args.n do said[i] = if typeof(args[i]) == "Instance" then args[i].Name elseif type(args[i]) == "table" then "{}" else tostring(args[i]) end
		table.insert(did, string.format("%6.1f %s%s(%s)", P.clock, if mate then "friend: " else "", name, table.concat(said, ", ")))
		if process.env.TRACE then P.say(did[#did]) end
		tally[name] = (tally[name] or 0) + 1
		if mate then e:say2(Net.Act, name, ...) else e:say(Net.Act, name, ...) end
	end
	-- What usually comes next, and how long after: a thing half done's where most of what goes wrong goes wrong
	local function follow(name, args)
		local who = me()
		local function on(wait, again, ...)
			-- (and now and then there's something else happens first)
			P.run(wait * (if rnd() < 0.2 then rnd() else 1)) check()
			if rnd() < 0.12 and me() == who and who.alive then
				table.insert(did, string.format("%6.1f ---- %s hurt, half way through", P.clock, who.player.Name))
				People.hurt(who, pick({ 5, 1e4 }), who.pos, "claw") P.run(0.1) check()
			end
			if me() ~= who or not who.alive then return false end
			act(again, ...)
			return true
		end
		if name == "stove" and args[2] == true then
			who.counts.meat, who.counts.ore, who.counts.wood = math.max(1, who.counts.meat), math.max(3, who.counts.ore), math.max(1, who.counts.wood)
			act("stove", args[1], true, args[3]) on(if args[3] then 6.3 else 4.9, "cook", args[1])
		elseif name == "board" then
			who.slots[1], who.hand, who.counts.nails, who.counts.plank = People.tool("hammer", 0.9), 1, 10, 3
			act("board", args[1]) P.run(0.1)
			local st = Openings.by[args[1]]
			for _ = 1, int(1, 5) do
				local k = nil
				if st then for n, b in st.boards do if b.by == who.player then k = n end end end
				if not on(0.5, "blow", args[1], k or 3, 1.2) then return end
			end
			if rnd() < 0.7 then act("unhold", args[1], 3) end
		elseif name == "bed" then
			if on(0.4, "settle", true) and rnd() < 0.6 then
				-- both of them, and it's dark
				local other = People.all[if mate then e.player else e.mate]
				if other and other.alive and not other.down and #beds > 1 then
					mate = not mate
					local b = pick(beds) stand(b.Position.X + 2, b.Position.Y + 1.5, b.Position.Z) P.run(0.1)
					act("bed", args[1]) P.run(0.3) act("settle", true)
					mate = not mate
				end
				P.run(pick({ 1, 6, 20 })) check()
				if rnd() < 0.7 and me() == who and who.alive then act("rise") end
			end
		elseif name == "workshop" and (args[1] == "fit" or args[1] == "make") then
			for _, f in Fittings.all do for _, c in f.fit.cost do who.counts[c.name] = math.max(who.counts[c.name] or 0, c.count) end for _, c in f.make.cost do who.counts[c.name] = math.max(who.counts[c.name] or 0, c.count) end end
			act("workshop", args[1], args[2], args[3], args[4]) on(pick({ 3, 6, 9 }), "workshop", "finish", args[2]) P.run(2)
		elseif name == "service" then on(pick({ 3, 6 }), "workshop", "finish", args[1]) P.run(2)
		elseif name == "lift" and args[2] == "on" then on(pick({ 3, 5 }), "lift", args[1], "done")
		elseif name == "neck" then on(pick({ 0.5, 1.5 }), "finish", args[1], true)
		elseif name == "flare" then on(0.6, "flare", look())
		elseif name == "drink" then on(0.2, "drink", args[1], true) end
	end
	for i = 1, ACTS do
		if i % 60 == 0 then
			-- some of it wants doing after dark
			if rnd() < 0.7 and Director.skip then Director.skip(int(60, 400)) end
		end
		mate = rnd() < 0.5 and People.all[e.mate] ~= nil
		local p = me()
		if p and p.alive then
			if rnd() < 0.3 or at.who ~= p then go() p = me() at.who = p end
			-- (kept going, or there'd be nothing left of them by the tenth thing)
			if p and p.alive and not p.down then
				p.hp = math.max(p.hp, 60)
				if rnd() < 0.1 then p.bleed, p.hp, p.ankle = rnd(), int(20, 60), rnd() end
			end
			if p and p.alive then
				local name = if rnd() < 0.6 then fits() else pick(ORDER)
				local ok, args = pcall(function() return table.pack(DO[name]()) end)
				if not ok then wrong("the monkey's own fault, " .. name .. ": " .. tostring(args)) args = { n = 0 } end
				if rnd() < 0.1 then args.n = math.max(args.n, 1) args[int(1, args.n)] = junk() end
				local before = me()
				act(name, table.unpack(args, 1, args.n))
				if rnd() < 0.6 then
					P.run(0.05)
					if me() == before and before.alive and not before.down then
						local fair, why = pcall(follow, name, args)
						if not fair then wrong("the monkey's own fault, after " .. name .. ": " .. tostring(why)) end
					end
				end
			end
		end
		P.run(pick({ 0.04, 0.04, 0.1, 0.1, 0.4, 0.4, 1.2, 5 }))
		check()
		if i % 25 == 0 then gather() end
		if i % 47 == 0 then
			Director.calm = rnd() < 0.7
			if rnd() < 0.12 and me() and next(P.server("Bellwethers").all) == nil then P.server("Bellwethers").put(me().pos + V.new(14, 0, 10), 3) end
			if rnd() < 0.4 and me() then Brain.spawn(pick({ "fresh", "resident", "resident", "crusted" }), "resident_logger", me().pos + V.new(8, 0, 6), V.zAxis, "wander") end
		end
		if i % 40 == 0 then
			local how = pick({ "down", "down", "dead", "leaves", "leaves", "leaves down", "leaves dead" })
			local f = People.all[e.mate]
			table.insert(did, string.format("%6.1f ---- friend: %s", P.clock, how))
			if process.env.TRACE then P.say(did[#did]) end
			if f and f.alive then
				if string.find(how, "down") then People.hurt(f, 1e4, f.pos, "claw") elseif string.find(how, "dead") then People.die(f, V.zero, "claw") end
			end
			P.run(0.1) check() lit("after " .. how)
			if string.find(how, "leaves") then
				e:leave2() P.run(0.3)
				if People.all[e.mate] then wrong("they've gone, and they're still here") end
				check() lit("after they left")
				P.run(pick({ 0.5, 3, 9 }))
				arrive()
			end
		elseif i % 97 == 0 then
			table.insert(did, string.format("%6.1f ---- died", P.clock))
			local p1 = People.all[e.player]
			if p1 and p1.alive then People.die(p1, V.zero, "claw") end
			P.run(0.1) check() lit("after dying")
			for _ = 1, 40 do local q = People.all[e.player] if q and q.alive then break end P.run(0.5) end
			local q = People.all[e.player]
			if not q or not q.alive then wrong("they never got up again") break end
		end
	end
	local t = {}
	for k, n in tally do table.insert(t, k .. " " .. n) end
	table.sort(t)
	P.say(ACTS, "things done:", table.concat(t, ", "))
	t = {}
	for k, n in came do table.insert(t, k .. " " .. n) end
	table.sort(t)
	P.say("and what came of them:", table.concat(t, ", "))
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
