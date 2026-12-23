-- what lives in the walls. PART: still (stand there and let it), look (turn round), noise, wall (your back to one), pull, elbow, open (through its wall, with it in there),
-- knock (hit the wall and don't get through), rob, kill, rain, listen, friend; ROOM=2..4 picks which wall it's in
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local env = require("@lune/process").env
	local part = env.PART or "still"
	local rs = e.game:GetService("ReplicatedStorage")
	local Body, Hands, Herd, Ear, Hud, Haptics, Lodge, Caught = P.client("Body"), P.client("Hands"), P.client("Herd"), P.client("Ear"), P.client("Hud"), P.client("Haptics"), P.client("Lodge"), P.client("Caught")
	local Lodgers, Hollows, Brain, People, Director, World, Home, Save, Noise = P.server("Lodgers"), P.server("Hollows"), P.server("Brain"), P.server("People"), P.server("Director"), P.server("World"), P.server("Home"), P.server("Save"), P.server("Noise")
	local FLAT = V.new(1, 0, 1)
	Director.calm = true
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
		local out, f = {}, {}
		for n, c in heard do if not string.find(n, "^Step") and n ~= "Cloth" and not string.find(n, "^In") and not string.find(n, "^Out") then table.insert(out, n .. " " .. c) end end
		for n, c in felt do table.insert(f, n .. " " .. c) end
		table.sort(out) table.sort(f)
		P.say(note .. ": " .. table.concat(out, ", ") .. " | felt " .. table.concat(f, ", "))
		heard, felt = {}, {}
	end
	local function well() me.hp, me.bleed, me.arm, me.ankle, me.bornAt, me.down = 100, 0, 0, 0, -99, nil end
	local id = tonumber(env.HOUSE or "1")
	local house = World.houses[id]
	local function at(x, z) return (house * CF.new(x, 0, z)).Position end
	e.cx = "server"
	for _, w in Brain.all do Brain.remove(w) end
	if Director.houses[id].state == "knot" then
		Director.strike(id, 500, house.Position)
		Director.houses[id].state = "open"
		Director.seal(id)
	end
	clock(tonumber(env.CLOCK or "2020")) -- the second night, once the rain's over
	P.run(0.2)
	local n = tonumber(env.ROOM or "2")
	local wall = Hollows.of[id][n]
	local g = Lodgers.lodge(id, n)
	want(g ~= nil, "one moves in")
	g.after, g.peep, g.want = 0, 1e9, 6 -- it's in a hurry, for once
	-- in the middle of the room it's in, facing the other way
	local out = wall.at.LookVector
	local far = tonumber(env.FAR or "9")
	local spot = wall.front + out * far
	P.put(spot.X, spot.Z)
	P.face(spot + out * 8 + V.new(0, 5, 0))
	well()
	Hands.light = false
	Body.light = false
	local last, was = "", nil
	local trail = {}
	local function row(force)
		local o = Herd.all[g.w.id]
		local l = o and o.lodge
		local now = g.plan .. " " .. g.w.state .. "/" .. g.w.mood
		if now ~= last or force then
			last = now
			local d = ((g.w.pos - me.pos) * FLAT).Magnitude
			P.say(string.format("%-24s %4.1f off at %.1f,%.1f pace %.1f din %.2f quiet %.1f | drawn %.1f from there, mode %s what %s u %.2f seen %.1f ago, level %s, near %.0f fear %.2f | hp %.0f", now, d, g.w.pos.X, g.w.pos.Z, g.w.vel.Magnitude, g.din, 0,
				o and ((o.pos - g.w.pos) * FLAT).Magnitude or -1, l and l.body.mode or "?", tostring(l and l.what), l and l.u or -1, l and math.min(99, e.now - l.seen) or -1, tostring(o and o.level), Herd.near, Herd.fear, me.hp))
		end
	end
	local function till(plan, secs, each)
		local t = 0
		while g.plan ~= plan and t < secs do
			P.run(1 / 30) t += 1 / 30
			row()
			if each then each(t) end
			if not Brain.all[g.w.id] or g.w.dead then P.say("   it's gone") return false end
		end
		return g.plan == plan
	end
	local function snap(note, cam) P.shots:take(cam or Body.cf, if cam then 60 else Body.fov, note, 60, P.sea()) end
	-- getting loose, by thumb or by stick
	local device = env.DEVICE or "keys"
	local Enum = require("@lune/roblox").Enum
	local L, R = P.finger(2), P.finger(1)
	local pad = { UserInputType = Enum.UserInputType.Gamepad1, KeyCode = Enum.KeyCode.Thumbstick1, Position = V.zero }
	local function haul(on)
		if device == "touch" then
			if on then P.down(L, 130, 250) P.run(0.05) P.move(L, 60, 330) else P.up(L) end
		elseif device == "pad" then
			pad.Position = if on then V.new(-0.7, -0.7, 0) else V.zero
			e:fire("UserInputService", "InputChanged", pad, false)
		else
			e:key("S", on)
		end
	end
	local function jab()
		if device == "touch" then
			local f = e.player.PlayerGui.Touch.shove
			want(f.BackgroundTransparency < 0.75 and f.TextLabel.Text == "SHOVE", "SHOVE is there to be pressed:", f.BackgroundTransparency)
			P.down(R, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2) P.run(0.1) P.up(R)
		elseif device == "pad" then
			local k = { UserInputType = Enum.UserInputType.Gamepad1, KeyCode = Enum.KeyCode.ButtonL2, Position = V.new(0, 0, 1) }
			e:fire("UserInputService", "InputBegan", k, false) P.run(0.1) k.Position = V.zero e:fire("UserInputService", "InputEnded", k, false)
		else
			P.tap("V")
		end
	end
	local function side(o, much) -- a look at it from beside
		local p = o.pos
		return CF.lookAt(p + V.new(0, 4.5, 0) - out:Cross(V.new(0, 1, 0)) * (much or 7) + out * 3, p + V.new(0, 2, 0) + out * 1)
	end
	P.run(1.5)
	want(Lodge.tucked(Herd.all[g.w.id].lodge), "it's in the wall, and not drawn")
	want(Herd.near > 100, "and nothing lets on: near", Herd.near)
	if part == "friend" then
		-- somebody else is stood in there on their own. You're out in the hall, with your back to it
		local Net = require("@lune/roblox") and e.cx and e:require(rs.Shared.Net, "client")
		local mate = e:join2("Friend")
		local tape
		e.toMate = function(name, _, what) if name == "Crew" and typeof(what) == "buffer" then tape = what e:say2(Net.Crew, what) end end
		e:say2(Net.Report, "ready")
		P.run(0.8)
		local other = People.all[mate]
		other.bornAt = -99
		local stood = CF.lookAt(spot + V.new(0, 2.95, 0), spot + V.new(0, 2.95, 0) + out)
		local function still() if not other.caught or true then mate.Character.HumanoidRootPart.CFrame = stood end end
		local hall = at(1.5, 11)
		P.put(hall.X, hall.Z) P.face(at(1.5, 40) + V.new(0, 5, 0))
		still()
		P.run(0.5)
		local got = till("hold", 60, function() still() if g.plan == "in" then other.hp = 100 well() end end)
		want(got and g.prey == other, "it goes for the one who's alone:", got and g.prey.player.Name)
		if not got then return end
		want(other.caught == g.w.id and not me.caught, "and has hold of them, not of you")
		P.run(0.5, still) row(true)
		me.slots, me.hand = { { name = "bat", wear = 1 } }, 1 People.sendBag(me)
		local p = at(-6, 5)
		P.put(p.X, p.Z)
		for k = 1, 4 do P.face(g.w.pos + V.new(0, 5, 0)) P.run(0.35, still) snap("your friend " .. k) end
		snap("from the side", CF.lookAt(spot + V.new(3, 5, 7), spot + V.new(0, 4.4, 0)))
		sounds("so far")
		local n_ = 0
		while g.plan == "hold" and n_ < 5 do n_ += 1 local d = (g.w.pos - spot) * FLAT local s = g.w.pos + V.new(0, 0, 3.6) P.put(s.X, s.Z) P.face(g.w.pos + V.new(0, 5, 0)) P.click(1, 0.35) P.run(0.6, still) P.say("   swing", n_, g.plan, string.format("hp %.0f", g.w.hp)) snap("swing") end
		want(g.plan ~= "hold", "hitting it makes it let go")
		want(not other.caught, "they're loose")
		P.run(2, function() still() row() end)
		P.say(string.format("your friend: hp %.0f", other.hp))
		sounds("after")
	elseif part == "still" or part == "pull" or part == "elbow" then
		if not till("peek", 40) then want(false, "it never looked out") return end
		P.run(0.5) snap("it's having a look (from beside)", side(Herd.all[g.w.id]))
		if not till("out", 6) then want(false, "it never came out") return end
		for _ = 1, 5 do P.run(0.3) row(true) snap(string.format("coming out, u %.2f", Herd.all[g.w.id].lodge.u), side(Herd.all[g.w.id], 8)) end
		local got = till("rear", 40)
		want(got, "it got up behind you")
		if not got then return end
		P.run(0.6) snap("up behind you", side(Herd.all[g.w.id], 9))
		want(till("hold", 4), "and it's got you")
		P.run(0.07)
		want(Caught.by == g.w.id, "you know it's got you:", tostring(Caught.by))
		for k = 1, 4 do P.run(if k == 1 then 0.1 else 0.22) snap("its hands") end
		sounds("so far")
		if part == "still" then
			local t = 0
			while me.alive and not me.down and t < 60 do P.run(0.5) t += 0.5 end
			P.say(string.format("stood there for %.1f s more: hp %.0f, down %s", t, me.hp, tostring(me.down)))
			P.run(0.4) snap("after")
			row(true)
			P.run(6)
			row(true)
		elseif part == "pull" then
			P.run(0.6)
			haul(true)
			local t = 0
			while g.plan == "hold" and t < 8 do P.run(1 / 30) t += 1 / 30
				if math.floor(t * 30) % 6 == 0 then
					local o = Herd.all[g.w.id]
					local b = o.lodge.body
					if env.LOUD then P.say(string.format("    you %.1f,%.1f it %.1f,%.1f told %.1f,%.1f body %.1f,%.1f v %.1f,%.1f oval %.1f,%.1f yaw %.2f %.2f mode %s", me.pos.X, me.pos.Z, g.w.pos.X, g.w.pos.Z, o.pos.X, o.pos.Z, b.at.X, b.at.Z, b.v.X, b.v.Z, o.vel.X, o.vel.Z, o.yaw, b.yaw, b.mode)) end
				end
				if math.floor(t * 30) % 12 == 0 then snap(string.format("pulling, %.2f", Caught.progress)) end end
			haul(false)
			P.say(string.format("loose after %.1f s of pulling, hp %.0f", t, me.hp))
			want(t < 3, "in no time")
			row(true)
			P.face(g.w.pos + V.new(0, 2, 0))
			for _ = 1, 6 do P.run(0.25) row(true) P.face(Herd.all[g.w.id].pos + V.new(0, 2, 0)) snap("there it goes") end
			want(till("in", 10), "back in a wall")
			want(Hollows.all[g.place.id] ~= nil and not g.place.open, "a whole one")
			P.run(3)
		elseif part == "elbow" then
			P.run(0.5)
			for k = 1, 4 do if g.plan == "hold" then jab() P.run(0.5) P.say("   elbow", k, g.plan, string.format("%.2f", g.pull)) end end
			want(g.plan ~= "hold", "elbows do it")
			P.run(0.5) row(true)
		end
		sounds("after")
	elseif part == "look" then
		if not till("creep", 60) then want(false, "it never came out") return end
		till("rear", 12, function() end)
		P.say("   turning round")
		Hands.light = true
		P.face(g.w.pos + V.new(0, 2, 0))
		for _ = 1, 8 do P.run(0.12) row(true) snap("you've seen it") P.face(Herd.all[g.w.id].pos + V.new(0, 2, 0)) end
		want(till("in", 12), "it went back in a wall")
		sounds("after")
	elseif part == "noise" then
		if not till("creep", 60) then want(false, "it never came out") return end
		P.run(0.7)
		P.say("   shutting a door")
		e.cx = "server"
		Noise.emit(me.pos, 80, 1, e.player, "door")
		P.run(0.2) row(true)
		want(g.plan == "bolt", "a slammed door sends it off:", g.plan)
		want(till("in", 12), "back in a wall")
	elseif part == "wall" then
		-- with your back to one
		local side_ = at(-19.2, 8)
		P.put(side_.X, side_.Z) P.face(at(0, 8) + V.new(0, 5, 0)) P.run(0.3)
		P.look(P.client("Body").yaw + 0.9, 0)
		P.run(90, function() row() end)
		want(me.hp >= 100 and not me.caught, "it can't get behind you: hp", me.hp)
	elseif part == "open" or part == "knock" or part == "kill" then
		me.slots, me.hand = { { name = "sledge", wear = 1 } }, 1
		if part == "knock" then me.slots[1].name = "machete" end
		People.sendBag(me)
		local p = wall.at.Position + out * 4.4
		P.put(p.X, p.Z) P.face(wall.at.Position + V.new(0, 4.4, 0))
		P.run(1)
		for k = 1, 8 do
			if g.plan ~= "in" then break end
			P.click(1, 0.45) P.run(1.1) P.say("   swing", k, "hits", wall.hits, "open", wall.open) row()
			snap("swing " .. k)
		end
		for _ = 1, 8 do P.run(0.16) row(true) snap("it's coming") end
		if part == "kill" then
			for _ = 1, 25 do
				if g.w.dead or not Brain.all[g.w.id] then break end
				well()
				P.face(Herd.all[g.w.id].pos + V.new(0, 2.4, 0))
				P.click(1, 0.4) P.run(0.6) row(true)
			end
			P.say("dead:", tostring(g.w.dead)) snap("done")
			P.run(3) snap("after")
			local n_ = 0
			Home.lying(function(x, item, count) if (x.CFrame.Position - me.pos).Magnitude < 16 then n_ += 1 P.say("   lying about:", item, count) end end)
		else
			P.run(8, function() row() end)
		end
		sounds("after")
	elseif part == "listen" then
		g.after = 1e9
		local p = wall.at.Position + out * 3.4
		P.put(p.X, p.Z) P.face(wall.at.Position + V.new(0, 5, 0))
		P.run(1)
		local c = P.client("Interact").choice
		P.say("offered", c and c.verb)
		e:key("E", true) P.run(9) sounds("nine seconds with an ear to it") snap("listening") e:key("Q", true) P.run(6) sounds("six more, holding your breath") e:key("Q", false) e:key("E", false) P.run(1)
	elseif part == "rob" then
		e.cx = "server"
		local page = Save.pages[e.player]
		page.chest = { tools = { { 0, "sledge", 0.9 } }, counts = { nails = 80, plank = 6, food = 4 } }
		P.put(at(0, 60).X, at(0, 60).Z)
		P.run(50, function() well() end) row(true)
		P.run(70, function() well() row() end)
		local h = require("@lune/serde").encode("json", page.chest)
		P.say("the chest now:", h, "taken:", require("@lune/serde").encode("json", page.taken or {}))
	elseif part == "rain" then
		clock(1815)
		P.run(0.3)
		P.run(100, function() row() end)
		want(g.plan == "in", "not while it's raining:", g.plan)
	end
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " wrong")
end
