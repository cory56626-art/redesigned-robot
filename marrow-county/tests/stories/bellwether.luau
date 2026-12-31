-- The Bellwether: it walks the roads, and whoever hears it falls in behind. PART=walk: feet, and the bell, and letting them by;
-- PART=still: the ring goes by you, and it feels you or it doesn't; PART=slam; PART=struck: somebody else rings it, and they all
-- lose their feet; PART=draw: a noise, and all of them off to see about it; PART=turn: back through the middle of them;
-- PART=crack: what breaks it, and what comes of that; PART=swing: what it does without; PART=quiet: hushed; PART=fallen: the bell
-- it leaves; PART=house: outside, in the yard; PART=days: when it comes, and when it's gone; PART=horn; PART=hand: a bell of your
-- own; PART=ends: how that stops; PART=make: the clapper, and saving it; PART=two: a friend; PART=dog; PART=panel; PART=looks,
-- PART=rings and PART=left: pictures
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
	if process.env.LOG then
		local Recorder = P.server("FlightRecorder")
		local note = Recorder.note
		Recorder.note = function(who, what, line, ...) P.say("      " .. tostring(what), line) return note(who, what, line, ...) end
	end
	Director.calm = true
	to(4, 10)
	clear()
	Director.calm = false
	Director.busy = function() return true end -- (nobody else, just now)
	local Step = Director.step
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
		keep(0.1) for _, d in e.workspace:GetDescendants() do if d.Name == "Loose" and d:IsA("BasePart") then d.CFrame = CF.new(0, -500, 0) end end -- (nothing falls, in here)
		keep(0.4) near("broken", V.new(8, 1, 10)) keep(1.5) near("broken, after", V.new(-9, 2, 9)) near("broken, side", V.new(12, 1, 0))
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
	-- holding one thing, and nothing the matter with it
	local function hold(name, wear)
		me.slots, me.hand = { People.tool(name, wear or 1) }, 1
		People.sendBag(me)
		P.run(0.9)
	end
	-- a hit, from the front, as your end of it would tell it
	local function hit(w, where, how)
		me.hitDue = 0
		e.cx = "client"
		Net.Act:FireServer("hit", w.id, where or "chest", how or 1, ((w.pos - me.pos) * FLAT).Unit)
		P.run(0.12)
	end
	-- you, so far off him, that way round from the way he's going (degrees), and looking at him
	local function by(m, far, round, exact)
		local f, at = m.w.face, nil
		for _, more in if exact then { 0 } else { 0, 14, -14, 28, -28, 45, -45, 70, -70 } do
			local a = math.rad((round or 0) + more)
			local d = V.new(f.X * math.cos(a) - f.Z * math.sin(a), 0, f.X * math.sin(a) + f.Z * math.cos(a))
			local x = m.w.pos + d * far
			at = at or x
			-- (with nothing in between)
			if Brain.clear(ground(x.X, x.Z) + V.yAxis * 4.8, m.w.pos + V.yAxis * 4) and Brain.clear(ground(x.X, x.Z) + V.yAxis * 2, m.w.pos + V.yAxis * 2) and Body.cast(ground(x.X, x.Z) + V.yAxis * 4.8, (m.w.pos + V.yAxis * 4 - ground(x.X, x.Z) - V.yAxis * 4.8) * 0.8) == nil then at = x break end
		end
		-- (you didn't get there by running)
		local players = Brain.players
		Brain.players = function() return {} end
		P.put(at.X, at.Z)
		P.face(m.w.pos + V.yAxis * 3)
		P.run(0.5)
		Brain.players = players
	end
	local function till(secs, ok) for _ = 1, math.ceil(secs / 0.05) do P.run(0.05) well() if ok() then return true end end return ok() end
	local function downs(m) local n = 0 for _, w in Brain.all do if w ~= m.w and (w.state == "down" or w.state == "rise") then n += 1 end end return n end
	local function stop(m) e.cx = "server" m.stage, m.t, m.secs, m.toll = "stop", 0, 1e9, 0 end

	if part == "still" then
		-- what it is he feels. Not from where, or how far off you can see him: only whether you were moving when it got to you
		P.put(18, 330)
		well()
		local m = him(3)
		stop(m)
		P.run(2)
		by(m, 40)
		P.run(1)
		local passed = Toll.passed
		for _ = 1, 24 do P.run(0.5) well() end
		P.say("stood still:", where(m), "gone by you:", Toll.passed - passed)
		want(m.stage == "stop" and Toll.passed - passed >= 2 and Toll.felt < 0, "stood still, you're a post", where(m), Toll.passed - passed)
		-- you're walking when it gets to you: once is only once
		by(m, 40)
		e:key("D", true)
		local felt = till(8, function() return m.stage ~= "stop" end)
		e:key("D", false)
		P.say("walking:", where(m))
		want(felt and m.stage == "feel", "he's stopped to see", where(m))
		P.face(m.w.pos + V.yAxis * 3)
		P.shot("he felt something", 100)
		want(Toll.mode(m.w.id) == "listen", "and that's how he looks", Toll.mode(m.w.id))
		want(till(9, function() return m.stage ~= "feel" end) and m.stage == "walk", "but there's nobody there after all", where(m))
		-- and again, and this time you keep going
		stop(m)
		for _ = 1, 34 do P.run(0.5) well() end
		by(m, 40)
		-- (up and down, up and down)
		for i = 1, 16 do
			local k = if i % 2 == 0 then "A" else "D"
			e:key(k, true)
			felt = till(1, function() return m.stage == "alarm" end)
			e:key(k, false)
			if felt then break end
		end
		P.say("kept walking:", where(m))
		want(felt, "twice, and he's got you", where(m))
		-- creeping: not from this far
		e.cx = "server"
		clear()
		P.put(70, 330)
		P.tap("C") P.run(0.6)
		m = him(3)
		stop(m)
		P.run(1)
		by(m, 34)
		e:key("D", true)
		for i = 1, 18 do e:key(if i % 6 < 3 then "D" else "A", true) e:key(if i % 6 < 3 then "A" else "D", false) P.run(0.5) well() end
		e:key("D", false) e:key("A", false)
		P.say("creeping, 34 off:", where(m), string.format("%.1f a second", flat(me.vel, V.zero)))
		want(m.stage == "stop", "low and slow, he'd have to be near", where(m))
		by(m, 17, 90)
		e:key("D", true)
		felt = till(9, function() return m.stage ~= "stop" end)
		e:key("D", false)
		P.say("creeping, 17 off:", where(m))
		want(felt, "nearer than that, he feels it", where(m))
		P.tap("C")
	elseif part == "slam" then
		P.put(18, 330)
		well()
		local m = him(4)
		stop(m)
		P.run(5)
		-- right up to him, and stood there
		by(m, 9)
		e.cx = "server"
		His.rouse(m, me)
		want(till(6, function() return m.stage == "rear" end), "up he goes", where(m))
		local t0 = P.clock
		reset()
		P.run(0.15)
		want(count("TollRear") == 1, "you can hear it coming", count("TollRear"))
		want(till(2, function() return m.stage == "stuck" end), "and down")
		local took = P.clock - t0
		P.run(0.4)
		P.say(string.format("%.2f s from going up to coming down", took), "you:", math.floor(me.hp), "his own, on the floor:", downs(m), where(m))
		want(took > 0.95 and took < 1.25, "long enough to get out from under", took)
		want(e.workspace:GetAttribute("nothing") == nil and (P.client("Body").fallen or P.client("Body").daze > 0 or P.client("Body").pain > 0), "it knocked you about")
		want(downs(m) >= 1, "and some of his own", downs(m))
		want(count("TollSlam") >= 1, "the noise it makes", count("TollSlam"))
		P.face(m.w.pos + V.yAxis * 3)
		P.shot("it's in the ground", 90)
		local s0 = P.clock
		want(till(5, function() return m.stage ~= "stuck" end), "he gets it out again")
		P.say(string.format("stuck for %.1f more", P.clock - s0))
		-- and out of the way of it
		e.cx = "server"
		clear()
		m = him(3)
		stop(m)
		P.run(4)
		by(m, 9)
		well()
		e.cx = "server"
		His.rouse(m, me)
		for _, w in m.flock.list do w.k = table.clone(w.k) w.k.damage = 0 end
		want(till(6, function() return m.stage == "rear" end), "up he goes again", where(m))
		me.hp = 100
		local hp = 100
		local d = ((me.pos - m.w.pos) * FLAT).Unit
		P.face(me.pos + d * 30 + V.yAxis * 3)
		e:key("W", true) e:key("LeftShift", true)
		for _ = 1, 26 do P.run(0.05) if m.stage == "stuck" then break end end
		hp = me.hp
		P.run(0.2)
		e:key("W", false) e:key("LeftShift", false)
		P.say(string.format("run from it: %.0f off when it landed, %d left", flat(me.pos, m.w.pos), me.hp))
		want(flat(me.pos, m.w.pos) > Bells.SLAM and me.hp >= 99, "you can run from it", flat(me.pos, m.w.pos), me.hp)
	elseif part == "struck" then
		P.put(18, 330)
		well()
		hold("hammer")
		me.counts.emptytin = 3
		People.sendBag(me)
		local m = him(4)
		P.run(7)
		-- a tin, from well off
		by(m, 26)
		P.run(0.4)
		reset()
		local tin = P.server("Toss")
		local function lob()
			P.face(m.w.pos + m.w.vel * 0.6 + V.yAxis * 6.6)
			P.tap("F", 0.55) P.run(0.35)
			P.face(m.w.pos + m.w.vel * 0.6 + V.yAxis * 6.6)
			P.tap("F")
		end
		local most, was = 0, #m.flock.list
		for _ = 1, 3 do
			lob()
			till(2.6, function() most = math.max(most, downs(m)) return most > 0 end)
			if most > 0 then break end
			by(m, 26)
		end
		P.run(0.5) well()
		most = math.max(most, downs(m))
		P.say("a tin:", most, "of", was, "down;", where(m), "heard:", count("TollHit"), "bell:", m.w.plates.bell)
		want(most >= was - 1 and most > 1, "they all lose their feet", most, was)
		want(count("TollHit") >= 1, "it rings", count("TollHit"))
		want(m.stage == "feel" or m.stage == "alarm", "and he wants to know who that was", where(m))
		P.face(m.w.pos + V.yAxis * 2)
		P.shot("all in a heap", 90)
		P.run(5)
		want(downs(m) == 0 or till(4, function() return downs(m) == 0 end), "up they get", downs(m))
		-- while he's up in the air with it: he can't keep it there
		e.cx = "server"
		clear()
		m = him(3)
		stop(m)
		P.run(4)
		by(m, 7)
		e.cx = "server"
		His.rouse(m, me)
		want(till(6, function() return m.stage == "rear" end), "up he goes", where(m))
		P.run(0.25)
		local hp = 100
		well()
		m.w.plates.bell = 99
		hit(m.w, "chest")
		P.run(0.1)
		hp = me.hp
		P.say("hit while he's up:", where(m), "you:", math.floor(hp))
		want(m.stage == "stuck" and hp >= 99, "over he goes, and it misses you", where(m), hp)
		P.run(0.3)
		P.face(m.w.pos + V.yAxis * 3)
		P.shot("tripped", 90)
	elseif part == "crack" then
		-- what does it, and how many
		local out = {}
		for _, name in { "sledge", "hammer", "crowbar", "axe", "machete", "fists" } do
			e.cx = "server"
			clear()
			well()
			if name == "fists" then me.slots, me.hand = {}, 1 People.sendBag(me) else hold(name) end
			P.put(18, 330)
			local m = him(2)
			stop(m)
			P.run(0.6)
			by(m, 5)
			local n = 0
			while m.w.plates and m.w.plates.bell and n < 12 and not m.w.dead do
				well()
				m.stage, m.t, m.secs, m.down = "stop", 0, 1e9, 1e9
				hit(m.w, "chest")
				n += 1
			end
			out[name] = if m.w.plates and m.w.plates.bell then 99 else n
			table.insert(out, string.format("%s %s", name, if out[name] == 99 then "no" else tostring(n)))
		end
		P.say("blows to break it:", table.concat(out, ", "))
		want(out.sledge == 1 and out.hammer >= 2 and out.hammer <= 3 and out.machete == 99 and out.fists == 99, "what breaks it", table.concat(out, ", "))
		-- the guns, and an arrow: the real thing, from where you'd stand
		local Guns, Gun = e:require(rs.Shared.Guns, "client"), P.client("Gun")
		local list = {}
		for _, g in { { "rifle", 1, 1 }, { "gun38", 2, 3 }, { "gun12", 1, 2 }, { "bow", 99, 99 } } do
			e.cx = "server"
			clear() well()
			P.put(18, 330)
			local gun = Guns.all[g[1]]
			local tool = People.tool(g[1], 1, if gun then Guns.load(gun.holds, 0, 0, 1) else nil)
			if gun then tool.seed = 0 repeat tool.seed += 1 local good = true for r = 1, 12 do good = good and Guns.pull(gun, 0.9, tool.seed, r, 1) == "fire" end until good end
			me.slots, me.hand = { tool }, 1
			me.counts.arrows = 12
			People.sendBag(me)
			local m = him(2)
			stop(m)
			P.run(0.5)
			by(m, 16)
			P.run(0.6)
			local n = 0
			local function look() well() local at = Herd.part(m.w.id, "chest") if at then P.face(at) end m.stage, m.t, m.secs, m.down = "stop", 0, 1e9, 1e9 end
			if process.env.LOG then
				local G = P.server("Gunfire")
				if not G.old then G.old = G.shoot G.shoot = function(p, way, hits, ...) for _, h in hits do local w = Brain.all[h[1]] P.say("       hit", w and w.kind, h[2], h[3]) end if #hits == 0 then local x = Body.cast(Body.cf.Position, Body.cf.LookVector * 60) P.say("       nothing; and in the way", x and x.Instance:GetFullName(), x and x.Distance, x and x.Instance.Size, x and x.Instance.CFrame.Position, x and x.Instance.Transparency) end return G.old(p, way, hits, ...) end end
			end
			e:button(2, true)
			P.run(0.6, look)
			while m.w.plates and m.w.plates.bell and n < 5 and not m.w.dead do
				n += 1
				e:button(1, true) P.run(if gun then 0.05 else 1.3, look) e:button(1, false)
				P.run((if gun then gun.every else 0.8) + 0.3, look)
			end
			e:button(2, false)
			P.run(0.2)
			local whole = m.w.plates and m.w.plates.bell
			table.insert(list, g[1] .. (if whole then string.format(": no (%.0f left of it, %.0f of him)", whole, m.w.hp) else " " .. n))
			want(if g[2] == 99 then whole == Plates.BELL else (not whole and n >= g[2] and n <= g[3]), "shots to break it", g[1], n, whole)
		end
		P.say("shots to break it:", table.concat(list, ", "))
		-- and what comes of it
		e.cx = "server"
		clear() well()
		P.put(18, 330)
		local m = him(5)
		P.run(4)
		local mine = table.clone(m.flock.list)
		by(m, 30)
		reset()
		e.cx = "server"
		Brain.crack(m.w, "bell", 99)
		Net.Tell:FireAllClients("struck", m.w.id, "chest", m.w.face * -8, 1, "hurt", false, e.player, "bell", true)
		P.run(0.3)
		want(m.stage == "cracked", "broken", where(m))
		P.run(4) well()
		local far = {}
		Director.step = Step
		for _, w in mine do table.insert(far, string.format("%.0f", flat(w.pos, m.w.pos))) want(flat(w.pos, m.w.pos) > 12 or w.dead, "off, anywhere", flat(w.pos, m.w.pos), w.state) end
		P.shot("off, anywhere", 110)
		for _ = 1, 40 do P.run(0.5) well() end
		local gone = 0
		for _, w in mine do if w.dead or w.leave or Brain.all[w.id] ~= w then gone += 1 end end
		P.say("four seconds after:", table.concat(far, " "), "off him; twenty after that", gone, "of", #mine, "have had enough;", where(m))
		want(m.stage == "cracked" and #m.flock.list == 0, "and nobody comes back to him", where(m))
	elseif part == "quiet" then
		P.put(18, 330)
		well()
		hold("machete")
		local m = him(4)
		stop(m)
		P.run(7)
		m.toll = 1e9
		local Take = P.client("Takedown")
		-- in from behind, low
		by(m, 13, 180, true)
		P.tap("C") P.run(0.5)
		e:key("W", true)
		local seen
		for _ = 1, 160 do
			P.face(m.w.pos + V.yAxis * 2.2)
			P.run(0.05) well()
			if Take.mark == m.w.id then seen = Take.mark break end
		end
		e:key("W", false)
		P.say("from behind:", where(m), "yours to take:", tostring(seen), Touch.useLabel)
		want(seen == m.w.id, "near enough to get at him", flat(m.w.pos, me.pos), where(m))
		P.shot("behind him", 60)
		local w = m.w
		local mine = table.clone(m.flock.list)
		P.click(1, 0.08)
		local function near(note, off, up, fov) local h = w.pos + V.yAxis * (up or 2.6) local f = CF.lookAt(V.zero, w.face) P.shots:take(CF.lookAt(h + f:VectorToWorldSpace(V.new(off.X, off.Y, -off.Z)), h), fov or 50, note, 110) end
		for i = 1, 4 do P.run(0.25) P.shot("quiet " .. i, 60) near("quiet, side " .. i, V.new(10, 1, -4)) end
		P.run(1.2) well()
		want(w.dead, "that's him", w.state, w.hp)
		local stood = 0
		for _, x in mine do if x.led and x.led.how == "stand" then stood += 1 end end
		P.say("him:", if w.dead then "done" else w.state, "and", stood, "of", #mine, "still stood there")
		want(stood == #mine, "and nobody's noticed", stood)
		local n = 0
		for _ = 1, 50 do P.run(0.5) well() end
		for _, x in mine do if x.led and x.led.how == "stand" then n += 1 end end
		want(n >= #mine - 1, "for a good while", n)
		P.shot("nobody's noticed", 90)
		want(#P.server("Tolls").all == 1, "and it's still sat there", #P.server("Tolls").all)
	elseif part == "fallen" then
		local Tolls, Interact = P.server("Tolls"), P.client("Interact")
		P.put(18, 330)
		well()
		local m = him(4)
		local w = m.w
		P.run(2)
		e.cx = "server"
		Brain.struck(w, "head", 999, w.face * -4, 10, e.player, "struck")
		Net.Tell:FireAllClients("struck", w.id, "head", w.face * -4, 1, "dead", false, e.player, nil, nil)
		P.run(2.5) well()
		local f = Tolls.all[1]
		want(f ~= nil, "it's left it behind")
		e.cx = "server"
		for id, x in Brain.all do if x ~= w then Brain.remove(x) end end
		for i = 1, 5 do local x = Brain.spawn("fresh", "fresh_denim", ground(f.at.X + 60 * math.cos(i * 1.2), f.at.Z + 60 * math.sin(i * 1.2)), V.zAxis, "wander") x.k = table.clone(x.k) x.k.sight = 0 end
		-- up to it
		P.put(f.at.X + 4.6, f.at.Z)
		P.face(f.at + V.yAxis * 2.5)
		P.run(0.6)
		local c = Interact.choice
		P.say("in front of it:", c and c.title or "nothing", c and c.verb or "")
		want(c and c.verb == "RING IT", "there's something to do with it", c and c.key, c and c.verb)
		P.shot("yours to ring", 60)
		reset()
		e:key("E", true) P.run(1.3) e:key("E", false)
		P.run(0.3)
		want(f.left == 3, "that's one", f.left)
		P.put(f.at.X + 48, f.at.Z + 20)
		P.tap("C")
		for _ = 1, 40 do P.run(0.5) well() end
		local round = 0
		for _, x in Brain.all do if not x.dead then if flat(x.pos, f.at) < 22 then round += 1 else P.say("not there:", x.state, x.led and x.led.how, string.format("%.0f off, %.0f, %.0f", flat(x.pos, f.at), x.pos.X, x.pos.Z), x.tries) end end end
		P.face(f.at + V.yAxis * 2)
		P.shot("what comes to it", 110)
		P.say("rung:", count("TollCall"), count("TollHit"), "come to it:", round, "left in it:", f.left)
		want(round >= 4, "they come and stand round it", round)
		-- until it's all rung out
		for i = 1, 3 do e.cx = "server" Tolls.struck(f.body, e.player) P.run(2.8) well() end
		want(f.left == 0 and f.body:GetAttribute("Use") == nil, "and it's had enough", f.left)
		for _ = 1, 100 do P.run(0.5) well() end
		round = 0
		for _, x in Brain.all do if x.led then round += 1 end end
		want(round == 0, "and they wake up", round)
	elseif part == "draw" then
		P.put(18, 330)
		well()
		local m = him(4)
		P.run(6)
		-- a tin, going off somewhere over there
		local t = m.path[math.min(m.i + 2, #m.path)]
		local way = ((t - m.w.pos) * FLAT).Unit
		local at = nil
		for _, s in { 1, -1 } do for _, r in { 34, 28, 40 } do
			local x = m.w.pos + V.new(-way.Z, 0, way.X) * r * s
			if not at and Brain.clear(ground(x.X, x.Z) + V.yAxis * 3, m.w.pos + V.yAxis * 4) then at = ground(x.X, x.Z) end
		end end
		at = at or ground(m.w.pos.X + 34, m.w.pos.Z)
		by(m, 70, 180)
		P.tap("C")
		e.cx = "server"
		Noise.emit(at, 74, 0.5, nil, "item") -- (a tin, on something hard)
		P.run(1.2)
		want(m.stage == "look", "off to see", where(m))
		local got = till(24, function() return flat(m.w.pos, at) < 10 end)
		P.run(3) well()
		local far = 0
		for _, w in m.flock.list do far = math.max(far, flat(w.pos, m.w.pos)) end
		P.say("he's", string.format("%.0f from it, and the furthest of the others %.0f from him", flat(m.w.pos, at), far), where(m))
		want(got and #m.flock.list == 4 and far < 22, "and all of them with him", where(m), far)
		want(till(30, function() return m.stage == "walk" end), "and back to it", where(m))
	end
	if part == "house" then
		local World = P.server("World")
		local cf, near, nth = nil, 1e9, 0
		for k, h in World.houses do if flat(h.Position, V.new(18, 0, 300)) < near then cf, near, nth = h, flat(h.Position, V.new(18, 0, 300)), k end end
		-- up the road from there, and him coming
		P.put(cf.Position.X, cf.Position.Z)
		P.run(1.5)
		P.say("house", nth, "at", string.format("%.0f, %.0f", cf.Position.X, cf.Position.Z), "you're in", me.cell)
		want(me.cell // 100 == nth, "you're indoors", me.cell)
		-- (the nearest bit of road that's far enough off)
		local on, gap = nil, 1e9
		for _, road in P.Land.roads do for _, q in road.line do local d = math.abs(flat(q, cf.Position) - 80) if d < gap then on, gap = q, d end end end
		local m = him(4, on.X, on.Z)
		P.run(2)
		P.say("he's on the road at", string.format("%.0f, %.0f", on.X, on.Z), where(m))
		-- moving about in there, with a floor under you: he can't feel that
		e:key("D", true) P.run(0.5) e:key("D", false) e:key("A", true) P.run(0.5) e:key("A", false)
		P.run(5) well()
		want(m.stage ~= "alarm" and m.stage ~= "feel", "indoors he can't feel you", where(m))
		e.cx = "server"
		Noise.emit(me.pos, 119, 0.6, e.player, "shot")
		P.run(0.5)
		want(m.stage == "look" and m.house == nth, "but he can hear you", where(m), m.house)
		want(till(50, function() return m.stage == "alarm" end), "he's come to the house", where(m))
		local inside, closest, bashed = false, 1e9, 0
		for i = 1, 60 do
			P.run(0.5) well()
			if i % 8 == 0 then e.cx = "server" Noise.emit(me.pos, 60, 0.5, e.player, "step") end
			inside = inside or m.w.cell ~= 0
			closest = math.min(closest, flat(m.w.pos, cf.Position))
			for w in m.band do if w.state == "bash" or w.state == "attack" or w.cell // 100 == nth then bashed += 1 end end
			if i == 26 then P.shots:take(CF.lookAt(m.w.pos + (m.w.pos - cf.Position).Unit * 16 + V.new(6, 9, 0), cf.Position + V.yAxis * 4), 70, "outside, in the yard", 120) end
			if m.stage ~= "alarm" and i > 30 then break end
		end
		P.say("he got to", string.format("%.0f", closest), "from the middle of it;", "at the boards or in:", bashed, where(m))
		want(not inside, "and he never comes in")
		want(bashed > 0, "but they have a go at it", bashed)
	elseif part == "swing" then
		-- no bell, and you've gone up to him: he's still got his hands
		P.put(18, 330)
		well()
		local m = him(1)
		local w = m.w
		P.run(1)
		e.cx = "server"
		Brain.crack(w, "bell", 99)
		Net.Tell:FireAllClients("struck", w.id, "chest", w.face * -8, 1, "hurt", false, e.player, "bell", true)
		for _, x in Brain.all do if x ~= w then Brain.remove(x) end end
		P.run(1.5)
		for _, d in e.workspace:GetDescendants() do if d.Name == "Loose" and d:IsA("BasePart") then d.CFrame = CF.new(0, -500, 0) end end -- (nothing falls, in here)
		local hurts = me.hp
		local function near(note, off, up, fov) local h = w.pos + V.yAxis * (up or 3) local f = CF.lookAt(V.zero, w.face) P.shots:take(CF.lookAt(h + f:VectorToWorldSpace(V.new(off.X, off.Y, -off.Z)), h), fov or 55, note, 110) end
		near("stood there: one side", V.new(10, 2, 5)) near("stood there: the other", V.new(-10, 2, 5)) near("stood there: front", V.new(0, 2, 11)) near("stood there: back", V.new(3, 4, -11))
		by(m, 7, 0)
		local n, was = 0, nil
		for i = 1, 300 do
			P.run(0.05)
			P.face(w.pos + V.yAxis * 3)
			local s = if w.state == "attack" then w.t else nil
			if s then
				local k = math.floor(s / 0.14)
				if k ~= was and n < 9 then was = k n += 1 near(string.format("swing %.2f s in", s), V.new(11, 2, 5)) if n % 3 == 1 then near("and from the other side", V.new(-9, 3, 7)) end if n == 5 or n == 7 then P.shot("swing, from there", 90) end end
			end
			hurts = math.min(hurts, me.hp)
			if n >= 9 then break end
			if i % 20 == 0 and hurts > 60 then me.bleed = 0 end
		end
		P.say("pictures", n, "and you're at", string.format("%.0f", hurts), where(m))
		want(n >= 5, "he has a swing at you", n)
		want(hurts < 100 and hurts > 40, "and it hurts, but it doesn't kill you", hurts)
	elseif part == "turn" then
		-- back the way he came, and they're all stood behind him: they've to let him by
		P.put(60, 372)
		well()
		local m = him(5)
		P.run(9) well()
		stop(m)
		P.run(5) well()
		local n = #m.path
		for k = 1, n // 2 do m.path[k], m.path[n + 1 - k] = m.path[n + 1 - k], m.path[k] end
		m.i = n + 2 - m.i
		m.stage, m.t, m.secs, m.toll = "walk", 0, 1e9, 1e9
		local from = m.w.pos
		local to = m.path[m.i]
		for i = 1, 5 do
			P.run(1) well()
			local h = m.w.pos + V.yAxis * 2
			if i % 2 == 1 then P.shots:take(CF.lookAt(h + V.new(12, 13, -12), h), 70, "through the middle of them, " .. i, 110) end
		end
		P.say("to", string.format("%.0f off", flat(from, to)), "went", string.format("%.0f in five seconds", flat(from, m.w.pos)), where(m))
		want(flat(from, m.w.pos) > 9, "they let him through", flat(from, m.w.pos))
		P.run(8) well()
		want(#m.flock.list == 5 and order(m) < 24, "and fall in again", order(m))
	elseif part == "horn" then
		P.put(375.4, 549.6)
		P.run(1)
		local Horn = P.server("Horn")
		e.cx = "server"
		local on, gap = nil, 1e9
		for _, road in P.Land.roads do for _, q in road.line do local d = math.abs(flat(q, me.pos) - 210) if d < gap then on, gap = q, d end end end
		local m = His.put(ground(on.X, on.Z), 4)
		want(m, "on the road")
		P.run(3) well()
		local w = m.w
		local from = flat(w.pos, P.Land.POINT)
		e.cx = "server"
		Director.step = Step
		want(Horn.sound(e.player), "it sounds")
		P.run(4) well()
		local called, step = 0, 0
		for _, x in Brain.all do if x.called then called += 1 if x.beat == 1 then step += 1 end end end
		P.say("called:", called, "in step:", step, where(m))
		want(w.called and called >= 5 and step >= 5, "all of them, and in step", called, step)
		for _ = 1, 30 do P.run(1) well() end
		local on = flat(w.pos, P.Land.POINT)
		P.say(string.format("him: %.0f from the Point, and it was %.0f", on, from), w.state)
		want(on < from - 35, "and he's on his way", on, from)
	elseif part == "days" then
		P.put(18, 330)
		-- by the rules, first
		want(not Bells.today(1, 0) and not Bells.today(3, 0) and Bells.today(4, 0.99) and Bells.today(5, 0.3) and not Bells.today(5, 0.8) and not Bells.today(7, 0) and not Bells.today(14, 0), "which days")
		want(Bells.size(1, 0) == 3 and Bells.size(1, 20) == 5 and Bells.size(2, 20) == 8, "how many", Bells.size(1, 0), Bells.size(1, 20), Bells.size(2, 20))
		Director.busy = function() return false end
		Director.step = Step
		local function day(n)
			clear()
			Director.calm = true
			to(n, 6.2)
			Director.calm = false
			local first
			for h = 8, 23, 1.5 do
				to(n, h)
				His.due = math.min(His.due, 0)
				for _ = 1, 3 do well() P.run(0.5) e.cx = "server" for _, m in His.all do first = first or m end if first then break end end
				if first then return h, first end
			end
			return nil, nil
		end
		want(day(2) == nil, "not the second day")
		want(day(3) == nil, "nor the third")
		local h, m = day(4)
		want(h, "the fourth, he's about", h)
		if m then
			P.say("at", h, where(m))
			want(flat(m.w.pos, me.pos) > 110, "nobody saw him come", flat(m.w.pos, me.pos))
			want(Director.tolled == 4, "it'll be on the radio", Director.tolled)
			want(#m.flock.list == 3, "three, the first time", #m.flock.list)
			-- and off he goes, on a night like that
			to(7, 18)
			P.put(-400, 300)
			for _ = 1, 40 do well() P.run(1) if not His.all[m.w.id] then break end end
			want(not His.all[m.w.id], "gone by the seventh night", where(m))
		end
	elseif part == "hand" then
		-- a bell of your own
		P.put(18, 330)
		well()
		hold("handbell")
		want(Handbell.active and Touch.useLabel == "RING", "it's in your hand", Handbell.active, Touch.useLabel)
		e.cx = "server"
		local ws = {}
		for i = 1, 8 do
			local a = i / 8 * 6.28
			local w = Brain.spawn(if i % 2 == 0 then "fresh" else "resident", if i % 2 == 0 then "fresh_denim" else "resident_logger", ground(18 + 30 * math.cos(a), 330 + 26 * math.sin(a)), V.new(math.cos(a), 0, math.sin(a)), "wander")
			w.k = table.clone(w.k) w.k.sight = 5
			ws[i] = w
		end
		local special = Brain.spawn("dowser", "dowser_usher", ground(18, 352), V.zAxis, "wander")
		reset()
		P.click(1, 0.08)
		P.run(0.4)
		local function led() local n = 0 for _, w in ws do if w.led and w.led.how == "follow" then n += 1 end end return n end
		P.say("behind you:", led(), "it says", Handbell.behind, string.format("%.1f s", Handbell.left))
		want(led() == Bells.MOST and Handbell.behind == Bells.MOST and Handbell.left > 7, "six, and no more", led(), Handbell.behind, Handbell.left)
		want(not special.led, "not that one")
		want(count("HandBell") == 1 and me.slots[1].wear < 1, "it's rung, and that's one less", me.slots[1].wear)
		P.shot("rung", 90)
		-- off down the road with them, ringing it again before it runs out
		P.face(V.new(18, 14, 200))
		e:key("W", true)
		local falls, last = {}, {}
		for i = 1, 260 do
			P.run(0.05) well()
			P.face(V.new(18, Body.cf.Position.Y, 200))
			if Handbell.left < 2 then P.click(1, 0.08) end
			for id, o in Herd.all do if o.beat == 2 and o.vel.Magnitude > 1 then if last[id] and last[id] ~= o.w.side then table.insert(falls, (Toll.beats[2].at + 0.5) % 1 - 0.5) end last[id] = o.w.side end end
			if i == 200 then P.face(ws[1].pos + V.yAxis * 3) P.run(0.2) P.face(ws[1].pos + V.yAxis * 3) P.shot("leading them", 100) end
		end
		e:key("W", false)
		local sum, far = 0, 0
		for _, f in falls do sum += math.abs(f) end
		for _, w in ws do if w.led then far = math.max(far, flat(w.pos, me.pos)) end end
		P.say("after a walk:", led(), "still behind you, the furthest", string.format("%.0f", far), "off;", #falls, "feet,", string.format("%.2f of a beat out", sum / math.max(1, #falls)), "went", string.format("%.0f", flat(me.pos, V.new(18, 0, 330))))
		want(led() >= 5 and far < 30 and #falls > 60 and sum / #falls < 0.17, "they come, and in step")
		want(me.hp >= 100, "and nobody's touched you", me.hp)
		-- and what happens when it stops
		local t0 = P.clock
		want(till(10, function() return led() == 0 end), "it runs out", led())
		local looking = 0
		for _, w in ws do if w.led and w.led.how == "look" then looking += 1 end end
		want(looking >= 5, "they look about them", looking)
		P.shot("it's stopped", 90)
		local when
		till(6, function() for _, w in ws do if w.prey == e.player then when = when or P.clock return true end end return false end)
		P.say("stopped", string.format("%.1f s after the last of it, and somebody had seen you %.1f s after that", P.clock - t0, (when or 99) - P.clock))
	elseif part == "ends" then
		-- everything that breaks it
		local function set()
			e.cx = "server"
			clear() well()
			P.put(18, 330)
			hold("handbell")
			e.cx = "server"
			for i = 1, 3 do local w = Brain.spawn("fresh", "fresh_denim", ground(10 + i * 5, 346), V.zAxis, "wander") w.k = table.clone(w.k) w.k.sight = 5 end
			P.run(0.3)
			P.click(1, 0.08)
			P.run(0.5)
			return P.server("Flock").of(e.player)
		end
		local said
		Handbell.said.Event:Connect(function(how) said = how end)
		for _, x in {
			{ "ran", function() P.face(V.new(18, 14, 200)) e:key("W", true) e:key("LeftShift", true) P.run(1.6) e:key("W", false) e:key("LeftShift", false) end },
			{ "hit", function() e.cx = "client" Net.Act:FireServer("shove") P.run(0.4) end },
			{ "out", function() P.run(Bells.HOLD + 0.5) end },
		} do
			local f = set()
			want(f and #f.list == 3, "three of them", f and #f.list)
			said = nil
			x[2]()
			P.say(x[1], "->", said, f and f.over, Handbell.left)
			want(f and f.over and said == x[1] and Handbell.left == 0, "that's the end of it", x[1], said, Handbell.left)
		end
		-- one that's seen you's got no use for it
		e.cx = "server"
		clear() well()
		P.put(18, 330)
		hold("handbell")
		e.cx = "server"
		local w = Brain.spawn("fresh", "fresh_denim", ground(18, 346), V.new(0, 0, -1), "hunt")
		w.prey, w.sure, w.seen = e.player, 1, 0
		P.run(0.2)
		said = nil
		P.click(1, 0.08)
		P.run(0.4)
		want(not w.led and said == "seen", "not once it's seen you", w.state, said)
		-- walking's all right; and he comes to see who that is
		e.cx = "server"
		clear() well()
		P.put(18, 400)
		local m = him(3)
		P.run(1)
		P.put(m.w.pos.X + 60, m.w.pos.Z)
		P.run(1)
		hold("handbell")
		P.click(1, 0.08)
		P.run(1.5)
		want(m.stage == "look" or m.stage == "alarm" or m.stage == "feel", "he'd like to know who that is", where(m))
		-- and that's as many times as it's good for
		e.cx = "server"
		clear()
		hold("handbell")
		local n = 0
		for _ = 1, 20 do
			if not me.slots[1] then break end
			P.click(1, 0.08)
			P.run(0.75)
			n += 1
		end
		P.say("rung", n, "times")
		want(n >= 11 and n <= 14 and not me.slots[1], "a dozen of them", n)
	elseif part == "make" then
		local Forage, Bench, Items = P.server("Forage"), P.server("Bench"), e:require(rs.Shared.Items, "server")
		P.put(18, 330)
		well()
		me.slots, me.hand = {}, 1
		me.counts.clapper, me.counts.metal, me.counts.stick = 1, 1, 1
		People.sendBag(me)
		want(Items.all.clapper and Items.all.handbell and Items.all.handbell.bell, "there are such things")
		want(Forage.hand(me, "handbell"), "made")
		want(me.slots[1] and me.slots[1].name == "handbell" and (me.counts.clapper or 0) == 0 and (me.counts.metal or 0) == 0 and (me.counts.stick or 0) == 0, "out of those", me.slots[1] and me.slots[1].name)
		People.sendBag(me)
		P.run(1)
		P.shot("in your hand", 60)
		want(Handbell.active and Hands.item.bell, "and it's a bell")
		-- saved, and got out again
		local Save = P.server("Save")
		me.slots[1].wear = 0.5
		local page = Save.pages and Save.pages[e.player]
		if page then
			Save.fill(e.player, page, false)
			local HS = e.game:GetService("HttpService")
			local back = HS:JSONDecode(HS:JSONEncode(page))
			P.say("on the page:", string.find(HS:JSONEncode(page), "handbell") ~= nil)
			want(string.find(HS:JSONEncode(back), "handbell"), "it's kept")
		end
	elseif part == "two" then
		P.put(18, 330)
		well()
		local mate = e:join2("Friend")
		local got = {}
		e.toMate = function(name, ...) if name == "Tell" then local a, _, c = ... table.insert(got, tostring(a) .. " " .. tostring(c)) end end
		e:say2(Net.Report, "ready")
		P.run(1)
		local other = People.all[mate]
		local at = ground(24, 326)
		local function beside() other.root.CFrame = CF.new(at.X, at.Y + 2.95, at.Z) other.hp, other.bornAt = 100, -99 well() end
		P.run(1, beside)
		-- a bell in their hand: they follow them, and they don't mind you, if you walk
		e.cx = "server"
		other.slots, other.hand = { People.tool("handbell", 1) }, 1
		People.sendBag(other)
		local ws = {}
		for i = 1, 4 do local w = Brain.spawn("fresh", "fresh_denim", ground(16 + i * 4, 344), V.zAxis, "wander") w.k = table.clone(w.k) w.k.sight = 5 ws[i] = w end
		P.run(0.4, beside)
		reset()
		e:say2(Net.Act, "chime")
		P.run(0.5, beside)
		local f = Flock.of(mate)
		want(f and #f.list == 4, "behind them", f and #f.list)
		want(count("HandBell") == 1, "you can hear it", count("HandBell"))
		for i = 1, 60 do at = ground(24, 326 - i * 0.55) P.run(0.1, beside) end
		local far = 0
		for _, w in ws do far = math.max(far, flat(w.pos, other.pos)) end
		P.face(ws[1].pos + V.yAxis * 3)
		P.shot("a friend, and who's behind them", 90)
		want(f and not f.over and far < 26, "and off they go after them", far)
		-- him, and both of you: whoever's moving
		e.cx = "server"
		clear()
		P.run(0.5, beside)
		local m = him(4)
		want(#m.flock.list == 4, "four")
		stop(m)
		at = ground(18, 262)
		P.put(60, 330)
		P.run(2, beside)
		local i = 0
		for _ = 1, 200 do
			i += 1
			at = ground(18 + (if i % 40 < 20 then i % 20 else 20 - i % 20) * 0.45, 262)
			P.run(0.05, beside)
			if m.stage == "alarm" then break end
		end
		P.say("one of you moving:", where(m), m.who and m.who.Name)
		want(m.who == mate and (m.stage == "alarm" or m.stage == "feel"), "that's who he feels", m.stage)
		local bells = 0
		for _, g in got do if string.sub(g, 1, 4) == "toll" then bells += 1 end end
		want(bells >= 2, "and they were told of it", bells)
	elseif part == "dog" then
		local Dogs = P.server("Dogs")
		P.put(18, 330)
		well()
		e.cx = "server"
		local dog = Dogs.spawn("mastiff", "tan", ground(21, 331), false, e.player, 338)
		Dogs.active[e.player], Dogs.kennel[e.player] = dog, {}
		dog.trust = 0.9
		P.run(2)
		local m = him(3, 18, 170)
		stop(m)
		m.toll = 1e9
		local growls = 0
		Net.listen(function(what, id, how) if what == "voice" and id == dog.w.id and how == "Growl" then growls += 1 end end)
		P.run(4) well()
		local d = ((m.w.pos - dog.w.pos) * FLAT).Unit
		P.say("the dog:", dog.w.state, dog.w.mood, string.format("%.2f towards him, and he's %.0f off", d:Dot(dog.w.face), flat(m.w.pos, me.pos)), "growls", growls)
		want(d:Dot(dog.w.face) > 0.8, "it's looking right at him", d:Dot(dog.w.face), dog.w.mood)
		local far = 0
		for _ = 1, 16 do well() P.run(0.5) far = math.max(far, flat(dog.w.pos, me.pos)) end
		want(far < 16, "and it stops with you", far)
	elseif part == "panel" then
		P.put(18, 330)
		well()
		local Command = P.server("Command")
		Command.may = function() return true end
		Director.calm = false
		Director.busy = function() return false end
		local said = {}
		local Recorder = P.server("FlightRecorder")
		local wrote = Recorder.note
		Recorder.note = function(who, what, line, ...) if what == "panel" then table.insert(said, tostring(line)) end return wrote(who, what, line, ...) end
		local function press(...) e.cx = "client" e:require(rs.Shared.Net, "client").Command:FireServer(...) P.run(0.4) end
		press("say")
		press("spawn", "bellwether", 1, ground(18, 372), false)
		local id, m = next(His.all)
		P.say(table.concat(said, " / "))
		want(m and #m.flock.list == 3, "he's there, and three behind him", m and #m.flock.list)
		press("spawn", "bellwether", 1, ground(18, 280), false)
		local n = 0
		for _ in His.all do n += 1 end
		want(n == 1 and string.find(said[#said] or "", "One's enough"), "and one's enough", n, said[#said])
		press("give", "handbell")
		P.run(0.4)
		local got = false
		for _, t in me.slots do if t.name == "handbell" then got = true end end
		want(got, "and a bell of your own", said[#said])
		if id then
			e.cx = "server"
			clear()
			P.run(1)
			press("spawn", "bellwether", 5, ground(18, 372), true)
			local _, o = next(His.all)
			want(o and (o.stage == "alarm" or o.stage == "rear"), "set off, straight away", o and where(o))
		end
	end
	if bad == 0 then P.say("all as it should be") end
	P.say("DONE")
end
