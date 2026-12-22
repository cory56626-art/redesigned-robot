-- the siege again, but only the part where blows stop landing: long after the knot breaks, with a crowd about
return function(P)
	local e, V = P.e, P.V
	local Body, Hands, Herd = P.client("Body"), P.client("Hands"), P.client("Herd")
	local People, Brain, Director = P.server("People"), P.server("Brain"), P.server("Director")
	Director.calm = true
	for _, w in Brain.all do Brain.remove(w) end
	local me = People.all[e.player]
	me.slots = { { name = "bat", wear = 1 } }
	me.hand = 1
	People.sendBag(me)
	P.put(-6, -14)
	P.run(0.5)
	local sent, struck = 0, 0
	local hit = Herd.hit
	Herd.hit = function(...) sent += 1 return hit(...) end
	local real = Brain.struck
	Brain.struck = function(...) struck += 1 return real(...) end
	local sweep = Herd.sweep
	local tries, got = 0, 0
	local loud = false
	Herd.sweep = function(a, b, c, d, ...)
		tries += 1
		local r = sweep(a, b, c, d, ...)
		if r then got += 1 end
		if loud then
			local s = Hands.swing
			local o for _, x in Herd.all do if not x.dead then o = x end end
			local w = o.w.rig.world
			local ix = o.w.rig.index
			local cam = Body.cf
			local function rel(p) local q = cam:PointToObjectSpace(p) return string.format("(%.1f %.1f %.1f)", q.X, q.Y, q.Z) end
			P.say(string.format("    th %.2f d(%.1f %.1f) tip %s mid %s | chest %s head %s hips %s | %s", s.theta, s.d.X, s.d.Y, rel(b), rel(d), rel(w[ix.Chest].Position), rel(w[ix.Head].Position), rel(w[ix.Pelvis].Position), r and ("HIT " .. r.where) or "-"))
		end
		return r
	end
	local walls = {}
	e.signal(e.unwrap(Hands.struck), "Event"):Connect(function(what) if what ~= "flesh" then local n = what.Name walls[n] = (walls[n] or 0) + 1 end end)
	for round = 1, 8 do
		local w = Brain.spawn(if round % 2 == 0 then "resident" else "fresh", "logger", V.new(-8.5, 13.6, -11), V.new(0, 0, -1))
		local swings, last, from, high = 0, -9, P.clock, 0
		sent, struck, tries, got = 0, 0, 0, 0
		table.clear(walls)
		while not w.dead and P.clock - from < 9 do
			me.hp = math.max(me.hp, 60) me.bleed = 0
			local o = Herd.all[w.id]
			if o then P.face(o.pos + V.new(0, 4.6, 0)) end
			if o and o.dist < 6.8 and P.clock - last > 0.8 then
				last = P.clock swings += 1
				loud = false
				if loud then P.say("  swing", swings, "flat", string.format("%.1f", ((o.pos - Body.feet) * V.new(1, 0, 1)).Magnitude), "walls", (next(walls))) end
				e:button(1, true) P.run(0.2) e:button(1, false)
			end
			P.run(1 / 15)
			if o then
				local feet = math.min(o.w.feet[1].at.Y, o.w.feet[2].at.Y)
				high = math.max(high, feet - w.pos.Y)
			end
		end
		P.say(string.format("round %d %s: %s hp %.0f after %.1f s; %d swings, %d sweeps, %d met it, %d sent, %d counted; bat %.2f, id %d, dead about %d, stood up to %.1f above its floor", round, w.kind, if w.dead then "dead" else "ALIVE", w.hp, P.clock - from, swings, tries, got, sent, struck, me.slots[1] and me.slots[1].wear or -1, w.id, Brain.count, high), (function() local t = {} for k, n in walls do table.insert(t, k .. " x" .. n) end return table.concat(t, ", ") end)())
		if not w.dead then
			P.say(string.format("    it's %s at %.1f,%.1f c%d, me %.1f,%.1f,%.1f c%d, legs %d of %d, target %s, prey %s, sure %.2f", w.state, w.pos.X, w.pos.Z, w.cell, Body.feet.X, Body.feet.Y, Body.feet.Z, me.cell, w.leg, #w.legs, tostring(w.target), tostring(w.prey ~= nil), w.sure))
			Brain.remove(w)
		end
	end
end
