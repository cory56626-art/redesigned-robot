-- the one that was a tree. PART: pass (walk by one, and look round now and then), run, stare, hold (stand still and let it), chop (with each of TOOLS),
-- fell, yard (night, from inside the farmhouse), sow (where they are, each day), wood (pictures of it among the real ones), flare
return function(P)
	local e, V, CF, Land = P.e, P.V, P.CF, P.Land
	local env = require("@lune/process").env
	local part = env.PART or "pass"
	local rs = e.game:GetService("ReplicatedStorage")
	local Body, Hands, Herd, Ear, Hud, Haptics = P.client("Body"), P.client("Hands"), P.client("Herd"), P.client("Ear"), P.client("Hud"), P.client("Haptics")
	local Copse, Mine, Brain, People, Director = P.server("Copse"), P.client("Copse"), P.server("Brain"), P.server("People"), P.server("Director")
	local Net = e:require(rs.Shared.Net, "client")
	local FLAT = V.new(1, 0, 1)
	Director.calm = true
	Copse.most = 0
	local me = People.all[e.player]
	local bad = 0
	local function want(ok, ...) if not ok then bad += 1 P.say("WRONG:", ...) end end
	local function clock(t) e.workspace:SetAttribute("Began", e.now + 1000 - t) Director.began = e.now + 1000 - t end
	local hint, play, buzz = Hud.hint, Ear.play, Haptics.play
	Hud.hint = function(line, ...) P.say("   tip:", line) return hint(line, ...) end
	local heard, felt = {}, {}
	Ear.play = function(name, ...) heard[name] = (heard[name] or 0) + 1 return play(name, ...) end
	Haptics.play = function(name, ...) felt[name] = (felt[name] or 0) + 1 return buzz(name, ...) end
	local function sounds(note)
		local out = {}
		for n, c in heard do if not string.find(n, "^Step") and n ~= "Cloth" and not string.find(n, "^In%d") and not string.find(n, "^Out%d") then table.insert(out, n .. " " .. c) end end
		table.sort(out)
		local f = {}
		for n, c in felt do table.insert(f, n .. " " .. c) end
		table.sort(f)
		P.say(note .. ": " .. table.concat(out, ", ") .. " | felt " .. table.concat(f, ", "))
		heard, felt = {}, {}
	end
	local function well() me.hp, me.bleed, me.arm, me.ankle, me.bornAt, me.down = 100, 0, 0, 0, -99, nil end
	local function clean() e.cx = "server" for id, w in Brain.all do Copse.all[id] = nil Brain.remove(w) end P.run(0.1) end
	local function on(x, z) return V.new(x, Land.height(x, z), z) end
	local function hold(name)
		me.slots, me.hand = { { name = name, wear = 1 } }, 1
		People.sendBag(me)
		P.run(0.9)
	end
	-- a stretch of the forest road, and which way along it
	local n = tonumber(env.AT or "6")
	local a, b = Land.road[n], Land.road[n + 1]
	local way = ((b - a) * FLAT).Unit
	local side = V.new(-way.Z, 0, way.X)
	local function row(note, w)
		local o = Herd.all[w.id]
		local m = Copse.all[w.id]
		local d = ((w.pos - me.pos) * FLAT).Magnitude
		P.say(string.format("%-10s %-6s pace %4.1f, %5.1f off; you %.1f; alone %.1f lost %.1f loom %.1f open %.1f stops %d; watched by %s | drawn %5.1f off, %4.1f from there, held %s owed %d mood %s hidden %.0f near %.0f fear %.2f hp %.0f", note, w.state, w.vel.Magnitude, d, Body.speed,
			m and m.alone or -1, m and m.lost or -1, m and m.loom or -1, m and m.open or -1, m and m.stops or -1, if Copse.watcher(w.pos) then "you" else "nobody",
			o and ((o.pos - Body.feet) * FLAT).Magnitude or -1, o and ((o.pos - w.pos) * FLAT).Magnitude or -1, tostring(o and o.wood and o.wood.held), o and o.wood and o.wood.owed or -1, tostring(o and o.mood), Herd.hidden, Herd.near, Herd.fear, me.hp))
	end
	-- never seen to move
	local lastAt, slipped = {}, 0
	local function honest(w)
		local o = Herd.all[w.id]
		if not o or not o.wood or o.dead then return end
		local t = o.wood
		local was = lastAt[w.id]
		if was and was.held and t.held and (o.mood == "root" or o.mood == "stalk") and math.abs((o.w.yaw - was.yaw + math.pi) % (2 * math.pi) - math.pi) > 0.15 then slipped += 1 if slipped < 6 then P.say("TURNED WHILE LOOKED AT", string.format("%.2f", o.w.yaw - was.yaw)) end end
		if was and was.held and t.held and (o.mood == "root" or o.mood == "stalk") and (was.at - o.w.x).Magnitude > 0.9 then slipped += 1 if slipped < 6 then P.say("MOVED WHILE LOOKED AT", string.format("%.2f", (was.at - o.w.x).Magnitude)) end end
		lastAt[w.id] = if t.held then { held = true, at = (was and was.held and was.at) or o.w.x, yaw = (was and was.held and was.yaw) or o.w.yaw } else { held = false, at = o.w.x, yaw = o.w.yaw }
	end
	local function walk(secs, w, every, each)
		local n, last = 0, 0
		for _ = 1, math.floor(secs * 30) do
			P.run(1 / 30)
			n += 1 / 30
			honest(w)
			if n - last >= (every or 0.5) then last = n row(string.format("%.1f", n), w) end
			if each and each(n) then return n end
		end
		return n
	end
	clean() well()
	if part == "pass" or part == "run" or part == "hold" or part == "stare" or part == "flare" then
		local at = a + way * 26 + side * (tonumber(env.OFF or "13"))
		at = on(at.X, at.Z)
		P.put(a.X, a.Z)
		P.face(a + way * 60 + V.new(0, 4, 0))
		local w = Copse.add(at, -side)
		P.run(1)
		well()
		row("start", w)
		P.shot("on the road", 300)
		e:key("W", true)
		if part == "run" then e:key("LeftShift", true) end
		-- going by
		walk(tonumber(env.WALK or "7"), w, 0.5)
		sounds("going by")
		if part == "hold" then
			e:key("W", false)
			walk(9, w, 0.4, function() return me.hp < 100 end)
			P.shot("hit", 200)
			walk(1.5, w, 0.3)
			sounds("held still")
			P.say("slipped", slipped)
			P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
			return
		end
		-- and looking round
		for k = 1, tonumber(env.TURNS or "4") do
			local yaw = Body.yaw
			e:key("W", false) e:key("LeftShift", false)
			P.face(w.pos + V.new(0, 5, 0))
			for i = 1, 4 do P.run(1 / 30) honest(w) end
			row("turn " .. k, w)
			P.shot("round " .. k, 300)
			walk(1.6, w, 0.4)
			P.shot("still " .. k, 300)
			if part == "stare" and k == 1 then
				local d = (w.pos - Body.feet) * FLAT
				if d.Magnitude > 8 then local p = w.pos - d.Unit * 6.5 P.put(p.X, p.Z) P.face(w.pos + V.new(0, 5, 0)) end
				walk(12, w, 0.5, function() P.face(w.pos + V.new(0, 5, 0)) return me.hp < 100 end)
				P.shot("stared at", 200)
				sounds("staring")
				break
			end
			Body.yaw = yaw Body.pitch = 0
			e:key("W", true)
			if part == "run" then e:key("LeftShift", true) end
			walk(tonumber(env.GAP or "4"), w, 0.5)
			sounds("on again " .. k)
			if me.hp < 100 then break end
		end
		e:key("W", false) e:key("LeftShift", false)
		want(slipped == 0, "moved while it was being looked at,", slipped, "times")
	elseif part == "chop" then
		for _, tool in string.split(env.TOOLS or "hammer crowbar hatchet machete bat axe sledge", " ") do
			clean() well()
			hold(tool)
			local p = a + way * 10
			P.put(p.X, p.Z)
			local at = on(p.X + way.X * 5, p.Z + way.Z * 5)
			P.face(at + V.new(0, 4, 0))
			local w = Copse.add(at, -way)
			P.run(0.3)
			local out, n = {}, 0
			while not w.dead and n < 60 do
				well()
				me.lastHit = -9
				if me.slots[1] then me.slots[1].wear = 1 else me.slots[1] = { name = tool, wear = 1 } end
				w.k = table.clone(w.k) w.k.damage = 0
				Brain.place(w, at)
				local was = w.hp
				e.cx = "client"
				Net.Act:FireServer("hit", w.id, "chest", 1, way)
				P.run(0.12)
				n += 1
				if n <= 3 then table.insert(out, string.format("%.0f", was - w.hp)) end
			end
			P.say(string.format("%-8s %d blows (%s…)", tool, n, table.concat(out, ", ")))
		end
		sounds("chopping")
	elseif part == "fell" then
		hold(env.HAND or "axe")
		local p = a + way * 10
		P.put(p.X, p.Z)
		local at = on(p.X + way.X * 6, p.Z + way.Z * 6)
		P.face(at + V.new(0, 4, 0))
		local w = Copse.add(at, -way)
		P.run(1.2)
		local mid = at + V.new(0, 4, 0)
		local cam = CF.lookAt(mid + side * 17 + V.new(0, 1.5, 0), mid)
		P.shots:take(cam, 50, "stood", 120)
		local t = 0
		for k = 1, 12 do
			if w.dead then break end
			well()
			local d = (w.pos - Body.feet) * FLAT
			if d.Magnitude > 5 or d.Magnitude < 3.5 then local q = w.pos - d.Unit * 4.6 P.put(q.X, q.Z) end
			P.face(w.pos + V.new(0, 4, 0))
			local was = w.hp
			e:button(1, true) P.run(0.5) e:button(1, false)
			for i = 1, 5 do P.run(0.1) if k < 3 then P.shots:take(cam, 50, string.format("blow %d, %.1f", k, i * 0.1), 120) end end
			row(string.format("blow %d: %.0f", k, was - w.hp), w)
			P.shot("blow " .. k, 120)
		end
		want(w.dead, "still standing after twelve")
		sounds("before it fell")
		local c = Body.feet + V.new(0, 2, 0)
		for i = 1, 14 do P.run(0.12) P.shots:take(cam, 50, string.format("falling %.1f", i * 0.12), 120) if i % 3 == 0 then P.shot("falling", 120) end end
		P.run(1)
		sounds("coming down")
		P.shot("down", 120)
		local planks = 0
		P.server("Home").lying(function(q, item) if item == "plank" and ((q.CFrame.Position - w.pos) * FLAT).Magnitude < 8 then planks += 1 end end)
		P.say("planks by it:", planks)
		want(planks == 2, "wanted two planks")
	elseif part == "burn" then
		-- a flare on the ground by it holds it as well as looking at it does
		local at = a + way * 20 + side * 8
		at = on(at.X, at.Z)
		P.put(a.X, a.Z)
		P.face(a + way * 60)
		local w = Copse.add(at, -side)
		me.slots, me.hand = { { name = "torch", wear = 1 } }, 1
		People.give(me, "flare", 2)
		P.run(0.5)
		P.put(at.X - side.X * 8, at.Z - side.Z * 8)
		P.face(at)
		e:key("F", true) P.run(0.7) e:key("F", false) P.run(0.6)
		row("struck", w)
		P.tap("F")
		P.run(1.2)
		for id, f in P.server("Flares").all do P.say(string.format("a flare %s, %.1f from it", f.holder and "in a hand" or "on the ground", (f.light.at - w.pos).Magnitude)) end
		P.face(a - way * 60)
		P.run(0.2)
		local seen = 0
		walk(24, w, 4, function() if w.state ~= "root" then seen += 1 end return seen > 60 end)
		P.shot("lit up", 200)
		sounds("by the light of it")
	elseif part == "mate" then
		-- your friend watching your back
		local mate = e:join2("Friend")
		e:say2(Net.Report, "ready")
		P.run(0.8)
		local other = People.all[mate]
		other.bornAt = -99
		local at = a + way * 20 + side * 9
		at = on(at.X, at.Z)
		P.put(a.X + way.X * 26, a.Z + way.Z * 26)
		P.face(a + way * 90)
		local w = Copse.add(at, -side)
		local function stand(p, face) other.root.CFrame = CF.lookAt(V.new(p.X, Land.height(p.X, p.Z) + 2.95, p.Z), V.new(face.X, Land.height(p.X, p.Z) + 2.95, face.Z)) end
		local there = a + way * 34 - side * 4
		for _ = 1, 40 do stand(there, at) P.run(0.1) honest(w) end
		row("watched", w)
		want(w.state == "root", "it stirred with your friend looking at it")
		for _ = 1, 40 do stand(there, there + way * 20) P.run(0.1) honest(w) end
		row("not now", w)
		want(w.state ~= "root", "it never stirred")
	elseif part == "wood" then
		-- in the woods, among the real ones
		local list = {}
		for _, t in Land.plants() do if t.kind == "snag3" or t.kind == "snag4" or t.kind == "snag5" then table.insert(list, t) end end
		P.say(#list, "that aren't")
		if env.LIST then for i, t in list do if i <= 60 then P.say(string.format("  %s %.0f,%.0f, %.0f from the road", t.kind, t.at.X, t.at.Z, (Land.toRoad(t.at.X, t.at.Z)))) end end end
		local shown = 0
		for _, t in list do
			local d = Land.toRoad(t.at.X, t.at.Z)
			local mid = string.split(env.MID or "0,104", ",")
			if d < 20 and math.abs(t.at.X - tonumber(mid[1])) < 150 and math.abs(t.at.Z - tonumber(mid[2])) < 150 then
				-- the nearest bit of road, and one of them as far off the other way
				local best, far = nil, 1e9
				for _, l in { Land.road, Land.tallow } do for i = 1, #l - 1 do for k = 0, 1, 0.1 do local q = l[i]:Lerp(l[i + 1], k) local m = ((q - t.at) * FLAT).Magnitude if m < far then best, far = { q, ((l[i + 1] - l[i]) * FLAT).Unit }, m end end end end
				for s = -1, 1, 2 do
					local eye = best[1] + best[2] * (26 * s)
					local over = ((t.at - best[1]) * FLAT)
					local other = best[1] - over * 1.1 + best[2] * (3 * s)
					local w = Copse.add(on(other.X, other.Z), (eye - other) * FLAT)
					P.put(eye.X, eye.Z)
					P.face(best[1] + V.new(0, 4, 0))
					P.run(1.5)
					P.shot(string.format("%s is the one that isn't, on the %s", t.kind, if (Body.cf:PointToObjectSpace(t.at)).X > 0 then "right" else "left"), 300)
					shown += 1
					clean()
				end
			end
			if shown >= 8 then break end
		end
	elseif part == "sow" then
		Copse.most = nil
		P.put(20, 340)
		for day = 1, 6 do
			clock((day - 1) * 1380 + 830 - 1380 + (if day == 1 then 600 else 0))
			P.run(14)
			local out, n = {}, 0
			for id, m in Copse.all do
				n += 1
				local p = m.w.pos
				table.insert(out, string.format("%.0f,%.0f (%s, road %.0f)", p.X, p.Z, Land.country(p), (Land.toRoad(p.X, p.Z))))
				want(m.w.state == "root", "not rooted", m.w.state)
			end
			P.say(string.format("day %d, %.1f h: %d of them: %s", Director.day, Director.hour, n, table.concat(out, "  ")))
		end
	elseif part == "yard" then
		-- night, and somebody in the farmhouse
		clock(1380 + 420)
		P.put(0, 8, 13.6 + 2.95)
		P.run(2)
		local w = Copse.add(on(20, 110), V.new(0, 0, -1))
		local m = Copse.all[w.id]
		m.yard = 1
		for i = 1, 40 do
			P.run(1)
			if i % 4 == 0 then P.say(string.format("%d s: %s at %.0f,%.0f, %.1f from the house's middle, state %s yard %s; you in cell %d", i, w.kind, w.pos.X, w.pos.Z, ((w.pos - P.server("World").houses[1].Position) * FLAT).Magnitude, w.state, tostring(m.yard), me.cell)) end
			if w.state == "root" and i > 14 then break end
		end
		-- from the front window, and from the porch step; and then the light on it
		local eye = V.new(-7, 13.6 + 5.2, 13.6)
		P.shots:take(CF.lookAt(eye, w.pos + V.new(0, 4.5, 0)), 60, "from the window", 300)
		P.put(1.5, 21, nil)
		P.face(w.pos + V.new(0, 5, 0))
		P.run(1)
		row("outside", w)
		P.shot("from the step", 300)
		hold("torch")
		P.tap("F")
		P.run(0.6)
		P.shot("with a light", 300)
		row("lit", w)
		-- and turn away from it
		local yaw = Body.yaw
		for k = 1, 3 do
			Body.yaw = yaw + math.pi
			walk(3, w, 1)
			Body.yaw = yaw
			P.face(w.pos + V.new(0, 5, 0))
			walk(0.6, w, 0.6)
			P.shot("again " .. k, 300)
			if me.hp < 100 then break end
		end
	end
	P.say("slipped", slipped)
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
