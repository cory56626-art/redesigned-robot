-- both hands in the chest: how far they go, how often they go over, what it costs, and what you can do to one that's down
return function(P)
	local e, V = P.e, P.V
	local Body, Herd, Hands = P.client("Body"), P.client("Herd"), P.client("Hands")
	local People, Brain, Director, Items = P.server("People"), P.server("Brain"), P.server("Director"), nil
	local rs = e.game:GetService("ReplicatedStorage")
	Items = e:require(rs.Shared.Items, "server")
	local Traits = e:require(rs.Shared.Traits, "server")
	Director.calm = true
	local me = People.all[e.player]
	local bad = 0
	local function want(ok, what) if not ok then bad += 1 P.say("WRONG:", what) end end
	local function well() me.hp, me.bleed, me.arm, me.ankle, me.bornAt = 100, 0, 0, 0, P.clock Body.effort, Body.pain, Body.daze, Body.loss = 0, 0, 0, 0 end
	local function clean() for _, w in Brain.all do Brain.remove(w) end P.run(0.1) end
	local LOOKS = { fresh = "fresh_denim", resident = "resident_logger", doorman = "doorman" }
	P.put(4, 300)
	P.face(V.new(4, Body.cf.Position.Y, 280))
	P.run(0.3)
	local at0 = Body.feet
	-- one of them, standing or coming at you, and one shove
	local function meet(kind, gap, state)
		clean() well()
		P.put(4, 300)
		P.face(V.new(4, Body.cf.Position.Y, 280))
		local w = Brain.spawn(kind, LOOKS[kind], Body.feet + V.new(0, 0, -gap), V.new(0, 0, 1), state or "wander")
		w.prey, w.sure, w.seen = e.player, 1, 0
		return w
	end
	local WALK = P.dt
	for _, kind in { "fresh", "resident", "doorman" } do
		local down, n, far, cost, buy, hurt = 0, 6, 0, 0, 0, 0
		local stood = 0
		for i = 1, n do
			local w = meet(kind, if kind == "doorman" then 5 else 3.9)
			P.run(0.2)
			local from, hp0, t0 = w.pos, me.hp, P.clock
			local e0 = Body.effort
			P.tap("V", 0.05)
			local most, struck = 0, nil
			local fell = false
			for _ = 1, 45 do
				P.run(1 / 30)
				most = math.max(most, ((w.pos - from) * V.new(1, 0, 1)):Dot(V.new(0, 0, -1)))
				if w.state == "down" then fell = true end
				if me.hp < hp0 and not struck then struck = P.clock - t0 end
			end
			if fell then down += 1 else stood += 1 buy += struck or 1.6 end
			far += most
			cost += 0
			if struck then hurt += 1 end
		end
		P.say(string.format("%-9s back %.1f studs, over %d of %d; standing ones needed %.1f s or more to hit back (%d did within 1.6 s)", kind, far / n, down, n, buy / math.max(stood, 1), hurt))
		if kind ~= "doorman" then want(far / n > 2.2, kind .. " hardly moves") else want(far / n < 1.8 and down == 0, "the Doorman gives way") end
	end
	-- what it costs
	do
		meet("fresh", 4)
		P.run(0.1)
		local list = {}
		for _ = 1, 8 do
			local before = Body.effort
			P.tap("V", 0.05)
			P.run(0.62)
			table.insert(list, string.format("%.2f", Body.effort))
		end
		P.say("effort after each of eight shoves in a row:", table.concat(list, " "))
		clean() well()
		P.tap("V", 0.05) P.run(0.6)
		P.say(string.format("a shove at nothing costs %.2f", Body.effort))
	end
	-- luck, by the server's own sums
	do
		clean()
		local Rng = 0
		local function odds(kind, faceTo, state, vel, power, limp)
			local w = Brain.spawn(kind, LOOKS[kind], me.pos + V.new(0, 0, -3.5), faceTo, "hunt")
			w.state, w.vel, w.limp = state, vel, limp or 0
			local c = 100 * math.min(1, Brain.luck(w, V.new(0, 0, -1), power))
			Brain.remove(w)
			return c
		end
		local at, away, Z = V.new(0, 0, 1), V.new(0, 0, -1), V.zero
		e.cx = "server"
		for _, kind in { "fresh", "resident", "doorman" } do
			P.say(string.format("%-9s goes over: standing %.0f%%, running at you %.0f%%, mid-lunge %.0f%%, reeling %.0f%%, lame %.0f%%, from behind %.0f%%, side-on %.0f%% / %.0f%%, when you're spent %.0f%%", kind,
				odds(kind, at, "hunt", Z, 1), odds(kind, at, "hunt", at * 13, 1), odds(kind, at, "attack", Z, 1), odds(kind, at, "stagger", Z, 1), odds(kind, at, "hunt", Z, 1, 0.8), odds(kind, away, "hunt", Z, 1),
				odds(kind, V.new(1, 0, 0.1).Unit, "hunt", Z, 1), odds(kind, V.new(-1, 0, 0.1).Unit, "hunt", Z, 1), odds(kind, at, "hunt", Z, 0.35)))
		end
		clean()
	end
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
