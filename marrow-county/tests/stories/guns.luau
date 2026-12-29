-- guns: what your hands do with one, what it does to whoever's in front of it, and how it lets you down
-- PART=pose (GUN=gun38|gun12|rifle), feed, jams, fight, rules, friend, or all of it. TOUCH=1: with a thumb; DEVICE=pad: with a controller
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local process = require("@lune/process")
	local part = process.env.PART or "all"
	local device = if process.env.TOUCH then "touch" else process.env.DEVICE or "keys"
	local rs = e.game:GetService("ReplicatedStorage")
	local Guns, Hash = e:require(rs.Shared.Guns, "client"), e:require(rs.Shared.Hash, "client")
	local Body, Hands, Gun, Hud, Herd, Input = P.client("Body"), P.client("Hands"), P.client("Gun"), P.client("Hud"), P.client("Herd"), P.client("Input")
	local People, Director, Brain = P.server("People"), P.server("Director"), P.server("Brain")
	local me = People.all[e.player]
	Director.calm = true
	e.options.wire = tonumber(process.env.WIRE or "") -- how long word takes to get there, one way
	if part == "pose" or part == "rules" or part == "fight" or part == "hit" or part == "marks" or part == "friend" or part == "find" or part == "screen" or part == "beasts" then
		for _, w in Brain.all do Brain.remove(w) end -- (they do come and look)
	end
	P.put(18, 330)
	P.run(3)
	Body.yaw, Body.pitch = 0, -0.02
	P.run(0.4)
	local function on(what) return part == "all" or part == what end
	local function hour(t)
		Director.began = e.now + 1000 - t
		e.workspace:SetAttribute("Began", Director.began)
		P.run(0.3)
	end
	-- seed and rev decide what it does next; so does how worn it is
	local function hold(name, load, spare, wear, seed, rev)
		local t = People.tool(name, wear or 1, load)
		-- (one that won't let anybody down, unless that's what's wanted)
		if not seed and Guns.all[name] then
			seed = 0
			repeat
				seed += 1
				local good = true
				for r = 1, 24 do
					good = good and Guns.pull(Guns.all[name], (wear or 1) - 0.1, seed, r, 1) == "fire"
				end
			until good
		end
		t.seed, t.rev = seed or t.seed, rev or 0
		me.slots, me.hand = { t, { name = "hammer", wear = 1 } }, 1
		local g = Guns.all[name]
		if g then
			me.counts[g.ammo] = spare or 0
		end
		People.sendBag(me)
		P.run(1)
		return t
	end
	-- a seed that'll do this, the time after next
	local function seedFor(name, what, wear, load)
		for s = 1, 9000 do
			if Guns.pull(Guns.all[name], wear, s, 1, load) == what then
				return s
			end
		end
		error("no seed for " .. what)
	end
	local thumb, other = P.finger(7), P.finger(8)
	local function button(name)
		local f = e.wrap(e.player.PlayerGui.Touch[name])
		return f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2
	end
	local R = require("@lune/roblox")
	local function pad(key, down)
		local at = { UserInputType = R.Enum.UserInputType.Gamepad1, KeyCode = R.Enum.KeyCode[key], Position = V.new(0, 0, if down then 1 else 0), Delta = V.zero }
		e:fire("UserInputService", if down then "InputBegan" else "InputEnded", at, false)
	end
	local function trigger(down)
		if device == "touch" then
			if down then P.down(thumb, button("use")) else P.up(thumb) end
		elseif device == "pad" then
			pad("ButtonR2", down)
		else
			e:button(1, down)
		end
	end
	local function aim(down) -- (a thumb hasn't got one of these: it's what holding the big button does)
		if device == "touch" then
			if down then P.down(thumb, button("use")) else Gun.lower() P.up(thumb) end
		elseif device == "pad" then
			pad("ButtonL2", down)
		else
			e:button(2, down)
		end
	end
	local function shoot()
		trigger(true)
		P.run(0.05)
		trigger(false)
	end
	local function see()
		if device == "touch" then
			P.down(other, button("context"))
			P.run(0.06)
			P.up(other)
		elseif device == "pad" then
			pad("ButtonR3", true)
			P.run(0.06)
			pad("ButtonR3", false)
		else
			P.tap("R", 0.06)
		end
	end
	local close = tonumber(process.env.CLOSE or "") -- a narrower look, at whatever your hands are doing
	local function shot(note, near)
		if close and near and process.env.SHOTS then
			local at = (Hands.frame * CF.new(0, 0.15, -0.45)).Position
			P.shots:take(CF.lookAt(e.camera.CFrame.Position, at), close, note, 150, P.sea())
		else
			P.shot(note, Body.fov)
		end
	end
	local function where()
		local c = Body.cf
		local L, Rt = c:PointToObjectSpace(Hands.wrist("L").Position), c:PointToObjectSpace(Hands.wrist("R").Position)
		local f = Hands.frame
		local back = f:PointToObjectSpace(Hands.wrist("L").Position)
		return string.format("left %.2f,%.2f,%.2f (on it %.2f,%.2f,%.2f) right %.2f,%.2f,%.2f", L.X, L.Y, L.Z, back.X, back.Y, back.Z, Rt.X, Rt.Y, Rt.Z)
	end

	if on("pose") then
		hour(1000)
		for _, name in (if process.env.GUN then { process.env.GUN } else { "gun38", "gun12", "rifle" }) do
			local g = Guns.all[name]
			hold(name, 3, 20, 1)
			shot(name .. ": carried")
			P.say(name, "carried", where())
			Body.yaw = 1.75
			e:key("W", true)
			P.run(0.7)
			shot("walking")
			e:key("LeftShift", true)
			P.run(1.1)
			shot("running")
			P.run(0.2)
			shot("running")
			P.say("running", where())
			e:key("LeftShift", false)
			e:key("W", false)
			P.run(1)
			P.put(18, 330)
			Body.yaw, Body.pitch = 0, -0.02
			P.run(0.5)
			-- from the hip
			if device == "touch" then
				shoot()
			else
				trigger(true)
			end
			for i = 1, 5 do
				P.run(1 / 30)
				if i == 3 or i == 5 then shot("from the hip " .. i) end
			end
			trigger(false)
			P.say("hip", where(), "live", Gun.live)
			P.run(1.4)
			aim(true)
			for i = 1, 4 do
				P.run(0.1)
				if i % 2 == 0 then shot("coming up " .. i) end
			end
			P.run(0.4)
			shot("aimed")
			P.say("aimed", where(), "aimed", Gun.aimed, "fov", Body.fov, "sights at", Body.cf:PointToObjectSpace((Hands.frame * CF.new(0, g.sight, g.muzzle.Z)).Position), "back of it", Body.cf:PointToObjectSpace((Hands.frame * CF.new(0, g.sight, -0.1)).Position))
			if device == "touch" then
				trigger(false)
			else
				trigger(true)
			end
			for i = 1, 6 do
				P.run(1 / 30)
				if i == 1 or i == 2 or i == 4 or i == 6 then shot("fired " .. i) end
			end
			if device ~= "touch" then trigger(false) end
			if name ~= "gun38" then
				for i = 1, 5 do
					P.run(0.13)
					shot("working it " .. i, true)
					P.say("working it", where())
				end
			end
			P.run(0.6)
			aim(false)
			P.run(1)
			see()
			for i = 1, 14 do
				P.run(0.24)
				shot("loading " .. i, true)
				local h = Gun.how()
				P.say("loading", i, where(), string.format("open %.2f slide %.2f lift %.2f in %d", h.open, h.slide, h.lift, Gun.live), Gun.busy, h.fingers or "")
			end
			P.run(4)
			shot("loaded")
			P.say("in it", Gun.live, Gun.spent, "left", Gun.pocket, Gun.busy)
			-- something stuck in it
			local bad = if name == "gun38" then "bind" else "stick"
			hold(name, 3, 20, 0.3, seedFor(name, bad, 0.3, 3), 1)
			shoot()
			P.run(0.5)
			shot("stuck")
			P.say("stuck", Gun.jam, Gun.busy)
			trigger(true)
			for i = 1, 6 do
				P.run(0.15)
				shot("clearing " .. i, true)
				P.say("clearing", where(), Gun.jam, Gun.busy)
			end
			P.run(1.5)
			trigger(false)
			P.run(1)
			P.say("clear", Gun.jam, Gun.busy, Gun.live)
		end
	end

	-- what each of them does to each of the others, from the shoulder, and how many it takes
	if on("fight") then
		hour(1000)
		local LOOKS = { fresh = "fresh_denim", resident = "resident_farmer", crusted = "crusted_miller", dowser = "dowser_usher", wrack = "wrack_deckhand", stander = "stander_hunter", doorman = "doorman" }
		-- somewhere with room to shoot
		local clear, way = 0, V.new(0, 0, -1)
		for i = 0, 71 do
			local a = i / 72 * math.pi * 2
			local d = V.new(math.sin(a), 0.01, math.cos(a))
			local hit = Body.cast(Body.cf.Position, d * 90)
			local far = if hit then hit.Distance else 90
			if far > clear then
				clear, way = far, d.Unit
			end
		end
		P.say(string.format("clear for %.0f", clear))
		for _, name in (if process.env.GUN then { process.env.GUN } else { "gun38", "gun12", "rifle" }) do
			local g = Guns.all[name]
			for _, far in { 11, 34 } do
				for _, kind in { "fresh", "resident", "crusted", "dowser", "wrack", "stander", "doorman" } do
					for _, place in { "head", "chest" } do
						if far > 20 and (kind == "doorman" or kind == "wrack" or kind == "dowser" or name == "gun12") then
							continue
						end
						local t = People.tool(name, 1, Guns.load(g.holds, 0, 0, 1))
						me.slots, me.hand, me.hp, me.bleed, me.bornAt = { t }, 1, 100, 0, 1e9
						People.sendBag(me)
						People.sendBody(me, true)
						P.put(18, 330)
						P.run(0.4)
						local at = me.pos + way * math.min(far, clear - 6)
						local w = Brain.spawn(kind, LOOKS[kind], at, -way, "hunt")
						w.prey = me
						if device ~= "touch" then aim(true) end
						local shots, first, how, from = 0, nil, {}, e.now
						local was = Gun.live
						local seen = {}
						local tell = Gun.said.Event:Connect(function(what) if what == "fired" then shots += 1 first = first or e.now end end)
						local function look()
							local p = Herd.part(w.id, place)
							if p then
								P.face(p + (if place == "head" then V.new(0, 0.3, 0) else V.zero))
							end
							if w.state ~= seen[#seen] then
								table.insert(seen, w.state)
							end
						end
						P.run(0.55, look)
						local tries = 0
						while not w.dead and tries < 14 do
							tries += 1
							t.load = Guns.load(math.max(2, (Guns.read(t.load))), 0, 0, 1) -- (as many as it takes)
							People.sendBag(me)
							trigger(true)
							P.run(0.05, look)
							trigger(false)
							P.run(g.every + 0.12, look)
						end
						tell:Disconnect()
						if device ~= "touch" then aim(false) end
						P.say(string.format("%-6s %-9s %-6s at %2.0f: %2d shots%s, %.1fs, %s", name, kind, place, far, shots, if w.dead then "" else " AND STILL UP", e.now - (first or from), table.concat(seen, " ")))
						if not w.dead then
							Brain.remove(w)
						end
						P.run(0.2)
					end
				end
			end
		end
	end

	-- the test panel, goats and the Wendigo, and what a gun does about them
	if part == "beasts" then
		hour(1000)
		local Command, Goats, Wendigos, Panel = P.server("Command"), P.server("Goats"), P.server("Wendigos"), P.client("Command")
		local right, wrong = 0, 0
		local function check(what, ok, more)
			if ok then right += 1 else wrong += 1 end
			P.say((if ok then "right: " else "WRONG: ") .. what .. (if more then " (" .. tostring(more) .. ")" else ""))
		end
		me.bornAt = 1e9
		me.slots, me.hand, me.counts = {}, 1, {}
		People.sendBag(me)
		local Net = e:require(rs.Shared.Net, "client")
		e.player.Chatted:Fire("/command")
		P.run(0.5)
		check("/command opens it for whoever's game it is", Panel.open == true, Panel.rank)
		e.options.creator = 99
		Net.Command:FireServer("give", "rifle")
		P.run(0.3)
		check("a stranger gets nothing for asking", me.slots[1] == nil and Command.may(e.player) == nil)
		Command.testers[tostring(e.player.UserId)] = "x"
		check("a tester's let in", Command.may(e.player) == "tester")
		for _, x in { "rifle", "round762", "gun38", "round38", "gun12", "shell12", "hammer" } do
			Net.Command:FireServer("give", x)
			P.run(0.15)
		end
		local t = me.slots[1]
		check("it gives you a rifle, loaded", t ~= nil and t.name == "rifle" and Guns.read(t.load) == Guns.all.rifle.holds, t and t.load)
		check("and rounds for all three", me.counts.round762 == 10 and me.counts.round38 == 12 and me.counts.shell12 == 8, me.counts.round762)
		if process.env.SHOTS then
			for _, b in e.player.PlayerGui.Command:GetDescendants() do
				if b.ClassName == "TextButton" and (b.Text == "YOU") then e.wrap(b).Activated:Fire() end
			end
			P.run(0.3)
			P.shot("the panel")
			for _, b in e.player.PlayerGui.Command:GetDescendants() do
				if b.ClassName == "ScrollingFrame" and b.Visible then e.wrap(b).CanvasPosition = R.Vector2.new(0, 520) end
			end
			P.run(0.2)
			P.shot("the panel, further down")
		end
		Panel.show(false)
		P.run(0.3)
		-- somewhere with room
		local clear, way = 0, V.new(0, 0, -1)
		for i = 0, 71 do
			local a = i / 72 * math.pi * 2
			local d = V.new(math.sin(a), 0.01, math.cos(a))
			local hit = Body.cast(Body.cf.Position, d * 90)
			local far = if hit then hit.Distance else 90
			if far > clear then clear, way = far, d.Unit end
		end
		local home = me.pos
		local function at(w, place)
			local p = Herd.part(w.id, place)
			if p then P.face(p) end
		end
		local function gun(name)
			local g = Guns.all[name]
			local x = People.tool(name, 1, Guns.load(g.holds, 0, 0, 1))
			me.slots, me.hand, me.hp, me.bleed = { x }, 1, 100, 0
			People.sendBag(me)
			People.sendBody(me, true)
			P.run(0.9)
			return x, g
		end
		local function until_(w, place, name, most, done)
			local x, g = gun(name)
			local n = 0
			if device ~= "touch" then aim(true) end
			P.run(0.6, function() at(w, place) end)
			while n < most and not w.dead and not (done and done()) do
				n += 1
				x.load = Guns.load(math.max(2, (Guns.read(x.load))), 0, 0, 1)
				People.sendBag(me)
				trigger(true)
				P.run(0.05, function() at(w, place) end)
				trigger(false)
				P.run(g.every + 0.15, function() at(w, place) end)
				if n == 1 then P.shot(name .. " at the " .. place .. " of a " .. w.kind) end
			end
			if device ~= "touch" then aim(false) end
			return n
		end
		-- goats
		local spot = home + way * math.min(32, clear - 8)
		Net.Command:FireServer("spawn", "goats", 4, V.new(spot.X, home.Y, spot.Z), false)
		P.run(1.2)
		local g = Goats.nearest(spot)
		local many = 0
		for _ in Goats.all do many += 1 end
		check("goats come when they're called", g ~= nil and many >= 4, many)
		P.face(g.w.pos + V.new(0, 2, 0))
		P.run(0.3)
		P.shot("goats", 60)
		local lead = Herd.lead(e.camera.CFrame.Position, e.camera.CFrame.LookVector, 0.2)
		check("your aim isn't helped to a goat", lead == nil or (lead - g.w.pos).Magnitude > 6)
		local n = until_(g.w, "chest", "rifle", 4)
		for _ = 1, 3 do
			-- (they don't stand about to be shot at twice)
			if g.w.dead then break end
			g = Goats.nearest(me.pos)
			n += until_(g.w, "chest", "rifle", 4)
		end
		check("a rifle kills a goat", g.w.dead, n .. " shots")
		local ran = 0
		for _, o in Goats.all do if o ~= g and o.w.real.Magnitude > 6 then ran += 1 end end
		check("and the others run", ran > 0, ran)
		for _, o in Goats.all do Brain.remove(o.w) end
		P.run(0.5)
		-- and what comes of one
		local function raise(far)
			local p = home + way * math.min(far, clear - 8)
			for _, w in Brain.all do Brain.remove(w) end
			P.run(1)
			me.hp = 100
			P.put(home.X, home.Z)
			Net.Command:FireServer("spawn", "wendigo", 1, V.new(p.X, home.Y, p.Z), false)
			P.run(0.4)
			local h = Wendigos.one()
			return h and h.w, h
		end
		for _, name in { "rifle", "gun38", "gun12" } do
			local w, h = raise(26)
			check("a Wendigo comes up", w ~= nil)
			if w then
				P.run(3.4, function() at(w, "chest") end)
				if name == "rifle" then P.shot("the Wendigo", 70) end
				local eye, look = e.camera.CFrame.Position, (Herd.part(w.id, "legL") - e.camera.CFrame.Position).Unit
				local to = Herd.lead(eye, look, 0.12)
				check("aim at its leg stays on its leg", to ~= nil and (to - Herd.part(w.id, "legL")).Magnitude < 2.2, to and (to - Herd.part(w.id, "legL")).Magnitude)
				local hp, down = w.hp, false
				local shots = until_(w, "legL", name, 6, function() down = down or w.state == "down" return down end)
				check(name .. " brings it down by the leg", down, string.format("%d shots, %.0f off it, state %s", shots, hp - w.hp, w.state))
				P.run(0.8, function() at(w, "chest") end)
				P.shot(name .. ": down", 70)
				local was = w.hp
				shots = until_(w, "head", name, 14)
				check(name .. " at its head hurts it", w.dead or w.hp < was - 40, string.format("%d shots, %.0f to %.0f%s", shots, was, w.hp, if w.dead then ", dead" else ""))
			end
		end
		P.say(string.format("%d right, %d wrong", right, wrong))
		return
	end

	-- one of them, and what it looks like. KIND, PLACE, FAR
	if part == "hit" then
		hour(tonumber(process.env.HOUR or "1000"))
		local LOOKS = { fresh = "fresh_denim", resident = "resident_farmer", crusted = "crusted_miller", stander = "stander_hunter", doorman = "doorman" }
		local name, kind, place, far = process.env.GUN or "gun38", process.env.KIND or "resident", process.env.PLACE or "chest", tonumber(process.env.FAR or "11")
		me.bornAt = 1e9
		hold(name, Guns.all[name].holds, 6, 1)
		if process.env.TORCH and not Body.light then
			P.tap("F", 0.05)
		end
		Body.yaw = -0.55
		P.run(0.2)
		local way = (Body.cf.LookVector * V.new(1, 0, 1)).Unit
		local w = Brain.spawn(kind, LOOKS[kind], me.pos + way * far, -way, "hunt")
		w.prey = me
		aim(true)
		local function look()
			local p = Herd.part(w.id, place)
			if p and not w.dead then
				P.face(p + (if place == "head" then V.new(0, 0.3, 0) else V.zero))
			end
		end
		if process.env.OUTSIDE then -- from beside it, not from behind the gun
			shot = function(note)
				local o = Herd.all[w.id]
				local at = if o then o.pos + V.new(0, 3, 0) else w.pos + V.new(0, 3, 0)
				local side = way:Cross(V.new(0, 1, 0))
				P.shots:take(CF.lookAt(at + side * 8 - way * 4 + V.new(0, 1.5, 0), at), 58, note, 150, P.sea())
			end
		end
		P.run(0.7, look)
		shot("on it")
		for i = 1, 2 do
			trigger(true)
			P.run(0.04)
			shot("shot " .. i .. ", .04")
			trigger(false)
			for _, t in { 0.06, 0.1, 0.2, 0.3 } do
				P.run(t)
				shot(string.format("+%.2f %s", t, w.state))
			end
			P.run(0.4, look)
		end
		aim(false)
	end

	-- what they do to the county itself
	if on("marks") then
		local Openings, Hollows, World = P.server("Openings"), P.server("Hollows"), P.server("World")
		hour(1000)
		me.bornAt = 1e9
		for _, name in (if process.env.GUN then { process.env.GUN } else { "gun38", "gun12", "rifle" }) do
			hold(name, Guns.all[name].holds, 0, 1)
			local function once(what, at, from, y, before, after)
				local t = me.slots[1]
				t.load = Guns.load(Guns.all[name].holds, 0, 0, 1)
				People.sendBag(me)
				P.put(from.X, from.Z, y)
				P.face(at)
				P.run(0.5)
				P.face(at)
				aim(true)
				P.run(0.8)
				P.face(at)
				P.run(0.05)
				local was = before()
				trigger(true)
				P.run(0.05)
				trigger(false)
				P.run(0.15)
				P.shot(name .. ": " .. what, 150)
				P.run(1.2)
				aim(false)
				P.run(0.4)
				P.say(string.format("%-6s %-22s %s -> %s", name, what, was, before()))
			end
			local function out(s, far) -- in front of it, outdoors
				local o = s.o
				local n = o.normal * (if o.b == 0 then 1 else -1)
				return o.pos + n * far
			end
			local function state(s)
				return function()
					local boards = {}
					for i = 1, 6 do
						local b = s.boards[i]
						if b then
							table.insert(boards, string.format("%.0f", b.health))
						end
					end
					return string.format("health %.0f glass %s broken %s boards %s", s.health, tostring(s.glass), tostring(s.broken), table.concat(boards, "/"))
				end
			end
			local house = { gun38 = 1, gun12 = 7, rifle = 14 }
			local id = house[name]
			local door, window, boarded
			for _, s in Openings.by do
				if s.o.id // 100 == id and (s.o.a == 0 or s.o.b == 0) then
					if s.o.kind == "door" and s.leaf ~= false and not s.broken then
						door = door or s
					elseif s.o.kind == "window" and Openings.count(s) == 0 and s.glass then
						window = window or s
					elseif s.o.kind == "window" and Openings.count(s) > 0 then
						boarded = boarded or s
					end
				end
			end
			for what, s in { door = door, window = window, boarded = boarded } do
				local from = out(s, 9)
				local mid = s.o.pos + V.new(0, if s.o.kind == "door" then 1.2 else -0.3, 0)
				if what == "boarded" then
					local _, b = next(s.boards)
					mid = e.wrap(b.part).Position
				end
				once(what .. " " .. s.o.id * 1, mid, from, nil, state(s))
				once(what .. " again", mid, from, nil, state(s))
			end
			local h = Hollows.of[id] and Hollows.of[id][1]
			if h then
				local p = h.at.Position + h.at.LookVector * 5
				once("hollow wall", h.at.Position + V.new(0, 4.4, 0), p, h.at.Position.Y, function() return string.format("hits %.1f open %s", h.hits, tostring(h.open)) end)
			end
			local knot = World.knots and World.knots[id]
			local core = knot and knot.core
			if core then
				local c = e.wrap(core).Position
				local cf = World.houses[id]
				local mid = cf:PointToObjectSpace(c)
				local p = cf * V.new(mid.X * 0.45, 0, mid.Z * 0.45)
				once("the knot", c, p, cf.Position.Y, function() return string.format("%.0f", Director.houses[id].knot) end)
			end
		end
	end

	-- how far off it's heard, and by whom: awake, and asleep on their feet
	if part == "far" then
		local Noise, Footing = P.server("Noise"), P.server("Footing")
		me.bornAt = 1e9
		local LOOKS = { fresh = "fresh_denim", resident = "resident_farmer", crusted = "crusted_miller", dowser = "dowser_usher" }
		for _, when in { { 1000, "dry" }, { 1900, "rain" } } do
			hour(when[1])
			P.run(2)
			for _, name in { "gun38", "gun12", "rifle" } do
				for _, state in { "wander", "still" } do
					for _, w in Brain.all do Brain.remove(w) end
					local list = {}
					for i, far in { 40, 80, 120, 160, 200, 260, 320, 400, 480, 560 } do
						for j, kind in { "fresh", "resident", "crusted", "dowser" } do
							local a = 0.9 + j * 0.06 + i * 0.02
							local at = me.pos + V.new(math.sin(a), 0, math.cos(a) * 0.9) * far
							local w = Brain.spawn(kind, LOOKS[kind], at, me.pos - at, state)
							table.insert(list, { w = w, far = far, kind = kind, was = w.state })
						end
					end
					e.cx = "server"
					Noise.emit(me.eye, Guns.all[name].loud, 0.4, me.player, "gun")
					e.cx = "client"
					P.run(0.4)
					local out = {}
					for _, kind in { "fresh", "resident", "crusted", "dowser" } do
						local s_ = ""
						for _, x in list do
							if x.kind == kind then
								s_ ..= if x.w.state == "hunt" then "H" elseif x.w.state ~= x.was then "c" else "."
							end
						end
						table.insert(out, kind .. " " .. s_)
					end
					P.say(string.format("%-5s %-6s %-7s %s", when[2], name, state, table.concat(out, "  ")))
				end
			end
		end
	end

	-- what somebody you're with sees and hears of it: your own hands are written down, and then it's a friend's device that says it
	-- the three of them, where they are: go up to each, take it, take what's by it, and see that it goes off
	if on("find") then
		local World = P.server("World")
		local fails = 0
		hour(1000)
		me.bornAt = 1e9
		for _, f in { { 1, "rifle", V.new(-8, 0, 4.6), "round762", V.new(-11, 0, -6) }, { 6, "gun38", V.new(10.4, 0, -10.6), "round38", V.new(10.4, 0, -10.6) }, { 5, "gun12", V.new(14, 0, -10.6), "shell12", V.new(11.4, 0, -10) } } do
			for _, w in Brain.all do Brain.remove(w) end
			me.slots, me.hand = {}, 1
			for _, n in { "round762", "round38", "shell12" } do me.counts[n] = 0 end
			People.sendBag(me)
			local house = World.houses[f[1]]
			for i = 0, 1 do
				local what, from = f[2 + i * 2], f[3 + i * 2]
				local it
				for _, x in e.workspace:GetDescendants() do
					if x:IsA("BasePart") and x:GetAttribute("Use") == "take" and x:GetAttribute("Item") == what and (e.wrap(x).Position - house.Position).Magnitude < 34 then it = e.wrap(x) end
				end
				if not it then fails += 1 P.say("NOT THERE", what) continue end
				local at, to = house * from, it.Position
				P.put(at.X, at.Z, house.Position.Y)
				P.face(to)
				P.run(0.5)
				P.face(to)
				P.run(0.2)
				P.shot("there: " .. what, 90)
				local c = P.client("Interact").choice
				P.say(what, "wear", it:GetAttribute("Wear"), "load", it:GetAttribute("Load"), "offered", c and c.verb, c and c.label, string.format("%.1f off", (to - Body.cf.Position).Magnitude))
				local had = #me.slots
				P.tap("E", 0.1)
				P.run(0.6)
				local ok = if i == 0 then (me.slots[me.hand] or {}).name == what else me.counts[what] > 0
				if not ok then fails += 1 end
				P.say(if ok then "got" else "DIDN'T GET", what, if i == 0 then "with " .. tostring((me.slots[me.hand] or {}).load) .. " in it" else me.counts[what], "slots", had, #me.slots)
			end
			P.run(1.2)
			P.shot("in hand: " .. f[2], 90)
			local before = Guns.read(me.slots[me.hand].load)
			P.face(Body.cf.Position + V.new(0, 0, 6))
			aim(true) P.run(0.9) trigger(true) P.run(0.05) trigger(false) P.run(0.5) aim(false)
			local after = Guns.read(me.slots[me.hand].load)
			if after ~= before - 1 then fails += 1 end
			P.say(f[2], "rounds", before, "->", after)
		end
		P.say(if fails == 0 then "FINDS ALL RIGHT" else fails .. " NOT RIGHT")
	end

	-- the words and marks on the screen that go with them
	if part == "screen" then
		local Hud, Items = P.client("Hud"), e:require(rs.Shared.Items, "client")
		hour(1000)
		me.bornAt = 1e9
		P.put(18, 330)
		hold("gun38", 4, 12, 1)
		P.run(2)
		shot("carried")
		aim(true) P.run(0.9) shot("aimed")
		trigger(true) P.run(0.04) trigger(false) P.run(0.5) aim(false)
		for _, x in { { "gun38", Guns.load(0, 6, 0, 0) }, { "rifle", Guns.load(2, 0, 3, 0) }, { "gun12", Guns.load(0, 0, 0, 0) } } do
			me.slots, me.hand = { People.tool(x[1], 1, x[2]) }, 1
			People.sendBag(me)
			P.run(1.6)
			shot(x[1])
		end
		for name, it in Items.all do if it.stack then me.counts[name] = it.stack end end
		me.slots = { People.tool("gun38", 1, 1003), People.tool("gun12", 1, 1003), People.tool("rifle", 1, 1003), { name = "hammer", wear = 1 } }
		People.sendBag(me)
		P.run(0.3)
		Hud.showBag(6)
		P.run(1)
		shot("everything")
		local tools, counts = {}, {}
		for i, n in { "gun38", "gun12", "rifle", "axe", "sledge", "bat" } do table.insert(tools, { 0, n, 0.8, 1003 }) end
		for name, it in Items.all do if it.stack then counts[name] = it.stack end end
		e.cx = "client"
		P.client("Chest").show({ tools = tools, counts = counts })
		P.run(0.6)
		shot("chest")
	end

	if on("friend") then
		local Net = e:require(rs.Shared.Net, "server")
		hour(tonumber(process.env.HOUR or "1000"))
		local mate = e:join2("Friend")
		e:say2(Net.Report, "ready")
		P.run(0.8)
		local friend = People.all[mate]
		friend.bornAt, me.bornAt = 1e9, 1e9
		for _, name in (if process.env.GUN then { process.env.GUN } else { "gun38", "gun12", "rifle" }) do
			local g = Guns.all[name]
			P.put(18, 330)
			Body.yaw, Body.pitch = 0, -0.02
			local n = math.min(3, g.holds)
			hold(name, n, 20, 1)
			friend.slots, friend.hand = { People.tool(name, 1, Guns.load(n, 0, 0, if g.power then 0 else 1)) }, 1
			People.sendBag(friend)
			P.run(0.4)
			local tape = {}
			local root = e.player.Character.HumanoidRootPart.CFrame
			local at, clip = root + V.new(0, 0, -7), nil
			e.toMate = function(to, _, what) if clip and to == "Crew" and typeof(what) == "buffer" then table.insert(clip, what) end end
			local function film(as, secs) tape[as] = {} clip = tape[as] P.run(secs) clip = nil end
			film("carried", 0.4)
			aim(true)
			film("raising", 0.8)
			film("aimed", 0.3)
			if device ~= "touch" then trigger(true) P.run(0.03) trigger(false) end
			film("firing", 1.2)
			if device ~= "touch" then aim(false) end
			P.run(1)
			see()
			film("loading", 3)
			P.run(3)
			e.toMate = nil
			local function play(as, first, last)
				for i = math.max(1, first), math.min(#tape[as], last) do
					friend.root.CFrame = at
					e:say2(Net.Crew, tape[as][i])
					P.run(1 / 12)
				end
			end
			for v, from in { V.new(3.2, 0.2, -4.6), V.new(-4.6, 0.2, -1.6) } do
				local to = at.Position + from
				P.put(to.X, to.Z)
				P.face(at.Position + V.new(0, 1.6, -1))
				local function pic(note) P.shot(name .. ": theirs, " .. note, 60) end
				play("carried", 1, 99)
				play("carried", 1, 99)
				pic("carried")
				play("raising", 1, 99)
				play("aimed", 1, 99)
				pic("aimed")
				friend.slots[1].load = Guns.load(n, 0, 0, if g.power then 0 else 1)
				if g.power then e:say2(Net.Act, "loose", friend.eye, V.new(0, 0, -1))
				else e:say2(Net.Act, "shoot", V.new(0, 0, -1), {}, {}, { at.Position + V.new(0, 1, -40) }) end
				play("firing", 1, 1)
				pic("fired")
				play("firing", 2, 4)
				pic("after")
				play("firing", 5, 99)
				play("loading", 1, 18)
				pic("loading")
				play("loading", 19, 24)
				pic("loading")
			end
			P.say(name, "they have it as", friend.slots[1].load, "yours", me.slots[1].load)
		end
	end

	if on("rules") then
		local fails = 0
		local function check(ok, what, ...)
			if not ok then
				fails += 1
				P.say("NOT RIGHT:", what, ...)
			end
		end
		local Interact, Watch, Touch = P.client("Interact"), P.client("Watch"), P.client("Touch")
		local told = {}
		Gun.said.Event:Connect(function(what) table.insert(told, what) end)
		local function heard(what)
			local yes = table.find(told, what) ~= nil
			table.clear(told)
			return yes
		end
		-- your hands and the county have to agree about what's in it, once everybody's heard
		local function same(t, note)
			local h = Gun.how()
			check(h.load == t.load and h.rev == t.rev and math.abs(h.wear - t.wear) < 1e-3, "the same at both ends: " .. note, h.load, t.load, h.rev, t.rev, h.wear, t.wear)
			local g = Guns.all[t.name]
			check(Gun.pocket == (me.counts[g.ammo] or 0), "and in your pocket: " .. note, Gun.pocket, me.counts[g.ammo])
		end
		hour(1000)
		for _, name in (if process.env.GUN then { process.env.GUN } else { "gun38", "gun12", "rifle" }) do
			local g = Guns.all[name]
			local two = g.fore ~= nil
			-- up, and down
			local t = hold(name, 3, 9, 1)
			table.clear(told)
			P.run(0.5)
			check(Gun.g == g and Gun.live == 3 and Gun.pocket == 9 and not Gun.up, name, "in your hands", Gun.live, Gun.pocket, Gun.up)
			aim(true)
			P.run(1)
			check(Gun.up and Gun.aimed == 1 and math.abs(Body.fov - g.narrow) < 1.5, name, "up to your eye", Gun.up, Gun.aimed, Body.fov)
			check(device ~= "touch" or Touch.watchLabel == "LOWER", "LOWER", Touch.watchLabel)
			check(Gun.live == 3, name, "nothing goes off on the way", Gun.live)
			if device == "touch" then
				-- letting go's what does it; and it stays up for a moment after
				P.up(thumb)
				P.run(0.1)
				check(Gun.live == 2 and Gun.up, name, "letting go fires it", Gun.live, Gun.up)
				P.run(1.6)
				check(not Gun.up and Gun.aimed == 0, name, "then it comes down", Gun.up, Gun.aimed)
				-- LOWER: down, with nothing fired; and the watch stays where it is
				aim(true)
				P.run(0.7)
				P.down(other, button("watch"))
				P.run(0.06)
				P.up(other)
				P.run(0.5)
				check(not Gun.up and not Watch.up, name, "LOWER only lowers it", Gun.up, Watch.up)
				P.up(thumb)
				P.run(0.5)
				check(Gun.live == 2, name, "and letting go after that does nothing", Gun.live)
			else
				P.run(0.4)
				shoot()
				P.run(0.1)
				check(Gun.live == 2 and Gun.up, name, "fires where you're looking", Gun.live, Gun.up)
				P.run(1.6)
				check(Gun.up and Gun.live == 2, name, "and stays up as long as you want", Gun.up, Gun.live)
				aim(false)
				P.run(0.6)
				check(not Gun.up and Gun.aimed == 0 and Hands.shoving == 0, name, "then it comes down", Gun.up, Gun.aimed)
				-- the watch, with it up
				aim(true)
				P.run(0.6)
				if device == "keys" then P.tap("T", 0.05) else pad("ButtonSelect", true) P.run(0.05) pad("ButtonSelect", false) end
				P.run(0.7)
				check(Watch.up and not Gun.up, name, "the watch instead", Watch.up, Gun.up)
				aim(false)
				P.run(0.3)
				aim(true)
				P.run(0.6)
				check(Gun.up and not Watch.up, name, "and back", Gun.up, Watch.up)
				aim(false)
				P.run(0.6)
			end
			same(t, name .. ", one gone")
			-- a tap of the other button's for getting somebody off you
			local shoved = false
			if device == "touch" then
				-- (the button for it's only there when there's somebody to use it on)
				local w = Brain.spawn("resident", "resident_farmer", me.pos + V.new(0, 0, -4), V.new(0, 0, 1), "still")
				P.run(1)
				P.down(other, button("shove"))
				P.run(0.08)
				P.up(other)
				shoved = Hands.shoving > 0
				P.run(0.3)
				check((w.pos - me.pos).Magnitude > 4.6, name, "and it goes back", (w.pos - me.pos).Magnitude)
				Brain.remove(w)
				me.hp, me.bleed = 100, 0 -- (it'll have had a go at you)
				People.sendBody(me, true)
			else
				aim(true)
				P.run(0.08)
				aim(false)
			end
			P.run(0.15, function() shoved = shoved or Hands.shoving > 0 end)
			check(shoved == (Guns.all[name].fore ~= nil) and Gun.live == 2, name, "a tap's a shove, if it's big enough to shove with", shoved, Gun.live)
			P.run(1)
			-- from the hip, till there's no more
			table.clear(told)
			shoot()
			P.run(1.6)
			shoot()
			P.run(1.6)
			check(Gun.live == 0, name, "two more", Gun.live)
			-- got out empty: nothing, till you've pulled the trigger on it. Then a click, and your hands see to the rest
			me.slots, me.hand = { { name = "hammer", wear = 1 } }, 1
			People.sendBag(me)
			P.run(1.2)
			t = hold(name, 0, 9, 1)
			table.clear(told)
			P.run(1)
			check(Gun.busy == "", name, "it's left alone till you know", Gun.busy)
			shoot()
			P.run(0.3)
			check(Gun.known and heard("empty"), name, "click", Gun.known)
			check(Gun.word() == "LOAD", name, "says so", Gun.word())
			same(t, name .. ", empty")
			local much, asked = 0, false
			P.run(3.4, function()
				if Gun.busy == "load" and not asked then
					asked = true
					check(Gun.word() == "LOAD", name, "and it's loaded without being asked", Gun.word())
				end
				if Gun.live >= 1 and much == 0 then much = 1 trigger(true) P.run(0.05) trigger(false) end
			end)
			check(asked, name, "it sees to itself", Gun.busy)
			P.run(1.2)
			check(Gun.busy == "" and Gun.live >= 1 and Gun.live < g.holds, name, "and one press stops it", Gun.busy, Gun.live)
			same(t, name .. ", some in it")
			see()
			P.run(6)
			check(Gun.live == g.holds and Gun.busy == "" and heard("loaded"), name, "then to the brim", Gun.live, Gun.busy)
			same(t, name .. ", full")
			P.run(0.5)
			see()
			P.run(0.4)
			check(Gun.busy == "", name, "no more'll go in it", Gun.busy)
			-- running, or being hit, and you've stopped
			t = hold(name, 1, 9, 1)
			see()
			P.run(0.9)
			local on_ = Gun.busy
			if device == "keys" then
				e:key("W", true)
				e:key("LeftShift", true)
				P.run(1.3)
				e:key("LeftShift", false)
				e:key("W", false)
				check(on_ == "load" and Gun.busy == "", name, "running puts a stop to it", on_, Gun.busy)
				P.run(0.8)
				P.put(18, 330)
				P.run(0.5)
				see()
				P.run(0.7)
				on_ = Gun.busy
			end
			me.bornAt = -99
			People.hurt(me, 3, me.pos + V.new(0, 0, -4), "claw")
			P.run(1.3)
			check(on_ == "load" and Gun.busy == "", name, "so does being hit", on_, Gun.busy)
			me.hp, me.bleed = 100, 0
			People.sendBody(me, true)
			P.run(0.4)
			same(t, name .. ", interrupted")
			-- put away in the middle of it, and got out again
			t = hold(name, 1, 9, 1)
			see()
			P.run(0.9)
			P.tap("Two", 0.05)
			P.run(1.2)
			check(Gun.g == nil and Gun.busy == "" and Hands.item.name == "hammer", name, "put away", Gun.busy, Hands.item.name)
			P.click(1, 0.05)
			P.run(1)
			P.tap("One", 0.05)
			P.run(1.2)
			check(Gun.g == g and Gun.busy == "" and Gun.live == Guns.read(t.load), name, "and out again", Gun.busy, Gun.live, t.load)
			same(t, name .. ", put away and got out")
			-- everything that can go wrong with it
			for _, bad in (if g.works == "wheel" then { "dud", "late", "bind" } else { "dud", "late", "stick" }) do
				t = hold(name, 3, 9, 0.3, seedFor(name, bad, 0.3, 3), 1)
				table.clear(told)
				shoot()
				P.run(0.25)
				if bad == "late" then
					check(Gun.live == 3 or heard("late"), name, bad, "nothing yet", Gun.live)
					P.run(1.7)
					check(Gun.live == 2 and Gun.jam == 0 and Gun.busy == "", name, bad, "and then it does", Gun.live, Gun.jam)
				else
					P.run(1.4)
					check(heard(if bad == "dud" and g.works == "wheel" then "dudwheel" else bad), name, bad, "says so")
					if bad == "dud" and g.works == "wheel" then
						check(Gun.live == 2 and Gun.jam == 0 and Gun.word() == "FIRE", name, bad, "round to the next", Gun.live, Gun.jam)
					else
						check(Gun.jam > 0 and Gun.word() == "CLEAR", name, bad, "won't go", Gun.jam, Gun.word())
						check(Gun.need() == "jam", name, bad, "something to see to", Gun.need())
						local n, was = 0, Gun.jam
						while Gun.jam > 0 and n < 9 do
							n += 1
							if n == 1 then see() end
							P.run(0.75)
						end
						check(Gun.jam == 0, name, bad, "the one press, and it's clear", n, was, Gun.jam)
						P.run(0.8)
						check(Gun.word() == "FIRE", name, bad, "and it's good again", Gun.word())
					end
				end
				same(t, name .. ", " .. bad)
				local l = Gun.live
				P.run(0.3)
				shoot()
				P.run(1.6)
				check(Gun.live == l - 1 and Gun.jam == 0, name, bad, "the one after's all right", l, Gun.live, Gun.jam)
				same(t, name .. ", after " .. bad)
			end
			-- as fast as a finger'll go
			t = hold(name, g.holds, 0, 0.5, 77, 3)
			local a = e.now
			local went = 0
			local c = Gun.said.Event:Connect(function(what) if what == "fired" then went += 1 end end)
			for _ = 1, 26 do
				trigger(true)
				P.run(0.05)
				trigger(false)
				P.run(0.05)
			end
			local took = e.now - a
			c:Disconnect()
			check(went <= took / g.every + 1.5, name, "no faster than it goes", went, took)
			P.say(name, "as fast as it goes:", went, string.format("in %.1fs", took), "left", Gun.live, "jam", Gun.jam)
			P.run(2)
			same(t, name .. ", in a hurry")
			-- not in the water, nor on the ground, nor dead
			t = hold(name, 3, 9, 1)
			if two then
				P.run(0.2)
				e:key("C", true)
				P.run(0.5)
				aim(true)
				P.run(0.7)
				check(Gun.up and Body.crouch > 0.9, name, "crouched", Gun.up, Body.crouch)
				if device == "touch" then P.up(thumb) else aim(false) end
				e:key("C", false)
				P.run(1.6)
				same(t, name .. ", crouched")
				-- C toggles. Leave the next weapon test standing, even on touch.
				P.tap("C")
				P.run(.45)
				check(not Body.crouched and Body.crouch < .1, name, "stood back up", Body.crouch)
			end
		end
		-- down, and dead
		local t = hold("gun38", 4, 9, 1)
		me.bornAt = -99
		aim(true)
		P.run(0.5)
		People.hurt(me, 500, me.pos + V.new(0, 0, -4), "claw")
		P.run(1)
		check(not Gun.up, "it drops when you do", Gun.up)
		if device == "touch" then P.up(thumb) else aim(false) end
		shoot()
		P.run(1)
		P.say("dead", me.alive, me.down, "in it", Gun.live)
		P.say(if fails == 0 then "RULES ALL RIGHT" else fails .. " NOT RIGHT")
	end
end
