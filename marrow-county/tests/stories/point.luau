-- Out at the lighthouse: infected and your dog round the keeper's cottage. Whoever goes in at a door has to mean it.
-- PART=doors|fight|dog, N= how many, SEED=, HOUSE= (20)
return function(P)
	local e, V = P.e, P.V
	local env = require("@lune/process").env
	local rs = e.game:GetService("ReplicatedStorage")
	local Nav = e:require(rs.Shared.Nav, "server")
	local People, Director, Brain, Dogs = P.server("People"), P.server("Director"), P.server("Brain"), P.server("Dogs")
	local me = People.all[e.player]
	local HOUSE = tonumber(env.HOUSE or "20")
	Director.calm = true
	local bad = 0
	local function want(ok, ...) if not ok then bad += 1 P.say("WRONG:", ...) end return ok end
	local function clearAll() for _, w in table.clone(Brain.all) do Brain.remove(w) end end
	local house for _, h in Nav.houses do if h.id == HOUSE then house = h end end
	local b = house.built
	local FLAT = V.new(1, 0, 1)
	-- each time something's cell or state changes, and where it was
	local seen, turned = {}, {}
	local function watch(w)
		local s = seen[w.id]
		local now = w.cell .. " " .. w.state .. (if w.passing then " passing" else "")
		if not s then s = { cells = { w.cell }, said = 0 } seen[w.id] = s end
		if s.now ~= now then
			s.now = now
			if env.LOUD then P.say(w.kind, w.id, now, string.format("%.1f, %.1f", (house.inv * w.pos).X, (house.inv * w.pos).Z), "y", string.format("%.1f", w.pos.Y), "sure", string.format("%.1f", w.sure or 0), "prey", w.prey and "me" or "-", "target", w.target and string.format("%.1f, %.1f", (house.inv * w.target).X, (house.inv * w.target).Z) or "-", "legs", #w.legs - w.leg + 1) end
		end
		if s.cells[#s.cells] ~= w.cell and not w.passing then
			table.insert(s.cells, w.cell)
			if #s.cells >= 3 and s.cells[#s.cells - 2] == w.cell then turned[w.id] = (turned[w.id] or 0) + 1 end
		end
	end
	local function at(x, z) local p = house.cf * V.new(x, 0, z) return p end
	local spots = { { -5, 14 }, { -16, -4 }, { 14, 5 }, { 3, -14 }, { -14, 12 }, { 16, -8 }, { 6, 14 }, { -8, -14 } }
	P.run(0.5) clearAll()
	local n = tonumber(env.N or "5")
	local where = env.AT or "-5,20"
	local x, z = where:match("([%-%.%d]+),([%-%.%d]+)")
	local stand = if env.WORLD then V.new(tonumber(x), 0, tonumber(z)) else at(tonumber(x), tonumber(z))
	P.put(stand.X, stand.Z) P.run(0.5)
	P.say("me at", me.pos, "cell", me.cell, "house local", house.inv * me.pos)
	me.hp = 1e6
	local dog
	if env.DOG ~= "0" then
		dog = Dogs.spawn("mastiff", "tan", me.pos + V.new(3, 0, 3), false, e.player, 338)
		Dogs.active[e.player], Dogs.kennel[e.player] = dog, {}
	end
	local kinds = { "resident", "fresh", "resident", "crusted", "fresh", "resident", "searcher", "resident" }
	local list = {}
	for i = 1, n do
		local s = spots[i]
		local k = kinds[i]
		local w = Brain.spawn(k, ({ resident = "resident_farmer", fresh = "fresh_nurse", crusted = "crusted_miller", searcher = "searcher_deputy" })[k], at(s[1] * 1.3, s[2] * 1.3), nil, "wander")
		table.insert(list, w)
	end
	if env.PART == "hunt" then
		-- and one that's after you, with a doorway between you; hurt in the legs, or not
		if dog then Dogs.leave(e.player) dog = nil end
		local got, tried, still = 0, 0, 0
		for i, c in { { "resident", { -5, 14 }, { -5, 3 } }, { "crusted", { -5, 14 }, { -5, 3 } }, { "resident", { -5, 14 }, { -5, 3 }, 1 }, { "crusted", { -5, 14 }, { -5, 3 }, 1 }, { "resident", { -5, 4 }, { -5, 16 }, 1 }, { "crusted", { -6, -4 }, { -6, 4 }, 1 }, { "resident", { 14.5, 5 }, { 4, 5 }, 1 }, { "doorman", { -5, 16 }, { -5, 2 }, 1 } } do
			if env.ONLY and i ~= tonumber(env.ONLY) then continue end
			clearAll()
			local a1, d1 = at(c[2][1], c[2][2]), at(c[3][1], c[3][2])
			P.put(d1.X, d1.Z, d1.Y + 0.1) P.face(a1 + V.new(0, 4, 0)) P.run(0.3)
			for _, s in P.server("Openings").all do if (s.o.pos - house.cf.Position).Magnitude < 20 and s.o.kind == "door" then P.server("Openings").swing(s, 1, 0) end end
			local w = Brain.spawn(c[1], ({ resident = "resident_farmer", fresh = "fresh_nurse", crusted = "crusted_miller", doorman = "doorman" })[c[1]], a1, (d1 - a1) * FLAT, "hunt")
			w.prey, w.sure, w.seen, w.knocks = e.player, 1, 0, 3
			if c[4] then w.limp, w.lame = 1, true end
			local flips, last, was, t, met = 0, nil, nil, 0, false
			me.hp = 1e6
			while t < 14 do
				P.run(0.05) t += 0.05
				local off = ((w.pos - me.pos) * FLAT).Magnitude
				if last then local by = off - last if math.abs(by) > 0.02 then local s = by > 0 if was ~= s then flips += 1 end was = s end end
				last = off
				if w.state == "attack" then met = true break end
			end
			tried += 1
			if met then got += 1 end
			P.say(c[1], if c[4] then "limping" else "", string.format("from %.0f, %.0f to you at %.0f, %.0f:", c[2][1], c[2][2], c[3][1], c[3][2]), if met then "at you after" else "NEVER got there", string.format("%.1f s", t), "changed its mind", flips, "ends", string.format("%.1f, %.1f", (house.inv * w.pos).X, (house.inv * w.pos).Z), w.state)
		end
		want(got == tried, "only", got, "of", tried, "got to you")
		P.say("point:", if bad == 0 then "all right" else bad .. " WRONG")
		return
	end
	if env.PART == "heel" then
		-- your dog, going round the house after you. Does it come, and does it settle once it has?
		local rest, near, all = 0, 0, 0
		local ROUND = { { -5, 16, "out at the front" }, { -7.5, 6.8, "kitchen" }, { -1.2, 5, "the arch" }, { 5.4, 4.4, "sitting room" }, { 6, -2.5, "bedroom" }, { 5.4, 4.4, "sitting room" }, { -3.4, 2.4, "kitchen" }, { -6, -4.5, "store" }, { -15, -4, "out at the back" }, { -20, 8, "round the side" }, { -5, 13, "front step" }, { -5, 10.6, "on the doorstep" }, { -5, 8, "just inside" }, { 14.5, 5, "at the window outside" }, { 26, 23, "off by the rocks" }, { 40, 20, "down the road" } }
		if env.SPOTS then
			-- (or where somebody really stood, as x,z x,z)
			ROUND = {}
			for sx, sz in env.SPOTS:gmatch("([%-%.%d]+),([%-%.%d]+)") do
				local l = house.inv * V.new(tonumber(sx), 0, tonumber(sz))
				table.insert(ROUND, { l.X, l.Z, sx .. "," .. sz })
			end
		end
		for i, s in ROUND do
			local to = at(s[1], s[2])
			for _, o in P.server("Openings").all do if (o.o.pos - house.cf.Position).Magnitude < 20 and o.o.kind == "door" then P.server("Openings").swing(o, 1, 0) end end
			P.put(to.X, to.Z)
			P.run(4)
			local off = ((dog.w.pos - me.pos) * FLAT).Magnitude
			-- standing still for five seconds: how far does it go, and how often does it turn round?
			local far, turns, last, dir = 0, 0, dog.w.pos, nil
			for k = 1, 100 do
				P.run(0.05)
				local by = (dog.w.pos - last) * FLAT
				last = dog.w.pos
				far += by.Magnitude
				if by.Magnitude > 0.04 then if dir and dir:Dot(by.Unit) < -0.2 then turns += 1 end dir = by.Unit end
			end
			all += 1
			if off < 14 then near += 1 end
			if far < 9 then rest += 1 end
			P.say(string.format("%-22s cell %d; dog in %d, %.1f off; then walked %.1f in 5 s, turned round %d", s[3], me.cell, dog.w.cell, off, far, turns), if off >= 14 then "TOO FAR" elseif far >= 9 then "RESTLESS" else "")
		end
		want(near == all, "with you in only", near, "of", all) want(rest == all, "settled in only", rest, "of", all)
		P.say("point:", if bad == 0 then "all right" else bad .. " WRONG")
		return
	end
	if env.PART == "spot" then
		-- you're stood out there somewhere, and one's after you from round the house: how long, and by what sort of a way?
		if dog then Dogs.leave(e.player) dog = nil end
		local got, tried = 0, 0
		for sx, sz in (env.SPOTS or "335,528 341,531 346,518 352,528"):gmatch("([%-%.%d]+),([%-%.%d]+)") do
			P.put(tonumber(sx), tonumber(sz)) P.run(0.3)
			for i, c in { { "resident", -5, 14 }, { "fresh", 14, -2 }, { "resident", -5, 32 }, { "crusted", 6, 14 } } do
				clearAll() me.hp = 1e6
				local w = Brain.spawn(c[1], ({ resident = "resident_farmer", fresh = "fresh_nurse", crusted = "crusted_miller" })[c[1]], at(c[2], c[3]), nil, "hunt")
				local first, walked, back, last, near, t, met = ((w.pos - me.pos) * FLAT).Magnitude, 0, 0, w.pos, 1e9, 0, false
				while t < 25 do
					w.prey, w.sure, w.seen = e.player, 1, 0
					P.run(0.05) t += 0.05
					walked += ((w.pos - last) * FLAT).Magnitude last = w.pos
					local off = ((w.pos - me.pos) * FLAT).Magnitude
					near = math.min(near, off) back = math.max(back, off - near)
					if w.state == "attack" then met = true break end
				end
				tried += 1
				if met then got += 1 end
				P.say(string.format("%-8s to you at %s,%s from %.0f off: %s %.1f s, walked %.0f, went back %.0f; ends %.0f, %.0f %s", c[1], sx, sz, first, if met then "at you after" else "NEVER,", t, walked, back, w.pos.X, w.pos.Z, w.state))
			end
		end
		want(got == tried, "only", got, "of", tried, "got to you")
		P.say("point:", if bad == 0 then "all right" else bad .. " WRONG")
		return
	end
	if env.PART == "chase" then
		-- one that's after your dog, with a doorway between them. How long till they're at each other?
		clearAll()
		local got, tried, longest = 0, 0, 0
		for i, c in { { "resident", { -5, 13 }, { -5, 4 } }, { "fresh", { -5, 13 }, { -5, 4 } }, { "resident", { -15, -4 }, { -6, -4 } }, { "fresh", { -15, -4 }, { -6, -4 } }, { "resident", { -6, -3 }, { -6, 3 } }, { "resident", { -5, 5 }, { -5, 14 } }, { "fresh", { 14.5, 5 }, { 6, 5 } }, { "crusted", { -5, 13 }, { -5, 4 } } } do
			if env.ONLY and i ~= tonumber(env.ONLY) then continue end
			local a1, d1 = at(c[2][1], c[2][2]), at(c[3][1], c[3][2])
			if dog then Dogs.leave(e.player) end
			clearAll()
			-- (you're round the far side of the house: near enough that it all goes on, and nothing to do with it)
			local way = V.new(c[2][1], 0, c[2][2]).Unit * -34
			local s = at(way.X, way.Z)
			P.put(s.X, s.Z) P.run(0.3)
			dog = Dogs.spawn("mastiff", "tan", d1, false, e.player, 338)
			Dogs.active[e.player], Dogs.kennel[e.player] = dog, {}
			dog.order, dog.orderAt = "stay", dog.w.pos
			local w = Brain.spawn(c[1], ({ resident = "resident_farmer", fresh = "fresh_nurse", crusted = "crusted_miller" })[c[1]], a1, (d1 - a1) * FLAT, "wander")
			for _, s in P.server("Openings").all do if (s.o.pos - house.cf.Position).Magnitude < 20 and s.o.kind == "door" then P.server("Openings").swing(s, 1, 0) end end
			dog.noticedUntil = math.huge
			w.game = { dog = dog, t = 0, repath = 9, near = 16, rush = true }
			local flips, last, was, hp, t, met = 0, nil, w.pos, dog.w.hp, 0, false
			while t < 9 do
				P.run(0.05) t += 0.05
				local off = ((w.pos - dog.w.pos) * FLAT).Magnitude
				-- (nearer, or further off?)
				if last then local by = off - last if math.abs(by) > 0.03 then local s = by > 0 if was ~= s then flips += 1 end was = s end end
				last = off
				if env.LOUD and (t * 20 + 0.5) // 1 % 5 == 0 then P.say("   ", w.state, w.cell, w.passing, w.game ~= nil, string.format("%.1f, %.1f y %.1f", (house.inv * w.pos).X, (house.inv * w.pos).Z, w.pos.Y), "legs", #w.legs - w.leg + 1, "dog", string.format("%.1f, %.1f y %.1f", (house.inv * dog.w.pos).X, (house.inv * dog.w.pos).Z, dog.w.pos.Y), "way", w.legs[w.leg] and w.legs[w.leg].way ~= nil, "faults", w.faults, "still", Brain.still, "t", string.format("%.2f", w.t), "prey", w.prey ~= nil, w.woke and w.woke.what, "ghost", me.ghost, "pace", w.pace, "vel", string.format("%.1f", w.vel.Magnitude), "aside", w.aside and tostring(house.inv * w.aside), "leg", w.legs[w.leg] and tostring(house.inv * w.legs[w.leg].at), "dog", dog.w.cell, "shut", next(P.server("Openings").all) and (function() local s = "" for _, o in P.server("Openings").all do if (o.o.pos - house.cf.Position).Magnitude < 20 and P.server("Openings").shut(o) then s ..= o.o.id .. " " end end return s end)()) end
				if dog.w.hp < hp or w.hp < w.k.hp then met = true break end
			end
			tried += 1
			if met then got += 1 end
			longest = math.max(longest, t)
			P.say(c[1], string.format("from %.0f, %.0f to your dog at %.0f, %.0f:", c[2][1], c[2][2], c[3][1], c[3][2]), if met then "at it after" else "NEVER in", string.format("%.1f s", t), "changed its mind", flips, "ends", string.format("%.1f, %.1f", (house.inv * w.pos).X, (house.inv * w.pos).Z), w.state)
		end
		want(got == tried, "only", got, "of", tried, "got to it")
		P.say("point:", if bad == 0 then "all right" else bad .. " WRONG")
		return
	end
	local hp0 = {} for _, w in list do hp0[w] = w.hp end
	local t0 = P.clock
	while P.clock - t0 < tonumber(env.SECS or "30") do
		P.run(0.05)
		for _, w in list do if not w.dead then watch(w) end end
		if dog then watch(dog.w) end
		me.hp = 1e6
	end
	for _, w in list do P.say(w.kind, w.id, if w.dead then "dead" else w.state, "hp", hp0[w], "->", w.hp, "turned back", turned[w.id] or 0, "ended", w.cell, string.format("%.1f off me", ((w.pos - me.pos) * FLAT).Magnitude)) end
	if dog then P.say("dog", dog.order, dog.w.state, "turned back", turned[dog.w.id] or 0, "in", dog.w.cell, string.format("%.1f off me", ((dog.w.pos - me.pos) * FLAT).Magnitude)) end
	for id, k in turned do want(k < 3, id, "went in and out", k, "times") end
	P.say("point:", if bad == 0 then "all right" else bad .. " WRONG")
end
