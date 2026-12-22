-- break the knot by hand, hold out, seal it; then the Doorman
return function(P)
	local e = P.e
	local V = P.V
	local Body, Hands, Interact, Doors, Herd, Hud, Sky, Amb = P.client("Body"), P.client("Hands"), P.client("Interact"), P.client("Doors"), P.client("Herd"), P.client("Hud"), P.client("Sky"), P.client("Ambience")
	local People, Openings, Brain, Director, World = P.server("People"), P.server("Openings"), P.server("Brain"), P.server("Director"), P.server("World")
	local me = People.all[e.player]
	local hour = tonumber(P.hour or "19")
	local function skip(to)
		local Day = e:require(e.game:GetService("ReplicatedStorage").Shared.Day, "server")
		local now = (e.now + 1000) - Director.began
		local s = Day.untilHour(now, to)
		Director.began -= s
		e.workspace:SetAttribute("Began", Director.began)
		P.run(0.6)
		P.say("skipped to", Director.hour, "day", Director.day, "dark", People.dark, "client hour", Sky.hour)
	end
	local function c() local x = Interact.active or Interact.choice return x and (x.verb .. " " .. x.label) or "nothing" end
	-- a clean house, for now
	for id, w in Brain.all do Brain.remove(w) end
	me.slots = { { name = "sledge", wear = 1 } }
	me.hand = 1
	me.torch = true
	People.sendBag(me)
	local k = World.knot
	P.say("knot at", k.Position, "size", k.Size)
	P.put(-3.5, -2)
	P.face(k.Position)
	P.run(1.5)
	P.say("near the knot", Body.feet, "sees", c(), "leak", Amb.leak)
	P.shot("the knot", 130)
	skip(21)
	Body.light = true
	P.run(0.5)
	P.shot("by night", 130)
	local swings, from = 0, P.clock
	while Director.houses[1].state == "knot" and P.clock - from < 60 do
		P.face(k.Position + V.new(math.sin(swings) * 0.8, 1, 0))
		local d = (k.Position - Body.feet) * V.new(1, 0, 1)
		if d.Magnitude > 8.2 then
			e:key("W", true) P.run(0.2) e:key("W", false)
		end
		e:button(1, true)
		P.run(0.45)
		e:button(1, false)
		if swings == 1 then for i = 1, 4 do P.run(0.12) P.shot("strike " .. i, 130) end else P.run(1.1) end
		swings += 1
	end
	P.say("knot:", Director.houses[1].state, math.floor(Director.houses[1].knot), "after", swings, "swings,", string.format("%.0f s", P.clock - from))
	P.shot("broken", 130)
	P.run(4)
	P.say("heard:", P.herd())
	-- hold it: stand in the hall with a bat and hit what comes in
	me.slots = { { name = "bat", wear = 1 } }
	People.sendBag(me)
	local last, seen = -9, 0
	from = P.clock
	local mark = 0
	while Director.houses[1].state == "siege" and P.clock - from < 200 do
		me.hp = math.max(me.hp, 60)
		me.bleed = 0
		local best
		for _, o in Herd.all do
			if not o.dead and o.dist < 12 and (not best or o.dist < best.dist) then best = o end
		end
		if best then
			P.face(best.pos + V.new(0, 4.6, 0))
			if best.dist < 6.8 and P.clock - last > 0.8 then
				last = P.clock
				e:button(1, true) P.run(0.2) e:button(1, false)
			end
		end
		P.run(1 / 15)
		if P.clock - mark > 25 then
			mark = P.clock
			P.say("siege", string.format("%.0f s", P.clock - from), "living", Brain.count, P.herd())
			P.shot("siege", 130)
		end
	end
	P.say("house:", Director.houses[1].state, "after", string.format("%.0f s", P.clock - from))
	Director.calm = true
	for id, w in Brain.all do Brain.remove(w) end
	P.put(-3.5, -2)
	P.face(k.Position)
	P.run(1)
	P.say("sees", c(), "house", Interact.house[1] and Interact.house[1].state)
	e:key("E", true)
	P.run(3.5)
	P.shot("sealing", 130)
	P.run(2)
	e:key("E", false)
	P.run(0.5)
	P.say("house:", Director.houses[1].state, "bed", People.bed ~= nil)
	-- the Doorman
	Director.calm = false
	P.put(1.5, 6)
	P.face(V.new(1.5, 18, 15))
	local front = Openings.by[101]
	Openings.swing(front, 0, 1)
	skip(23.6)
	from = P.clock
	local dm
	while P.clock - from < 150 do
		me.hp = 100
		P.run(1 / 15)
		for _, w in Brain.all do if w.kind == "doorman" then dm = w elseif not w.dead and w.cell // 100 == 1 then Brain.remove(w) end end
		if P.clock - mark > 8 then
			mark = P.clock
			if dm then P.say("doorman", dm.state, "knocks", dm.knocks, string.format("%.0f,%.0f", dm.pos.X, dm.pos.Z), "door", front.health, front.broken) end
		end
		if front.broken then break end
	end
	P.shot("he's in", 130)
	P.run(0.8)
	P.shot("he's in 2", 130)
	P.run(1.2)
	P.shot("he's in 3", 130)
	P.say("after", string.format("%.0f s", P.clock - from), dm and dm.state, "hp", me.hp)
end
