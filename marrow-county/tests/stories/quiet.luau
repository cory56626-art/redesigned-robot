-- the moment a siege is over: do they all stop, stand there, and go? And does the one you wake come for you all the same?
return function(P)
	local e, V = P.e, P.V
	local Herd = P.client("Herd")
	local People, Brain, Director, World, Noise = P.server("People"), P.server("Brain"), P.server("Director"), P.server("World"), P.server("Noise")
	local me = People.all[e.player]
	local bad = 0
	local function want(ok, what) if not ok then bad += 1 P.say("WRONG:", what) end end
	Director.calm = true
	for _, w in Brain.all do Brain.remove(w) end
	P.put(0.6, 24) P.face(V.new(0, 16, 60)) P.run(0.6)
	e.cx = "server"
	Director.strike(1, 1000, World.knots[1].prop.CFrame.Position)
	me.visible = 0
	local all = {}
	for i, at in { V.new(-9, 12, 52), V.new(2, 12, 60), V.new(13, 12, 50), V.new(22, 12, 66) } do
		local kind = i == 3 and "resident" or i == 4 and "crusted" or "fresh"
		local w = Brain.spawn(kind, ({ "fresh_denim", "fresh_nurse", "resident_logger", "crusted_miller" })[i], at, V.new(0, 0, -1), "wander")
		w.siege, w.home = true, World.houses[1].Position
		w.k = table.clone(w.k) w.k.sight = 0
		all[i] = w
	end
	P.run(1.4)
	P.shot("on their way", 60)
	for i, w in all do P.say(w.look, w.state, "off", math.floor((w.pos - me.pos).Magnitude)) end
	e.cx = "server"
	Director.houses[1].till = 0
	P.run(0.6)
	want(Director.houses[1].state == "open", "it isn't over: " .. Director.houses[1].state)
	local at = {}
	for i, w in all do at[i] = w.pos want(w.state == "still" or w.state == "attack", w.look .. " hasn't stopped: " .. w.state) end
	P.run(0.8)
	P.shot("it's gone quiet", 60)
	P.run(1.4)
	for i, w in all do want((w.pos - at[i]).Magnitude < 0.5, w.look .. " moved while it was standing there") end
	P.shot("still standing there", 60)
	-- a hammer, now, would be a mistake; but only what's near enough to hear it
	P.run(4)
	P.shot("going", 60)
	for i, w in all do
		local d = (w.pos - at[i]) * V.new(1, 0, 1)
		P.say(w.look, w.state, w.leave and "leaving" or "", string.format("%.0f gone, %s", d.Magnitude, d:Dot(at[i] - me.pos) > 0 and "away" or "nearer"))
		want(w.leave, w.look .. " isn't leaving")
	end
	P.say(bad == 0 and "ALL RIGHT" or bad .. " WRONG")
end
