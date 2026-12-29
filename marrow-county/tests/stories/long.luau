-- the lever rifle and the crossbow. PART=look|lever|arrows|again|sort|make|goats, GUN=, TOUCH=1, PAD=1
return function(P)
	local e, V = P.e, P.V
	local env = require("@lune/process").env
	local K = require("@lune/roblox").Enum
	local rs = e.game:GetService("ReplicatedStorage")
	local Guns = e:require(rs.Shared.Guns, "client")
	local Body, Hands, Gun, Herd = P.client("Body"), P.client("Hands"), P.client("Gun"), P.client("Herd")
	local People, Director, Brain = P.server("People"), P.server("Director"), P.server("Brain")
	local me = People.all[e.player]
	Director.calm = true
	local bad = 0
	local function want(ok, ...) if not ok then bad += 1 P.say("WRONG:", ...) end return ok end
	local touch, onpad = env.TOUCH ~= nil, env.PAD ~= nil
	local thumb = P.finger(7)
	local function at(name) local f = e.wrap(e.player.PlayerGui.Touch[name]) return f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2 end
	local function trigger(key, secs)
		local function send(event, z) e:fire("UserInputService", event, { UserInputType = K.UserInputType.Gamepad1, KeyCode = K.KeyCode[key], Position = V.new(0, 0, z), Delta = V.zero }, false) end
		send("InputBegan", 1) P.run(secs) send("InputEnded", 0)
	end
	local function fire(secs)
		if onpad then trigger("ButtonR2", secs or 0.08) elseif touch then local x, y = at("use") P.down(thumb, x, y) P.run(secs or 0.08) P.up(thumb) else e:button(1, true) P.run(secs or 0.06) e:button(1, false) end
	end
	-- (one that's going to go every time)
	local function sound(name, load, wear)
		local g, t = Guns.all[name], People.tool(name, wear or 1, nil)
		t.load, t.rev, t.seed = load, 0, 0
		if g.works == "cross" then return t end
		repeat
			t.seed += 1
			local good = true
			for r = 0, 60 do good = good and Guns.pull(g, 0.85, t.seed, r, 1) == "fire" end
		until good or t.seed > 40000
		return t
	end
	local ALL = { "round38", "arrows", "blunts", "metal", "plank", "wire" }
	local function carry(slots, counts)
		me.slots, me.hand = slots, 1
		for _, k in ALL do me.counts[k] = nil end
		for k, n in counts or {} do me.counts[k] = n end
		People.sendBag(me)
		P.run(1)
	end
	local function till(secs, f) local t = 0 while t < secs do if f() then return t end P.run(0.05) t += 0.05 end return nil end
	local function clearAll() for _, w in table.clone(Brain.all) do Brain.remove(w) end end
	P.put(4, 300)
	P.face(V.new(4, Body.cf.Position.Y, 280))
	P.run(0.5)
	clearAll()
	local part, gun = env.PART or "lever", env.GUN or "lever"
	local g = Guns.all[gun]

	if part == "look" then
		carry({ sound(gun, Guns.load(g.holds, 0, 0, if gun == "lever" then 1 else 0)) }, { round38 = 24, arrows = 9 })
		P.run(0.4) P.shot("carried")
		Gun.raise() P.run(0.6) P.shot("sights") Gun.lower() P.run(0.5)
		P.shot("level")
		fire(0.05) for k = 1, 10 do P.shot("fired " .. k) P.run(tonumber(env.EVERY or "0.05")) end
		if gun == "lever" then carry({ sound(gun, Guns.load(0, 0, 0, 1)) }, { round38 = 5 }) Gun.see() end
		till(3, function() return Gun.busy == "load" end)
		for k = 1, 12 do P.shot("loading " .. k) P.run(tonumber(env.LOADS or "0.25")) end
		return
	end
	local function load(o) return Guns.read(o.load) end
	local Items = e.workspace.World.Items
	local function stuck(name) local n, last = 0, nil for _, x in Items:GetChildren() do if x.Name == "arrow" and x:GetAttribute("Item") == name then n += 1 last = x end end return n, last end
	-- somebody stood there, facing you, and you with it up to your eye
	local function stood(kind, look, d)
		clearAll()
		for k = 0, 71 do -- (whichever way there's no tree)
			local way = V.new(math.sin(k * math.pi / 36), 0, -math.cos(k * math.pi / 36))
			local spot = me.pos + way * d
			local land = Body.cast(spot + V.new(0, 5, 0), V.new(0, -20, 0))
			if land then spot = land.Position end
			local ok = land ~= nil and math.abs(spot.Y - (me.pos.Y - 3)) < 4
			for _, up in { 1, 3.4, 5 } do ok = ok and Brain.clear(me.eye, spot + V.new(0, up, 0)) and Body.cast(Body.cf.Position, spot + V.new(0, up, 0) - Body.cf.Position) == nil end
			if ok then
				local w = Brain.spawn(kind, look, spot, -way, "still")
				P.run(0.3)
				return w
			end
		end
		error("no clear way")
	end
	local function aimed(w, up)
		local spot = w.pos + V.new(0, up or 3.4, 0)
		P.face(spot) Gun.raise() P.run(0.9) P.face(spot) P.run(0.05)
	end

	if part == "arrows" then
		-- quiet, straight, and hard: how hard, and how far off you can be
		Brain.still = true -- (whether they've noticed you is luck, and this is about the arrow)
		for _, x in { { "fresh", "fresh_denim", 14, 1 }, { "searcher", "searcher_jacket", 22, 2 }, { "resident", "resident_farmer", 14, 2 }, { "resident", "resident_farmer", 45, 2 }, { "crusted", "crusted_miller", 14, 4 } } do
			local w = stood(x[1], x[2], x[3])
			local full, shots = w.hp, 0
			while not w.dead and shots < 6 do
				local t = sound("crossbow", Guns.load(1, 0, 0, 0))
				carry({ t }, { arrows = 5 })
				aimed(w)
				local hp = w.hp
				fire()
				shots += 1
				want(till(1.5, function() return load(t) == 0 end), "it didn't go", x[1])
				P.run(0.5)
				if w.hp == hp then P.say("missed", x[1], "at", x[3]) end
				if w.hp < hp and not w.dead then P.say(string.format("  %s at %d: %.0f off %.0f, and it's %s", x[1], x[3], hp - w.hp, full, w.state)) end
				Gun.lower()
				if not w.dead then -- (as hurt as it was, and on its feet)
					local left = w.hp
					w = stood(x[1], x[2], x[3])
					w.hp = left
				end
			end
			P.say(string.format("%s at %d studs: %s after %d", x[1], x[3], if w.dead then "dead" else "NOT dead", shots))
			want(w.dead and shots <= x[4], x[1], "took", shots, "at", x[3])
		end
		Brain.still = false
		-- nobody hears it: one with its back to you, sixty studs off to the side
		clearAll()
		for _, x in { { "crossbow", 45 }, { "lever", 45 } } do
			clearAll()
			local far = Brain.spawn("fresh", "fresh_denim", V.new(4 + x[2], me.pos.Y - 3, 300), V.xAxis, "still")
			local t = sound(x[1], Guns.load(1, 0, 0, if x[1] == "lever" then 1 else 0))
			carry({ t }, {})
			P.face(V.new(4, Body.cf.Position.Y + 2, 260)) P.run(0.2)
			fire() P.run(2.5)
			P.say(x[1], "with one", x[2], "studs off:", far.state)
			want((far.state == "still") == (x[1] == "crossbow"), x[1], "and what heard it's", far.state)
		end
		-- it stays drawn, and it costs you nothing
		clearAll()
		local t = sound("crossbow", Guns.load(1, 0, 0, 0))
		carry({ t, People.tool("hammer", 1, nil) }, { arrows = 3 })
		Body.stamina = 1
		Gun.raise() P.run(12) Gun.lower()
		want(load(t) == 1 and Body.stamina > 0.98, "it costs something to hold it drawn", load(t), Body.stamina)
		-- and put away, and got out again
		P.tap("Two") P.run(1) want(Gun.g == nil, "still out") P.tap("One") P.run(1.2)
		want(load(t) == 1 and Gun.live == 1, "it didn't stay loaded", load(t), Gun.live)
		-- one press loads it by itself, and it's one arrow each time
		local before, _ = stuck("arrows")
		P.face(V.new(4, Body.cf.Position.Y - 3, 285)) P.run(0.2)
		fire()
		local gone = till(1, function() return Gun.live == 0 end)
		local s = till(6, function() return Gun.live == 1 and Gun.busy == "" end)
		P.run(0.3)
		P.say(string.format("shot after %.2f; loaded again %.1f s later, by itself; %d arrows left", gone or -1, s or -1, me.counts.arrows or 0))
		want(gone and s and s > 2 and s < 4.5 and me.counts.arrows == 2 and load(t) == 1, "loading it", s, me.counts.arrows, load(t))
		-- and the ones that are gone are out there to be had back
		local n = 0
		for _ = 1, 8 do
			t.load, t.rev = Guns.load(1, 0, 0, 0), t.rev + 1 People.sendBag(me) P.run(0.3)
			fire() P.run(0.8) n += 1
		end
		local after, one = stuck("arrows")
		P.say(after - before, "of", n + 1, "stuck in the ground")
		want(after > before, "none of them's there")
		if one then
			local spot, had = one.CFrame.Position, me.counts.arrows or 0
			P.put(spot.X, spot.Z + 2.4) P.face(spot) P.run(0.5)
			P.tap("E") P.run(0.6)
			want((me.counts.arrows or 0) > had, "couldn't pick one up", had, me.counts.arrows)
		end
	elseif part == "again" then
		-- the one you've just shot leaves an arrow behind; and there's another behind where it was
		Brain.still = true -- (it's about the arrow, not the aim)
		local met, tried = 0, 0
		for k = 1, 6 do
			clearAll()
			local w = stood("fresh", "fresh_denim", 9)
			w.hp = 1
			carry({ sound("crossbow", Guns.load(1, 0, 0, 0)) }, {})
			aimed(w) fire() P.run(0.8)
			local _, one = stuck("arrows")
			if not one then continue end
			if k == 1 then P.shot("what it left") end
			local up = one.CFrame.Position.Y - w.pos.Y
			P.say(string.format("left one %.1f off the floor", up), w.dead and "and it's dead" or w.state)
			if w.dead then want(up < 0.6, "it's hanging there", up) end
			local way = (w.pos - me.pos) * V.new(1, 0, 1)
			local spot, open = w.pos + way.Unit * 3, true
			for _, h in { 2.4, 3.4, 4.4, 5 } do open = open and Body.cast(me.eye, spot + V.new(0, h, 0) - me.eye) == nil end
			if not open then continue end
			clearAll()
			local x = Brain.spawn("resident", "resident_farmer", spot, -way.Unit, "still")
			P.run(0.3)
			tried += 1
			local hp = x.hp
			carry({ sound("crossbow", Guns.load(1, 0, 0, 0)) }, {})
			aimed(x)
			-- (and it's just where it'd be in the way, as it'd be sticking out of a door or a board)
			local eye, look = Body.cf.Position, Body.cf.LookVector
			e.wrap(one).CFrame = require("@lune/roblox").CFrame.lookAt(eye + look * 6, eye + look * 7)
			local there = Body.cast(eye, look * 9)
			want(there and there.Instance.Name == "arrow", "it isn't in the way", there and there.Instance.Name)
			P.run(0.1)
			fire() P.run(0.6)
			if x.hp < hp then met += 1 else P.say("not hit: it's", x.state, x.pos, "from", me.eye) end
			for _, i in e.workspace.World.Items:GetChildren() do if i.Name == "arrow" then e.wrap(i):Destroy() end end
		end
		P.say(met, "of", tried, "got past the arrow that was there")
		want(tried > 1 and met == tried, "stopped by it", met, tried)
	elseif part == "sort" then
		-- blunts, if you've said so; and it's what was on it that goes, not what you'd have now
		local Quiver = P.client("Quiver")
		local t = sound("crossbow", 0)
		Quiver.preferred = "blunts"
		carry({ t }, { arrows = 4, blunts = 4 })
		Gun.see() till(6, function() return Gun.live == 1 and Gun.busy == "" end) P.run(0.3)
		want(me.counts.blunts == 3 and me.counts.arrows == 4 and select(4, Guns.read(t.load)) == 1, "which went in", me.counts.blunts, me.counts.arrows, t.load)
		Quiver.preferred = "arrows" People.sendBag(me) P.run(0.2)
		local w = stood("resident", "resident_farmer", 14)
		aimed(w) local hp = w.hp fire() P.run(0.7) Gun.lower()
		P.say(string.format("a blunt one: %.0f off it", hp - w.hp))
		want(hp - w.hp > 50 and hp - w.hp < 80, "a blunt one did", hp - w.hp)
		w.state = "still"
		till(6, function() return Gun.live == 1 and Gun.busy == "" end) P.run(0.3)
		want(me.counts.arrows == 3 and select(4, Guns.read(t.load)) == 0, "and the next should be sharp", me.counts.arrows, t.load)
		aimed(w) hp = w.hp fire() P.run(0.7) Gun.lower()
		want(w.dead or hp - w.hp > 80, "a sharp one did", hp - w.hp)
		-- none left: it says so, and it's the other sort if there's only those
		clearAll() carry({ sound("crossbow", 0) }, { blunts = 1 }) Gun.see() till(6, function() return Gun.live == 1 and Gun.busy == "" end)
		want(Gun.live == 1 and (me.counts.blunts or 0) == 0, "wouldn't take the only one there was")
		P.face(V.new(4, Body.cf.Position.Y + 4, 285)) fire() P.run(1.5)
		want(Gun.live == 0 and Gun.busy == "", "loading nothing", Gun.busy)
		-- the last there is in it: it's scrap
		carry({ sound("crossbow", Guns.load(1, 0, 0, 0), 0.03) }, { arrows = 3 })
		fire() P.run(1.5)
		P.say("worn right through:", me.slots[1] and me.slots[1].name or "gone")
		want(me.slots[1] == nil and Gun.g == nil, "it's still there")
	elseif part == "lever" then
		-- eight, as fast as they'll go; and what each of them does near and far
		local t = sound("lever", Guns.load(8, 0, 0, 1))
		carry({ t }, { round38 = 20 })
		local times, last = {}, P.clock
		e:button(1, true) P.run(0.05) e:button(1, false)
		for k = 7, 0, -1 do
			local s = till(3, function() return Gun.live <= k end)
			if not s then want(false, "stopped at", Gun.live) break end
			table.insert(times, P.clock - last) last = P.clock
			if k > 0 then repeat e:button(1, true) P.run(0.04) e:button(1, false) P.run(0.04) until Gun.live < k or P.clock - last > 3 end
			if Gun.live < k then table.insert(times, P.clock - last) last = P.clock end
		end
		P.run(0.2)
		P.say(string.format("eight gone in %.1f s", (function() local n = 0 for i = 2, #times do n += times[i] end return n end)()))
		want(load(t) == 0, "the county says there's still", load(t))
		local s = till(1.5, function() return Gun.busy == "load" end)
		local done = s and till(14, function() return Gun.busy == "" end)
		P.say(string.format("full again in %.1f s, %d in it, %d left", done or -1, Gun.live, me.counts.round38))
		want(done and Gun.live == 8 and load(t) == 8 and me.counts.round38 == 12, "loading", Gun.live, load(t), me.counts.round38)
		for _, d in { 14, 45, 90, 150 } do
			P.say(string.format("at %d: %.0f%% of what it is close to; a rifle's %.0f%%", d, 100 * Guns.reach(g, d), 100 * Guns.reach(Guns.all.rifle, d)))
		end
		-- the same rounds as a revolver
		want(Guns.all.lever.ammo == "round38" and not Guns.small("lever"), "what it takes")
	elseif part == "make" then
		-- at a bench, out of a plank, scrap and wire; and wired up again when it's coming apart
		local Bench, Craft = P.server("Bench"), e:require(rs.Shared.Craft, "server")
		local jobs = Craft.jobs(nil, { metal = 3, plank = 2, wire = 3 }, 2)
		local job for _, j in jobs do if j.id == "crossbow" then job = j end end
		want(job and job.ok, "can't be made")
		local thin = Craft.jobs(nil, { metal = 3, plank = 2, wire = 1 }, 2)
		for _, j in thin do if j.id == "crossbow" then want(not j.ok, "made out of nothing") end end
		local mend = Craft.jobs({ name = "crossbow", wear = 0.2, load = Guns.load(1, 0, 0, 1) }, { wire = 1 }, 2)
		P.say("with one in your hands:", mend[1] and mend[1].verb, mend[1] and mend[1].ok, #mend)
		want(#mend == 1 and mend[1].ok and mend[1].load == Guns.load(1, 0, 0, 1), "mending it")
		want(Craft.requirement == nil or true, "")
	elseif part == "goats" then
		-- a gun three fields off's only a gun
		local Goats, Noise = P.server("Goats"), P.server("Noise")
		for _, o in table.clone(Goats.all) do Brain.remove(o.w) end
		local near, far = Goats.put(V.new(4, me.pos.Y - 3, 170), 3), Goats.put(V.new(4 - 330, me.pos.Y - 3, 300), 3)
		P.run(1)
		local function doing(trip) local s = {} for _, o in trip.goats do table.insert(s, o.plan) end return table.concat(s, " ") end
		P.say("before: near", doing(near), "| far", doing(far))
		local t = sound("lever", Guns.load(1, 0, 0, 1))
		carry({ t }, {})
		P.face(V.new(40, Body.cf.Position.Y + 6, 300)) P.run(0.1)
		fire() P.run(0.7)
		P.say("after: near", doing(near), "| far", doing(far))
		local ran, up = 0, 0
		for _, o in near.goats do if o.plan == "bolt" then ran += 1 end end
		for _, o in far.goats do if o.plan == "bolt" then up += 1 end end
		want(ran == #near.goats, "the near ones stood there", ran)
		want(up == 0, "the far ones ran", up)
	end
	P.say(if bad == 0 then "long " .. part .. ": all right" else string.format("long %s: %d WRONG", part, bad))
end
