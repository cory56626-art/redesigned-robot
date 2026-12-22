-- the one with plate grown over it. PART=blows (what each tool does to it), charge (when it comes at you), look (pictures)
local process = require("@lune/process")
return function(P)
	local e, V = P.e, P.V
	local rs = e.game:GetService("ReplicatedStorage")
	local Body, Herd, Hud, Ear = P.client("Body"), P.client("Herd"), P.client("Hud"), P.client("Ear")
	local People, Brain, Director = P.server("People"), P.server("Brain"), P.server("Director")
	local Net, Plates = e:require(rs.Shared.Net, "client"), e:require(rs.Shared.Plates, "server")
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
	local function hold(name)
		me.slots = { { name = name, wear = 1 } }
		me.hand = 1
		People.sendBag(me)
		P.run(0.9)
	end
	local function meet(gap, state, look)
		clean() well()
		P.put(4, 300)
		P.face(V.new(4, Body.cf.Position.Y, 280))
		local w = Brain.spawn("crusted", look or "crusted_miller", Body.feet + V.new(0, 0, -gap), V.new(0, 0, 1), state or "wander")
		return w
	end
	local function plates(w) local n = {} for k, v in w.plates do table.insert(n, string.format("%s %.0f", k, v)) end table.sort(n) return if #n == 0 then "bare" else table.concat(n, " ") end
	-- from off to one side, where nobody's standing
	local CF = require("@lune/roblox").CFrame
	local function side(note, at, off) if process.env.SHOTS then P.shots:take(CF.lookAt(at + off, at), 48, note, 60) end end
	local part = process.env.PART or "blows"
	if part == "blows" then
		-- square to its face, all to the head; then all to the back; then the belly
		for _, tool in string.split(process.env.TOOLS or "hammer crowbar wrench hatchet machete bat axe spade sledge", " ") do
			hold(tool)
			local out = {}
			for _, aim in { { "head", V.new(0, 0, -1) }, { "chest", V.new(0, 0, 1) }, { "chest", V.new(0, 0, -1) }, { "belly", V.new(0, 0, -1) } } do
				local w = meet(4.5, "wander")
				w.k = table.clone(w.k) w.k.walk = 0.01
				local n, off, last = 0, {}, plates(w)
				while not w.dead and n < 40 do
					well()
					w.prey = nil
					if w.state ~= "down" and w.state ~= "rise" then w.state = "wander" w.t = 0 w.burst = 99 end
					me.lastHit = -9
					e.cx = "client"
					Net.Act:FireServer("hit", w.id, aim[1], 1, aim[2])
					P.run(0.12)
					n += 1
					local left = Plates.left(w.plates)
					if left ~= last then if type(last) == "number" and left < last then table.insert(off, n) end last = left end
					me.slots[1] = me.slots[1] or { name = tool, wear = 1 }
					me.slots[1].wear = 1
				end
				table.insert(out, string.format("%s%s %d%s", aim[1], if aim[2].Z > 0 then " from behind" else "", n, if #off > 0 then " (plates off at " .. table.concat(off, ",") .. ")" else ""))
			end
			P.say(string.format("%-8s blows to finish it: %s", tool, table.concat(out, " | ")))
		end
		sounds("heard")
	elseif part == "swing" then
		-- a real swing with a real arm, first an edge and then a hammer, with pictures
		for _, tool in { "machete", "sledge" } do
			hold(tool)
			local w = meet(3.7, "wander")
			w.k = table.clone(w.k) w.k.walk = 0.01
			P.run(0.2)
			P.dt = 1 / 60
			for i = 1, 5 do
				well()
				P.face(Herd.all[w.id].w.pose.Head.Position)
				local hp, was = w.hp, plates(w)
				e:button(1, true) P.run(0.3) e:button(1, false)
				local shot = false
				for f = 1, 66 do
					P.run(1 / 60)
					if w.hp < hp and not shot then
						shot = true
						P.shot(tool .. " lands", 60)
						P.run(0.05) f += 3
						P.shot(tool .. " +.05", 60)
						P.run(0.1) f += 6
						P.shot(tool .. " +.15", 60)
					end
				end
				P.say(string.format("%s: hp %.0f -> %.0f, plates %s -> %s, %s", tool, hp, w.hp, was, plates(w), w.state))
				if w.dead then break end
			end
			P.dt = 1 / 30
			sounds(tool)
		end
	elseif part == "charge" then
		-- it's got you in front of it, some way off
		local function rush(note, how, gap)
			local w = meet(gap or 14, "hunt")
			w.prey, w.sure, w.seen, w.rush = e.player, 1, 0, 0
			local t0, hp0, went, met, fell = P.clock, me.hp, nil, nil, nil
			local from = Body.feet
			local most = 0
			P.dt = 1 / 60
			for f = 1, 300 do
				if how and went then how(w, P.clock - went) end
				P.run(1 / 60)
				if w.state == "charge" and not went then went = P.clock end
				most = math.max(most, w.vel.Magnitude)
				if me.hp < hp0 and not met then met = P.clock end
				if w.state == "down" and not fell then fell = P.clock end
				if went and process.env.SHOTS and f % (tonumber(process.env.EVERY or "9") :: number) == 0 and P.clock - went < 2 then
					P.face(Herd.all[w.id].w.pose.Chest.Position)
					P.shot(string.format("%s %.2f %s", note, P.clock - went, w.state), 60)
				end
				if went and P.clock - went > 3.2 then break end
			end
			for _, k in { "W", "A", "S", "D", "LeftShift" } do e:key(k, false) end
			P.dt = 1 / 30
			P.say(string.format("%s: starts after %s, top speed %.1f, %s, %s, ends %s; you were pushed %.1f; plates %s", note, if went then string.format("%.1f s", went - t0) else "never", most,
				if met then string.format("hits you %.2f s later for %.0f", met - (went or 0), hp0 - me.hp) else "doesn't touch you", if fell then string.format("goes down %.2f s in", fell - (went or 0)) else "stays up", w.state, ((Body.feet - from) * V.new(1, 0, 1)).Magnitude, plates(w)))
			return w, met, fell, went
		end
		local _, met, _, went = rush("standing there")
		want(went and met, "it doesn't charge, or misses somebody standing still")
		sounds("heard")
		for _, late in if process.env.TRACE then {} else { 0.5, 0.8, 1, 1.15 } do
			local _, m2 = rush(string.format("a step aside after %.2f s", late), function(_, t) if t > late then e:key("D", true) end end)
			if late <= 0.8 then want(not m2, "you can't get out of its way") end
		end
		local _, m3 = rush("running from it", function(_, t) if t > 0.4 then P.face(Body.cf.Position + V.new(0, 0, 9)) e:key("W", true) e:key("LeftShift", true) end end)
		P.say("running from it", if m3 then "gets you hit" else "works")
		-- a tree or a wall behind you: find something solid
		local spot = nil
		local d = e.game:GetService("ReplicatedStorage")
		for _, t in e.workspace.World.Trunks:GetChildren() do
			local s, c = t.Size, t.CFrame
			local long = if s.X > s.Y and s.X > s.Z then c.XVector * s.X elseif s.Y > s.Z then c.YVector * s.Y else c.ZVector * s.Z
			local p = c.Position - long * (if long.Y > 0 then 0.5 else -0.5) -- where it comes out of the ground
			if p.Z > 250 and p.Z < 330 and math.abs(p.X) < 40 and t.Size.Magnitude > 6 then spot = p break end
		end
		P.say("a tree at", tostring(spot))
		if spot then
			clean() well()
			local wall = V.new(spot.X, 0, spot.Z)
			-- straight at it, a little off the middle, and well off it
			for _, off in { 0, 0.4, 2.6 } do
				clean() well()
				P.put(wall.X + 14, wall.Z)
				P.face(V.new(wall.X, Body.cf.Position.Y, wall.Z))
				local w = Brain.spawn("crusted", "crusted_pumps", wall + V.new(off, 14, 12), V.new(0, 0, -1), "charge")
				w.mood, w.heading, w.prey = "charge", V.new(0, 0, -1), nil
				local fell = nil
				P.dt = 1 / 60
				for f = 1, 170 do
					P.run(1 / 60)
					if w.state == "down" and not fell then fell = P.clock end
					if off == 0 and f > 90 and f % 7 == 0 then side(string.format("tree %.2f %s", f / 60, w.state), wall + V.new(0, 13.4, 1), V.new(11, 1, 5)) end
				end
				P.dt = 1 / 30
				P.say(string.format("at a tree, %.1f off the middle: %s, hp %.0f, plates %s", off, if fell then "goes down" else "goes by", w.hp, plates(w)))
				if off < 1 then want(fell, "it doesn't come to grief on a tree") end
			end
			sounds("heard")
		end
		do
			-- and with the wall of a house behind you
			clean() well()
			local Nav = e:require(rs.Shared.Nav, "server")
			local x, z = 19, nil
			for q = 60, -30, -0.25 do if Nav.cell(V.new(x, 14, q)) ~= 0 then z = q + 0.25 break end end
			P.put(x, z + 3.2)
			P.face(V.new(x, Body.cf.Position.Y, z + 30))
			local w = Brain.spawn("crusted", "crusted_miller", Body.feet + V.new(0, 0, 13), V.new(0, 0, -1), "hunt")
			w.prey, w.sure, w.seen, w.rush = e.player, 1, 0, 0
			local went, fell = nil, nil
			P.dt = 1 / 60
			for f = 1, 260 do
				if went and P.clock - went > 0.6 then e:key("D", true) end
				P.run(1 / 60)
				if w.state == "charge" and not went then went = P.clock end
				if w.state == "down" and not fell then fell = P.clock end
				if process.env.TRACE and f % 6 == 0 then P.say(string.format("  %s %.2f  it %.1f,%.1f going %.1f,%.1f at %.1f blocked %.2f  you %.1f,%.1f  hp %.0f", w.state, w.t, w.pos.X - x, w.pos.Z - z, w.heading.X, w.heading.Z, w.vel.Magnitude, w.blocked, Body.feet.X - x, Body.feet.Z - z, me.hp)) end
				if went and P.clock - went > 1.75 and f % 6 == 0 then side(string.format("wall %.2f %s", P.clock - went, w.state), w.pos + V.new(0, 2.4, 0), V.new(9, 1, 5)) end
				if went and P.clock - went > 3 then break end
			end
			e:key("D", false)
			P.dt = 1 / 30
			P.say(string.format("a wall behind you (x %.0f, z %.1f): goes down %s, hp %.0f, plates %s, you lost %.0f", x, z, if fell and went then string.format("%.2f s in", fell - went) else "never", w.hp, plates(w), 100 - me.hp))
			want(fell, "it doesn't come to grief on a wall")
			sounds("heard")
		end
	elseif part == "shove" then
		for _, r in { { "from in front", V.new(0, 0, 1) }, { "from behind", V.new(0, 0, -1) }, { "from the side", V.new(1, 0, 0) } } do
			local down, n = 0, 12
			for _ = 1, n do
				local w = meet(3.8, "wander")
				w.face = r[2]
				w.k = table.clone(w.k) w.k.walk, w.k.turn = 0.01, 0.01
				P.run(0.2)
				P.tap("V", 0.05)
				P.run(0.5)
				if w.state == "down" then down += 1 end
			end
			P.say(string.format("shoved %s: over %d of %d", r[1], down, n))
		end
	elseif part == "look" then
		for i, look in { "crusted_miller", "crusted_pumps" } do
			local w = meet(7, "wander", look)
			w.k = table.clone(w.k) w.k.walk = 0.01
			P.run(0.5)
			for a = 0, 5 do
				local t = a / 6 * 2 * math.pi
				local at = w.pos + V.new(math.sin(t) * 6, 0, math.cos(t) * 6)
				P.put(at.X, at.Z)
				P.face(w.pos + V.new(0, 3.6, 0))
				P.run(0.05)
				P.shot(look .. " " .. a, 60)
			end
		end
	end
	if part == "mill" then
		-- the one that's boarded into the back bedroom of the house on Mill Street
		local Plans, Plan = e:require(rs.Shared.Plans, "server"), e:require(rs.Shared.Plan, "server")
		local Doors, Openings, Noise = P.client("Doors"), P.server("Openings"), P.server("Noise")
		local p, id for i, q in Plans do if q.name == "mill" then p, id = q, i end end
		local at = Plan.stand(p, P.Land.height(p.x, p.z))
		local function stand(x, z) local s = at * V.new(x, 0, z) P.put(s.X, s.Z, s.Y + 3) end
		stand(6, 8)
		hold("sledge")
		P.run(4)
		local w for _, q in Brain.all do if q.kind == "crusted" then w = q end end
		want(w ~= nil, "there's nobody in the nursery")
		if w then
			P.say("asleep:", w.look, w.state, tostring(at:Inverse() * w.pos))
			P.tap("F")
			P.face(at * V.new(8, 5.2, -1)) P.run(0.6)
			P.shot("the boarded door", 130)
			local was, way = "", nil
			for _, s in Openings.by do if s.o.id // 100 == id and ((s.o.pos - at * V.new(8, 0, -1)) * V.new(1, 0, 1)).Magnitude < 1 then way = s end end
			-- you knock something over
			Noise.emit(Body.feet, 78, 0.6, e.player, "knock")
			for f = 1, 30 * 45 do
				P.run(1 / 30)
				if w.state ~= was then P.say(string.format("   %4.1f s: %s, %.1f studs from you; door %.0f, boards %d; hp %.0f", f / 30, w.state, ((w.pos - Body.feet) * V.new(1, 0, 1)).Magnitude, way.health, (function() local n = 0 for _ in way.boards do n += 1 end return n end)(), me.hp)) was = w.state end
				if f % 30 == 0 and Herd.all[w.id] then P.face(if Openings.shut(way) then at * V.new(8, 4.6, -1) else Herd.all[w.id].w.pose.Head.Position) P.run(0.02) if f % 90 == 0 or not Openings.shut(way) then P.shot(string.format("%.0f s %s", f / 30, w.state), 130) end end
				me.hp, me.bleed = 100, 0 for _, q in Brain.all do if q ~= w and q.state ~= "still" then Brain.remove(q) end end
			end
			P.say(string.format("it ends %s, %.1f studs from you, in %s; the door's %s", w.state, ((w.pos - Body.feet) * V.new(1, 0, 1)).Magnitude, tostring(w.cell), if Openings.shut(way) then "still shut" else "down"))
			want(not Openings.shut(way), "it never got out")
			sounds("heard")
		end
	end
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
