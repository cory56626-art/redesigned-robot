-- your weight against a door: what the button says in every state, that one press is enough, that a tap never opens it
-- while something's at it, and how long it holds. PART=labels, or PART=time with KIND=fresh|resident|doorman
return function(P)
	local e, V = P.e, P.V
	local process = require("@lune/process")
	local Body, Hands, Interact, Doors, Herd, Touch = P.client("Body"), P.client("Hands"), P.client("Interact"), P.client("Doors"), P.client("Herd"), P.client("Touch")
	local People, Openings, Brain, Director = P.server("People"), P.server("Openings"), P.server("Brain"), P.server("Director")
	local me = People.all[e.player]
	Director.calm = true
	local bad = 0
	local function want(ok, what) if not ok then bad += 1 P.say("WRONG:", what) end end
	local function well() me.hp, me.bleed, me.arm, me.ankle, me.bornAt = 100, 0, 0, 0, P.clock Body.effort, Body.strain, Body.pain, Body.daze, Body.loss, Body.arm = 0, 0, 0, 0, 0, 0 end
	local function clean() for _, w in Brain.all do Brain.remove(w) end P.run(0.1) end
	local function c() local x = Interact.active or Interact.choice return x and (if x.label ~= "" then x.verb .. " " .. x.label else x.verb) or "nothing" end
	local function says(what, when) P.run(0.3) local s = c() want(s == what, string.format("%s: the button says %s, not %s", when, s, what)) return s end
	local function hold(tool, planks, nails)
		me.slots = if tool then { { name = tool, wear = 1 } } else {}
		me.hand = 1
		me.counts.plank, me.counts.nails = planks or 0, nails or 0
		People.sendBag(me)
		P.run(0.7)
	end
	clean() well()

	if process.env.PART == "flung" then
		-- knocked clean across the yard with your weight still on it: letting go counts from there too
		hold(nil)
		local front, s = Doors.by[101], Openings.by[101]
		Openings.swing(s, 0, 1)
		P.put(1.5, 11.5) P.face(front.at.Position + V.new(0, 4.4, 0)) P.run(1)
		e:key("E", true) P.run(0.6) e:key("E", false) P.run(0.6)
		want(Interact.bracing == front and next(s.brace) ~= nil, "it's not being held to begin with")
		P.put(1.5, -20) P.run(1)
		want(Interact.bracing == nil, "still holding it from the other end of the house")
		want(next(s.brace) == nil, "the server thinks it's still held")
		-- and back near it, but not touching it: what's hitting it's no business of yours
		P.put(1.5, 6.5) P.run(0.5)
		local e0 = Body.effort
		e.cx = "server" Openings.bash(s, 60, V.new(1.5, 14, 24)) P.run(0.2)
		want(Body.effort <= e0 + 0.01, "a door they're not touching takes it out of them")
	elseif (process.env.PART or "labels") == "labels" then
		hold(nil)
		local front, s = Doors.by[101], Openings.by[101]
		local outside = V.new(1.5, 14, 24)
		local at = front.at.Position + V.new(0, 4.4, 0)
		Openings.swing(s, 0, 1)
		P.put(1.5, 11.5) P.face(at) P.run(1)
		local st = me
		-- calm: tap opens it, tap shuts it, holding leans on it and it stays
		says("OPEN DOOR", "calm, shut")
		P.tap("E") P.run(0.9)
		want(s.open == 1, "a tap didn't open it")
		says("CLOSE DOOR", "open")
		P.tap("E") P.run(1.2)
		want(s.open == 0, "a tap didn't shut it")
		says("OPEN DOOR", "shut again")
		e:key("E", true) P.run(0.6) e:key("E", false) P.run(0.6)
		want(Interact.bracing == front, "holding the button didn't lean on it")
		P.run(3)
		want(Interact.bracing == front and next(s.brace) ~= nil, "it let go by itself")
		says("LET GO HOLDING", "leaning on it, nothing there")
		P.shot("leaning on it", 130)
		P.tap("E") P.run(0.3)
		want(Interact.bracing == nil and next(s.brace) == nil, "LET GO didn't")
		says("OPEN DOOR", "after letting go")
		-- something hits it: one tap, and it stays
		local function thump(f) if s.health > 0 then s.health = 100 end e.cx = "server" Openings.bash(s, f or 13, outside) end
		thump() P.run(0.2)
		says("BRACE HOLD THE DOOR", "just hit")
		P.tap("E")
		P.run(0.2)
		want(Interact.bracing == front, "one tap under fire didn't brace")
		P.run(0.5)
		want(next(s.brace) ~= nil, "the server doesn't know you're on it")
		P.say("strength", s.brace[e.player], "gap", (front.at:PointToObjectSpace(Body.feet)).Z)
		thump() P.run(0.3)
		says("HOLDING", "holding under fire")
		P.shot("holding under fire", 130)
		-- mashing it doesn't let go, and doesn't open it
		for i = 1, 12 do P.tap("E", 0.05) if i % 4 == 0 then thump() end want(s.open == 0, "mashing the button opened it") P.run(0.1) end
		want(Interact.bracing == front, "mashing the button let go of it")
		-- stepping back does
		e:key("S", true) P.run(0.4) e:key("S", false)
		want(Interact.bracing == nil, "stepping back didn't let go")
		P.run(0.5)
		-- walking into it takes hold again
		thump()
		P.put(1.5, 10.5) P.face(at)
		e:key("W", true) P.run(1) local on = Interact.bracing == front P.run(0.5) e:key("W", false)
		want(on and Interact.bracing == front, "walking into it didn't brace")
		-- a tap at random moments between blows never opens it
		e:key("S", true) P.run(0.3) e:key("S", false)
		local opened = 0
		for i = 1, 14 do
			if Interact.bracing then e:key("S", true) P.run(0.25) e:key("S", false) end
			P.put(1.5, 11 - (i % 3)) P.face(at)
			thump()
			P.run(0.1 + (i * 0.37) % 1.3)
			P.tap("E")
			P.run(0.25)
			if s.open > 0 then opened += 1 Openings.swing(s, 0, 1) end
			want(Interact.bracing == front, "tap " .. i .. " under fire didn't brace")
		end
		want(opened == 0, opened .. " taps under fire opened the door")
		-- from across the room
		if Interact.bracing then e:key("S", true) P.run(0.3) e:key("S", false) end
		P.put(1.5, 8.2) P.face(at) thump()
		local s0 = says("BRACE HOLD THE DOOR", "from 7 studs away")
		P.tap("E")
		local t0 = P.clock
		while next(s.brace) == nil and P.clock - t0 < 2 do P.run(1 / 30) end
		P.say(string.format("from 7 studs away it took %.2f s to get there", P.clock - t0))
		want(P.clock - t0 < 1, "too slow across the room")
		-- your back against it
		Body.yaw += math.pi P.run(0.8)
		want(Interact.bracing == front and next(s.brace) ~= nil, "turning round let go")
		P.shot("back against it", 130)
		thump(60) P.run(0.8)
		want(Interact.bracing == front, "a blow with your back to it threw you off")
		P.face(at) P.run(0.4)
		-- what makes you let go: a shove, a swing
		P.tap("V", 0.05) P.run(0.3)
		want(Interact.bracing == nil and s.open == 1, "a shove didn't throw it open")
		Openings.swing(s, 0, 1) P.put(1.5, 10.5) P.face(at)
		P.run(0.8)
		thump() P.tap("E") P.run(0.4) want(Interact.bracing == front, "couldn't brace again")
		-- hit from behind
		P.server("People").hurt(me, 13, V.new(1.5, 14, 6), "claw") P.run(0.3)
		want(Interact.bracing == nil, "being hit from behind didn't throw you off")
		well()
		-- one hunting outside is reason enough, before it's touched the door
		Doors.by[101].hitAt = -99
		P.put(1.5, 11.5) P.face(at) P.run(0.3)
		says("OPEN DOOR", "calm again")
		local w = Brain.spawn("resident", "resident_logger", V.new(1.5, 13.6, 19), V.new(0, 0, -1), "wander")
		w.prey, w.sure, w.seen = e.player, 1, 0
		w.state = "stagger" w.burst = 99 w.mood = "hunt"
		P.run(0.6)
		says("BRACE HOLD THE DOOR", "one hunting on the porch")
		clean()
		-- a knock is reason enough too
		P.run(0.5) says("OPEN DOOR", "it's gone")
		local d = Brain.spawn("doorman", "doorman", V.new(1.5, 13.6, 18), V.new(0, 0, -1), "wander")
		d.state, d.way, d.knocks, d.bashAt = "knock", s, 0, 0.3
		P.run(0.7)
		P.say("knocks", d.knocks)
		says("BRACE HOLD THE DOOR", "the Doorman has knocked")
		clean()
		-- boards: calm with a crowbar you can pull them, and under fire you can only hold them
		Doors.by[101].hitAt = -99
		for k = 1, 2 do local slot = Openings.hold(s, me.pos) for _ = 1, 4 do Openings.blow(s, slot, 1, 1) end end
		P.run(0.5)
		P.say("boards", Doors.count(front), "nails", s.boards[3].nails, s.boards[2].nails)
		says("TAKE DOWN 2 BOARDS", "boarded, bare hands")
		hold("crowbar")
		says("TAKE DOWN 2 BOARDS", "boarded, calm, crowbar")
		thump()
		says("BRACE HOLD THE BOARDS", "boarded, crowbar, just hit")
		P.tap("E") P.run(0.6)
		want(Interact.bracing == front and next(s.brace) ~= nil, "couldn't hold the boards")
		P.shot("holding the boards", 130)
		P.say("standing off", (front.at:PointToObjectSpace(Body.feet)).Z)
		e:key("S", true) P.run(0.3) e:key("S", false)
		-- a boarded window
		local win, ws = Doors.by[105], Openings.by[105]
		P.put(12.5, 11.5) P.face(win.at.Position + V.new(0, 5, 0))
		for k = 1, 2 do local slot = Openings.hold(ws, me.pos) for _ = 1, 4 do Openings.blow(ws, slot, 1, 1) end end
		hold(nil)
		Openings.bash(ws, 13, V.new(12.5, 14, 22)) P.run(0.2)
		says("BRACE HOLD THE BOARDS", "a boarded window, just hit")
		P.tap("E") P.run(0.7)
		want(Interact.bracing == win and next(ws.brace) ~= nil, "couldn't hold the window")
		P.shot("holding the window", 130)
		-- shut and quiet, crouched, tired, one arm gone: how much of you there is
		for _, x in { { 0, 0 }, { 0.5, 0 }, { 1, 0 }, { 1.2, 0 }, { 0.5, 1 } } do
			Body.effort, Body.strain, Body.arm, me.arm = x[1], 9, x[2], x[2]
			P.run(0.5)
			local k = ws.brace[e.player] or 0
			P.say(string.format("effort %.1f, arm %.1f: strength %.2f, lets through %.0f%%, button %s", x[1], x[2], k, 100 * (1 - 0.8 * k), c()))
		end
	elseif process.env.PART == "looks" then
		-- each way of holding it, for looking at: bare hands, tools short and long, boards, a door that's had enough
		local front, s = Doors.by[101], Openings.by[101]
		local at = front.at.Position + V.new(0, 4.4, 0)
		local function lean(name)
			e.cx = "server" Openings.bash(s, 24, V.new(1.5, 14, 24))
			P.tap("E") P.run(0.9)
			P.shot(name, 130)
			e:key("S", true) P.run(0.3) e:key("S", false)
		end
		P.put(1.5, 11.5) P.face(at) P.run(0.4)
		for _, h in { 90, 60, 35, 12 } do s.health = h + 24 lean("bare hands, door at " .. h) end
		s.health = 100
		hold("hammer") P.face(at) lean("hammer")
		hold("bat") P.face(at) lean("bat")
		for k = 1, 3 do local slot = Openings.hold(s, me.pos) for _ = 1, 4 do Openings.blow(s, slot, 1, 1) end end
		hold("crowbar") P.face(at) lean("crowbar on three boards")
		hold(nil) P.face(at) lean("bare hands on three boards")
		-- looking down at yourself doing it
		e.cx = "server" Openings.bash(s, 24, V.new(1.5, 14, 24)) P.tap("E") P.run(0.6)
		Body.pitch = -1.05 P.run(0.6) P.shot("looking down", 130)
	else
		-- how long each thing lasts
		local kind = process.env.KIND or "doorman"
		local K = Brain.KINDS[kind]
		local spots = {
			-- opening, where you stand, where it is
			{ 101, V.new(1.5, 0, 12.4), V.new(1.5, 14, 19) }, { 102, V.new(16.4, 0, -12.4), V.new(16.4, 14, -19) },
			{ 117, V.new(-7.6, 0, -4), V.new(-1, 14, -4) }, { 115, V.new(7.6, 0, 7), V.new(1, 14, 7) },
		}
		local set = { { "nothing", 0, false }, { "your shoulder", 0, true }, { "two boards", 2, false }, { "two boards and your shoulder", 2, true } }
		if process.env.MORE then set = { { "four boards", 4, false }, { "one board and your shoulder", 1, true }, { "three boards and your shoulder", 3, true }, { "four boards and your shoulder", 4, true } } end
		for i, how in set do
			local id, stand, from = spots[i][1], spots[i][2], spots[i][3]
			local s, w = Openings.by[id], Doors.by[id]
			Openings.swing(s, 0, 1)
			well()
			P.put(stand.X, stand.Z)
			P.face(w.at.Position + V.new(0, 4.4, 0))
			for _ = 1, how[2] do local slot = Openings.hold(s, me.pos) for _ = 1, 4 do Openings.blow(s, slot, 1, 1) end end
			P.run(0.6)
			if how[3] then
				-- you've heard it coming
				if how[2] > 0 then P.tap("E") else e:key("E", true) P.run(0.6) e:key("E", false) end
				P.run(0.8)
				want(Interact.bracing == w, "couldn't brace with " .. how[1])
			end
			local hits, t0, next_ = 0, P.clock, P.clock + 0.4
			local trace = {}
			local rng = Random and Random.new(7) or nil
			local seed = 7
			local function r() seed = (seed * 16807) % 2147483647 return seed / 2147483647 end
			while Openings.shut(s) and P.clock - t0 < 100 do
				if P.clock >= next_ then
					hits += 1
					e.cx = "server"
					Openings.bash(s, K.bash * (0.8 + 0.4 * r()), from)
					next_ = P.clock + K.bashEvery * (0.75 + 0.65 * r())
					if hits % (if kind == "doorman" then 2 else 8) == 1 then table.insert(trace, string.format("%.0f/%.2f", s.health, s.brace[e.player] or 0)) end
				end
				P.run(P.dt)
				if how[3] and hits > 1 and not Interact.bracing and Openings.shut(s) then want(false, "you came off it after hit " .. hits) P.tap("E") P.run(0.3) end
				if hits == 5 and P.clock - next_ + K.bashEvery < 0.1 and not trace.shot then trace.shot = true P.shot(how[1], 130) end
			end
			P.say(string.format("%s at a door with %s: %s after %.0f s and %d blows; effort %.2f; health/strength %s", kind, how[1], if Openings.shut(s) then "STILL SHUT" else "through", P.clock - t0, hits, Body.effort, table.concat(trace, " ")))
			if Interact.bracing then e:key("S", true) P.run(0.3) e:key("S", false) end
		end
	end
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
