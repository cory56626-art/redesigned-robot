-- something to throw that isn't on fire: taken out, picked from, thrown, put away, and who goes to see. And what arrows, dogs
-- and trees do to what they learn. PART: hands | thumbs (TOUCH=1) | lure | arrow
return function(P)
	local e, V, CF, Land = P.e, P.V, P.CF, P.Land
	local env = require("@lune/process").env
	local part = env.PART or "hands"
	local Body, Hands, Herd, Flares, Toss, Input = P.client("Body"), P.client("Hands"), P.client("Herd"), P.client("Flares"), P.client("Toss"), P.client("Input")
	local Served, Brain, People, Director, Noise = P.server("Toss"), P.server("Brain"), P.server("People"), P.server("Director"), P.server("Noise")
	local FLAT = V.new(1, 0, 1)
	Director.calm = true
	local me = People.all[e.player]
	local right, wrong = 0, 0
	local function want(ok, what, more)
		if ok then right += 1 else wrong += 1 end
		P.say(if ok then "right:" else "WRONG:", what, if more == nil then "" else tostring(more))
	end
	local function bag(tool, tins, stones, flares)
		me.slots, me.hand = if tool then { { name = tool, wear = 1 } } else {}, 1
		me.counts.emptytin, me.counts.pebbles, me.counts.flare = tins, stones, flares or 0
		People.sendBag(me)
		P.run(0.8)
	end
	local function flying() for _, o in Served.all do return o end end
	local function clean() for _, w in Brain.all do Brain.remove(w) end P.run(0.1) end
	local function lying(at)
		for _, x in e.game:GetService("CollectionService"):GetTagged("Use") do
			if x:IsA("BasePart") and x:GetAttribute("Item") == "emptytin" and (x.Position - at).Magnitude < 1.5 then return x end
		end
		return nil
	end
	if part == "hands" then
		P.put(450, 262) P.run(2)
		-- nothing on you: it's the light, and only that
		bag(env.HAND, 0, 0)
		local lit = Hands.light
		P.tap("F") P.run(0.3)
		want(Hands.light ~= lit, "with nothing to throw it's only the light")
		bag(env.HAND, 2, 0)
		lit = Hands.light
		P.tap("F") P.run(0.3)
		want(Hands.light ~= lit and not Toss.mine, "a tap's still the light, with a tin on you")
		Body.yaw, Body.pitch = -1.57, 0.12
		P.run(0.3)
		e:key("F", true)
		for i = 1, 7 do P.run(0.1) if i > 3 then P.shot("out " .. i, 70) end end
		e:key("F", false) P.run(0.4)
		want(Toss.mine ~= nil and me.counts.emptytin == 2, "hold it, and it's in your hand")
		P.shot("a tin", 70)
		e:key("W", true) P.run(0.5) P.shot("walking", 70) e:key("W", false) P.run(0.4)
		if env.HAND then e:button(1, true) P.run(0.3) e:button(1, false) for i = 1, 3 do P.run(0.09) P.shot("swing " .. i, 70) end P.run(0.8) end
		P.tap("F", 0.6) P.run(0.4)
		want(Toss.mine == nil and Hands.flare == nil and me.counts.emptytin == 2, "hold it again, and it's put away")
		P.tap("F", 0.5) P.run(0.4)
		P.tap("F")
		for i = 1, 6 do P.run(0.06) P.shot("throw " .. i, 80) end
		local o = flying()
		want(o ~= nil and me.counts.emptytin == 1 and Toss.mine == nil, "thrown, and one less in the bag", me.counts.emptytin)
		local rest = o.path.rest
		P.say("it goes", string.format("%.0f away, still after %.1f s, %d arcs, seen %d", ((rest - me.pos) * FLAT).Magnitude, o.path.till, #o.path.arcs, (function() local n = 0 for _ in Toss.all do n += 1 end return n end)()))
		P.run(o.path.till + 1)
		local x = lying(rest)
		want(x ~= nil, "and there's a tin lying there after", x and string.format("%.2f off the ground", x.Position.Y - x.Size.Y / 2 - Land.height(rest.X, rest.Z)))
		want(next(Toss.all) == nil and flying() == nil, "with nothing left over")
		if x then P.shots:take(CF.lookAt(rest + V.new(3, 2, 3), rest), 50, "where it lies", 30, P.sea()) end
		want(Hands.flare == nil, "your hand's your own again")
		-- three things: their names go by
		bag(env.HAND, 2, 5, 1)
		e:key("F", true) P.run(0.45)
		want(Toss.choices[Toss.pick] == "emptytin", "what you had last comes first", Toss.choices[Toss.pick])
		P.shot("picking 1", 70)
		P.run(0.52) want(Toss.choices[Toss.pick] == "pebbles", "then a pebble") P.shot("picking 2", 70)
		P.run(0.5) want(Toss.choices[Toss.pick] == "flare", "then a flare") P.shot("picking 3", 70)
		P.run(1) want(Toss.choices[Toss.pick] == "pebbles", "and round again")
		e:key("F", false) P.run(0.5)
		want(Toss.mine and Toss.mine.id == "pebbles" and me.counts.flare == 1, "let go on the one you want")
		P.shot("a pebble", 70)
		for i = 1, 4 do P.run(0.12) P.shot("a pebble " .. i, 70) end
		P.tap("F") for i = 1, 5 do P.run(0.06) P.shot("pebble " .. i, 70) end
		want(me.counts.pebbles == 4 and Flares.mine == nil, "and it's thrown", me.counts.pebbles)
		P.run(9)
		want(next(Toss.all) == nil, "and lost among the rest")
		P.tap("F", 0.5) P.run(0.6)
		want(Toss.mine and Toss.mine.id == "pebbles", "let go at once, and it's what you had last")
		for _, w in Brain.all do if (w.pos - me.pos).Magnitude < 25 then P.say("(there's a " .. w.kind .. " here, " .. w.state .. ")") end end
		clean() me.hp, me.bleed = 100, 0
		P.tap("F", 0.6) P.run(0.6)
		bag(env.HAND, 2, 0, 1)
		P.tap("F", 0.5) P.run(0.6)
		want(Flares.mine ~= nil and me.counts.flare == 0, "or a flare, if there's none of that left")
		P.tap("F") P.run(1.5)
		want(Flares.mine == nil, "and that's thrown as well")
		-- somebody else's, and one that goes in the sea
		local tin = Flares.flight(me.eye + V.new(3, 0, 0), V.new(20, 10, 0))
		Toss.told(900, me, "emptytin", tin)
		P.run(0.4)
		want(Toss.all[900] ~= nil and (Toss.all[900].part.Position - me.eye).Magnitude > 6, "you see a friend's go over")
		P.run(tin.till + 0.6)
		want(Toss.all[900] == nil, "and land")
		clean() P.put(480, 292) P.run(0.8)
		local sea = P.sea()
		bag(env.HAND, 1, 0)
		Body.yaw, Body.pitch = math.pi, 0.05
		P.run(0.3) P.tap("F", 0.5) P.run(0.35) P.tap("F") P.run(0.35)
		o = flying()
		P.say("off the quay:", string.format("%.0f, %.1f, %.0f, the sea at %.1f", o.path.rest.X, o.path.rest.Y, o.path.rest.Z, sea))
		if o.path.rest.Y < sea - 0.3 then
			local down = o.path.rest
			P.run(o.path.till + 1)
			want(lying(down) == nil and flying() == nil, "what goes in the sea stays in it")
		else
			P.say("WRONG: that never went in the sea")
		end
		P.put(450, 262) P.run(0.6)
		-- things that stop you
		bag(env.HAND, 1, 0) P.tap("F", 0.5) P.run(0.4)
		me.down = true
		local Net = e:require(e.game:GetService("ReplicatedStorage").Shared.Net, "server")
		People.sendBag(me) me.down = false
		me.counts.emptytin = 0 People.sendBag(me) P.run(0.2)
		P.tap("F") P.run(0.8)
		want(flying() == nil, "nothing's thrown that you haven't got")
		P.run(4)
		want(Toss.mine == nil and Hands.flare == nil, "and nothing's stuck in your hand")
	elseif part == "thumbs" then
		P.put(450, 262) P.run(2)
		bag("hammer", 2, 5, 1)
		Body.yaw, Body.pitch = -1.57, 0.1
		local b = e.player.PlayerGui.Touch.light
		local c = b.AbsolutePosition + b.AbsoluteSize / 2
		local f = P.finger(3)
		P.down(f, c.X, c.Y) P.run(0.5) P.shot("picking 1", 70)
		local row = e.player.PlayerGui:FindFirstChild("Throwing", true)
		want(row ~= nil and row.Visible, "their names are up")
		P.run(0.62) P.shot("picking 2", 70)
		P.up(f) P.run(0.5)
		want(Toss.mine and Toss.mine.id == "emptytin", "a tin, let go on") want(not row.Visible, "and the names are gone")
		P.shot("in hand", 70)
		local label = b:FindFirstChildOfClass("TextLabel")
		want(label.Text == "THROW", "the button says so", label.Text)
		P.down(f, c.X, c.Y) P.run(0.08) P.up(f) P.run(0.3)
		want(me.counts.emptytin == 1 and Toss.mine == nil, "and a tap throws it")
		P.shot("gone", 70)
		P.run(0.5) want(label.Text == "LIGHT", "and it's the light again", label.Text)
		local lit = Hands.light
		P.down(f, c.X, c.Y) P.run(0.08) P.up(f) P.run(0.3)
		want(Hands.light ~= lit, "which a tap still is")
	elseif part == "lure" then
		-- who goes to see: at each distance from where it lands, on what it lands on
		P.put(tonumber(env.X) or 450, tonumber(env.Z) or 262) P.run(2)
		local Kinds = e:require(e.game:GetService("ReplicatedStorage").Shared.Toss, "server")
		for _, id in { "emptytin", "pebbles" } do
			for _, s in { { "road", 1, 0 }, { "grass", -7, 0.9 } } do
				local said = {}
				for _, kind in if env.QUICK then {} else { "fresh", "resident", "dowser" } do
					local far = 0
					for _, d in { 12, 20, 30, 45, 60, 80, 105, 135, 170, 210 } do
						clean()
						local at = me.pos + V.new(40, 0, 0)
						local w = Brain.spawn(kind, ({ fresh = "fresh_denim", resident = "resident_logger", dowser = "dowser_usher" })[kind], at, V.new(1, 0, 0), "wander")
						w.home, w.burst, w.t = w.pos, 99, 0
						P.run(0.1)
						Noise.emit(w.pos + V.new(0, 0, -d), Kinds.sounds(Kinds.by[id], s[2], s[3], 34), 0.3, nil, "item")
						if w.state == "curious" then far = d end
					end
					table.insert(said, kind .. " " .. far)
				end
				P.say(string.format("%s on %s: heard to %s", id, s[1], table.concat(said, ", ")))
			end
		end
		clean()
		-- three of them between you and the road, and a tin over their heads
		bag("hammer", 2, 0)
		local list = {}
		for i, k in { { "resident", "resident_logger", 24, -5 }, { "resident", "resident_farmer", 27, 4 }, { "fresh", "fresh_nurse", 30, 0 } } do
			local at = if env.ROAD then V.new(me.pos.X + k[4], 0, me.pos.Z - k[3]) else V.new(me.pos.X + k[3], 0, me.pos.Z + k[4])
			local w = Brain.spawn(k[1], k[2], V.new(at.X, Land.height(at.X, at.Z), at.Z), if env.ROAD then V.new(0, 0, -1) else V.new(1, 0, 0), "wander")
			w.home, w.burst = w.pos, 30
			table.insert(list, w)
		end
		Body.yaw, Body.pitch = if env.ROAD then 0 else -1.57, 0.12
		Hands.light = false
		P.run(0.4)
		for _, w in list do P.say("before", w.kind, w.state, w.prey ~= nil) end
		P.tap("F", 0.5) P.run(0.35) P.tap("F") P.run(0.35)
		local o = flying()
		local rest = o.path.arcs[2].at -- (where they first hear it)
		P.say("it comes down", string.format("%.0f from you, and stops at %.0f", ((rest - me.pos) * FLAT).Magnitude, ((o.path.rest - me.pos) * FLAT).Magnitude))
		if env.LOUD then
			local emit = Noise.emit
			Noise.emit = function(at, level, carry, who, kind)
				P.say("    noise", kind, string.format("%.0f at %.0f from you", level, (at - me.pos).Magnitude), who ~= nil, string.format("first of them: %s, facing you %.2f", list[1].state, list[1].face:Dot(((me.pos - list[1].pos) * FLAT).Unit)))
				return emit(at, level, carry, who, kind)
			end
		end
		local best, t0, early = {}, P.clock, 0
		for _ = 1, 24 do
			P.run(0.5)
			for i, w in list do if w.prey and P.clock - t0 > 8 then w.told_ = true end if w.prey and not w.told_ then w.told_ = true early += 1 P.say("  after you:", w.kind, w.state, string.format("sees %.2f, facing you %.2f", me.visible, w.face:Dot(((me.pos - w.pos) * FLAT).Unit)), string.format("%.1f", ((w.pos - me.pos) * FLAT).Magnitude)) end best[i] = math.min(best[i] or 999, ((w.pos - rest) * FLAT).Magnitude) end
		end
		local n, seen = 0, early
		for i, w in list do if best[i] < 9 then n += 1 end P.say("  ", w.kind, w.state, string.format("got within %.1f", best[i])) end
		want(n == 3 and seen == 0, "all three went to see, and none of them saw you for a good while", n .. " went, " .. seen .. " after you")
		-- and one that's all ears, when it's already after you
		clean()
		Brain.levels = { none = 3 }
		local w
		for _ = 1, 60 do
			local at = if env.ROAD then V.new(me.pos.X, 0, me.pos.Z - 34) else V.new(me.pos.X + 34, 0, me.pos.Z)
			w = Brain.spawn("resident", "resident_logger", V.new(at.X, Land.height(at.X, at.Z), at.Z), V.new(-1, 0, 0), "wander")
			if w.known and w.known.none then break end
			Brain.remove(w)
		end
		Brain.levels = {}
		w.prey, w.sure, w.seen = e.player, 1, 0
		Brain.become(w, "hunt", "hunt")
		Body.yaw, Body.pitch = if env.ROAD then 1.2 else -0.4, 0.45
		P.run(0.3) P.tap("F", 0.5) P.run(0.35) P.tap("F") P.run(1.9)
		want(w.prey == nil and w.state == "curious", "one that's all ears goes off after it", w.state)
	elseif part == "arrow" then
		P.put(4, 300) P.run(1)
		local Archery, Coroner = P.server("Archery"), P.server("Coroner")
		local rs = e.game:GetService("ReplicatedStorage")
		local Plates = e:require(rs.Shared.Plates, "server")
		local function one(kind, id, at, look)
			Brain.levels = if id then { [id] = 3 } else {}
			for _ = 1, 80 do
				local w = Brain.spawn(kind, look, V.new(at.X, Land.height(at.X, at.Z), at.Z), V.new(0, 0, 1), "wander")
				local only = true
				for k in w.known or {} do only = only and k == id end
				if (not id and not w.known) or (w.known and w.known[id] and only) then Brain.levels = {} return w end
				Brain.remove(w)
			end
			error("nobody learnt " .. tostring(id))
		end
		-- how far to the side of the straight line it gets, and how long it takes
		for _, kind in { { "fresh", "fresh_denim" }, { "resident", "resident_logger" } } do
			local took, wide, near_ = {}, {}, {}
			for i, id in { false, "arrow" } do
				clean()
				me.hp = 100
				local at = V.new(450 + 60, 0, 262)
				P.put(450, 262) P.run(0.3)
				local w = one(kind[1], id or nil, at, kind[2])
				w.prey, w.sure, w.seen = e.player, 1, 0
				Brain.become(w, "hunt", "hunt")
				local t0, most, close = P.clock, 0, 0
				repeat
					P.run(0.1)
					me.hp = 100
					w.sure, w.seen, w.prey = 1, 0, e.player
					local d = (w.pos - me.pos) * FLAT
					local side = math.abs(w.pos.Z - 262)
					if d.Magnitude > 16 then most = math.max(most, side) end
					if id and i == 2 and kind[1] == "fresh" and d.Magnitude < 45 and d.Magnitude > 20 and math.floor(P.clock * 10) % 7 == 0 then P.shot("weaving", 60) end
				until d.Magnitude < 5 or P.clock - t0 > 60
				took[i], wide[i] = P.clock - t0, most
			end
			want(wide[2] > wide[1] + 1.5 and took[2] > took[1] * 1.1 and took[2] < took[1] * 2.2, kind[1] .. " weaves, and it costs it time", string.format("%.1f s and %.1f wide, against %.1f s and %.1f", took[2], wide[2], took[1], wide[1]))
		end
		-- arrows against what they've grown
		P.put(4, 300) P.run(0.5)
		local function shots(id, where, up)
			clean()
			local w = one("resident", id, V.new(4, 0, 286), "resident_logger")
			Brain.still = true
			local n = 0
			repeat
				me.slots, me.hand = { { name = "bow", wear = 1 } }, 1
				me.counts.arrows = 5
				w.state, w.cool = "wander", 99
				w.face = V.new(0, 0, 1)
				P.run(0.6)
				local at = w.pos + V.new(0, up, 0)
				local hit = Archery.shoot(me, me.eye, (at - me.eye).Unit, 1, w.id, where, at)
				if not hit then P.say("missed", w.state, (w.pos - me.pos).Magnitude) end
				n += 1
			until w.dead or n > 12
			Brain.still = false
			return n
		end
		local head, capped, bare, breast = shots(nil, "head", 5.1), shots("head", "head", 5.1), shots(nil, "chest", 3.4), shots("chest", "chest", 3.4)
		want(capped > head and capped <= head + 4, "a skullcap turns an arrow, for a while", capped .. " against " .. head)
		want(breast > bare and breast <= bare + 4, "and so does a chest that's closed over", breast .. " against " .. bare)
		-- who gets the credit
		clean()
		Coroner.tally = {}
		local function die(how, where)
			local w = one("resident", nil, V.new(4, 0, 280), "resident_logger")
			Brain.struck(w, where, 1e4, V.zero, 0, if how == "arrow" then e.player else nil, how)
		end
		for _ = 1, 5 do die("arrow", "head") end
		for _ = 1, 3 do die("bite", "belly") end
		die("timber", "chest")
		want(Coroner.tally.arrow == 5 and Coroner.tally.bite == 3 and Coroner.tally.timber == 1 and Coroner.tally.head == nil and Coroner.tally.chest == nil, "each under its own name")
		local Http = e.game:GetService("HttpService")
		local page = Http:JSONDecode(Http:JSONEncode(Coroner.page()))
		Coroner.tally = {} Coroner.restore(page)
		want(Coroner.tally.bite == 3 and Coroner.tally.timber == 1 and Coroner.tally.arrow == 5, "and on the page after")
		local lines, v = Coroner.dawn(3)
		for _, l in lines do P.say("   radio:", l) end
		want(Brain.levels.arrow == 1, "and arrows are what they've learnt from")
		P.client("Paper").show(3, v) P.run(1.8) P.shot("the card", Body.fov)
		Brain.levels = {}
	end
	P.say(string.format("%d right, %d wrong", right, wrong))
end
