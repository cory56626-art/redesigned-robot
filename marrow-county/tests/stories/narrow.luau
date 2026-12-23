-- every kind in every room, the Doorman in the narrowest of them: nothing trips, everyone stays put in their room, the
-- clock runs, and what each screen shows is where each one really is
return function(P)
	local e, V = P.e, P.V
	local Body, Herd = P.client("Body"), P.client("Herd")
	local People, Brain, Director, World = P.server("People"), P.server("Brain"), P.server("Director"), P.server("World")
	local Nav = e:require(e.game:GetService("ReplicatedStorage").Shared.Nav, "server")
	local Openings = P.server("Openings")
	Director.calm = true
	local me = People.all[e.player]
	local faults, said = 0, nil
	local rounds = tonumber(P.rounds or "1")
	Brain.fault = function(what) faults += 1 said = said or what end
	for _, o in Openings.all do if o.o.kind == "door" then Openings.swing(o, 1, 1) end end
	for _, w in Brain.all do Brain.remove(w) end
	local quarter = tonumber(require("@lune/process").env.QUARTER or "0") :: number -- (a fourth of the houses, if it's asked for)
	for n, h in Nav.houses do
		if quarter > 0 and n % 4 ~= quarter % 4 then continue end
		for i, room in h.plan.rooms do
			for _, w in Brain.all do Brain.remove(w) end
			local cell = h.id * 100 + i
			local mid = h.cf * V.new((room.x0 + room.x1) / 2, 0, (room.z0 + room.z1) / 2)
			P.put(mid.X, mid.Z)
			P.run(0.2)
			local list = {}
			for k, kind in { "doorman", "resident", "fresh" } do
				local at = h.cf * V.new((room.x0 + room.x1) / 2 + (k - 2) * 0.8, 0, (room.z0 + room.z1) / 2 + (k - 2) * 0.6)
				table.insert(list, Brain.spawn(kind, if kind == "doorman" then "doorman" elseif kind == "fresh" then "fresh_denim" else "resident_logger", at, V.new(0, 0, 1)))
			end
			local hour, before = Director.hour, faults
			local worst, out, moved = 0, 0, 0
			local from = {}
			for _, w in list do from[w] = w.pos end
			for _ = 1, 60 do
				me.hp, me.bleed = 100, 0
				P.run(1 / 15)
				for _, w in list do
					local o = Herd.all[w.id]
					if not w.dead then
						local gap = if o then ((o.w.x - w.pos) * V.new(1, 0, 1)).Magnitude else 0
						if not o then out += 1 else worst = math.max(worst, gap) end
						if o and gap > 4 and not w.told then
							w.told = true
							local n = o.snaps[#o.snaps]
							P.say("   FAR", w.kind, w.state, "server", w.pos, "vel", w.vel, "slide", w.slide, "cell", w.cell, "passing", w.passing, "| place", o.pos, "vel", o.vel, "| walker r", o.w.r, "rv", o.w.rv, "d", o.w.d, "sway", o.w.sway, "walking", o.w.walking, "loose", o.w.pts ~= nil, "rise", o.w.rise, "| last word", n and (e.now + 1000) % 4096 - n.t, n and n.pos, n and n.state, "level", o.level)
						end
						moved = math.max(moved, (w.pos - from[w]).Magnitude)
					end
				end
			end
			P.say(string.format("%-12s faults %d, clock ran %.3f h, not on the screen %d, furthest a body is from where it is %.1f, moved %.1f", room.name, faults - before, Director.hour - hour, out, worst, moved))
		end
	end
	if said then P.say("first fault:", string.sub(said, 1, 300)) end
	P.say(if faults == 0 then "NOTHING TRIPPED" else "FAULTS " .. faults)
end
