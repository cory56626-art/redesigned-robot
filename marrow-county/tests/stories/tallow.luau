-- the town, from inside somebody's head. PART=street (walking in by day), night (the lamps), shop (going in, taking things),
-- bell (ringing it), hold (keeping the Marsh House), picture (the Orpheum)
return function(P)
	local e, V = P.e, P.V
	local process = require("@lune/process")
	local rs = e.game:GetService("ReplicatedStorage")
	local Body, Goal, Hud, Interact, Herd, Ear, Ambience, Sky = P.client("Body"), P.client("Goal"), P.client("Hud"), P.client("Interact"), P.client("Herd"), P.client("Ear"), P.client("Ambience"), P.client("Sky")
	local People, Openings, Brain, Director, World, Noise = P.server("People"), P.server("Openings"), P.server("Brain"), P.server("Director"), P.server("World"), P.server("Noise")
	local Day = e:require(rs.Shared.Day, "server")
	local Plans, Plan = e:require(rs.Shared.Plans, "server"), e:require(rs.Shared.Plan, "server")
	local T = P.Land.TOWN
	local me = People.all[e.player]
	local bad = 0
	local function want(ok, what) if not ok then bad += 1 P.say("WRONG:", what) end end
	local function clean() e.cx = "server" for _, w in Brain.all do Brain.remove(w) end P.run(0.1) end
	local last = nil
	local was = Hud.goal
	Hud.goal = function(head, line, secs) last = head P.say("   GOAL:", head, "|", line) return was(head, line, secs) end
	local hint = Hud.hint
	Hud.hint = function(line, ...) P.say("   tip:", line) return hint(line, ...) end
	local heard = {}
	local play = Ear.play
	Ear.play = function(name, ...) heard[name] = (heard[name] or 0) + 1 return play(name, ...) end
	local function sounds(note)
		local out = {}
		for n, c in heard do table.insert(out, n .. " " .. c) end
		table.sort(out)
		P.say(note .. ": " .. table.concat(out, ", "))
		heard = {}
	end
	local function skip(hour) Director.began -= Day.untilHour(e.now + 1000 - Director.began, hour) e.workspace:SetAttribute("Began", Director.began) end
	local function told(head, secs)
		local t0 = P.clock
		while last ~= head and P.clock - t0 < (secs or 4) do P.run(0.2) end
		want(last == head, string.format("wanted %q, it says %q", head, tostring(last)))
		P.run(1)
	end
	-- a place in the street, or on the floor of a building in its own drawing's terms
	local function out(u, v) P.put(T.X + u, T.Z + v, P.Land.height(T.X + u, T.Z + v) + 3.4) end
	local ids = {}
	for i, p in Plans do ids[p.name] = i end
	local function within(name, x, z)
		local p = Plans[ids[name]]
		local c = Plan.stand(p, P.Land.height(p.x, p.z)) * V.new(x, 0, z)
		P.put(c.X, c.Z, c.Y + 3)
		return c
	end
	local function spot(name, x, y, z)
		local p = Plans[ids[name]]
		return Plan.stand(p, P.Land.height(p.x, p.z)) * V.new(x, y, z)
	end
	local part = process.env.PART or "street"
	if part ~= "street" then Director.calm = true end
	if part == "street" then
		out(-160, 6) P.face(V.new(T.X, 24, T.Z))
		P.run(1) P.shot("the way in", 220)
		e:key("W", true)
		for i = 1, 26 do
			P.run(1)
			P.face(V.new(T.X + (i > 13 and 150 or 0), 23, T.Z + (i > 9 and 9 or -9)))
			if i % 4 == 0 then P.shot(string.format("%d s along", i), 200) end
		end
		e:key("W", false)
		sounds("walking in")
		P.say("room", string.format("%.2f s, %.0f dB, %.0f hz", Ear.room.ring, Ear.room.wet, Ear.room.top), "gust", Ambience.gust, "voices", Ear.count())
		P.say(P.herd())
		want((heard.x or 0) == 0, "")
	elseif part == "night" then
		skip(22) clean()
		for i, at in { { -120, 2, 0, -6 }, { -70, -4, 0, 0 }, { -14, 2, 60, 10 }, { 30, -12, 72, 14 }, { 8, 30, 0, -60 }, { 2, -60, 0, -100 } } do
			out(at[1], at[2]) P.face(V.new(T.X + at[3], 26, T.Z + at[4])) P.run(4)
			local n, on = 0, 0
			for _, x in e.game:GetService("CollectionService"):GetTagged("Lamp") do local l = x:FindFirstChildWhichIsA("Light") n += 1 if l.Enabled and l.Brightness > 0.2 then on += 1 end end
			P.say(string.format("lamps lit %d of %d, dark %.2f, hum %.2f, thick %.2f", on, n, Sky.dark, Sky.hum, Ambience.thick))
			P.shot("night " .. i, 200)
		end
		sounds("at night")
		P.run(20)
		sounds("twenty seconds on")
	elseif part == "shop" then
		clean() skip(10)
		within("hollis", 0, 21) P.face(spot("hollis", 0, 5, 0)) P.run(1)
		P.shot("at the door", 120)
		P.say("choice", Interact.choice and Interact.choice.verb, Interact.choice and Interact.choice.label)
		e:key("W", true) P.run(0.5) e:key("W", false)
		if Interact.choice and Interact.choice.verb == "OPEN" then P.tap("E") P.run(1.2) end
		e:key("W", true) P.run(1.6) e:key("W", false)
		P.say("inside?", Ambience.house, "at", Body.feet)
		want(Ambience.house == ids.hollis, "didn't get in through the front door")
		P.shot("inside", 90)
		within("hollis", 9.4, 4.4) P.face(spot("hollis", 9.4, 3.6, 1.2)) P.run(0.6)
		P.say("choice", Interact.choice and Interact.choice.verb, Interact.choice and Interact.choice.label)
		P.shot("the counter", 60)
		P.tap("E") P.run(1)
		want(me.slots[1] and me.slots[1].name == "hammer", "no hammer: " .. tostring(me.slots[1] and me.slots[1].name))
		for _, w in { { "bell", 0, 6 }, { "drug", 0, 4 }, { "pruitt", 0, 6 }, { "clinic", 0, 4 }, { "dunmore", 0, 4 }, { "church", 0, 0 }, { "sheriff", -4, 8 }, { "marsh", 0, 8 }, { "mill", -4, 5 }, { "orpheum", 0, 18 } } do
			within(w[1], w[2], w[3]) P.face(spot(w[1], w[2] + 4, 4, w[3] - 9)) P.run(1.4)
			P.say(w[1], "house", Ambience.house, string.format("rings %.2f s at %.0f dB, top %.0f, lets in %.2f", Ear.room.ring, Ear.room.wet, Ear.room.top, Ambience.leak))
			want(Ambience.house == ids[w[1]], "not in the " .. w[1])
			P.shot(w[1], 90)
		end
	elseif part == "picture" then
		clean() skip(14)
		within("orpheum", 0, 26) P.face(spot("orpheum", 0, 12, 23)) P.run(1) P.shot("under the marquee", 150)
		within("orpheum", 0, 9) P.face(spot("orpheum", 0, 7, -16)) P.run(3) P.shot("the picture", 90)
		within("orpheum", 3, -8) P.face(spot("orpheum", 0, 9, 11)) P.run(1) P.shot("the machine", 90)
		local l = nil
		for _, x in e.game:GetService("CollectionService"):GetTagged("Picture") do l = x:FindFirstChildWhichIsA("Light") end
		P.say("its light", l and l.Brightness)
		sounds("at the picture")
		e.cx = "server"
		local s = Noise.steady[1]
		P.say("machine", s and s.at, s and s.level, s and s.house)
		-- can the audience hear a careful step in there?
		local w = Brain.spawn("resident", "resident_logger", spot("orpheum", -9, 0.2, -3), V.new(0, 0, 1), "still")
		P.run(0.5)
		local before = w.interest
		e.cx = "server"
		Noise.emit(spot("orpheum", 4, 1, -3), 46, 0.3, e.player, "step") P.run(0.3)
		P.say("a walking step, thirteen studs off, under the machine: interest", before, "->", w.interest, w.state)
	elseif part == "bell" then
		skip(12)
		-- nobody can hurt you while you count them
		People.hurt = function() end
		within("church", 1.4, 16) P.face(spot("church", 3.3, 5, 14)) P.run(2.5)
		P.say("choice", Interact.choice and Interact.choice.verb, Interact.choice and Interact.choice.label)
		P.shot("the rope", 60)
		P.say("before:", P.herd())
		want(Interact.choice and Interact.choice.verb == "RING IT", "the rope isn't what's offered")
		e:key("E", true) P.run(2.2) e:key("E", false)
		P.run(1)
		want((heard.Bell or 0) > 0, "no bell")
		P.shot("rung", 60)
		sounds("after ringing")
		out(-60, -60) -- out of it, to watch
		local function near() local n, m = 0, 0 for _, w in Brain.all do if not w.dead then m += 1 if (w.pos - spot("church", 0, 0, 0)).Magnitude < 70 then n += 1 end end end return n, m end
		for i = 1, 8 do
			P.run(6)
			local n, m = near()
			P.say(string.format("%d s on: %d of %d near the church; you've %d left", i * 6, n, m, me.hp))
		end
	elseif part == "hold" then
		clean() skip(9)
		out(-160, 6) P.run(1)
		told("FIND SOMEWHERE TO HOLD", 8)
		within("marsh", 0, 8) told("FIND A HAMMER")
		People.give(me, "hammer", 1)
		told("FIND PLANKS AND NAILS")
		People.give(me, "plank", 4) People.give(me, "nails", 12)
		within("marsh", 8, -12)
		told("BOARD UP ROOM THREE")
		P.shot("room three", 60)
		e.cx = "server"
		local id = ids.marsh
		for _, g in Plans[id].lair.hold do
			local s = Openings.by[id * 100 + g]
			for _ = 1, 2 do
				local slot = Openings.hold(s, spot("marsh", 8, 1, -12))
				if slot then for _ = 1, 40 do if not Openings.blow(s, slot, 1, 1) then break end end end
			end
		end
		P.face(World.knots[id].prop.CFrame.Position)
		told("BREAK THE KNOT") P.shot("the knot", 60)
		e.cx = "server"
		Director.strike(id, 1000, World.knots[id].prop.CFrame.Position)
		told("KEEP THEM OUT")
		for i = 1, 3 do P.run(6) P.say(P.herd()) end
		P.shot("holding", 60)
		clean()
		e.cx = "server"
		Director.houses[id].till = 0
		clean()
		told("PACK THE CRACK", 8)
		P.face(World.knots[id].crack[1].CFrame.Position) P.run(0.5)
		P.say("choice", Interact.choice and Interact.choice.verb, Interact.choice and Interact.choice.label)
		e.cx = "server"
		Director.seal(id)
		P.run(3)
		P.say("state", Director.houses[id].state, "bed", People.beds[id])
		want(People.beds[id] ~= nil, "no bed in the Marsh House")
		-- and the next thing is the sheriff's, or the farmhouse
		P.run(4)
		P.say("goal now", last)
		-- dying brings you back here, not to the road
		e.cx = "server"
		me.bornAt = 0
		out(-60, 0)
		e.cx = "server"
		People.hurt(me, 500, me.pos + V.new(0, 0, -4), "claw")
		P.run(9)
		me = People.all[e.player]
		P.say("came round at", me.pos)
		want((me.pos - spot("marsh", 0, 0, 0)).Magnitude < 30, "didn't wake in the Marsh House")
	end
	P.say(bad == 0 and "ALL RIGHT" or bad .. " WRONG")
end
