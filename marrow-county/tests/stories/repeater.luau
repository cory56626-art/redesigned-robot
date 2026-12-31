-- The Repeater: she follows, she listens, she gives it back, and they go to her. PART=says: what she's got, in what order, and
-- who believes it; PART=quiet: when you've made no noise; PART=meet: seen, walked in on, hit, and crept up on, on your own;
-- PART=nights: when she comes, and when she's gone; PART=tin: what can be made of her; PART=two: somebody else's noise, and a
-- friend on the floor; PART=dog; PART=panel: the test panel, and the foghorn; PART=looks: pictures
local process = require("@lune/process")
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local rs = e.game:GetService("ReplicatedStorage")
	local Body, Herd, Hud, Ear, Said, Toss = P.client("Body"), P.client("Herd"), P.client("Hud"), P.client("Ear"), P.client("Repeat"), P.client("Toss")
	local Brain, Director, People, Noise, Echo, Hers, Home = P.server("Brain"), P.server("Director"), P.server("People"), P.server("Noise"), P.server("Echo"), P.server("Repeaters"), P.server("Home")
	local Rules, Day, Net = e:require(rs.Shared.Repeater, "server"), e:require(rs.Shared.Day, "server"), e:require(rs.Shared.Net, "server")
	local Bank = e:require(rs.Shared.SoundBank, "server")
	local me = People.all[e.player]
	local part, FLAT = process.env.PART or "says", V.new(1, 0, 1)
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
	-- what there was to hear, what was put up in words, and what there was for them to hear
	local played, words, copies = {}, {}, {}
	local play, emit, caption = Ear.play, Noise.emit, Hud.caption
	Ear.play = function(name, where, o) table.insert(played, { t = P.clock, name = name, o = o, at = where }) return play(name, where, o) end
	Ear.heard.Event:Connect(function(text) table.insert(words, { t = P.clock, text = text }) end)
	Noise.emit = function(at, level, c, who, kind) if kind == "copy" then table.insert(copies, { t = P.clock, level = level, at = at }) end return emit(at, level, c, who, kind) end
	local function reset() table.clear(played) table.clear(words) table.clear(copies) end
	local function count(name) local n = 0 for _, x in played do if x.name == name then n += 1 end end return n end
	local function text(find) for _, x in words do if x.text:find(find, 1, true) then return x end end return nil end
	local function hers(at)
		e.cx = "server"
		local m = Hers.raise(at, V.new(0, 0, 1))
		m.due = 1e9
		return m
	end
	-- the things you do, from where you are
	local function did(kind, level, who) e.cx = "server" Noise.emit(me.pos, level, 0.5, if who == false then nil else me.player, kind) end
	-- have her say what she's got, and wait till she's at it
	local function ask(m, each)
		e.cx = "server"
		Hers.ask(m)
		for i = 1, 300 do P.run(0.05, each) if m.stage == "say" then return true end if i % 60 == 0 then Hers.ask(m) end end
		return false
	end
	-- a way she could be seen down: straight ahead of you, and nothing stood in it
	local function lane(gap, first)
		for turn = first or 0, 35 do
			local a = math.rad(turn * 10)
			local at = ground(me.pos.X - math.sin(a) * gap, me.pos.Z - math.cos(a) * gap)
			if Brain.clear(me.eye, at + V.yAxis * 5) and Brain.clear(me.eye, at + V.yAxis * 2) and flat(at, me.pos) > 1 then return at, a end
		end
		return ground(me.pos.X, me.pos.Z - gap), 0
	end
	local function where(m) local w = m.w return string.format("%s, %s, %.0f off", m.stage, w.state, flat(w.pos, me.pos)) end
	Director.calm = true
	to(3, 22)
	clear()

	if part == "says" then
		for key, k in Rules.KINDS do want(Bank.sounds[k.sound], "there's no such sound", key, k.sound) end
		for _, n in { "RepeatBreath", "RepeatPipe", "RepeatClick", "RepeatAll" } do want(Bank.sounds[n], "nor that one", n) end
		-- out in the woods, up by the logging road
		P.put(18, 330)
		well()
		local m = hers(ground(18, 392))
		-- (calm, and it's as if it were over: she'd go. Not while this is on)
		Director.calm = false
		Director.busy = function() return false end
		local tick = Director.step
		P.run(1)
		want(Hers.all[m.w.id], "she's still about")
		-- a shot, a real one
		e.cx = "server"
		me.slots, me.hand = { { name = "gun38", wear = 1 } }, 1
		People.sendBag(me)
		P.run(0.5)
		did("hammer", 80, false) P.run(0.7) did("hammer", 80, false) P.run(1.1) did("hit", 74)
		P.run(0.3)
		want(#m.heard == 3, "what she's got", #m.heard)
		want(m.heard[1] and m.heard[1].key == "hammer" and m.heard[1].who == e.player and m.heard[3].key == "axe", "and whose", m.heard[1] and m.heard[1].key, m.heard[3] and m.heard[3].key)
		-- nothing small, nothing that isn't a person's, and nobody's knock
		local before = #m.heard
		did("step", 40) did("hammer", 50, false) did("item", 67, false) emit(m.w.pos + V.new(6, 4, 0), 90, 0.5, nil, "bash") emit(m.w.pos + V.new(6, 4, 0), 84, 0.5, nil, "knock") did("copy", 90, false)
		want(#m.heard == before, "she'll take anything", #m.heard, m.heard[#m.heard].key)
		-- somebody else to hear it, between here and there and well out of it
		e.cx = "server"
		local far = Brain.spawn("fresh", "fresh_denim", ground(58, 420), V.new(1, 0, 0), "wander")
		far.burst, far.t = 99, 0
		P.run(0.5)
		reset()
		local her = m.w
		Hers.ask(m)
		local n = 0
		while m.stage ~= "say" and n < 200 do P.run(0.05) n += 1 end
		want(m.stage == "say", "she's at it", where(m))
		local t0, spot = P.clock, her.pos
		P.run(0.3)
		local back = (me.pos - her.pos).Unit:Dot(her.face)
		P.run(1.6)
		want(back < 0.1 or (me.pos - her.pos).Unit:Dot(her.face) < -0.3, "she's got her back to you", (me.pos - her.pos).Unit:Dot(her.face))
		P.run(3)
		want(#copies == 3, "how many times", #copies)
		if #copies == 3 then
			want(math.abs((copies[2].t - copies[1].t) - 0.7) < 0.15 and math.abs((copies[3].t - copies[2].t) - 1.1) < 0.15, "the same waits", copies[2].t - copies[1].t, copies[3].t - copies[2].t)
			want(copies[1].t - t0 > 1, "a breath first", copies[1].t - t0)
			want(flat(copies[1].at, spot) < 2, "from where she is")
		end
		want(count("RepeatBreath") == 1 and count("RepeatPipe") == 3, "what you'd have heard", count("RepeatBreath"), count("RepeatPipe"))
		local first
		for _, x in played do if x.name == "Nail1" then first = x break end end
		want(first and first.o.pitch < 0.97 and math.abs(first.t - copies[1].t) < 0.35, "a hammer, but lower", first and first.o.pitch)
		want(text("your hammer, but hollow") and text("your axe, but hollow"), "and in words", words[1] and words[1].text, #words)
		P.say(string.format("she's at %.0f, %.0f; it was at %.0f, %.0f; it's at %.0f, %.0f, off to %s", her.pos.X, her.pos.Z, spot.X, spot.Z, far.pos.X, far.pos.Z, tostring(far.target)))
		P.say("said it:", where(m), "the other one:", far.state, string.format("%.0f from her", flat(far.pos, her.pos)))
		want(far.state == "curious" or far.state == "hunt" or far.state == "wander", "the other one's away to see", far.state)
		want(far.prey == nil, "and it isn't you it's after")
		for _ = 1, 48 do P.run(0.5) if flat(far.pos, spot) < 20 then break end end
		want(flat(far.pos, spot) < 26, "it went where the noise was", flat(far.pos, spot), far.state)
		-- deaf, for as long as it lasts
		ask(m)
		did("glass", 86, false)
		want(#m.heard == before, "she heard that, and she was talking", #m.heard)
		for _ = 1, 60 do P.run(0.2) if m.stage ~= "say" then break end end
		did("glass", 86, false)
		want(#m.heard == before + 1, "and she hears it now", #m.heard, where(m))
		-- she keeps her distance as you go
		if not far.dead then e.cx = "server" Brain.remove(far) end
		local near, wide, sum, k = 1e9, 0, 0, 0
		for i = 1, 30 do
			P.put(18 - i * 3, 330 + i * 1.5)
			well()
			P.run(1)
			local d = flat(her.pos, me.pos)
			near, wide = math.min(near, d), math.max(wide, d)
			if i > 8 then sum += d k += 1 end
		end
		P.say(string.format("a walk in the woods: never nearer than %.0f, never further than %.0f, mostly %.0f. %s", near, wide, sum / k, where(m)))
		want(Hers.all[her.id] and near > 26 and wide < 125, "she keeps up, out of sight", near, wide)
		want(her.prey == nil and Herd.fear < 0.2, "and nobody's after you", Herd.fear)
	elseif part == "quiet" then
		P.put(18, 330)
		well()
		local m = hers(ground(18, 392))
		Director.calm = false
		Director.busy = function() return false end
		P.run(1)
		reset()
		Hers.ask(m)
		local n = 0
		while m.stage ~= "say" and n < 200 do P.run(0.05) n += 1 end
		P.run(4)
		want(#copies == 0, "there's nothing to say", #copies)
		want(count("RepeatClick") >= 1 and count("RepeatBreath") == 0, "only a click", count("RepeatClick"))
		want(m.clicks == 1 and m.plays == 0, "how she's counted it")
		-- on her own account, and not too often
		did("gun", 119)
		P.run(0.2)
		want(#m.heard <= 1, "a shot with nobody's name for it")
		did("hammer", 80, false)
		P.run(0.5)
		m.due = 0
		local times = {}
		reset()
		for _ = 1, 200 do
			well()
			P.run(1)
			if m.stage == "say" and m.t < 1.01 and #m.list > 0 then table.insert(times, P.clock) end
			if #times == 3 or not Hers.all[m.w.id] then break end
		end
		local least = 1e9
		for i = 2, #times do least = math.min(least, times[i] - times[i - 1]) end
		P.say("three times in", times[#times] and times[#times] - times[1], "never sooner than", least)
		want(#times >= 3 and least > 35, "not all the time", #times, least)
		-- with a few of them round her already, she waits
		e.cx = "server"
		for i = 1, 4 do local w = Brain.spawn("fresh", "fresh_denim", m.w.pos + V.new(8 * i - 20, 0, 9), V.new(0, 0, 1), "curious") w.burst = 99 end
		m.stage, m.due, m.look = "follow", 0, 99
		local plays = m.plays
		for _ = 1, 12 do well() P.run(0.5) end
		want(m.plays == plays, "there's enough of them here already")
		-- and that's the last of her, once there's nobody left to listen to
		for _, w in Brain.all do if w ~= m.w then Brain.remove(w) end end
		want(Hers.all[m.w.id], "she's still here for it")
		People.hurt(me, 900, me.pos + V.new(0, 0, -4), "claw")
		P.run(1.5)
		want(not me.alive and not Hers.all[m.w.id] and not Brain.all[m.w.id], "she's gone when you are", me.alive, where(m))
	elseif part == "meet" then
		Director.busy = function() return false end
		local function fresh(gap, face)
			Director.calm = true
			clear()
			P.put(18, 330)
			well()
			P.run(0.1)
			local at, a = lane(gap)
			Body.yaw, Body.pitch = a, 0
			P.run(0.1)
			local m = hers(at)
			if face then m.w.face = face end
			Director.calm = false
			return m
		end
		-- seen, by torchlight
		local m = fresh(40)
		m.look = 99
		P.face(m.w.pos + V.yAxis * 4)
		P.tap("F")
		P.run(0.2)
		P.say("your light's on:", me.light, "clear:", Brain.clear(me.eye, m.w.pos + V.yAxis * 5), "looking at her:", (m.w.pos + V.yAxis * 5 - me.eye).Unit:Dot(me.gaze))
		for _ = 1, 40 do P.run(0.05) if m.stage == "flee" then break end end
		want(m.stage == "flee" and m.shy == 1, "she's off", where(m))
		local from = flat(m.w.pos, me.pos)
		P.run(3)
		want(flat(m.w.pos, me.pos) > from + 20, "and quickly", from, flat(m.w.pos, me.pos))
		want(Hers.all[m.w.id] and m.due > 0, "but she's not finished")
		P.tap("F")
		-- walked right into
		m = fresh(30)
		m.look = 99
		did("hammer", 80, false) did("hit", 74)
		P.run(0.2)
		reset()
		local by = m.w.pos + ((me.pos - m.w.pos) * FLAT).Unit * 6
		P.put(by.X, by.Z)
		m.w.face = ((me.pos - m.w.pos) * FLAT).Unit
		local hp = me.hp
		for _ = 1, 20 do P.run(0.05) if m.stage == "caught" then break end end
		want(m.stage == "caught", "in her face", where(m))
		P.run(0.2)
		want(count("RepeatAll") == 1, "all of it at once", count("RepeatAll"))
		local n = 0
		while m.stage == "caught" and n < 100 do P.run(0.05) n += 1 end
		P.say(string.format("in your face for %.1f s, and it cost you %.0f. %s", n * 0.05, hp - me.hp, where(m)))
		want(m.stage == "flee" and hp - me.hp < 24, "once, and away", where(m), hp - me.hp)
		P.run(3)
		want(flat(m.w.pos, me.pos) > 25, "well away", flat(m.w.pos, me.pos))
		-- hit
		m = fresh(30)
		m.look = 99
		e.cx = "server"
		Brain.struck(m.w, "chest", 20, V.new(0, 0, 4), 6, e.player)
		P.run(0.3)
		want(m.stage == "flee", "hit, and off", where(m))
		-- how many it takes
		for _, blow in { { "machete", 26 }, { "axe", 40 } } do
			m = fresh(30)
			n = 0
			while not m.w.dead and n < 9 do e.cx = "server" Brain.struck(m.w, "chest", blow[2], V.new(0, 0, 1), 1, e.player) n += 1 end
			P.say(blow[1] .. " would take", n)
			want(n <= 3, "she's no fighter", blow[1], n)
		end
		P.run(1)
		local reeds = 0
		for _, x in e.workspace.World.Items:GetChildren() do if x:GetAttribute("Item") == "reed" then reeds += 1 end end
		want(reeds >= 1, "there's a reed to be had out of her", reeds)
		-- crept up on, while she's giving you your own hammer back, with nobody to help
		local got = 0
		for i = 1, 4 do
			e.cx = "server"
			me.slots, me.hand = { { name = "machete", wear = 1 } }, 1
			People.sendBag(me)
			m = fresh(44)
			if Body.crouch > 0.5 then P.tap("C") end
			for _ = 1, 4 do did("hammer", 80, false) P.run(0.9) end
			m.look = 99
			Hers.ask(m)
			for _ = 1, 40 do P.run(0.05) if m.stage == "say" then break end end
			local Take, low = P.client("Takedown"), false
			local slow = 0
			for _ = 1, 220 do
				well()
				local d = (m.w.pos - Body.feet) * FLAT
				Body.yaw = math.atan2(-d.X, -d.Z)
				if process.env.TRACE and _ % 10 == 0 then P.say("   ", where(m), string.format("facing %.2f, you at %.1f, %s low %s", m.w.face:Dot(((me.pos - m.w.pos) * FLAT).Unit), (me.vel * FLAT).Magnitude, tostring(m.turned), tostring(me.crouch))) end
				if m.stage == "caught" or m.stage == "flee" then break end
				if Take.mark == m.w.id then break end
				e:key("W", d.Magnitude > 2.4)
				-- (round whatever's in the way; and at a run for as long as she's talking)
				if m.stage == "say" and m.t > 0.5 and m.t < m.secs - 0.6 and d.Magnitude > 16 then e:key("LeftShift", true) else e:key("LeftShift", false) end
				slow = if Body.speed < 1.5 and _ > 8 then slow + 1 else math.max(0, slow - 0.34)
				e:key("D", slow > 2)
				-- (at a walk while she's talking, and low the rest of the way)
				if d.Magnitude < 13 and Body.crouch < 0.5 and not low then low = true P.tap("C") end
				P.run(0.05)
			end
			e:key("W", false) e:key("D", false) e:key("LeftShift", false)
			if Take.mark == m.w.id then
				reset()
				P.click(1, 0.08)
				P.run(1.6)
				if m.w.dead then
					got += 1
					want(count("RepeatAll") == 0, "and never a sound out of her")
				end
			end
			P.say("creeping up", i, where(m), "dead", m.w.dead, string.format("%.1f into it", m.t))
		end
		want(got >= 3, "she can be crept up on", got)
	elseif part == "nights" then
		P.put(18, 330)
		Director.busy = function() return false end
		local function night(day)
			clear()
			Director.calm = true
			to(day, 14)
			Director.calm = false
			to(day, 20.4)
			local n, first = 0, nil
			for _ = 1, 6 do
				well()
				Hers.due = 0
				P.run(2.5)
				e.cx = "server"
				for _, w in Brain.all do if w.kind ~= "repeater" then Brain.remove(w) end end
				local c = 0
				for _, m in Hers.all do c += 1 first = first or m end
				n = math.max(n, c)
				if first then break end
			end
			return n, first
		end
		want(night(1) == 0, "not the first night")
		want(night(2) == 0, "nor the second")
		local n, m = night(3)
		want(n == 1, "the third", n)
		if m then
			P.say("came up", where(m))
			want(flat(m.w.pos, me.pos) > 60, "nobody saw her come", flat(m.w.pos, me.pos))
			want(Director.echoed == 3, "and it'll be on the radio", Director.echoed)
			want(Director.laid().echo == 3, "and it's kept")
			-- the horn
			e.cx = "server"
			P.run(6)
			-- and she's away before it's light
			Director.calm = false
			to(4, 7.5)
			for _ = 1, 30 do well() P.run(1) if not Hers.all[m.w.id] then break end end
			want(not Hers.all[m.w.id] and not Brain.all[m.w.id], "gone by daylight", where(m))
		end
		want(night(7) == 0, "never on a seventh")
	elseif part == "tin" then
		local Forage, Craft = P.server("Forage"), e:require(rs.Shared.Craft, "server")
		P.put(18, 330)
		well()
		e.cx = "server"
		me.slots, me.hand = { { name = "hammer", wear = 1 } }, 1
		for k in me.counts do me.counts[k] = 0 end
		me.counts.reed, me.counts.emptytin, me.counts.wire = 1, 1, 1
		want(Forage.hand(me, "echotin") and me.counts.echotin == 1 and me.counts.reed == 0 and me.counts.emptytin == 0 and me.counts.wire == 0, "what it's made of")
		People.sendBag(me)
		P.run(0.5)
		local function throw(yaw)
			Body.yaw, Body.pitch = yaw or 0, 0.25
			P.run(0.2)
			P.tap("F", 0.5) P.run(0.4)
			want(Toss.mine and Toss.mine.id == "echotin", "it's in your hand", Toss.mine and Toss.mine.id)
			P.shot("in your hand", 40)
			reset()
			P.tap("F")
			P.run(0.4)
		end
		local function lying()
			for _, x in e.workspace.World.Items:GetChildren() do if x:GetAttribute("Item") == "echotin" then return x end end
			return nil
		end
		did("glass", 86, false)
		want(Echo.last[e.player] == "glass", "the last loud thing you did", Echo.last[e.player])
		local far = Brain.spawn("fresh", "fresh_denim", ground(18, 262), V.new(0, 0, -1), "wander")
		far.burst, far.t = 99, 0
		throw()
		P.run(4)
		P.shot("saying it", 60)
		P.run(9.5)
		want(#copies == 3, "three times", #copies)
		if #copies == 3 then
			P.say(string.format("at %.1f, %.1f and %.1f, %.0f away", copies[1].t, copies[2].t, copies[3].t, flat(copies[1].at, me.pos)))
			want(copies[2].t - copies[1].t > 3.5 and copies[1].level == Rules.KINDS.glass.level, "and as loud as that")
		end
		want(count("RepeatBreath") == 3 and count("HitGlass") == 3, "what you'd have heard", count("RepeatBreath"), count("HitGlass"))
		want(text("your breaking glass, but hollow"), "and in words", words[#words] and words[#words].text)
		want(flat(far.pos, copies[1] and copies[1].at or me.pos) < 30 and far.prey == nil, "it's gone to look", flat(far.pos, me.pos), far.state)
		if not far.dead then Brain.remove(far) end
		P.run(1)
		local t = lying()
		want(t ~= nil, "it's still a tin")
		local parts = 0
		for _ in Toss.all do parts += 1 end
		want(parts == 0, "nothing left hanging about", parts)
		-- go and get it, and once more, having said nothing since
		if t then
			local at = t.CFrame.Position
			P.put(at.X, at.Z + 2.4)
			well()
			P.face(at)
			P.run(0.6)
			P.shot("on the ground", 40)
			e:key("E", true) P.run(0.6) e:key("E", false) P.run(0.6)
			want((me.counts.echotin or 0) == 1 and not lying(), "it's yours again", me.counts.echotin)
			Echo.last[e.player] = nil
			throw(math.pi)
			P.run(4.6)
			want(#copies == 1 and copies[1].level == Rules.KINDS.tins.level, "with nothing to say but itself", #copies)
		end
	elseif part == "two" then
		P.put(18, 330)
		well()
		local mate = e:join2("Friend")
		e.toMate = function() end
		e:say2(Net.Report, "ready")
		P.run(1)
		local other = People.all[mate]
		local function beside()
			local at = ground(24, 326)
			other.root.CFrame = CF.new(at.X, at.Y + 2.95, at.Z)
			other.hp, other.bornAt = math.max(other.hp, 60), -99
		end
		P.run(1, beside)
		local m = hers(ground(18, 392))
		Director.calm = false
		Director.busy = function() return false end
		P.run(0.5, beside)
		e.cx = "server"
		Noise.emit(other.pos, 74, 0.5, mate, "voice")
		P.run(0.3, beside)
		want(#m.heard == 1 and m.heard[1].who == mate and Rules.voice(m.heard[1].key), "their voice", #m.heard, m.heard[1] and m.heard[1].key)
		reset()
		want(ask(m, beside), "she's at it", where(m))
		P.run(2.4, beside)
		want(text("your friend's voice, but hollow"), "whose it was", #copies, #words, words[1] and words[1].text, m.last)
		-- somebody really is on the floor
		P.run(4, beside)
		e.cx = "server"
		local function floor() beside() other.down, other.left = true, 60 end
		floor()
		reset()
		want(ask(m, floor), "she's at it", where(m))
		P.run(3, floor)
		want(#copies == 0, "not that. Not now", #copies, other.down, m.heard[#m.heard].key)
		other.down = false
	elseif part == "dog" then
		local Dogs = P.server("Dogs")
		P.put(18, 330)
		well()
		e.cx = "server"
		local dog = Dogs.spawn("mastiff", "tan", ground(21, 331), false, e.player, 338)
		Dogs.active[e.player], Dogs.kennel[e.player] = dog, {}
		dog.trust = 0.9
		P.run(2)
		local m = hers(ground(40, 384))
		m.look, m.w.k = 99, table.clone(m.w.k)
		Director.calm = false
		Director.busy = function() return false end
		local growls = 0
		local tell = {}
		Net.listen(function(what, id, how) if what == "voice" and id == dog.w.id and how == "Growl" then growls += 1 end end)
		P.run(3)
		local d = ((m.w.pos - dog.w.pos) * FLAT).Unit
		P.say("the dog:", dog.w.state, dog.w.mood, string.format("%.2f towards her, %.0f from you", d:Dot(dog.w.face), flat(dog.w.pos, me.pos)))
		want(d:Dot(dog.w.face) > 0.8 and dog.w.mood == "loom", "it's looking right at her", d:Dot(dog.w.face), dog.w.mood)
		local far = 0
		for _ = 1, 20 do well() P.run(0.5) far = math.max(far, flat(dog.w.pos, me.pos)) end
		want(far < 14 and not dog.targetId, "and it stops with you", far)
		-- and comes along when you go
		for i = 1, 14 do P.put(18 - i * 2, 330) well() P.run(0.4) end
		P.run(2)
		want(flat(dog.w.pos, me.pos) < 16, "and follows on", flat(dog.w.pos, me.pos))
	elseif part == "panel" then
		-- put there and set off from the test panel; and the foghorn, that calls her with the rest
		local Horn, Command = P.server("Horn"), P.server("Command")
		Command.may = function() return true end
		P.put(18, 330)
		Director.calm = false
		Director.busy = function() return false end
		local said = {}
		Net.listen(function(what, a, b) if what == "test" and a == "said" then table.insert(said, b) end end)
		local function press(...) e.cx = "client" e:require(rs.Shared.Net, "client").Command:FireServer(...) P.run(0.4) end
		press("say")
		press("spawn", "repeater", 1, ground(18, 362), false)
		local id, m = next(Hers.all)
		want(m, "she's there")
		press("spawn", "repeater", 1, ground(18, 300), false)
		local n = 0
		for _ in Hers.all do n += 1 end
		want(n == 1, "and there's only one of her", n)
		if m then
			did("hammer", 80, false)
			P.run(0.4)
			reset()
			press("say")
			for _ = 1, 200 do well() P.run(0.1) if #copies > 0 then break end end
			want(#copies == 1, "she says it", where(m), #m.heard)
			P.run(5)
			e.cx = "server"
			want(Horn.sound(e.player), "sounded")
			for _ = 1, 8 do well() P.run(0.5) end
			want(m.w.called ~= nil, "she's called", where(m))
			local from = m.w.pos
			did("glass", 86, false)
			want(#m.heard == 1, "and isn't listening", #m.heard)
			for _ = 1, 20 do well() P.run(1) end
			want(flat(m.w.pos, from) > 40 or m.w.dead, "on her way down", flat(m.w.pos, from))
			e.cx = "server"
			Horn.stop()
			for _ = 1, 12 do well() P.run(0.5) end
			want(m.w.called == nil and (m.stage == "follow" or m.off), "and it's you again", where(m))
			want(id == m.w.id, "the same one")
		end
		Director.lay({ echo = 3 }, 0)
		want(Director.echoed == 3 and Director.laid().echo == 3, "which night it was is kept", Director.echoed)
	elseif part == "looks" then
		Director.busy = function() return false end
		P.put(18, 330)
		well()
		P.run(0.2)
		local at, a = lane(20, 9)
		Body.yaw, Body.pitch = a, 0
		P.run(0.1)
		local m = hers(at)
		m.look = 99
		local w = m.w
		local function hold(secs) for _ = 1, math.ceil(secs / 0.1) do m.stage, m.look, m.seen = if m.stage == "say" then "say" else "follow", 99, 0 P.run(0.1) end end
		Director.calm = false
		did("hammer", 80, false) P.run(0.6) did("hammer", 80, false)
		w.face = ((me.pos - w.pos) * FLAT).Unit
		hold(1.5)
		-- (off: how far to her left, up, and in front of her)
		local function near(note, off, up, fov) local h = w.pos + V.yAxis * (up or 5.7) local f = CF.lookAt(V.zero, w.face) P.shots:take(CF.lookAt(h + f:VectorToWorldSpace(V.new(off.X, off.Y, -off.Z)), h), fov or 40, note, 90) end
		P.say("what time it looks like:", e.game:GetService("Lighting").ClockTime, "dark:", People.dark)
		near("face", V.new(0.5, 0.2, 3)) near("side", V.new(3, 0.2, 0.6)) near("behind", V.new(-1.4, 0.5, -3)) near("all of her", V.new(3, 1, 8), 3.2, 50)
		P.face(w.pos + V.yAxis * 3)
		P.shot("across the clearing", 90)
		P.tap("F") hold(0.4) P.shot("by torchlight", 90) near("by torchlight, close to", V.new(1, 0, 4))
		Hers.ask(m)
		for _ = 1, 40 do m.look, m.seen = 99, 0 P.run(0.05) if m.stage == "say" then break end end
		hold(1.7)
		near("saying it", V.new(1.6, 0.1, 2.8)) near("saying it, all of her", V.new(-3, 1, 7), 3.6, 50)
		P.shot("saying it, from you", 90)
		want(text("your hammer, but hollow"), "in words", words[1] and words[1].text)
		-- the tin and the reed, lying about
		e.cx = "server"
		local by = me.pos + V.new(-math.sin(a), 0, -math.cos(a)) * 4
		Home.lay("echotin", V.new(by.X - 0.6, P.Land.height(by.X - 0.6, by.Z), by.Z), 1)
		Home.lay("reed", V.new(by.X + 0.6, P.Land.height(by.X + 0.6, by.Z), by.Z), 1)
		P.run(0.4)
		P.face(by - V.yAxis * 2.9)
		P.run(0.2)
		P.shot("an echo tin, and a reed", 60)
	end
	P.say(if bad == 0 then "all right" else "NOT RIGHT: " .. bad)
end
