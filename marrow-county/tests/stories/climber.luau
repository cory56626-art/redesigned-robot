-- the one up the tree. PART: up (it's seen to move, and it stays up there), fell (cut its tree down, with real swings), solo (the same, and stand there),
-- hurt (wing it), kill (shoot it dead up there), shove (knocked loose, alive), back (lose it, and it goes up another), join (somebody comes in with one
-- up a tree), felled (its own tree doesn't kill it, twenty times), sow (where they are, each day), all the trees (kinds)
return function(P)
	local e, V, CF, Land = P.e, P.V, P.CF, P.Land
	local env = require("@lune/process").env
	local part = env.PART or "up"
	local rs = e.game:GetService("ReplicatedStorage")
	local Body, Herd, Ear, Hud = P.client("Body"), P.client("Herd"), P.client("Ear"), P.client("Hud")
	local Climbers, Copse, Brain, People, Director, L = P.server("Climbers"), P.server("Copse"), P.server("Brain"), P.server("People"), P.server("Director"), P.server("Logging")
	local FLAT, UP = V.new(1, 0, 1), V.new(0, 1, 0)
	Director.calm = true
	Copse.most = 0
	local me = People.all[e.player]
	local bad = 0
	local function want(ok, ...) if not ok then bad += 1 P.say("WRONG:", ...) end return ok end
	local function done() P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG") end
	local tips = {}
	local hint, play = Hud.hint, Ear.play
	Hud.hint = function(line, ...) table.insert(tips, tostring(line)) P.say("   tip:", line) return hint(line, ...) end
	local heard = {}
	Ear.play = function(name, ...) heard[name] = (heard[name] or 0) + 1 return play(name, ...) end
	local function sounds(note)
		local out = {}
		for n, c in heard do if not string.find(n, "^Step") and n ~= "Cloth" and not string.find(n, "^In%d") and not string.find(n, "^Out%d") then table.insert(out, n .. " " .. c) end end
		table.sort(out)
		P.say(note .. ": " .. table.concat(out, ", "))
		local was = heard
		heard = {}
		return was
	end
	local function well() me.hp, me.bleed, me.arm, me.ankle, me.bornAt, me.down = 100, 0, 0, 0, -99, nil end
	local function clean() e.cx = "server" for id, w in Brain.all do Copse.all[id] = nil Climbers.all[id] = nil Brain.remove(w) end P.run(0.1) end
	local function hold(name)
		me.slots, me.hand = { { name = name, wear = 1 } }, 1
		People.sendBag(me)
		P.run(0.9)
	end
	local function flat(a, b) return ((a - b) * FLAT).Magnitude end
	-- a tree of that sort, out in the open woods, with nothing in the way on that side of it. n: not the first, the next
	local function pick(kind, n, far)
		local list = {}
		for _, t in L.trees do
			if t.crown.Name == kind and Climbers.suits(t) and Land.country(t.root) == "woods" and t.root.Y > 6 then
				local alone = 99
				for _, o in L.trees do if o ~= t then alone = math.min(alone, flat(o.root, t.root)) end end
				if alone > (far or 8) then table.insert(list, t) end
			end
		end
		table.sort(list, function(a, b) return a.key < b.key end)
		return list[n or 1]
	end
	local function row(note, w)
		local o, m = Herd.all[w.id], Climbers.all[w.id]
		P.say(string.format("%-12s %-7s %-6s %-6s hp %3.0f at %.1f up, %4.1f off | drawn %s %s%s %.1f from there, way %.1f", note, m and m.mode or "-", w.state, w.mood, w.hp, w.pos.Y - Land.height(w.pos.X, w.pos.Z), flat(w.pos, me.pos),
			o and tostring(o.climb and o.climb.mode) or "NOT", o and o.mood or "", if o and o.down then " down" else "", o and (V.new(o.w.x.X, o.w.feet[1].at.Y, o.w.x.Z) - w.pos).Magnitude or -1, o and o.climb and o.climb.way or -1))
	end
	-- how far what's drawn is from what's so, and whether any of it went through the wood; every frame it's up there
	local worst, jumped, lastAt, sunk = 0, 0, nil, 0
	local Climber = e:require(rs.Shared.Climber, "client")
	local function honest(w)
		local o = Herd.all[w.id]
		if not o or not o.climb or not o.climb.mode or o.level == 4 then lastAt = nil return end
		local rig = o.w.rig
		local at = rig.world[rig.index.Pelvis].Position
		if o.climb.mode == "up" then
			worst = math.max(worst, (o.pos - w.pos).Magnitude)
			local g = o.climb
			for _, name in { "Pelvis", "Chest", "Head", "HandL", "HandR", "FootL", "FootR" } do
				local p = g.foot:PointToObjectSpace(rig.world[rig.index[name]].Position)
				local mid, r = Climber.bole(g.kind, g.k, p.Y)
				local out = ((p - mid) * FLAT).Magnitude - r
				if out < sunk then sunk = out if out < -0.35 then P.say("IN THE WOOD:", name, string.format("%.2f at %.1f up, r %.2f", out, p.Y, r)) end end
			end
		end
		if lastAt then
			local v = (at - lastAt).Magnitude * 30
			if v > 50 then jumped += 1 if jumped < 6 then P.say("JUMPED", string.format("%.1f studs/s in %s, %.2f in", v, o.climb.mode, o.climb.t)) end end
		end
		for i, cf in rig.world do if cf.Position ~= cf.Position then want(false, "nowhere:", rig.joints[i].name) break end end
		lastAt = at
	end
	local function watch(secs, w, every, each)
		local n, last = 0, 0
		for _ = 1, math.floor(secs * 30) do
			P.run(1 / 30)
			n += 1 / 30
			honest(w)
			if n - last >= (every or 1) then last = n row(string.format("%.1f", n), w) end
			if each and each(n) then return n end
		end
		return n
	end
	-- stand that far off it, and look up at it
	local function by(t, far, dir)
		local at = t.root + (dir or V.new(-1, 0, 0)) * far
		P.put(at.X, at.Z)
		P.face(t.root + UP * 9)
		well()
	end
	-- a view of the two of them from the side
	local function side(t, note, off, high)
		local d = ((me.pos - t.root) * FLAT)
		d = if d.Magnitude > 0.1 then d.Unit else V.new(1, 0, 0)
		local across = V.new(-d.Z, 0, d.X)
		local mid = t.root + d * 2 + UP * (high or 7)
		P.shots:take(CF.lookAt(mid + across * (off or 26) + UP * 1, mid), 50, note, 120)
	end
	clean() well()
	local kind = env.KIND or "pine1"

	if part == "up" then
		for _, k in string.split(env.KINDS or "pine1 pine2 pine3 snag1 snag2", " ") do
			clean()
			worst, jumped, sunk, lastAt = 0, 0, 0, nil
			local t = pick(k, 1, 5)
			if not want(t, "no", k, "for one") then continue end
			by(t, 30)
			local w = Climbers.add(t, 9)
			P.run(0.4)
			local least, most, moved, still, was = 99, 0, 0, 0, w.pos
			watch(tonumber(env.SECS or "24"), w, 6, function()
				local h = w.pos.Y - t.root.Y
				least, most = math.min(least, h), math.max(most, h)
				if (w.pos - was).Magnitude > 0.02 then moved += 1 / 30 else still += 1 / 30 end
				was = w.pos
				well()
			end)
			P.shot(k .. " from 30 off", 200)
			P.say(string.format("%s k %.2f: between %.1f and %.1f up, moving %.1f s of %.0f; drawn up to %.2f from there, deepest in the wood %.2f, jumps %d", k, t.k, least, most, moved, moved + still, worst, sunk, jumped))
			local secs = moved + still
			want(moved > secs * 0.1, "it kept still") want(still > secs * 0.1, "it never kept still")
			want(most - least > 3, "it hardly went anywhere")
			want(w.aloft and least > 5, "it came down for nothing")
			want(worst < 3, "drawn", worst, "from where it is") want(sunk > -0.6, "in the wood by", sunk) want(jumped == 0, "it jumped")
			want(me.hp == 100, "and it hurt somebody")
		end
		sounds("up there")
	elseif part == "film" then
		-- the whole of it, as whoever's cutting the tree down sees it. EVERY: how many frames to a picture
		local t = pick(kind, tonumber(env.N or "1"))
		me.slots, me.hand = {}, 1
		People.sendBag(me)
		by(t, tonumber(env.FAR or "24"))
		local w = Climbers.add(t, 8, math.pi + 1.3)
		local m = Climbers.all[w.id]
		m.rest = 99
		m.met[e.player] = true
		local every, n = tonumber(env.EVERY or "3"), 0
		local function film(secs, note, each)
			for _ = 1, math.floor(secs * 30) do
				P.run(1 / 30)
				if each then each() end
				n += 1
				if n % every == 0 then P.shot(note, 150) end
			end
		end
		P.run(2)
		P.face(t.root + UP * 9)
		film(0.5, "")
		m.toHigh, m.rest = 15, 99
		film(1.6, "")
		m.toRound, m.rest = math.pi + 0.7, 99
		film(0.9, "")
		m.toHigh, m.toRound, m.rest = 9.5, math.pi + 1.4, 99
		film(1.3, "")
		by(t, 5)
		P.run(0.4)
		t.cut = t.cuts - 3
		for _ = 1, 3 do
			e.cx = "server"
			L.chop(me, t.trunk, 1)
			film(if t.day then 0.1 else 0.6, "", function() P.face(t.root + UP * 5) end)
		end
		film(2.6, "", function()
			local at = w.pos + UP * 3
			local d = at - Body.cf.Position
			local yaw, pitch = math.atan2(-d.X, -d.Z), math.atan2(d.Y, (d * FLAT).Magnitude)
			-- (a head only turns so fast)
			Body.yaw += math.clamp((yaw - Body.yaw + math.pi) % (2 * math.pi) - math.pi, -0.28, 0.28)
			Body.pitch += math.clamp(pitch - Body.pitch, -0.2, 0.2)
			me.hp = math.max(me.hp, 40)
		end)
	elseif part == "look" then
		-- pictures of how it's holding on: still, going up, coming down, going round; from out at the side of it, and from behind
		for _, k in string.split(env.KINDS or "pine1 snag1", " ") do
			clean()
			local t = pick(k, 1, 5)
			by(t, 26)
			local w = Climbers.add(t, 11, 2.6)
			local m = Climbers.all[w.id]
			local function go(high, round, note, secs)
				m.toHigh, m.toRound, m.rest = high, round, 99
				m.met[e.player] = true
				P.run(secs)
				local o = Herd.all[w.id]
				local at, n = o.w.rig.world[o.w.rig.index.Chest].Position, (o.pos - (m.foot * (Climber.bole(m.kind, m.k, m.high)))) * FLAT
				n = n.Unit
				local across = V.new(-n.Z, 0, n.X)
				P.shots:take(CF.lookAt(at + across * 9 + n * 3 + UP * 0.5, at), 50, k .. " " .. note, 90)
				P.shots:take(CF.lookAt(at + n * 9.5 + across * 2 - UP * 2, at), 50, k .. " " .. note, 90)
			end
			w.prey = nil
			go(11, 2.6, "still", 1.5)
			go(19, 2.6, "up", 0.45)
			go(19, 2.6, "up 2", 0.13)
			go(19, 2.6, "there", 1.2)
			go(8, 2.6, "down", 0.6)
			go(8, 2.6, "down 2", 0.13)
			go(8, 2.6, "stopped", 1.2)
			go(8, 4.4, "round", 0.3)
		end
	elseif part == "fell" or part == "solo" then
		local t = pick(kind, tonumber(env.N or "1"))
		by(t, 4)
		hold("axe")
		by(t, 4)
		local w = Climbers.add(t, 14)
		P.run(1.5)
		row("before", w)
		P.shot("looking up", 200)
		side(t, "before", 30, 9)
		local n, was = 0, t.cut
		while not t.day and n < 40 do
			P.face(t.root + UP * 3)
			if part == "fell" and env.REAL then
				e:button(1, true) P.run(0.5) e:button(1, false) P.run(0.5)
			else
				e.cx = "server"
				L.chop(me, t.trunk, 1)
				watch(0.7, w, 9)
			end
			n += 1
			if n % 3 == 0 then row("cut " .. n, w) end
			if t.cut < t.cuts then want(w.aloft, "it came down before the tree did") end
		end
		want(t.day, "never got it down")
		row("felled", w)
		sounds("cutting")
		local came, landed, hit, first = nil, nil, nil, nil
		local m = Climbers.all[w.id]
		P.shot("the last of it", 200)
		local k = 0
		watch(6, w, 0.2, function(s)
			k += 1
			if k % 3 == 0 and s < 3.2 then
				P.face(w.pos + UP * 3)
				P.shot(string.format("%.1f %s", s, m.mode), 200)
				side(t, string.format("%.1f %s", s, m.mode), 30, 8)
			end
			if m.mode == "leap" and not came then came = s end
			if m.mode == "land" and not landed then landed = s want(flat(w.pos, me.pos) < 15, "it landed miles off") end
			if me.hp < 100 and not hit then hit = s row("HIT YOU", w) end
			return hit and s > hit + 0.6
		end)
		P.say(string.format("off it %.2f s after it went, down at %.2f, hit you at %.2f", came or -1, landed or -1, hit or -1))
		want(came and landed, "it never came down") want(not w.dead, "it was dead when it got here") want(hit, "and it never touched you")
		want(jumped == 0, "it jumped")
		sounds("and down")
		-- and once you've seen where it came from, you're told to look up next time
		local told = false
		for _ = 1, 24 do
			me.hp = 100
			P.run(0.5)
			for _, line in tips do told = told or line:find("up that tree", 1, true) ~= nil end
			if told then break end
		end
		want(told, "nobody said it was up that tree")
	elseif part == "felled" then
		-- however the tree goes over, it isn't on top of the one that was in it
		local dead, lands, n = 0, 0, 0
		for i = 1, tonumber(env.TIMES or "20") do
			clean() well()
			local t = pick(if i % 2 == 0 then "pine2" else "pine1", i)
			if not t then break end
			by(t, 4)
			local w = Climbers.add(t)
			P.run(0.2)
			t.cut = t.cuts - 1
			e.cx = "server"
			L.chop(me, t.trunk, 1)
			n += 1
			local m = Climbers.all[w.id]
			for _ = 1, 90 do P.run(1 / 30) honest(w) well() if m.mode == "ground" then break end end
			if m.mode == "ground" then lands += 1 end
			P.run(1.5)
			if w.dead then dead += 1 row("DEAD " .. i, w) end
		end
		P.say(string.format("%d trees: %d got down on their feet, %d dead of it, jumps %d", n, lands, dead, jumped))
		want(n > 10 and lands == n, "not all of them landed") want(dead == 0, "the tree got them") want(jumped == 0, "jumped")
	elseif part == "hurt" then
		local t = pick(kind)
		by(t, 24)
		local w = Climbers.add(t, 14)
		P.run(1)
		e.cx = "server"
		local m = Climbers.all[w.id]
		Brain.struck(w, "armR", 14, V.new(1, 0, 0) * 3, 0.2, e.player, "shot")
		row("winged", w)
		watch(4, w, 0.3)
		want(m.mode == "ground" and not w.dead, "it never came down for it, or it died of it")
		want(w.prey == e.player, "and it doesn't know who did it")
		want(jumped == 0, "it jumped")
	elseif part == "kill" or part == "shove" then
		for _, high in { 9, 16 } do
			clean() well()
			local t = pick(kind, 2)
			by(t, 20)
			local w = Climbers.add(t, high, 2.4)
			P.run(1)
			side(t, "before", 24, 8)
			e.cx = "server"
			local o = Herd.all[w.id]
			local top = o.pos.Y
			if part == "kill" then
				-- (what Gunfire does)
				local push = V.new(1, 0, 0) * 8
				local fate = Brain.struck(w, "head", 500, push, 1, e.player, "shot")
				e:require(rs.Shared.Net, "server").Tell:FireAllClients("struck", w.id, "head", push, 1, fate, false)
			else
				Brain.loose(w, V.new(1, 0, 0))
			end
			row("let go", w)
			local s, low, atRest = 0, 99, 0
			local fast = 0
			local lastY
			for i = 1, 75 do
				P.run(1 / 30)
				s += 1 / 30
				local y = if o.w.pts then o.w.pts[1].Y else o.w.rig.world[o.w.rig.index.Pelvis].Position.Y
				if lastY then fast = math.max(fast, (lastY - y) * 30) end
				lastY = y
				low = math.min(low, y)
				if i % 5 == 0 and i < 50 then side(t, string.format("%.1f", s), 24, 8) end
				if i % 10 == 0 then P.say(string.format("   %.1f: hips %.1f over the ground", s, y - Land.height(w.pos.X, w.pos.Z))) end
			end
			local up = lastY - Land.height(w.pos.X, w.pos.Z)
			row("after", w)
			want(up < 3 and up > -0.6, "it's not on the ground:", up)
			want(fast < 60, "it came down at", fast)
			want(o.dead == w.dead, "dead here and not there")
			if part == "shove" and not w.dead then P.run(4) row("later", w) want(w.state ~= "down" and w.pos.Y - Land.height(w.pos.X, w.pos.Z) < 2, "never got up") end
		end
		sounds("off it")
	elseif part == "back" then
		local t = pick(kind)
		by(t, 6)
		local w = Climbers.add(t, 12)
		P.run(0.5)
		e.cx = "server"
		t.cut = t.cuts - 1
		L.chop(me, t.trunk, 1)
		watch(2.2, w, 1)
		-- and you're gone
		local far = t.root + V.new(-150, 0, 0)
		P.put(far.X, far.Z)
		w.prey, w.sure, w.interest = nil, 0, 0
		Brain.become(w, "wander", "idle")
		local up = watch(60, w, 4, function() return w.aloft ~= nil end)
		want(w.aloft, "it never went up another one")
		P.say(string.format("up another after %.1f s", up))
		local m = Climbers.all[w.id]
		want(m and m.tree ~= t, "it's the same one, and that's on the ground")
		watch(6, w, 1)
		want(w.pos.Y - m.foot.Y > 5, "it's hardly up it")
		P.put(m.foot.X + 24, m.foot.Z)
		P.face(w.pos + UP * 3)
		P.run(1)
		row("and there", w)
		local o = Herd.all[w.id]
		want(o and o.climb.mode == "up", "and nobody's told you")
	elseif part == "join" then
		local t = pick(kind)
		by(t, 20)
		local w = Climbers.add(t, 14)
		P.run(3)
		-- somebody else's screen, that's only got describe to go by
		local server, client = e:require(rs.Shared.Net, "server"), e:require(rs.Shared.Net, "client")
		local listen, receive = client.listen, nil
		e.cx = "client"
		local second = e.run(rs.Client.Herd)
		client.listen = function(f) receive = f end
		second.start()
		client.listen = listen
		local tell, box = server.Tell, {}
		server.Tell = { FireClient = function(_, _, ...) table.insert(box, table.pack(...)) end, FireAllClients = function(_, ...) tell:FireAllClients(...) end }
		e.cx = "server"
		Brain.describe(e.player)
		server.Tell = tell
		e.cx = "client"
		for _, msg in box do receive(table.unpack(msg, 1, msg.n)) end
		local o = second.all[w.id]
		want(o and o.climb and o.climb.mode == "up", "it's standing on nothing on theirs")
		want(o and (o.pos - w.pos).Magnitude < 0.1, "and it's in the wrong place")
	elseif part == "sow" then
		Director.calm = false
		for id, w in Brain.all do Brain.remove(w) end
		for _, day in { 1, 2, 3, 4, 6 } do
			clean()
			Director.day, Director.hour = day, 10
			local at = Land.road[7]
			local t = pick("pine1", 5 + day)
			P.put(t.root.X - 5, t.root.Z)
			P.face(t.root + V.new(30, 6, 0))
			Climbers.step(1)
			for _ = 1, 40 do
				well()
				Director.day, Director.hour = day, 10
				P.run(1)
				for id, w in Brain.all do if w.kind ~= "climber" then Brain.remove(w) end end
			end
			local n = {}
			for _, m in Climbers.all do table.insert(n, string.format("%s %.0f off, %.0f up", m.kind, flat(m.w.pos, me.pos), m.high)) end
			P.say("day " .. day .. ": " .. #n .. " | " .. table.concat(n, "; "))
			want(if day == 1 then #n == 0 else #n >= 1 and #n <= 4, "day", day, "has", #n)
		end
	end
	done()
end
