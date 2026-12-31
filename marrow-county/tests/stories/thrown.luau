-- the things you only throw once. PART=bottle: in the face, and on the road; PART=fire: who burns, where, and for how long;
-- PART=nails; PART=crackers: who comes, and when they stop; PART=make: by hand; PART=pick (TOUCH=1): choosing out of all of
-- them; PART=looks: pictures; PART=house: indoors
local process = require("@lune/process")
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local Body, Herd, Hands, Toss, Blaze, Flares, Touch = P.client("Body"), P.client("Herd"), P.client("Hands"), P.client("Toss"), P.client("Blaze"), P.client("Flares"), P.client("Touch")
	local People, Brain, Director, Served, Fires, Noise, Coroner = P.server("People"), P.server("Brain"), P.server("Director"), P.server("Toss"), P.server("Fires"), P.server("Noise"), P.server("Coroner")
	local me = People.all[e.player]
	local part = process.env.PART or "bottle"
	local FLAT = V.new(1, 0, 1)
	local bad, good = 0, 0
	local function want(ok, ...) if ok then good += 1 else bad += 1 P.say("WRONG:", ...) end end
	Director.calm = true
	local LOOKS = { fresh = "fresh_denim", resident = "resident_logger", crusted = "crusted_miller", doorman = "doorman", searcher = "searcher", dowser = "dowser_usher", stander = "stander", wendigo = "wendigo" }
	local ALL = { "bottle", "crackers", "firejar", "nailbomb", "emptytin", "echotin", "pebbles", "flare" }
	local loud = {}
	local emit = Noise.emit
	Noise.emit = function(at, level, c, who, kind) table.insert(loud, { t = P.clock, level = level, at = at, kind = kind, who = who }) return emit(at, level, c, who, kind) end
	local function clean() for _, w in Brain.all do Brain.remove(w) end P.run(0.1) end
	local function bag(t)
		for _, n in ALL do me.counts[n] = (t or {})[n] or 0 end
		me.slots, me.hand = { { name = "hammer", wear = 1 } }, 1
		People.sendBag(me) P.run(0.6)
	end
	local function ground(x, z) return V.new(x, P.Land.height(x, z), z) end
	local function put(x, z) P.put(x, z) me.hp, me.bleed, me.bornAt, me.graced = 100, 0, P.clock - 9, 0 Body.yaw, Body.pitch = 0, 0 P.run(0.5) end
	local function spawn(kind, at, state, face)
		local w = Brain.spawn(kind, LOOKS[kind], at, face or V.new(0, 0, 1), state or "wander")
		if state == "hunt" then w.prey, w.sure, w.seen = e.player, 1, 0 else w.home, w.burst, w.t = w.pos, 99, 0 end
		return w
	end
	-- looking there, and away it goes. at: where it ought to come down, or what it ought to meet
	local function throw(id, at)
		local eye = Body.cf.Position
		local d = at - eye
		local far = (d * FLAT).Magnitude
		local Flight = P.e:require(e.game:GetService("ReplicatedStorage").Shared.Flight, "server")
		Body.yaw = math.atan2(-d.X, -d.Z)
		-- (the pitch that gets it there)
		local best, off = 0, 1e9
		for i = -80, 60 do
			local p = i / 80
			local look = V.new(d.X / far * math.cos(p), math.sin(p), d.Z / far * math.cos(p))
			local v = Flight.away(look, V.zero)
			local t = far / (v * FLAT).Magnitude
			local y = v.Y * t - 0.5 * 52 * t * t
			if math.abs(y - d.Y) < off then best, off = p, math.abs(y - d.Y) end
		end
		Body.pitch = best
		P.run(0.15)
		if not Toss.mine then P.tap("F", 0.5) P.run(0.4) end
		want(Toss.mine and Toss.mine.id == id, "it isn't in your hand", id, Toss.mine and Toss.mine.id)
		table.clear(loud)
		P.tap("F")
		return P.clock
	end
	-- somewhere to look so it goes in the sea
	local function seaward()
		for i = 0, 23 do for _, p in { 0.1, 0.3, -0.05 } do
			local yaw = i * 0.2618
			local look = CF.Angles(0, yaw, 0) * CF.Angles(p, 0, 0)
			local path = Flares.flight(Body.cf.Position + look.LookVector * 0.8, e:require(e.game:GetService("ReplicatedStorage").Shared.Flight, "server").away(look.LookVector, V.zero))
			if path.arcs[2] and path.arcs[2].sinks and path.rest.Y < P.sea() - 0.5 then Body.yaw, Body.pitch = yaw, p return true end
		end end
		P.say("WRONG: there's no sea to be had")
	end
	local function workspace_() local n = {} for _, x in e.game:GetService("Workspace").Fx:GetChildren() do if x.Name == "Blaze" then table.insert(n, x) end end return n end
	local function most() local n, k = 0, "" for _, x in loud do if x.level > n and x.who == nil then n, k = x.level, x.kind end end return n, k end
	local function count(t) local n = 0 for _ in t do n += 1 end return n end
	if part == "bottle" then
		put(450, 262)
		for _, kind in { "fresh", "resident", "dowser", "searcher", "crusted", "doorman" } do
			clean() put(450, 262) bag({ bottle = 1 })
			local w = spawn(kind, ground(450, 262 - 14), "wander")
			w.k = table.clone(w.k) w.k.sight = 0 w.k.walk = 0.01
			P.run(0.2)
			local hp = w.hp
			throw("bottle", w.pos + V.new(0, 5, 0))
			local hit, stood, still_ = nil, w.pos, 0

			for i = 1, 70 do
				P.run(0.05)
				if not hit and w.hp < hp then hit = P.clock w.k.sight = 40 end
				if kind == "dowser" and i < 20 and i % 2 == 0 then for _, o in Served.all do P.say(string.format("  (it's at %.1f,%.1f,%.1f, %s; the bottle's at %.1f,%.1f,%.1f)", w.pos.X, w.pos.Y, w.pos.Z, tostring(w.state), o.was.X, o.was.Y, o.was.Z)) end end
				if hit and (w.state == "stagger" or w.state == "down") then still_ = P.clock - hit end
			end
			local n = most()
			P.say(string.format("%s: %s, %.0f off it of %.0f, out of it for %.1f s, now %s, %.0f dB", kind, hit and "hit" or "MISSED", hp - w.hp, hp, still_, w.state, n))
			want(hit and hp - w.hp > 3, kind, "nothing happened to it")
			want(kind == "doorman" or still_ > 1, kind, "it isn't put off by it", still_)
			want(count(Toss.all) == 0 and count(Served.all) == 0, "there's one left over")
			want(me.counts.bottle == 0, "you've still got it")
		end
		-- on the road: it breaks where it lands, and it's heard a good way off
		clean() put(450, 262) bag({ bottle = 1 })
		throw("bottle", ground(450, 226))
		P.run(1.6)
		local n, k = most()
		P.say(string.format("on the ground: %.0f dB, %s, %d pieces of it about", n, k, count(Toss.all)))
		want(n > 60, "it isn't loud", n)
		want(count(Served.all) == 0, "it's still going")
		-- and in the sea it doesn't
		put(480, 292) bag({ bottle = 1 })
		seaward() P.run(0.3) P.tap("F", 0.5) P.run(0.35) table.clear(loud) P.tap("F") P.run(0.3) for _, o in Served.all do P.say(string.format("it stops at %.1f,%.1f,%.1f; the sea's at %.1f, there %.1f; %d arcs", o.path.rest.X, o.path.rest.Y, o.path.rest.Z, P.sea(), P.Land.water(o.path.rest.X, o.path.rest.Z, P.sea()), #o.path.arcs)) end P.run(4)
		P.say(string.format("in the sea: %.0f dB", most()))
		want(most() < 50, "it broke on the water")
	elseif part == "fire" then
		-- three after you, and it's between you
		if process.env.ALONE ~= "1" then for _, set in { { "fresh", "resident", "fresh" }, { "crusted" }, { "doorman" }, { "dowser" }, { "stander" }, { "wendigo" } } do
			clean() put(18, 330) bag({ firejar = 1 })
			local list = {}
			local own = set[1] == "stander" or set[1] == "wendigo" or set[1] == "dowser"
			for i, k in set do table.insert(list, spawn(k, ground(18 + (i - (#set + 1) / 2) * 2.4, 330 - 26), "hunt")) end
			local hp = {} for i, w in list do hp[i] = w.hp end
			local t = throw("firejar", if own then list[1].pos else ground(18, 330 - 13))
			local lit, dead, saw, most_ = nil, {}, 0, 0
			local near = 99
			for i = 1, 90 do
				P.run(0.1)
				if not lit and count(Fires.all) > 0 then lit = P.clock - t end
				local going = 0 for _, b in Blaze.all do if b.left > 0 then going += 1 end end
				saw = math.max(saw, going) most_ = math.max(most_, count(Blaze.lit))
				for j, w in list do if w.dead and not dead[j] then dead[j] = P.clock - t end if not w.dead then near = math.min(near, ((w.pos - me.pos) * FLAT).Magnitude) end end
				me.hp = math.max(me.hp, 60) if i > 45 then me.hp = 100 end
				if i == 12 or i == 16 or i == 22 or i == 30 then P.shot(set[1] .. " " .. i, 74) end
			end
			local said = {}
			for j, w in list do table.insert(said, string.format("%s %s", w.kind, dead[j] and string.format("dead in %.1f s", dead[j]) or string.format("%.0f of %.0f left, %s", w.hp, hp[j], w.state))) end
			P.say(string.format("lit in %s; %s; %d fires seen, %d of them alight at once; nearest %.1f", lit and string.format("%.1f s", lit) or "NEVER", table.concat(said, "; "), saw, most_, near))
			want(lit and saw == 1, "there's no fire")
			local burnt = 0 for j, w in list do if w.hp < hp[j] - 5 or w.dead then burnt += 1 end end
			want(burnt == #list, "somebody got through it", burnt)
			P.run(7)
			want(count(Fires.all) == 0 and count(Fires.burning) == 0 and count(Blaze.lit) == 0, "it's still burning", count(Fires.all), count(Fires.burning), count(Blaze.lit))
		end
		end
		if process.env.ALONE ~= "0" then
		-- stood in it yourself
		clean() put(18, 330) bag({ firejar = 1 })
		me.hp = 100
		throw("firejar", ground(18, 330 - 7)) P.run(1)
		Fires.start(me.pos, e.player) P.run(2)
		P.say(string.format("two seconds stood in it: %.0f hp", me.hp))
		want(me.hp < 90 and me.hp > 65, "that's not what standing in it should do", me.hp)
		P.shot("stood in it", 80)
		local out = P.clock
		P.run(9)
		P.say(string.format("till it's out: %.0f hp, %s", me.hp, tostring(me.alive)))
		-- in the water
		want(Fires.start(ground(520, 420), e.player) == false, "it burns on the sea")
		-- too many
		put(18, 330)
		for i = 1, 9 do Fires.start(ground(60 + i * 12, 330), e.player) end
		P.run(0.6)
		want(count(Fires.all) <= Fires.MOST, "there's no end to them", count(Fires.all))
		P.run(10)
		want(count(Fires.all) == 0, "they don't go out")
		P.run(36)
		want(count(Blaze.all) == 0 and #workspace_() == 0, "what's left of it is still there", count(Blaze.all))
		-- what killed them
		clean() Coroner.tally = {}
		for i = 1, 3 do spawn("fresh", ground(60 + i, 330), "wander") end
		Fires.start(ground(62, 330), e.player)
		P.run(9)
		P.say("the report: fire", Coroner.tally.fire or 0, "chest", Coroner.tally.chest or 0)
		want((Coroner.tally.fire or 0) == 3, "that isn't counted as fire")
		end
	elseif part == "nails" then
		for _, set in { { "fresh", "resident", "fresh", "resident" }, { "crusted" }, { "doorman" } } do
			for _, off in { 2, 6, 11 } do
				clean() put(18, 330)
				local at = ground(18, 296)
				local list = {}
				for i, k in set do local a = i * 6.28 / #set table.insert(list, spawn(k, ground(at.X + math.cos(a) * off, at.Z + math.sin(a) * off), "wander")) end
				P.run(0.1)
				local hp = {} for i, w in list do hp[i] = w.hp end
				Fires.blast(at + V.new(0, 0.3, 0), e.player)
				P.run(0.3)
				local said = {}
				for i, w in list do table.insert(said, w.kind .. " " .. (if w.dead then "dead" else string.format("%.0f/%.0f %s%s", w.hp, hp[i], w.state, if w.limp > 0 then string.format(" limp %.1f", w.limp) else ""))) end
				P.say(string.format("%d off: %s", off, table.concat(said, ", ")))
				if off == 2 and #set > 1 then local d = 0 for _, w in list do if w.dead then d += 1 end end want(d >= 3, "they lived through that", d) end
				P.run(1)
			end
		end
		-- you
		for _, far in { 3, 7, 11, 16 } do
			clean() put(18, 330) me.hp, me.down = 100, false
			Fires.blast(me.pos + V.new(far, 0.3, 0), e.player) P.run(0.3)
			P.say(string.format("you, %d from it: %.0f hp left", far, me.hp))
			want(me.hp > 30, "that's you dead from one", far) want(far < 14 or me.hp == 100, "from that far away?")
		end
		-- thrown
		clean() put(18, 330) bag({ nailbomb = 1 }) me.hp = 100
		local list = {}
		for i = 1, 4 do table.insert(list, spawn(if i % 2 == 0 then "resident" else "fresh", ground(18 + (i - 2.5) * 2.5, 330 - 38), "hunt")) end
		local t = throw("nailbomb", ground(18, 330 - 24))
		local bang
		for i = 1, 40 do P.run(0.1) for _, x in loud do if x.level > 100 and not bang then bang = x.t - t P.shot("bang", 74) end end if bang and P.clock - t - bang < 0.6 then P.shot("after", 74) end end
		local d = 0 for _, w in list do if w.dead then d += 1 end end
		P.say(string.format("thrown at four of them coming on: goes off after %s, %d dead, you %.0f", bang and string.format("%.1f s", bang) or "NEVER", d, me.hp))
		want(bang and bang > 0.5 and bang < 2.6, "the fuse") want(d >= 1, "nobody's the worse for it")
		want(count(Served.all) == 0 and count(Toss.all) == 0, "it's still lying there")
		-- in the sea: nothing
		clean() put(480, 292) bag({ nailbomb = 1 })
		seaward() P.run(0.3) P.tap("F", 0.5) P.run(0.35) table.clear(loud) P.tap("F") P.run(0.3) for _, o in Served.all do P.say(string.format("it stops at %.1f,%.1f,%.1f; the sea's at %.1f, there %.1f; %d arcs", o.path.rest.X, o.path.rest.Y, o.path.rest.Z, P.sea(), P.Land.water(o.path.rest.X, o.path.rest.Z, P.sea()), #o.path.arcs)) end P.run(4)
		want(most() < 90, "it went off under water", most()) P.run(6) want(count(Served.all) == 0 and count(Toss.all) == 0, "and it's left something")
	elseif part == "crackers" then
		clean() put(450, 262) bag({ crackers = 1 })
		local list = {}
		for i, k in { "resident", "fresh", "resident", "dowser" } do table.insert(list, spawn(k, ground(450 + (i - 2.5) * 6, 262 - 60), "wander")) end
		-- and one that's after you already
		local mean = spawn("fresh", ground(450, 262 - 34), "hunt")
		local t = throw("crackers", ground(450, 262 - 32))
		P.run(0.15)
		local spot for _, o in Served.all do spot = o.path.rest end
		P.say(string.format("it stops at %.0f, %.0f: %.0f from you", spot.X, spot.Z, ((spot - me.pos) * FLAT).Magnitude))
		local first, last, n, best, turned = nil, nil, 0, {}, nil
		for i = 1, 130 do
			P.run(0.1)
			for j, w in list do best[j] = math.min(best[j] or 999, ((w.pos - spot) * FLAT).Magnitude) end
			if not turned and mean.prey == nil then turned = P.clock - t end
			if i == 20 or i == 40 then P.shot("popping", 74) end
			if process.env.TRACE and i % 10 == 0 then local x = {} for j, w in list do table.insert(x, string.format("%s %s light %s t %.1f/%.1f v %.1f at %.0f", w.kind, w.state, tostring(w.light ~= nil), w.t, w.burst, w.vel.Magnitude, ((w.pos - spot) * FLAT).Magnitude)) end P.say(table.concat(x, "; ")) end
			me.hp = 100
		end
		for _, x in loud do if x.level == 80 then n += 1 first = first or x.t - t last = x.t - t end end
		P.say(string.format("%d of them, from %.1f s to %.1f s", n, first or -1, last or -1))
		for j, w in list do P.say(string.format("  %s got to %.1f from it, now %s", w.kind, best[j], w.state)) end
		P.say("  the one that was after you: " .. (turned and string.format("gave up on you after %.1f s", turned) or "never gave up"))
		local came = 0 for _, b in best do if b < 9 then came += 1 end end
		want(came >= 3, "nobody came", came) want(n >= 2 and last - first > 3 and last < 11, "they don't go on for long enough", n)
		want(count(Served.all) == 0, "it's still going") P.run(3) want(count(Toss.all) == 0, "it's still lying there")
	elseif part == "make" then
		local Craft = e:require(e.game:GetService("ReplicatedStorage").Shared.Craft, "server")
		local Forage = P.server("Forage")
		put(18, 330) bag({})
		want(not Forage.hand(me, "firejar"), "out of nothing")
		me.counts.bottle, me.counts.lampoil, me.counts.rags = 1, 1, 1
		People.sendBag(me) P.run(1.5)
		want(Forage.hand(me, "firejar") and me.counts.firejar == 1 and me.counts.bottle == 0 and me.counts.lampoil == 0 and me.counts.rags == 0, "a jar of fire")
		me.counts.emptytin, me.counts.crackers, me.counts.nails, me.counts.tape = 1, 1, 12, 1
		People.sendBag(me) P.run(1.5)
		want(Forage.hand(me, "nailbomb") and me.counts.nailbomb == 1 and me.counts.nails == 2, "a nail bomb", me.counts.nailbomb, me.counts.nails)
		-- and the page they're on
		me.counts.bottle, me.counts.lampoil, me.counts.rags = 1, 1, 1 People.sendBag(me) P.run(0.6)
		local Hud, Notebook = P.client("Hud"), P.client("Notebook")
		for name in Notebook do if type(Notebook[name]) == "function" and process.env.LIST then P.say("Notebook." .. name) end end
		-- by hand, the way a player does it
		P.tap("J") P.run(0.8) P.shot("the book", 70)
		-- found: how often
		local Loot = P.server("Loot")
	elseif part == "pick" then
		put(18, 330) bag({ bottle = 2, crackers = 1, firejar = 1, nailbomb = 1, emptytin = 2, pebbles = 5, flare = 1 })
		local touch = process.env.TOUCH == "1"
		local f, c
		if touch then
			local b = e.wrap(e.player.PlayerGui.Touch.light)
			c = b.AbsolutePosition + b.AbsoluteSize / 2
			f = P.finger(3)
		end
		local function down() if touch then P.down(f, c.X, c.Y) else e:key("F", true) end end
		local function up() if touch then P.up(f) else e:key("F", false) end end
		local function screen() return e.player.PlayerGui.Touch.AbsoluteSize end
		down() P.run(0.42)
		local seen, order = {}, {}
		for i = 1, 40 do
			local id = Toss.choices[Toss.pick]
			if id and not seen[id] then seen[id] = true table.insert(order, id) if #order == 1 or #order == 4 or #order == 7 then P.shot("picking " .. id, 70) end end
			P.run(0.1)
		end
		P.say("in order: " .. table.concat(order, " "))
		want(#order == 7, "they don't all go by", #order)
		local row = e.wrap(e.player.PlayerGui:FindFirstChild("Throwing", true))
		local boxes = {}
		for _, t in row:GetChildren() do if t.ClassName == "TextLabel" and t.Visible then
			local a, z = t.AbsolutePosition, t.AbsoluteSize
			want(a.X >= 0 and a.Y >= 0 and a.X + z.X <= screen().X and a.Y + z.Y <= screen().Y, "off the screen", t.Text, a.X, a.Y)
			for _, o in boxes do want(a.X >= o[1].X + o[2].X - 1 or o[1].X >= a.X + z.X - 1 or a.Y >= o[1].Y + o[2].Y - 1 or o[1].Y >= a.Y + z.Y - 1, "on top of another", t.Text) end
			if touch then want(a.X + z.X < c.X - 10, "under your thumb", t.Text) end
			table.insert(boxes, { a, z })
		end end
		while Toss.choices[Toss.pick] ~= "nailbomb" do P.run(0.05) end
		up() P.run(0.5)
		want(Toss.mine and Toss.mine.id == "nailbomb", "not the one you let go on", Toss.mine and Toss.mine.id)
		down() P.run(0.6) up() P.run(0.5)
		want(Toss.mine == nil and me.counts.nailbomb == 1, "it isn't put away")
		down() P.run(0.5)
		want(Toss.choices[Toss.pick] == "nailbomb", "it doesn't start where you left it", Toss.choices[Toss.pick])
		up() P.run(0.5)
		Body.pitch = 0.2
		down() P.run(0.06) up() P.run(0.4)
		want(me.counts.nailbomb == 0, "it isn't thrown")
	elseif part == "house" then
		-- the farmhouse kitchen: does it come down on the floor, and does it stay in the room
		P.put(0, 0) P.run(1)
		local Acoustics = e:require(e.game:GetService("ReplicatedStorage").Shared.Acoustics, "server")
		local h = Acoustics.houses[1]
		local mid = (h.min + h.max) / 2
		P.say(string.format("the house: %.0f,%.0f to %.0f,%.0f, floor %.1f", h.min.X, h.min.Z, h.max.X, h.max.Z, h.min.Y))
		local Footing = P.server("Footing")
		for i = 1, 5 do
			local x, z = h.min.X + 6 + (i * 7.3) % (h.max.X - h.min.X - 12), h.min.Z + 6 + (i * 11.9) % (h.max.Z - h.min.Z - 12)
			local y = Footing.height(V.new(x, h.min.Y + 5, z))
			P.put(x, z, y) P.run(0.4)
			clean() bag({ firejar = 1, nailbomb = 0 })
			Body.yaw, Body.pitch = i, -0.3 P.run(0.2)
			P.tap("F", 0.5) P.run(0.4) P.tap("F") P.run(1.4)
			local f = nil for _, q in Fires.all do f = q end
			P.say(f and string.format("  thrown from %.0f,%.0f: burning at %.1f,%.1f,%.1f, floor there %.1f, inside %s", x, z, f.at.X, f.at.Y, f.at.Z, Footing.height(f.at + V.new(0, 1, 0)), tostring(Acoustics.houseAt(f.at + V.new(0, 2, 0)) ~= nil)) or "  NOTHING")
			want(f, "no fire indoors") if f then want(math.abs(f.at.Y - Footing.height(f.at + V.new(0, 1, 0))) < 0.5, "it isn't on the floor") f.left = 0 end
			P.shot("indoors " .. i, 80)
			P.run(0.6)
		end
	elseif part == "show" then
		-- the same things, from close by
		local spot = ground(450, 238)
		local function near(note, far) P.shots:take(CF.lookAt(spot + V.new(far * 0.75, 4.5, far * 0.75), spot + V.new(0, 2, 0)), 60, note, 60, P.sea()) end
		clean() put(450, 262) bag({ firejar = 1 })
		local a, b = spawn("resident", ground(450, 236)), spawn("fresh", ground(452.5, 239))
		throw("firejar", spot)
		for _, t in { 0.75, 0.5, 1.3, 3, 5, 4 } do
			P.run(t)
			local n = 0 for _, f in Blaze.all do n += 1 spot = f.spot.Position end
			P.say(string.format("%d fires, at %.0f,%.0f,%.0f; %s %.1f off, %s %.1f off", n, spot.X, spot.Y, spot.Z, a.state, (a.pos - spot).Magnitude, b.state, (b.pos - spot).Magnitude))
			near("fire, " .. t .. " on", 15)
		end
		P.shot("from where you are", 70)
		spot = ground(450, 238)
		clean() put(450, 266) bag({ nailbomb = 1 })
		spawn("resident", ground(450, 233)) spawn("fresh", ground(455, 240))
		throw("nailbomb", spot)
		loud = {}
		for _ = 1, 60 do P.run(0.04) if #loud > 0 and loud[#loud].level == 116 then spot = loud[#loud].at break end end
		for i = 1, 5 do P.run(0.06) near("blast " .. i, 17) end
		clean() put(450, 262) bag({ crackers = 1 })
		throw("crackers", spot)
		P.run(1.1)
		for i = 1, 3 do P.run(0.2) near("crackers " .. i, 9) end
	elseif part == "looks" then
		for _, id in { "bottle", "firejar", "nailbomb", "crackers" } do
			clean() put(18, 330) bag({ [id] = 1 })
			Body.pitch = -0.05
			P.tap("F", 0.5) P.run(0.6) P.shot(id .. " in hand", 70)
			P.tap("F") P.run(0.12) P.shot(id .. " going", 70) P.run(0.2) P.shot(id .. " gone", 70) P.run(3)
		end
	end
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
