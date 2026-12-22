-- the blind one. PART=feel (how near you can go, on what, how fast), lose (it felt you: stop, and it's lost), fight (its hands),
-- hall (the usher at the Orpheum), look (pictures)
local process = require("@lune/process")
return function(P)
	local e, V = P.e, P.V
	local rs = e.game:GetService("ReplicatedStorage")
	local Body, Herd, Hud, Ear = P.client("Body"), P.client("Herd"), P.client("Hud"), P.client("Ear")
	local People, Brain, Director, Noise = P.server("People"), P.server("Brain"), P.server("Director"), P.server("Noise")
	local Nav = e:require(rs.Shared.Nav, "server")
	Director.calm = true
	local me = People.all[e.player]
	local bad = 0
	local function want(ok, what) if not ok then bad += 1 P.say("WRONG:", what) end end
	local function well() me.hp, me.bleed, me.arm, me.ankle, me.bornAt, me.down = 100, 0, 0, 0, -99, nil Body.effort, Body.pain, Body.daze, Body.loss = 0, 0, 0, 0 end
	local function clean() e.cx = "server" for _, w in Brain.all do Brain.remove(w) end P.run(0.1) end
	local hint = Hud.hint
	Hud.hint = function(line, ...) P.say("   tip:", line) return hint(line, ...) end
	local heard = {}
	local play = Ear.play
	Ear.play = function(name, ...) heard[name] = (heard[name] or 0) + 1 return play(name, ...) end
	local function sounds(note)
		local out = {}
		for n, c in heard do table.insert(out, n .. " " .. c) end
		table.sort(out)
		P.say(note .. ": " .. table.concat(out, ", "))
		heard = {}
	end
	local function off() for _, k in { "W", "A", "S", "D", "LeftShift", "X", "C" } do e:key(k, false) end end
	local CF = require("@lune/roblox").CFrame
	local function side(note, at, o) if process.env.SHOTS then P.shots:take(CF.lookAt(at + o, at), 48, note, 60) end end
	local part = process.env.PART or "feel"
	-- keep it standing still with its hands down, or on the move, whichever is asked for
	local function hold(w, how)
		if w.state == "hunt" or w.state == "attack" then return end
		if how == "listening" then
			if w.state ~= "curious" then w.state, w.mood, w.t = "curious", "curious", 0 end
			w.burst = 99
		else
			w.state, w.mood, w.burst, w.target, w.legs, w.leg = "wander", "idle", 99, nil, {}, 1
			if w.t > 50 then w.t = 0 end
		end
	end
	if part == "feel" then
		-- up and down in front of it, on each kind of ground, at each speed: does it notice?
		local GAITS = { { "sprint", { "W", "LeftShift" } }, { "jog", { "W" } }, { "walk", { "W", "X" } }, { "creep", { "W", "X", "C" } } }
		local only = process.env.GAIT
		-- where you start, and which way you go
		local PLACES = { { "the road", 4, 330, V.new(0, 0, -1) }, { "off the road", 18, 330, V.new(0, 0, -1) }, { "main street", 420, -20, V.new(1, 0, 0) } }
		for i, place in PLACES do
			if process.env.WHERE and tonumber(process.env.WHERE) ~= i then continue end
			local on = place[4]
			local off_ = V.new(-on.Z, 0, on.X)
			for _, g in GAITS do
				if only and only ~= g[1] then continue end
				local got = {}
				for _, how in { "left alone", "listening" } do
					local least = nil
					for _, gap in (if i == 3 then { 44, 34, 26, 20, 15, 11, 8, 5 } else { 32, 24, 18, 14, 10, 7, 5 }) do
						clean() well()
						P.put(place[2], place[3])
						P.face(Body.cf.Position + on * 50)
						local from = Body.feet
						-- off to one side of where you'll be halfway along. On the street, further along it
						local spot = if i == 3 then from + on * (gap + 8) else from + on * 8 + off_ * gap
						local w = Brain.spawn("dowser", "dowser_usher", V.new(spot.X, P.Land.height(spot.X, spot.Z), spot.Z), -off_, "wander")
						if how == "listening" then hold(w, how) else w.burst = 99 end
						w.k = table.clone(w.k) w.k.walk = 0.01
						local noticed = false
						for _, k in g[2] do e:key(k, true) end
						local t0 = P.clock
						while P.clock - t0 < 6 and ((Body.feet - from) * V.new(1, 0, 1)).Magnitude < (if i == 3 then 8 else 16) do
							P.run(1 / 30)
							Body.effort = 0
							if how == "listening" then hold(w, how) end
							if w.state == "hunt" then noticed = true break end
						end
						off()
						for _ = 1, 20 do P.run(1 / 30) if w.state == "hunt" then noticed = true end end
						if noticed then least = gap break end
					end
					table.insert(got, string.format("%s %s", how, if least then least .. " studs" else "not at all"))
				end
				P.say(string.format("%-13s %-6s: felt from %s", place[1], g[1], table.concat(got, ", ")))
			end
		end
	elseif part == "rates" then
		-- it's coming for you, from GAP studs off, and you stop dead. How often does it find you?
		local i = tonumber(process.env.WHERE or "1")
		local x, z, on = table.unpack(if i == 3 then { 440, -20, V.new(1, 0, 0) } else { 4, 330, V.new(0, 0, -1) })
		for _, gap in (if process.env.GAP then { tonumber(process.env.GAP) } else { 8, 12, 18, 26 }) do
			local n, found, near, hp = 0, 0, 0, 0
			for turn = 1, tonumber(process.env.TIMES or "8") do
				clean() well()
				P.put(x, z)
				P.face(Body.cf.Position + on * 50)
				local spot = Body.feet + on * gap
				local w = Brain.spawn("dowser", if turn % 2 == 0 then "dowser_usher" else "dowser_piano", V.new(spot.X, P.Land.height(spot.X, spot.Z), spot.Z), -on, "wander")
				w.burst = 99
				P.run(0.2)
				Brain.feel(w, Body.feet, 14, e.player) -- one loud step
				local least = 1e9
				local away = V.new(-on.Z, 0, on.X)
				local was = ""
				for f = 1, 30 * 14 do
					P.run(1 / 30)
					if process.env.TRACE and (w.state ~= was or f % 15 == 0) then
						was = w.state
						local flat = function(v) return if v then string.format("%.1f,%.1f", v.X - Body.feet.X, v.Z - Body.feet.Z) else "-" end
						P.say(string.format("   %5.1f %-8s it %s  felt %s (%.1f s ago) target %s pokes %d home %s hp %.0f", f / 30, w.state, flat(w.pos), flat(w.felt), e.now - 0 - 0, flat(w.target), w.pokes, flat(w.home), me.hp))
					end
					Body.effort = 0
					if process.env.DANCE then
						-- while it taps, creep off to one side; when it stops, so do you
						local go_ = w.state == "wander" and not Herd.all[w.id].quiet and least < 1e9
						if go_ then P.face(Body.cf.Position + away * 50) end
						e:key("W", go_) e:key("X", go_) e:key("C", go_)
					end
					least = math.min(least, ((w.pos - Body.feet) * V.new(1, 0, 1)).Magnitude)
				end
				off()
				n += 1
				if me.hp < 95 then found += 1 end
				near += least hp += me.hp
			end
			P.say(string.format("one loud step, %d studs off, then dead still for 14 s: found you %d of %d times; nearest it came %.1f on average, health left %.0f", gap, found, n, near / n, hp / n))
		end
	elseif part == "lose" then
		-- in the open: run past it, stop dead, see what it does
		for _, place in { { "the road", 4, 330, 14 }, { "the farmhouse", 0, 0, 12 } } do
			clean() well()
			if place[1] == "the road" then
				P.put(place[2], place[3])
				P.face(V.new(place[2], Body.cf.Position.Y, 0))
			else
				P.put(-1, 11)
				P.face(V.new(-1, Body.cf.Position.Y, -20))
			end
			local from = Body.feet
			local w = Brain.spawn("dowser", "dowser_piano", if place[1] == "the road" then V.new(place[2] + 15, 14, place[3] - 12) else V.new(6, 14, 24), V.new(-1, 0, 0), "wander")
			w.burst = 5
			heard = {}
			local was, t0 = "", P.clock
			local function watch(secs, note)
				for _ = 1, math.floor(secs * 30) do
					P.run(1 / 30)
					if w.state ~= was then
						local d = ((w.pos - Body.feet) * V.new(1, 0, 1)).Magnitude
						P.say(string.format("   %s: %-7s %.1f studs from you, felt you %.1f s ago, tips %s; hp %.0f", note, w.state, d, math.min(99, e.now and P.clock and (w.feltAt > 0 and 0 or 99) or 0), tostring(Herd.all[w.id] and Herd.all[w.id].w.rods and #Herd.all[w.id].w.rods), me.hp))
						was = w.state
					end
				end
			end
			watch(1, "standing")
			P.say(place[1] .. ": you run")
			e:key("W", true) e:key("LeftShift", true)
			watch(1.2, "running")
			off()
			P.say("   and stop")
			local least = 1e9
			for _ = 1, 100 do watch(0.1, "still") least = math.min(least, ((w.pos - Body.feet) * V.new(1, 0, 1)).Magnitude) end
			P.say(string.format("%s: it came within %.1f studs in ten seconds; you have %.0f", place[1], least, me.hp))
			sounds("heard")
		end
	elseif part == "fight" then
		-- it's found you. What does it do to you in ten seconds of standing there, and of backing off?
		for _, how in { "standing there", "backing off slowly", "running" } do
			clean() well()
			P.put(4, 300)
			P.face(V.new(4, Body.cf.Position.Y, 280))
			local w = Brain.spawn("dowser", "dowser_usher", Body.feet + V.new(0, 0, -9), V.new(0, 0, 1), "hunt")
			w.felt, w.feltAt, w.prey, w.pokes = Body.feet, 1e9, e.player, 3
			P.run(0.2) w.feltAt = -99
			Brain.feel(w, Body.feet, 20, e.player)
			local hits, hp = 0, 100
			if how == "backing off slowly" then e:key("S", true) e:key("X", true) elseif how == "running" then P.face(Body.cf.Position + V.new(0, 0, 10)) e:key("W", true) e:key("LeftShift", true) end
			for f = 1, 300 do
				P.run(1 / 30)
				if me.hp < hp - 5 then hits += 1 end
				hp = me.hp
				if how == "standing there" then P.face(Herd.all[w.id].w.pose.Head.Position) if f < 90 and f % 5 == 0 then P.shot(string.format("%s %.2f", w.state, f / 30), 60) end end
				if me.hp < 20 then break end
			end
			off()
			want(how ~= "running" or hits < 2, "running didn't get you away from it")
			P.say(string.format("%s: hit %d times, %.0f left, it's %.1f studs off and %s", how, hits, me.hp, ((w.pos - Body.feet) * V.new(1, 0, 1)).Magnitude, w.state))
		end
		sounds("heard")
		-- hands, head and chest with a crowbar and a hatchet: how many blows
		local Net = e:require(rs.Shared.Net, "client")
		for _, tool in { "hammer", "crowbar", "hatchet", "bat", "machete", "sledge" } do
			local out = {}
			me.slots = { { name = tool, wear = 1 } } me.hand = 1 People.sendBag(me)
			P.run(0.4)
			for _, where in { "head", "chest", "armL" } do
				clean() well()
				P.put(4, 300)
				local w = Brain.spawn("dowser", "dowser_usher", Body.feet + V.new(0, 0, -4), V.new(0, 0, 1), "wander")
				local n = 0
				while not w.dead and n < 30 do
					well() me.lastHit = -9 e.cx = "client"
					if w.state ~= "down" and w.state ~= "rise" then w.state, w.t, w.burst = "wander", 0, 99 end
					Net.Act:FireServer("hit", w.id, where, 1, V.new(0, 0, -1))
					P.run(0.12) n += 1
				end
				table.insert(out, where .. " " .. n)
			end
			P.say(string.format("%-8s blows to finish it: %s", tool, table.concat(out, ", ")))
		end
	elseif part == "hall" then
		local Plans, Plan = e:require(rs.Shared.Plans, "server"), e:require(rs.Shared.Plan, "server")
		local p for _, q in Plans do if q.name == "orpheum" then p = q end end
		local at = Plan.stand(p, P.Land.height(p.x, p.z))
		P.put((at * V.new(0, 0, 17)).X, (at * V.new(0, 0, 17)).Z, (at * V.new(0, 0, 17)).Y + 3)
		P.run(4)
		local w for _, q in Brain.all do if q.kind == "dowser" then w = q end end
		want(w ~= nil, "there's no usher")
		P.say("asleep in the picture house:", if w then w.look .. " " .. w.state .. " " .. tostring(at:Inverse() * w.pos) else "nobody")
		local spot = at * V.new(0, 0, 9.6)
		P.put(spot.X, spot.Z, spot.Y + 3)
		P.run(3)
		if not w then
			local s = at * V.new(0.6, 0, -13)
			w = Brain.spawn("dowser", "dowser_usher", s, (at * V.new(0.6, 0, 0) - s).Unit, "still")
			P.run(1)
		end
		P.face(w.pos + V.new(0, 4, 0)) P.run(0.1)
		P.tap("F") P.run(0.3)
		P.shot("from the back of the hall", 120)
		local was = ""
		local function watch(secs, note, every)
			for f = 1, math.floor(secs * 30) do
				P.run(1 / 30)
				if w.state ~= was then P.say(string.format("   %s: %s, %.1f studs from you; hp %.0f", note, w.state, ((w.pos - Body.feet) * V.new(1, 0, 1)).Magnitude, me.hp)) was = w.state end
				if every and f % every == 0 then P.face(Herd.all[w.id].w.pose.Head.Position) P.shot(note .. " " .. w.state, 90) end
			end
		end
		watch(1, "sitting quiet")
		-- down the aisle at a creep, on carpet
		e:key("W", true) e:key("X", true)
		for i = 1, 12 do P.face(w.pos + V.new(0, 4, 0)) watch(0.5, "creeping down the aisle") if ((w.pos - Body.feet) * V.new(1, 0, 1)).Magnitude < 7 then break end end
		off()
		P.face(Herd.all[w.id].w.pose.Head.Position) P.run(0.05)
		P.shot("close to it", 60)
		watch(2, "standing by it")
		-- and then somebody runs
		P.face(spot + V.new(0, 5, 0))
		e:key("W", true) e:key("LeftShift", true)
		watch(0.9, "running up the aisle", 9)
		off()
		watch(5, "standing still", 15)
		sounds("heard")
	else
		for i, look in { "dowser_usher", "dowser_piano" } do
			clean()
			P.put(4, 300)
			local w = Brain.spawn("dowser", look, Body.feet + V.new(0, 0, -7), V.new(0, 0, 1), "wander")
			w.k = table.clone(w.k) w.k.walk = 0.01
			P.run(0.5)
			for a = 0, 5 do
				local t = a / 6 * 2 * math.pi
				w.state, w.mood, w.burst, w.t = if a % 2 == 0 then "wander" else "curious", if a % 2 == 0 then "idle" else "curious", 99, 0.5
				P.run(0.6)
				side(look .. " " .. (if a % 2 == 0 then "tapping" else "listening"), w.pos + V.new(0, 2.6, 0), V.new(math.sin(t) * 9, 1.4, math.cos(t) * 9))
			end
		end
	end
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
