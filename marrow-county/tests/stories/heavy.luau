-- a quick swing and a heavy one with each sort of thing, at somebody who stands there and takes it. PART=table: what each
-- comes to; PART=looks: pictures; PART=two: an edge goes on through to the next; PART=lean: who it's for, on a phone
local process = require("@lune/process")
return function(P)
	local e, V = P.e, P.V
	local Body, Hands, Herd, Moves = P.client("Body"), P.client("Hands"), P.client("Herd"), P.client("Hands") and P.e:require(P.e.game:GetService("ReplicatedStorage").Shared.Moves, "client")
	local People, Brain, Director = P.server("People"), P.server("Brain"), P.server("Director")
	local Items = e:require(e.game:GetService("ReplicatedStorage").Shared.Items, "client")
	local me = People.all[e.player]
	local part = process.env.PART or "table"
	local bad = 0
	local function check(ok, ...) if not ok then bad += 1 P.say("WRONG:", ...) end end
	Director.calm = true
	for id in Brain.all do Brain.remove(Brain.all[id]) end
	P.put(18, 330)
	P.run(4)
	local function tool(name)
		me.slots = if name == "fists" then {} else { { name = name, wear = 1 } }
		me.hand = 1
		People.sendBag(me)
		P.run(1.2)
	end
	local function stand(kind, look, x, z)
		local at = Body.feet + V.new(x, 0, z)
		local w = Brain.spawn(kind, look, V.new(at.X, P.Land.height(at.X, at.Z), at.Z), V.new(0, 0, 1), "wander")
		Brain.pin(w)
		w.sure = 1
		return w
	end
	local function swing(hold)
		e:button(1, true)
		P.run(hold)
		e:button(1, false)
	end
	local function fresh() me.hp = 100 Body.effort = 0 Body.strain = 0 Body.yaw, Body.pitch = 0, -0.05 end

	-- where it landed, and how squarely
	local last, real = "", Herd.hit
	Herd.hit = function(id, where, d, power, item, at, big)
		last = string.format("%s %.2f%s", where, power, big and " big" .. big or "")
		return real(id, where, d, power, item, at, big)
	end
	local only = process.env.TOOL and { process.env.TOOL }
	if part == "table" then
		P.dt = 1 / 60
		for _, name in only or { "fists", "hammer", "bat", "sledge", "hatchet", "machete", "axe", "stonespear", "boathook", "leg_knife", "haft_saw" } do
			tool(name)
			local item = Items.all[name]
			local row = {}
			for _, hold in { 0.1, 1.1 } do
				local far = if item.thrust then 6 else 4.6
				local best
				for try = 1, 3 do
					local w = stand("resident", "resident_farmer", 0, -far)
					P.run(0.6)
					fresh()
					local o = Herd.all[w.id]
					P.face(o.pos + V.new(0, 4.4, 0))
					local hp, from, z = w.hp, P.clock, w.pos
					local state, hurtAt, down = "-", nil, false
					local function off() return ((w.pos - Body.feet) * V.new(1, 0, 1)).Magnitude end
					local away, most = off(), 0
					swing(hold)
					local free
					for _ = 1, 100 do
						P.run(1 / 60)
						most = math.max(most, off() - away)
						if w.hp < hp and not hurtAt then hurtAt = P.clock - from end
						if w.state == "down" or w.state == "stagger" or w.dead then state = if w.dead then "dead" elseif state == "down" then state else w.state end
						if not Hands.swing and not free then free = P.clock - from end
					end
					local got = { hurt = hp - w.hp, state = state, sent = most, secs = free or 9, breath = 0, where = last, at = hurtAt or -1 }
					Brain.remove(w)
					P.run(0.3)
					-- the same place for the both of them, if they'll be hit there: a quick one to the head's as good as a big one anywhere else
					local fair, was = string.sub(got.where, 1, 5) == "chest", best and string.sub(best.where, 1, 5) == "chest"
					if not best or (fair and not was) or (fair == was and got.hurt > best.hurt) then best = got end
					if fair and got.hurt > 0 then break end
				end
				-- what it takes out of you, at nobody
				fresh()
				local e0 = Body.effort
				swing(hold)
				local top = 0
				for _ = 1, 40 do P.run(1 / 60) top = math.max(top, Body.effort) end
				best.breath = top - e0
				P.run(0.8)
				table.insert(row, best)
			end
			local q, h = row[1], row[2]
			local function said(r) return string.format("%3.0f hurt (%s) %-7s sent %4.1f in %.2f s, breath %.2f", r.hurt, r.where, r.state, r.sent, r.secs, r.breath) end
			P.say(string.format("%-10s %-7s quick %s | heavy %s", name, Moves.family(item), said(q), said(h)))
			check(q.hurt > 0 and h.hurt > q.hurt * 1.25, name, "a heavy one ought to do more")
			check(h.breath > q.breath, name, "and cost more")
			check(h.secs > q.secs + 0.25, name, "and take longer")
			local family = Moves.family(item)
			if family == "crush" then check(h.state == "down" or h.state == "dead", name, "should have floored it:", h.state) end
			if family == "drive" then check(h.sent > q.sent + 1.2, name, "should have sent it further") end
		end
	elseif part == "two" then
		P.dt = 1 / 60
		for _, name in only or { "axe", "machete", "hammer" } do
			for _, hold in { 0.1, 1.1 } do
				local both = 0
				for try = 1, 4 do
					tool(name)
					local a, b = stand("resident", "resident_farmer", -1.1, -4.4), stand("resident", "resident_logger", 1.5, -4.4)
					P.run(0.6)
					fresh()
					P.face((Herd.all[a.id].pos + Herd.all[b.id].pos) / 2 + V.new(0, 4.4, 0))
					local x, y = a.hp, b.hp
					local sent = ""
					e:button(1, true) P.run(hold) e:button(1, false)
					for _ = 1, 70 do
						P.run(1 / 60)
						local s = Hands.swing
						if s and s.phase == "strike" and hold > 0.5 then sent ..= string.format(" %.2f/%.1f%s", s.theta, s.w, s.through > 0 and "*" .. s.through or "") end
						if s and sent == "" and s.phase == "strike" then sent = string.format("d %.1f,%.1f ", s.d.X, s.d.Y) end
					end
					P.say("   try", try, sent, a.hp < x and "left hit" or "", b.hp < y and "right hit" or "")
					if a.hp < x and b.hp < y then both += 1 end
					Brain.remove(a) Brain.remove(b)
					P.run(0.2)
				end
				P.say(name, hold > 0.5 and "heavy" or "quick", "hit both", both, "of 4")
				if hold > 0.5 and name ~= "hammer" then check(both >= 3, name, "ought to carry on through") end
				if hold < 0.5 or name == "hammer" then check(both <= 1, name, "ought to stop at the first") end
			end
		end
	elseif part == "looks" then
		for _, name in { "hammer", "axe", "stonespear", "fists" } do
			tool(name)
			local w = stand("resident", "resident_farmer", 0, if name == "stonespear" then -6.5 else -5)
			P.run(0.6)
			fresh()
			P.face(Herd.all[w.id].pos + V.new(0, 4.4, 0))
			P.dt = 1 / 60
			e:button(1, true)
			P.run(0.8)
			P.shot(name .. " held", 60)
			e:button(1, false)
			for i = 1, 5 do
				P.run(0.07)
				P.shot(string.format("%s %s %.1f", name, Hands.swing and Hands.swing.phase or "-", Hands.swing and Hands.swing.theta or 0), 60)
			end
			P.run(1)
			P.dt = 1 / 30
			Brain.remove(w)
			P.run(0.5)
		end
	elseif part == "things" then
		-- and at what doesn't hit back: a tree, a knot, a door. Quick ones and heavy ones, how many and how long
		local L, Openings, World, Director2 = P.server("Logging"), P.server("Openings"), P.server("World"), Director
		local trees = {}
		for _, t in L.trees do
			if #trees < 2 and t.cuts == 6 and not t.day and t.cut == 0 and t.root.Y > 4 then
				local clear = true
				for _, o in L.trees do if o ~= t and (o.root - t.root).Magnitude < 13 then clear = false break end end
				if clear and math.abs(P.Land.height(t.root.X, t.root.Z + 6) - t.root.Y) < 0.8 then table.insert(trees, t) end
			end
		end
		for i, hold in { 0.1, 1.1 } do
			local tree = trees[i]
			tool("hatchet")
			P.put(tree.root.X, tree.root.Z + tree.width / 2 + 2.6)
			P.run(0.5)
			fresh()
			me.counts.wood = 0
			P.face(tree.root + V.new(0, 3, 0))
			local from, n, spent, was = P.clock, 0, 0, 0
			while not tree.day and n < 20 do
				was = Body.effort
				local cut = tree.cut
				swing(hold)
				for _ = 1, 45 do P.run(1 / 30) if not Hands.swing then break end end
				spent += math.max(0, Body.effort - was)
				n += 1
				Body.effort = 0
				if tree.cut == cut and not tree.day then P.say("   nothing", n, tree.cut) end
			end
			P.say(string.format("a tree of %d: %s, %d swings, %.0f s, breath %.1f", tree.cuts, hold > 0.5 and "heavy" or "quick", n, P.clock - from, spent))
			check(tree.day, "still standing")
		end
		-- a door, from outside
		local s = Openings.by[101]
		local at, out = s.o.pos, (s.o.normal * V.new(1, 0, 1)).Unit
		for _, hold in { 0.1, 1.1 } do
			tool("sledge")
			P.put((at + out * 3.4).X, (at + out * 3.4).Z)
			P.run(0.3)
			fresh()
			P.face(at)
			local was = s.health
			swing(hold)
			P.run(1.4)
			P.say(string.format("a door: %s, %s", hold > 0.5 and "heavy" or "quick", was and string.format("%.0f of %.0f off it", was - s.health, was) or "?"))
		end
	elseif part == "lean" then
		-- off to one side: does it find them, and does your head come round
		tool("crowbar")
		for _, off in { 0, 1.4, 2.6, 3.6, 5 } do
			local w = stand("resident", "resident_farmer", off, -4.2)
			P.run(0.6)
			fresh()
			local hp, yaw = w.hp, Body.yaw
			if process.env.TOUCH then local f = e.wrap(e.player.PlayerGui.Touch.use) local t = P.finger(7) P.down(t, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2) P.run(0.1) P.up(t) else swing(0.1) end
			P.run(0.9)
			P.say(string.format("%.0f degrees off: %s, your head came round %.0f", math.deg(math.atan2(off, 4.2)), w.hp < hp and "hit" or "missed", math.deg(math.abs(Body.yaw - yaw))))
			Brain.remove(w)
			P.run(0.4)
		end
	end
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
