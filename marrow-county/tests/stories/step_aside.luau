-- Walk at your dog, on purpose: outside, in rooms, in doorways, at a walk and at a run. It's to be out of the way before you get
-- there, and back with you after. PART: out, rooms, doors, stay, fight
local process = require("@lune/process")
return function(P)
	local e, V = P.e, P.V
	local People, Brain, Dogs, Openings = P.server("People"), P.server("Brain"), P.server("Dogs"), P.server("Openings")
	local Body = P.client("Body")
	P.server("Director").calm = true
	for _, w in Brain.all do Brain.remove(w) end
	local wrong, tried, touched = 0, 0, 0
	local function want(ok, what, ...) if not ok then wrong += 1 P.say("WRONG: " .. what, ...) end end
	local FLAT, UP = V.new(1, 0, 1), V.new(0, 1, 0)
	local me = People.all[e.player]
	me.hp = 1e4
	local breeds = { "mastiff", "shepherd", "cur" }
	local d
	local function dog(i)
		if d then Dogs.leave(e.player) end
		d = Dogs.spawn(breeds[i % #breeds + 1], "tan", me.pos + V.new(3, 0, 3), false, e.player, 330 + i)
		Dogs.active[e.player], Dogs.kennel[e.player] = d, {}
	end
	-- start here, dog there, and walk straight at it (and past it, if there's room)
	local function walkAt(what, from, at, run, secs)
		tried += 1
		P.put(from.X, from.Z) P.face(at + UP * 4)
		me.vel = V.new(0, 0, 0)
		Brain.place(d.w, at) d.trail, d.yieldTo = nil, nil
		d.w.face = ((from - at) * FLAT).Unit
		local dir = ((at - Body.feet) * FLAT).Unit
		local gap = ((at - Body.feet) * FLAT).Magnitude
		e:key("W", true)
		if run then e:key("LeftShift", true) end
		local least, slow, t0 = 99, 0, P.clock
		local went = false
		while P.clock - t0 < (secs or 2.2) do
			P.run(1 / 30)
			P.face(Body.feet + dir * 20 + UP * 4)
			local off = ((d.w.pos - Body.feet) * FLAT)
			least = math.min(least, off.Magnitude)
			if P.clock - t0 > 0.7 and not went and Body.speed < 2 then slow += 1 end
			if ((Body.feet - from) * FLAT):Dot(dir) > gap + 1 then went = true end
		end
		e:key("W", false) if run then e:key("LeftShift", false) end
		local bad = least < 1.9
		if bad then touched += 1 end
		P.say(string.format("%s%s: nearest %.1f, held up %d frames%s", what, run and ", running" or "", least, slow, bad and "  CLOSE" or ""))
		return least, went, slow
	end
	local PART = process.env.PART or "out"
	if PART == "out" then
		for i = 1, 8 do
			dog(i)
			local a = i * math.pi / 4
			local from = V.new(20 + i * 3, 0, 60)
			local least = walkAt("open ground " .. i, from, from + V.new(math.cos(a), 0, math.sin(a)) * 11, i % 2 == 0)
			want(least > 1.9, "bumped into it outside", i, least)
			P.run(2.4)
			want(((d.w.pos - me.pos) * FLAT).Magnitude < 9, "it's come back to you", ((d.w.pos - me.pos) * FLAT).Magnitude)
		end
	elseif PART == "rooms" then
		-- each room big enough to walk across, in the farmhouse and two others
		local Nav = e:require(e.game:GetService("ReplicatedStorage").Shared.Nav, "server")
		local n = 0
		for _, h in Nav.houses do
			if h.id ~= 1 and h.id ~= 14 and h.id ~= 17 then continue end
			local F = P.server("Footing")
			for k, r in h.plan.rooms do
				-- the longest clear walk there is across it, corner to corner or along
				local cell = h.id * 100 + k
				local function ok(p) return Nav.cell(p) == cell and (F.clear(p, V.zero, cell, 1.1) - p).Magnitude < 0.02 and (F.confine(p, cell, 1.1) - p).Magnitude < 0.02 end
				local pts = {}
				for u = 0.12, 0.9, 0.19 do for v = 0.12, 0.9, 0.19 do
					local p = h.cf * V.new(r.x0 + (r.x1 - r.x0) * u, 0, r.z0 + (r.z1 - r.z0) * v)
					if ok(p) then table.insert(pts, p) end
				end end
				local from, at, best = nil, nil, 7
				for _, p in pts do for _, q in pts do
					local m = (p - q).Magnitude
					if m > best and m < 13 then
						local good = true
						for t = 0, 1, 0.1 do good = good and ok(p:Lerp(q, t)) end
						if good then from, at, best = p, p:Lerp(q, 0.75), m end
					end
				end end
				if not from then continue end
				n += 1
				dog(n)
				local least = walkAt(string.format("house %d room %d (%.0f by %.0f)", h.id, cell, r.x1 - r.x0, r.z1 - r.z0), from, at, false, 1.7)
				if least < 1.9 then P.say("   ends", d.w.pos, Body.feet) end
			end
		end
		want(touched <= tried * 0.15, "in the way indoors", touched, tried)
	elseif PART == "doors" then
		-- it's standing in the doorway and you want through
		for i, id in { 117, 115, 101, 114, 116 } do
			local s = Openings.by[id]
			if not s or s.o.kind == "window" then continue end
			dog(i)
			Openings.swing(s, 1, 1) P.run(0.3)
			local n = s.o.normal
			walkAt("doorway " .. id, s.o.pos - n * 7, V.new(s.o.pos.X, me.pos.Y, s.o.pos.Z), false, 2)
			want(d.w.dead == false, "still with us")
		end
		want(touched <= 1, "stood its ground in a doorway", touched, tried)
	elseif PART == "stay" then
		dog(1)
		P.put(-7, 6) P.run(0.3)
		local at = V.new(-11, 13, 6)
		for i = 1, 3 do
			local spot = V.new(20, 0, 60)
			P.put(spot.X - 9, spot.Z) P.run(0.2)
			Brain.place(d.w, spot) d.order, d.orderAt = "stay", d.w.pos
			local post = d.w.pos
			local least = walkAt("told to stay " .. i, spot - V.new(9, 0, 0), spot, i == 2, 2.4)
			want(least > 1.9, "in the way", least)
			P.run(3)
			want(((d.w.pos - post) * FLAT).Magnitude < 1.2 and d.order == "stay", "back where it was told", ((d.w.pos - post) * FLAT).Magnitude, d.order)
		end
	elseif PART == "fight" then
		-- something's after you: it doesn't go being polite about it
		P.put(20, 60) P.run(0.4)
		dog(1)
		local w = Brain.spawn("fresh", "fresh_denim", me.pos + V.new(14, 0, 0), V.new(-1, 0, 0), "wander")
		w.prey, w.sure, w.seen, w.interest = e.player, 1, 0, 100
		Brain.become(w, "hunt", "hunt")
		local hp = w.hp
		for _ = 1, 6 do P.run(1) P.say(w.state, w.prey ~= nil, w.seen, ((w.pos - me.pos) * FLAT).Magnitude, d.defending, d.w.mood, d.w.state) end
		P.say("defended", d.defending, "it has", w.hp, "of", hp)
		want(w.hp < hp or w.dead, "it's still your dog")
	end
	P.say(tried .. " tries, close " .. touched)
	P.say(if wrong == 0 then "step_aside ALL RIGHT" else wrong .. " WRONG")
end
