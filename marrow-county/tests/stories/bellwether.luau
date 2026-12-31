-- The Bellwether: he walks the roads with a bell, and whoever hears it falls in behind. PART=walk: feet, and the bell, and
-- letting them by; PART=draw: a noise, and all of them off to see about it; PART=alarm: he's seen you, and he keeps on; PART=crack:
-- what breaks it, and what comes of that; PART=quiet: done without a sound; PART=house: outside, in the yard; PART=days: when
-- he comes, and when he's gone; PART=horn; PART=hand: a bell of your own; PART=ends: how that stops; PART=make: the clapper, the
-- bench, the chest; PART=two: a friend; PART=dog; PART=panel; PART=looks: pictures
local process = require("@lune/process")
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local rs = e.game:GetService("ReplicatedStorage")
	local Body, Herd, Hud, Ear, Toll, Hands, Handbell, Touch = P.client("Body"), P.client("Herd"), P.client("Hud"), P.client("Ear"), P.client("Toll"), P.client("Hands"), P.client("Handbell"), P.client("Touch")
	local Brain, Director, People, Noise, His, Flock, Home = P.server("Brain"), P.server("Director"), P.server("People"), P.server("Noise"), P.server("Bellwethers"), P.server("Flock"), P.server("Home")
	local Bells, Day, Net = e:require(rs.Shared.Bells, "server"), e:require(rs.Shared.Day, "server"), e:require(rs.Shared.Net, "server")
	local Bank, Plates = e:require(rs.Shared.SoundBank, "server"), e:require(rs.Shared.Plates, "server")
	local me = People.all[e.player]
	local part, FLAT = process.env.PART or "walk", V.new(1, 0, 1)
	local bad = 0
	local function want(ok, what, ...) if not ok then bad += 1 P.say("WRONG", what, ...) end end
	local function flat(a, b) return ((a - b) * FLAT).Magnitude end
	local function to(day, hour)
		Director.began = e.now + 1000 - Day.when(day, hour)
		e.workspace:SetAttribute("Began", Director.began)
		P.run(1)
	end
	local function clear() e.cx = "server" for _, w in Brain.all do Brain.remove(w) end P.run(0.1) end
	local function well() me.hp, me.bleed, me.bornAt, me.graced = 100, 0, P.clock - 9, 0 end
	local function ground(x, z) return V.new(x, P.Land.height(x, z), z) end
	-- what there was to hear, and what there was for them to hear
	local played, rung = {}, {}
	local play, emit = Ear.play, Noise.emit
	Ear.play = function(name, where, o) table.insert(played, { t = P.clock, name = name, o = o, at = where }) return play(name, where, o) end
	Noise.emit = function(at, level, c, who, kind) if kind == "toll" or kind == "chime" then table.insert(rung, { t = P.clock, level = level, at = at, kind = kind }) end return emit(at, level, c, who, kind) end
	local function reset() table.clear(played) table.clear(rung) end
	local function count(name) local n = 0 for _, x in played do if x.name == name then n += 1 end end return n end
	local function near(at) for _, o in Herd.all do if o.kind == "bellwether" then return o end end return nil end
	-- him, on a straight bit of the road, with that many behind him, and coming this way
	local function him(n, x, z)
		e.cx = "server"
		local m = His.put(ground(x or 18, z or 300), n)
		want(m, "nowhere to walk")
		return m
	end
	local function where(m) local w = m.w return string.format("%s, %s, %.0f off, %d behind him", m.stage, w.state, flat(w.pos, me.pos), #m.flock.list) end
	-- how far each of them is from where it ought to be
	local function order(m) local far = 0 for i, w in m.flock.list do far = math.max(far, flat(w.pos, m.w.pos)) end return far end
	Director.calm = true
	to(4, 10)
	clear()
	Director.calm = false
	Director.busy = function() return true end -- (nobody else, just now)
	Director.step = function() end

	if part == "walk" then
		for _, n in { "TollWalk", "TollCall", "TollFast", "TollHit", "TollCrack", "TollStill", "Tread", "HandBell" } do want(Bank.sounds[n], "there's no such sound", n) end
		local path = His.route(ground(18, 300))
		want(path and #path > 8, "a road to walk", path and #path)
		if path then P.say(string.format("%d places on it, from %.0f, %.0f to %.0f, %.0f", #path, path[1].X, path[1].Z, path[#path].X, path[#path].Z)) end
		P.put(18, 330)
		well()
		local m = him(4)
		P.say("he's at", string.format("%.0f, %.0f, going to %.0f, %.0f", m.w.pos.X, m.w.pos.Z, m.path[2].X, m.path[2].Z), where(m))
		want(#m.flock.list == 4, "four behind him", #m.flock.list)
		-- well off the road to one side, and down
		local function aside(gap)
			local t = m.path[math.min(m.i + 2, #m.path)]
			local way = ((t - m.w.pos) * FLAT).Unit
			for _, s in { 1, -1 } do
				local at = t + V.new(-way.Z, 0, way.X) * gap * s
				if Brain.clear(at + V.yAxis * 3, t + V.yAxis * 3) then return at end
			end
			return t + V.new(-way.Z, 0, way.X) * gap
		end
		local at = aside(34)
		P.put(at.X, at.Z)
		P.tap("C")
		P.run(3)
		P.face(m.w.pos + V.yAxis * 3)
		reset()
		-- when each foot comes down, and whose
		local last, falls, worst, off = {}, {}, 0, 0
		for i = 1, 400 do
			P.run(0.05)
			well()
			for id, o in Herd.all do
				if o.beat > 0 and not o.hoof and o.vel.Magnitude > 1 then
					local side = o.w.side
					if last[id] and last[id] ~= side then table.insert(falls, { t = P.clock, id = id, side = side, beat = Toll.beats[o.beat].at }) end
					last[id] = side
				end
			end
			worst = math.max(worst, order(m))
			if m.stage ~= "walk" and m.stage ~= "stop" then break end
		end
		-- (a foot down is a whole number of beats, or it's out of step)
		local out, sum, wrong = 0, 0, 0
		for _, f in falls do
			local d = (f.beat + 0.5) % 1 - 0.5
			sum += math.abs(d)
			if math.abs(d) > 0.2 then out += 1 end
			if (math.floor(f.beat + 0.5) + f.side) % 2 ~= 1 then wrong += 1 end
		end
		P.say(string.format("%d feet down, on average %.2f of a beat out; %d of them more than a fifth, %d on the wrong foot. The furthest back was %.0f", #falls, sum / math.max(#falls, 1), out, wrong, worst))
		P.say("bell:", count("TollWalk"), "tread:", count("Tread"), "steps:", count("Step"), where(m))
		want(#falls > 80 and sum / #falls < 0.13 and out < #falls * 0.12, "all in step", #falls)
		want(count("TollWalk") >= 5 and count("TollWalk") <= 8, "the bell, as he goes", count("TollWalk"))
		want(count("Tread") > 15, "and all the feet at once", count("Tread"))
		want(worst < 24, "they keep up", worst)
		want(m.stage ~= "alarm" and me.hp == 100 and #m.flock.list >= 4, "and nobody saw you", where(m))
		for _, w in m.flock.list do want(w.led and w.beat == 1 and not w.prey, "asleep on its feet", w.kind, w.state) end
		P.shot("letting them by", 90)
	end
	if part == "looks" then
		P.put(18, 330)
		well()
		local m = him(4)
		local w = m.w
		local function keep(secs) for _ = 1, math.ceil(secs / 0.05) do P.run(0.05) well() end end
		local function near(note, off, up, fov) local h = w.pos + V.yAxis * (up or 3.6) local f = CF.lookAt(V.zero, w.face) P.shots:take(CF.lookAt(h + f:VectorToWorldSpace(V.new(off.X, off.Y, -off.Z)), h), fov or 50, note, 110) end
		local to_ = m.path[math.min(5, #m.path)]
		P.put(to_.X + 30, to_.Z)
		P.tap("C")
		keep(6)
		P.face(w.pos + V.yAxis * 3)
		near("walking: side", V.new(13, 1, 1)) near("walking: front", V.new(3, 1, 13)) near("walking: behind", V.new(-6, 6, -20), 3, 60) near("the rope", V.new(9, 3, -16), 3, 55)
		P.run(0.35) near("a quarter on", V.new(13, 1, 1)) P.run(0.35) near("half on", V.new(13, 1, 1)) P.run(0.35) near("three quarters", V.new(13, 1, 1))
		P.shot("from off the road", 110)
		-- stopped
		e.cx = "server"
		m.stage, m.t, m.secs, m.toll = "stop", 0, 12, 0
		keep(3.2) near("stopped", V.new(9, 2, 9)) near("all of them, stopped", V.new(-13, 9, -17), 2, 60)
		-- it comes for you, and up it goes
		local at = w.pos + w.face * 9
		P.put(at.X, at.Z)
		P.face(w.pos + V.yAxis * 4)
		e.cx = "server"
		His.rouse(m, me)
		for _ = 1, 100 do P.run(0.05) well() if m.stage == "rear" then break end end
		want(m.stage == "rear", "he goes up", where(m))
		for i, dt in { 0.3, 0.35, 0.3, 0.1, 0.05, 0.05, 0.1, 0.5 } do P.run(dt) well() near("slam " .. i, V.new(15, 1.5, 3), 4, 55) if i == 3 then P.shot("slam, from under it", 90) end end
		P.shot("just after", 90)
		keep(1)
		-- ringing
		m.down = 1e9
		for _ = 1, 160 do P.run(0.05) well() if m.stage == "alarm" and Toll.mode(w.id) == "ring" then break end end
		keep(0.3) near("ringing 1", V.new(3, 2, 14)) keep(0.3) near("ringing 2", V.new(3, 2, 14)) P.shot("ringing", 90)
		near("the ring, from above", V.new(20, 45, 20), 0, 70)
		-- the bell goes
		e.cx = "server"
		Brain.crack(w, "bell", 99)
		Net.Tell:FireAllClients("struck", w.id, "chest", w.face * -8, 1, "hurt", false, e.player, "bell", true)
		keep(0.5) near("broken", V.new(8, 1, 10)) keep(1.5) near("broken, after", V.new(-9, 2, 9)) near("broken, side", V.new(12, 1, 0))
	elseif part == "rings" then
		-- what you see of it, from where you'd be stood
		P.put(18, 330)
		well()
		local m = him(4)
		local w = m.w
		P.run(4)
		local ahead = m.path[math.min(m.i + 3, #m.path)]
		P.put(ahead.X, ahead.Z)
		P.face(w.pos + V.yAxis * 3)
		for i = 1, 200 do P.run(0.05) well() if flat(w.pos, me.pos) < 46 then break end end
		P.say(where(m))
		local n = 0
		for i = 1, 160 do
			P.run(0.05) well()
			local v = Toll.waves[#Toll.waves]
			if v and n < 6 then
				local r = (e.now + 1000 - v.t) % 86400 * Bells.SPEED
				if r > n * 11 + 6 and r < 84 then n += 1 P.face(w.pos + V.yAxis * 2) P.shot(string.format("ring %.0f out, him %.0f", r, flat(w.pos, me.pos)), 110) end
			end
		end
		P.say("felt", Toll.felt, "passed", Toll.passed, where(m))
	elseif part == "left" then
		P.put(18, 330)
		well()
		local m = him(4)
		local w = m.w
		P.run(3)
		e.cx = "server"
		Brain.struck(w, "head", 999, w.face * -4, 10, e.player, "struck")
		Net.Tell:FireAllClients("struck", w.id, "head", w.face * -4, 1, "dead", false, e.player, nil, nil)
		local function near(note, off, up, fov) local h = w.pos + V.yAxis * (up or 2.6) local f = CF.lookAt(V.zero, w.face) P.shots:take(CF.lookAt(h + f:VectorToWorldSpace(V.new(off.X, off.Y, -off.Z)), h), fov or 50, note, 110) end
		for i, dt in { 0.2, 0.3, 0.3, 0.4, 0.3, 1.5 } do P.run(dt) well() near("going " .. i, V.new(10, 2, 9)) end
		near("lying there", V.new(-9, 2, 9)) near("lying there, behind", V.new(3, 5, -11))
	end
	if bad == 0 then P.say("all as it should be") end
	P.say("DONE")
end
