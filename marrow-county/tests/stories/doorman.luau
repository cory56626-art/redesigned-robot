-- the Doorman's visit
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
	for id, w in Brain.all do Brain.remove(w) end
	me.torch = true
	Director.houses[1].state = "sealed"
	-- the Doorman
	Director.calm = false
	P.put(1.5, 6)
	P.face(V.new(1.5, 18, 15))
	local front = Openings.by[101]
	Openings.swing(front, 0, 1)
	Director.skip(2 * e:require(e.game:GetService("ReplicatedStorage").Shared.Day,"server").CYCLE)
	Director.houses[1].till = -100
	skip(23.6)
	local from = P.clock
	local dm, broke
	local mark = 0
	while P.clock - from < 150 do
		me.hp = 100
		P.run(1 / 15)
		for _, w in Brain.all do if w.kind == "doorman" then dm = w elseif not w.dead and w.cell // 100 == 1 then Brain.remove(w) end end
		if P.clock - mark > (if dm and dm.knocks > 0 then 1.5 else 6) then
			mark = P.clock
			if dm then P.say("doorman", dm.state, "knocks", dm.knocks, string.format("%.1f,%.1f cell %d", dm.pos.X, dm.pos.Z, dm.cell), "door", front.health, front.broken, "me", string.format("%.1f,%.1f cell %d hp %.0f", Body.feet.X, Body.feet.Z, me.cell, me.hp)) end
		end
		if front.broken and not broke then broke = P.clock P.shot("he's in", 130) end
		if broke and P.clock - broke > 12 then break end
	end
	P.shot("twelve seconds on", 130)
	P.say("after", string.format("%.0f s", P.clock - from), dm and dm.state, "hp", me.hp)
end
