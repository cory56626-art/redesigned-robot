-- small guns: one in each hand, and what each of the new ones does. PART=look|fire|load|swap|nail|flare|pipe|stock|block|friend|butt, GUN=, WITH=, TOUCH=1, PAD=1
return function(P)
	local e, V = P.e, P.V
	local env = require("@lune/process").env
	local rs = e.game:GetService("ReplicatedStorage")
	local Guns = e:require(rs.Shared.Guns, "client")
	local Body, Hands, Gun, Herd, Input, Guard = P.client("Body"), P.client("Hands"), P.client("Gun"), P.client("Herd"), P.client("Input"), P.client("Guard")
	local People, Director, Brain, Fires, Flares, Openings = P.server("People"), P.server("Director"), P.server("Brain"), P.server("Fires"), P.server("Flares"), P.server("Openings")
	local me = People.all[e.player]
	Director.calm = true
	local bad = 0
	local function want(ok, ...) if not ok then bad += 1 P.say("WRONG:", ...) end return ok end
	local touch = env.TOUCH ~= nil
	local thumb, other = P.finger(7), P.finger(8)
	local function at(name) local f = e.wrap(e.player.PlayerGui.Touch[name]) return f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2 end
	local onpad, K = env.PAD ~= nil, require("@lune/roblox").Enum
	local function trigger(key, secs)
		local function send(event, z) e:fire("UserInputService", event, { UserInputType = K.UserInputType.Gamepad1, KeyCode = K.KeyCode[key], Position = V.new(0, 0, z), Delta = V.zero }, false) end
		send("InputBegan", 1) P.run(secs) send("InputEnded", 0)
	end
	local PADDED = { V = "ButtonL2", R = "ButtonR3" }
	local function press(name, key, secs)
		if onpad and PADDED[key] then trigger(PADDED[key], secs) return end
		if touch then local x, y = at(name) P.down(thumb, x, y) P.run(secs) P.up(thumb) else P.tap(key, secs) end
	end
	local function fire(secs)
		if onpad then trigger("ButtonR2", secs or 0.08) elseif touch then press("use", nil, secs or 0.08) else e:button(1, true) P.run(secs or 0.06) e:button(1, false) end
	end
	local function button(secs) press("shove", "V", secs or 0.08) end
	local function tool(name, live, spent, wear, jam)
		local t = People.tool(name, wear or 1, nil)
		t.load, t.rev = Guns.load(live, spent or 0, jam or 0, 1), 0
		return t
	end
	-- what's in your slots, and which is out. counts: what's in your pockets
	local function carry(slots, hand, counts)
		me.slots, me.hand = slots, hand or 1
		for _, k in { "round38", "nails", "flare", "plank", "shell12", "round762" } do me.counts[k] = nil end
		for k, n in counts or {} do me.counts[k] = n end
		People.sendBag(me)
		P.run(1)
	end
	local function till(secs, f) local t = 0 while t < secs do if f() then return t end P.run(0.05) t += 0.05 end return nil end
	local Net = e:require(rs.Shared.Net, "client")
	local function asked(...) local was = e.cx e.cx = "client" Net.Act:FireServer(...) e.cx = was end
	-- two of them together, as if it had been done in your pack; and apart again
	local function couple(i, j) asked("pair", i or 1, j or 2, me.slots[i or 1].name, me.slots[j or 2].name) P.run(0.8) end
	local function apart(i) asked("split", i or 1) P.run(0.6) end
	local function clearAll() for _, w in table.clone(Brain.all) do Brain.remove(w) end end
	local function out(x) return Guns.read(x.load) end
	P.put(4, 300)
	P.face(V.new(4, Body.cf.Position.Y, 280))
	P.run(0.5)
	clearAll()
	local part, gun, with = env.PART or "fire", env.GUN or "gun38", env.WITH or "gun38"

	if part == "look" then
		local g = Guns.all[gun]
		local spent = 0
		carry({ tool(gun, if spent == 1 then 0 else g.holds, spent), tool(with, if Guns.all[with].works == "single" then 1 else Guns.all[with].holds) }, 1, { round38 = 24, nails = 40, flare = 6 })
		if env.LIGHT then Hands.light = true end
		P.run(0.4)
		P.shot("carried")
		if env.CLOSE then
			-- and with your finger in the guard
			for k = 1, 12 do Gun.right.squeeze = 0.1 P.run(0.05) end P.shot("pulled")
			Gun.raise() P.run(0.8) P.shot("sights")
			for k = 1, 12 do Gun.right.squeeze = 0.1 P.run(0.05) end P.shot("sights, pulled")
			return
		end
		if env.WHERE then
			-- where the trigger finger is, in the gun's own millimetres: along the barrel, up, and across
			for _, at in { "carried", "pulled" } do
				if at == "pulled" then for k = 1, 12 do Gun.right.squeeze = 0.1 P.run(0.05) end end
				local out = {}
				for j = 1, 3 do
					local b = Hands.bone("IndexR" .. j)
					for _, l in { 0, 0.5, 1 } do
						local p = Hands.frame:PointToObjectSpace(b.Position + b.UpVector * l * tonumber(env.LONG or "0.09"))
						table.insert(out, string.format("(%.0f,%.0f,%.0f)", -p.Z / 0.003667 - 17, p.Y / 0.003667, p.X / 0.003667))
					end
				end
				P.say(gun, at, table.concat(out, " "))
			end
			Gun.lower()
			return
		end
		if env.LOAD then
			Gun.see()
			for k = 1, 9 do P.run(tonumber(env.EVERY or "0.24")) P.shot("loading " .. k) end
			return
		end
		Gun.raise() P.run(0.6) P.shot("sights") Gun.lower() P.run(0.5)
		couple() P.shot("both")
		fire(0.05) for k = 1, 4 do P.shot("fired " .. k) P.run(0.05) end
		P.run(0.6)
		for _, x in { me.slots[1], me.slots[1].mate } do x.load = if Guns.all[x.name].works == "single" then Guns.load(0, 1, 0, 1) else Guns.load(1, 0, 0, 1) end
		People.sendBag(me) P.run(1.4)
		Gun.see() for k = 1, 9 do P.run(tonumber(env.EVERY or "0.5")) P.shot("loading both " .. k) end
		return
	end

	if part == "screen" then
		-- what the buttons say, and the marks for what's in them
		local tips = P.client("Hud")
		carry({ tool("gun38", 6), People.tool("hammer", 1, nil), tool("nailgun", 9) }, 1, { round38 = 14, nails = 30 }) P.run(0.6)
		P.shot("one, and another to go with it")
		couple(1, 3) P.shot("both")
		fire() P.run(0.4) fire() P.run(0.6) P.shot("some gone")
		carry({ tool("gun38", 6), People.tool("hammer", 1, nil), tool("gun38", 2, 3) }, 1, { round38 = 14, nails = 30 }) couple(1, 3) P.shot("two the same")
		P.tap("Two", 0.05) P.run(1) P.shot("put away")
		carry({ tool("gun38", 6), tool("nailgun", 9), tool("pipe38", 1), tool("flaregun", 1) }, 1, { round38 = 14, nails = 30 }) couple(1, 2) couple(3, 4)
		me.slots[2], me.slots[4] = People.tool("hammer", 1, nil), tool("rifle", 3) People.sendBag(me) P.run(0.5) P.shot("two pairs, and two more")
		carry({ tool("pipe38", 0, 1), People.tool("hammer", 1, nil) }, 1, { round38 = 0 }) P.run(0.6) P.shot("a pipe pistol by itself, and nothing for it")
		return
	end

	if part == "friend" then
		-- somebody else with one in each hand: what you see of it, and what they hit
		local Others = P.client("Others")
		local Net = e:require(rs.Shared.Net, "server")
		local tape
		local mate = e:join2("Friend")
		e.toMate = function(name, _, what) if name == "Crew" and typeof(what) == "buffer" and tape then table.insert(tape, { t = P.clock, what = what, root = e.player.Character.HumanoidRootPart.CFrame }) end end
		e:say2(Net.Report, "ready") P.run(0.6)
		local theirs = People.all[mate]
		theirs.bornAt, me.bornAt = P.clock + 999, P.clock + 999
		-- what yours looks like, to them
		carry({ tool("gun38", 6), tool("nailgun", 9) }, 1, { round38 = 24, nails = 40 })
		couple()
		want(me.model:GetAttribute("HeldLeft") == "nailgun", "they're told", me.model:GetAttribute("HeldLeft"))
		tape = {}
		local t0 = P.clock
		P.run(0.4) fire() P.run(0.8)
		local rec = tape tape = nil
		-- and then it's them doing it
		theirs.slots, theirs.hand = { tool("gun38", 6), tool("nailgun", 9) }, 1
		theirs.counts.round38 = 24
		People.sendBag(theirs)
		e:say2(Net.Act, "pair", 1, 2, "gun38", "nailgun") P.run(0.3)
		want(theirs.slots[1].mate ~= nil and theirs.model:GetAttribute("HeldLeft") == "nailgun", "a pair of them")
		local base = rec[1].root
		P.put(base.Position.X + 2.6, base.Position.Z - 5.4)
		local m
		local seen = {}
		local w = Brain.spawn("resident", "resident_logger", base.Position * V.new(1, 0, 1) + V.new(0, 12, -14), V.new(0, 0, 1), "still")
		P.run(0.3)
		local hp = w.hp
		local i, t1, shot, snap = 1, P.clock, 0, 0
		while P.clock - t1 < 1.2 do
			local t = P.clock - t1
			while rec[i] and rec[i].t - t0 <= t do e:say2(Net.Crew, rec[i].what) theirs.root.CFrame = rec[i].root i += 1 end
			P.face(base.Position + V.new(0, 1.2, -0.6))
			local way = (w.pos + V.new(0, 3.2, 0) - theirs.eye).Unit
			if shot == 0 and t > 0.4 then shot = 1 e:say2(Net.Act, "shoot", way, { { w.id, "chest", 1, 1 } }, {}, { w.pos }) end
			if shot == 1 and t > 0.52 then shot = 2 e:say2(Net.Act, "shoot", way, { { w.id, "chest", 1, 1 } }, {}, { w.pos }, true) end
			P.run(1 / 30)
			if t > 0.2 and snap < 1 or t > 0.42 and snap < 2 or t > 0.54 and snap < 3 or t > 1 and snap < 4 then snap += 1 P.shot("friend " .. snap, 100) end
		end
		m = Others.all[mate]
		want(m and m.tool and m.other and m.other.Transparency == 0 and m.tool.Transparency == 0, "both to be seen")
		if m and m.tool and m.other then P.say("one hand's from the other", (m.tool.Position - m.other.Position).Magnitude) want((m.tool.Position - m.other.Position).Magnitude > 0.5, "apart") end
		P.say("it took", hp - w.hp, "in them", out(theirs.slots[1]), out(theirs.slots[1].mate))
		want(out(theirs.slots[1]) == 5 and out(theirs.slots[1].mate) == 8, "one out of each")
		e:say2(Net.Act, "split", 1) P.run(0.4)
		want(theirs.slots[1].mate == nil and out(theirs.slots[2]) == 8 and m.other == nil, "put away again", m.other)
		clearAll()
		P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
		return
	end

	if part == "stocklook" then
		for _, name in { "rifle", "gun12" } do
			carry({ tool(name, 3) }, 1)
			local w = Brain.spawn("resident", "resident_logger", Body.feet + V.new(0, 0, -3.9), V.new(0, 0, 1), "wander")
			P.run(0.25)
			button(0.05)
			for k = 1, 8 do P.shot(name .. " " .. k) P.run(0.03) end
			Brain.remove(w)
		end
		return
	end

	if part == "fire" then
		-- one press: the right, and then the left, and nothing gone astray
		local a, b = tool(gun, Guns.all[gun].holds), tool(with, Guns.all[with].holds)
		carry({ a, b }, 1, { round38 = 24, nails = 40, flare = 6 })
		want(Gun.partnered(P.client("Interact").bag) and not Gun.two, "there's one to go with it")
		if touch then want(P.client("Touch").shoveLabel == "BLOCK", "the button's for blocking", P.client("Touch").shoveLabel) end
		button() P.run(0.5)
		want(not Gun.two and me.slots[2] == b, "and that's all it's for: nothing's paired on the fly")
		couple()
		want(till(1, function() return Gun.two and me.model:GetAttribute("HeldLeft") == with end), "didn't come out", Gun.two, me.model:GetAttribute("HeldLeft"))
		P.run(0.5)
		want(me.slots[1] == a and a.mate == b and me.slots[2] == nil, "the two of them in the one place")
		button() P.run(0.3) want(Gun.two and Hands.shoving == 0, "and that button does nothing to them", Gun.two)
		local la, lb = out(a), out(b)
		for k = 1, 3 do
			local wasA, wasB = Gun.right.live, Gun.left.live
			local ta, tb, t = nil, nil, 0
			if touch then local x, y = at("use") P.down(thumb, x, y) else e:button(1, true) end
			while t < 1 do
				P.run(1 / 60) t += 1 / 60
				if t > 0.1 then if touch then P.up(thumb) else e:button(1, false) end end
				if not ta and Gun.right.live < wasA then ta = t end
				if not tb and Gun.left.live < wasB then tb = t end
			end
			P.say(string.format("press %d: right at %.2f, left at %.2f", k, ta or -1, tb or -1))
			if wasA > 0 and wasB > 0 then
				want(ta and tb and tb > ta and tb - ta < 0.2 and ta < 0.25, "right and then left", ta, tb)
			end
			P.run(0.3)
			want(out(a) == Gun.right.live and out(b) == Gun.left.live, "both sides agree", out(a), Gun.right.live, out(b), Gun.left.live)
			if wasB <= 1 then break end
		end
		-- a dry one, and nothing to put in it: you hear that once, and the other goes all the same
		local g, h = Guns.all[gun], Guns.all[with]
		local heard, Ear = 0, P.client("Ear")
		local play = Ear.play
		Ear.play = function(name, ...) if name == "GunClick" then heard += 1 end return play(name, ...) end
		a.load, b.load = Guns.load(0, 0, 0, 1), Guns.load(math.min(2, h.holds), 0, 0, 1)
		me.counts = { round38 = 0 } People.sendBag(me) P.run(1.5)
		fire() P.run(0.7)
		want(out(b) == math.min(2, h.holds) - 1 and heard == 1, "a click from the right one, and the left one goes", out(a), out(b), heard)
		if h.holds > 1 then fire() P.run(0.5) want(out(b) == 0 and heard == 1, "and it doesn't click every time", out(b), heard) end
		Ear.play = play
		-- a dry one, or a stuck one, with some to put in it: your hands see to that by themselves, whichever it is, and then
		-- there's the two of them again
		for _, x in { { a, b, "right" }, { b, a, "left" } } do
			local dry, full = x[1], x[2]
			local gd, gf = Guns.all[dry.name], Guns.all[full.name]
			for _, stuck in { false, true } do
				if stuck and gd.works ~= "wheel" and gd.works ~= "strip" or gf.holds < 2 then continue end
				me.counts = { round38 = 24, nails = 40, flare = 6 }
				dry.load, full.load = if stuck then Guns.load(2, 0, 2, 0) else Guns.load(0, 0, 0, 1), Guns.load(gf.holds, 0, 0, 1)
				People.sendBag(me) P.run(0.2)
				fire() P.run(0.3)
				want(out(full) == gf.holds - 1, "the " .. x[3] .. " one won't, and the other does", out(dry), out(full), stuck)
				local took = till(2, function() return Gun.busy ~= "" end)
				want(took, "the " .. x[3] .. " one's seen to by itself", stuck)
				till(20, function() return Gun.busy == "" end) P.run(0.3)
				want(out(dry) == gd.holds and select(3, Guns.read(dry.load)) == 0 and out(full) == gf.holds, "and then they're both full", out(dry), out(full))
				-- and pressed before they've done: it's left, and what there is goes off
				dry.load, full.load = Guns.load(0, 0, 0, 1), Guns.load(gf.holds, 0, 0, 1)
				People.sendBag(me) P.run(0.2)
				Gun.see() P.run(0.4) want(Gun.busy == "load", "seeing to it")
				want(Gun.word() == "FIRE", "it still says fire", Gun.word())
				local was = out(full) fire()
				local quick = till(3, function() return out(full) < was end)
				P.say("  the", x[3], "one dry, and pressed while it's being seen to: off in", quick)
				want(quick and quick < 1.6, "and it goes off", quick)
				till(20, function() return Gun.busy == "" and Gun.right.live == Guns.all[a.name].holds end)
			end
		end
		-- as they come out of your pocket: the first press is both of them
		me.slots[3] = People.tool("hammer", 1, nil)
		a.load, b.load = Guns.load(g.holds, 0, 0, 1), Guns.load(h.holds, 0, 0, 1) People.sendBag(me) P.run(0.5)
		P.tap("Three", 0.05) P.run(0.8) P.tap("One", 0.05)
		till(2, function() return Gun.two and Hands.up > 0.62 end)
		fire() P.run(0.9)
		want(out(a) == g.holds - 1 and out(b) == h.holds - 1, "pressed as they came up", out(a), out(b))
		me.slots[3], me.counts = nil, {}
		-- neither
		a.load, b.load = Guns.load(0, 0, 0, 1), Guns.load(0, 0, 0, 1)
		People.sendBag(me) P.run(1.5)
		fire() P.run(0.5)
		want(Gun.word() == "EMPTY" and Gun.right.known, "nothing in either, and nothing on you", Gun.word())
		-- hold it down for a while, as fast as it'll go
		a.load, b.load = Guns.load(Guns.all[gun].holds, 0, 0, 1), Guns.load(Guns.all[with].holds, 0, 0, 1)
		People.sendBag(me) P.run(1.5)
		local n, t0 = 0, e.now
		while (Gun.right.live > 0 or Gun.left.live > 0) and n < 60 do fire(0.05) P.run(0.05) n += 1 if Gun.right.jam > 0 or Gun.left.jam > 0 then break end end
		P.say(string.format("as fast as it goes: %d presses, %.1f s; jams %d %d", n, e.now - t0, Gun.right.jam, Gun.left.jam))
		P.run(0.6)
		want(out(a) == Gun.right.live and out(b) == Gun.left.live, "and still agree")
	elseif part == "load" then
		-- one press for the two of them, and every round accounted for
		local ga, gb = Guns.all[gun], Guns.all[with]
		local function other() return me.slots[1].mate end
		local function total() local n = {} for k, x in me.counts do n[k] = x end n[ga.ammo] = (n[ga.ammo] or 0) + (out(me.slots[1])) n[gb.ammo] = (n[gb.ammo] or 0) + (out(other())) return n[ga.ammo] .. "/" .. n[gb.ammo] end
		carry({ tool(gun, 0, if ga.works == "strip" then 0 else ga.holds) }, 1, { round38 = 30, nails = 60, flare = 9 })
		me.slots[1].load = Guns.load(0, if ga.works == "strip" then 0 else ga.holds, 0, 1) People.sendBag(me) P.run(1)
		Gun.see()
		local one = till(20, function() return Gun.busy == "" end)
		want(Gun.live == ga.holds, "one of them, full", Gun.live)
		carry({ tool(gun, 0, if ga.works == "strip" then 0 else ga.holds), tool(with, 0, if gb.works == "strip" then 0 else gb.holds) }, 1, { round38 = 30, nails = 60, flare = 9 })
		local function settled() P.run(0.6) till(30, function() return Gun.busy == "" end) P.run(0.5) till(30, function() return Gun.busy == "" end) P.run(0.3) end
		couple()
		want(Gun.two, "both out")
		settled()
		carry({ tool(gun, 0, if ga.works == "strip" then 0 else ga.holds), tool(with, 0, if gb.works == "strip" then 0 else gb.holds) }, 1, {}) couple()
		for k, n in { round38 = 30, nails = 60, flare = 9 } do me.counts[k] = n end People.sendBag(me) P.run(0.2)
		local before = total()
		P.say("needs", Gun.need(), "busy", Gun.busy)
		if touch and P.has("LOAD") then P.press("LOAD") elseif not touch then P.tap("R", 0.05) else Gun.see() end
		P.run(0.1)
		want(Gun.busy == "load", "one press", Gun.busy)
		local both = till(30, function() return Gun.busy == "" end)
		P.run(0.4)
		P.say(string.format("one %.1f s, both %.1f s", one or -1, both or -1), before, total())
		want(out(me.slots[1]) == ga.holds and out(other()) == gb.holds, "both full", out(me.slots[1]), out(other()))
		want(before == total(), "none lost", before, total())
		want(both and one and both < 2.6 * math.max(one, 3.4) + 1, "about twice as long")
		-- and stopped halfway: they go off with what there is, and then your hands go back to it
		settled()
		me.slots[1].load, other().load = Guns.load(0, 0, 0, 1), Guns.load(0, 0, 0, 1) People.sendBag(me) P.run(1.4)
		before = total()
		Gun.see()
		till(6, function() return Gun.right.live > 0 end) local from = Gun.right.live
		fire() local quick = till(2.5, function() return Gun.right.live < from end)
		P.say("told to go off with what's in them, and it took", quick, "in them", Gun.right.live, Gun.left.live)
		want(quick and quick < 1.3, "goes off when it's told", quick)
		settled()
		want(Gun.right.live == ga.holds and Gun.left.live == gb.holds, "and then they're filled", Gun.right.live, Gun.left.live)
		local a0, b0 = string.match(before, "(%d+)/(%d+)") local a1, b1 = string.match(total(), "(%d+)/(%d+)")
		want(a0 - a1 == (if ga.ammo == gb.ammo and b0 ~= b1 then a0 - a1 else 1) and a0 - a1 <= 2, "one gone, and none lost", before, total())
		-- one stuck and one dry: the one press sees to it all
		if ga.works ~= "single" then
			settled()
			for k, n in { round38 = 30, nails = 60, flare = 9 } do me.counts[k] = n end
			me.slots[1].load, other().load = Guns.load(2, 0, 3, 0), Guns.load(0, 0, 0, 1) People.sendBag(me) P.run(1.4)
			want(Gun.need() == "jam" or Gun.busy == "load", "stuck", Gun.need(), Gun.busy)
			Gun.see()
			settled()
			want(out(me.slots[1]) == ga.holds and select(3, Guns.read(me.slots[1].load)) == 0 and out(other()) == gb.holds, "cleared, and filled, the both of them", me.slots[1].load, other().load)
		end
		-- and by themselves, when they're both dry and your hands have nothing to do
		settled()
		for k, n in { round38 = 30, nails = 60, flare = 9 } do me.counts[k] = n end
		me.slots[1].load, other().load = Guns.load(1, 0, 0, 1), Guns.load(1, 0, 0, 1) People.sendBag(me) P.run(1.4)
		P.say("in them", Gun.right.live, Gun.left.live, Gun.busy) fire() P.run(0.4) P.say("in them", Gun.right.live, Gun.left.live, Gun.busy, Gun.need())
		want(till(3, function() return Gun.busy == "load" end), "sees to itself")
		till(30, function() return Gun.busy == "" end) P.run(0.3)
		want(out(me.slots[1]) == ga.holds and out(other()) == gb.holds, "all of it")
	elseif part == "swap" then
		-- bringing them out, putting them away, changing them over, dropping one, dying with them
		local a, b, h = tool("gun38", 4), tool("nailgun", 7), People.tool("hammer", 1, nil)
		carry({ a, b, h }, 1, { round38 = 5, nails = 9 })
		couple()
		want(Gun.two and a.mate == b and me.slots[2] == nil and me.hand == 1, "paired, and one place")
		want(not Body.light, "no torch")
		apart()
		want(not Gun.two and a.mate == nil and me.slots[2] == b and Gun.g.name == "gun38" and me.model:GetAttribute("HeldLeft") == nil, "one again", Gun.two)
		couple(2, 1) want(Gun.two and me.slots[2] == b and b.mate == a and me.slots[1] == nil and me.hand == 2 and Gun.right.g.name == "nailgun", "and the other way round, and it's in your hand still", me.hand)
		apart(2) want(me.slots[1] == a and me.slots[2] == b and me.hand == 2, "one again")
		P.tap("One", 0.05) P.run(0.5) couple()
		P.tap("Three", 0.05) P.run(0.8)
		want(Hands.item.name == "hammer" and not Gun.two and a.mate == b, "put away for a hammer", Hands.item.name, Gun.two)
		P.tap("One", 0.05) P.run(0.9)
		want(Gun.two and Gun.right.g.name == "gun38" and Gun.left.g.name == "nailgun" and Gun.right.live == 4 and Gun.left.live == 7, "both come back", Gun.two, Gun.right.live, Gun.left.live)
		fire() P.run(0.3)
		want(out(b) == 6 and out(a) == 3, "each goes on being itself", out(b), out(a))
		P.tap("F", 0.05) P.run(0.3) want(not Body.light, "nothing to hold the torch with")
		till(20, function() return Gun.busy == "" end)
		-- nowhere to put the other one
		me.slots[2], me.slots[4] = People.tool("axe", 1, nil), People.tool("crowbar", 1, nil) People.sendBag(me) P.run(0.3)
		apart() want(Gun.two and a.mate == b, "no room to split them, so they aren't, and nothing's lost")
		me.slots[2], me.slots[4] = nil, nil People.sendBag(me) P.run(0.3)
		-- in the chest and out again
		local Home = P.server("Home")
		-- both on the floor, each with what was in it
		local la, lb = out(a), out(b)
		P.tap("G", 0.05) P.run(0.8)
		want(me.slots[1] == nil and not Gun.two, "dropped")
		local lying = {}
		for _, x in e.game:GetService("CollectionService"):GetTagged("Use") do local it = x:GetAttribute("Item") if (it == "gun38" or it == "nailgun") and (x.Position - me.pos).Magnitude < 12 then table.insert(lying, it .. Guns.read(x:GetAttribute("Load"))) end end
		table.sort(lying)
		want(table.concat(lying, " ") == "gun38" .. la .. " nailgun" .. lb, "both of them lying there, with what was in them", table.concat(lying, " "), la, lb)
		-- and a big one doesn't go with anything
		local bag = P.client("Interact")
		carry({ tool("rifle", 3), tool("gun38", 6) }, 1) want(not Gun.partnered(bag.bag), "a rifle's enough for two hands")
		carry({ tool("gun38", 3), tool("rifle", 6) }, 1) want(not Gun.partnered(bag.bag), "and nothing small to go with it")
		carry({ tool("gun38", 3), People.tool("worn_gun12", 1, nil) }, 1) want(not Gun.partnered(bag.bag), "nor anything broken")
		-- the server's told something that isn't so
		couple() want(me.slots[1].mate == nil and me.slots[2] ~= nil, "and it won't be told")
		carry({ tool("gun38", 3), tool("gun38", 6), tool("nailgun", 6) }, 1) couple() couple(1, 3) want(me.slots[1].mate.name == "gun38" and me.slots[3] ~= nil, "nor made to hold three")
		asked("pair", 1, 1, "gun38", "gun38") asked("pair", "x", {}) asked("split", 0 / 0) asked("pair", 3, 1, "nailgun", "rifle") P.run(0.3)
		want(me.slots[1].mate and me.slots[3].name == "nailgun", "nor anything else")
		-- one of them in bits, and there's still the other
		local p, q = tool("pipe38", 1), tool("gun38", 6) p.wear, p.seed = 0.03, 5
		carry({ p, q }, 1, { round38 = 5 }) couple() want(Gun.two, "a pair")
		for _ = 1, 6 do if me.slots[1] == p then p.load = Guns.load(1, 0, 0, 1) People.sendBag(me) P.run(0.8) fire() P.run(0.6) end end
		want(me.slots[1] == q and q.mate == nil and Gun.g and Gun.g.name == "gun38" and not Gun.two, "the pipe pistol's in bits, and there's a revolver in your hand", me.slots[1] and me.slots[1].name, Gun.g and Gun.g.name)
		p, q = tool("gun38", 6), tool("pipe38", 1) q.wear, q.seed = 0.03, 5
		carry({ p, q }, 1, { round38 = 5 }) couple()
		for _ = 1, 6 do if p.mate then q.load, p.load = Guns.load(1, 0, 0, 1), Guns.load(6, 0, 0, 1) People.sendBag(me) P.run(0.8) fire() P.run(0.6) end end
		want(me.slots[1] == p and p.mate == nil and not Gun.two, "or the left one is", me.slots[1] and me.slots[1].name)
		-- lost with everything else
		carry({ tool("gun38", 4), tool("pipe38", 1) }, 1, { round38 = 5 }) couple() want(Gun.two, "a pair")
		People.hurt(me, 500, me.pos, "claw") P.run(1.5)
		want(not Gun.two or not Body.alive, "nothing in your hands when you're dead")
		P.say("alive", me.alive, "down", me.down, "slots", me.slots[1] and me.slots[1].name, me.slots[2] and me.slots[2].name)
	elseif part == "nail" then
		-- a board up, two presses
		local Interact, Doors, Hud = P.client("Interact"), P.client("Doors"), P.client("Hud")
		for _, name in { "hint", "note" } do local was = Hud[name] Hud[name] = function(line, ...) P.say("   " .. name .. ":", line) return was(line, ...) end end
		for i, x in { { 9, 0, 105, V.new(12.5, 0, 11.4) }, { 1, 1, 106, V.new(-16.4, 0, 2) }, { 0, 6, 107, V.new(16.6, 0, 6) } } do
			-- in it, on you, which window
			local w, s = Doors.by[x[3]], Openings.by[x[3]]
			carry({ tool("nailgun", x[1]) }, 1, { nails = x[2], plank = 2 })
			P.put(x[4].X, x[4].Z) P.face(w.at.Position + V.new(0, 5, 0)) P.run(0.6)
			local c = Interact.choice
			want(c and string.sub(c.verb, 1, 5) == "BOARD", "it's something to board with", c and c.verb, Interact.lack)
			P.tap("E") P.run(0.6)
			want(Interact.boarding ~= nil, "a plank held up")
			P.shot("held up", 100)
			local t0, n = P.clock, 0
			while Interact.boarding and P.clock - t0 < 8 do
				local b, bd = Interact.boarding, nil
				for _, y in w.boards do if y.slot == b.slot then bd = y end end
				if bd then P.face(Doors.nailAt(bd, b.which)) end
				if touch then press("use", nil, 0.07) else e:button(1, true) P.run(0.07) e:button(1, false) end
				n += 1
				for _ = 1, 3 do P.shot("nail " .. n, 100) P.run(0.06) end
				P.run(0.4)
			end
			local b for _, y in s.boards do b = y end
			P.say(string.format("%d presses, %.1f s; nails in the board %s, in the gun %d, on you %d", n, P.clock - t0, tostring(b and b.nails), out(me.slots[1]), me.counts.nails or 0))
			want(b and b.nails == 2 and n == 2, "two presses and it's up", n)
			want(out(me.slots[1]) + (me.counts.nails or 0) == x[1] + x[2] - 2, "two nails")
			want(Gun.right.live == out(me.slots[1]), "and you know what's left", Gun.right.live)
		end
		-- in the leg
		clearAll() carry({ tool("nailgun", 9) }, 1, {}) P.put(4, 300) P.face(V.new(4, Body.cf.Position.Y, 280)) P.run(0.4)
		local w = Brain.spawn("resident", "resident_logger", Body.feet + V.new(0, 0, -14), V.new(0, 0, 1), "wander")
		P.run(0.2)
		for k = 1, 4 do P.face(w.pos + V.new(0.3, 1.2, 0)) P.run(0.05) fire() P.run(0.35) P.say("leg", k, "hp", w.hp, "limp", w.limp) end
		want((w.limp or 0) > 0.2, "it slows them", w.limp)
	elseif part == "flare" then
		-- somebody hit with one burns; the light lies where they were; and there's one to look at where it lands if it hits nobody
		carry({ tool("flaregun", 1) }, 1, { flare = 3 })
		local w = Brain.spawn("resident", "resident_logger", Body.feet + V.new(0, 0, -16), V.new(0, 0, 1), "wander") w.prey = nil
		P.run(0.2)
		P.face(w.pos + V.new(0, 3.4, 0)) P.run(0.1)
		local hp = w.hp
		fire() P.run(0.3)
		want(Fires.burning[w.id] ~= nil, "it's alight") P.run(4.5)
		P.say("hurt it", hp, "to", w.hp, w.dead and "dead" or "")
		local n = 0 for _, f in Flares.all do n += 1 P.say("lies at", f.light.at, "for another", f.left, (f.light.at - me.pos).Magnitude) end
		want(n == 1, "one lying there", n)
		clearAll() for id in Flares.all do Flares.all[id] = nil end
		-- by yourself, off across the road
		Gun.see() till(6, function() return Gun.busy == "" end) P.run(0.3)
		want(out(me.slots[1]) == 1 and me.counts.flare == 2, "another one in", out(me.slots[1]), me.counts.flare)
		P.face(Body.cf.Position + V.new(0, 0.1, -1) * 60) P.run(0.1)
		fire() P.run(3)
		for _, f in Flares.all do local d = (f.light.at - me.pos).Magnitude P.say("nobody there: it went", d) want(d > 20, "a good long way", d) end
		-- something that wanders on to it catches
		for _, f in Flares.all do
			local at_ = f.light.at
			f.hot = 3
			local x = Brain.spawn("resident", "resident_logger", at_, V.new(0, 0, 1), "wander")
			P.run(0.7) want(Fires.burning[x.id] ~= nil, "trod on it, and it's alight") break
		end
		clearAll() for id in Flares.all do Flares.all[id] = nil end
		-- and one at your own feet
		carry({ tool("flaregun", 1) }, 1, { flare = 3 })
		me.hp = 100
		P.face(Body.feet + V.new(0, 0, -0.5)) P.run(0.2) fire()
		for _ = 1, 5 do P.run(0.5) for _, f in Flares.all do P.say("away", (f.light.at - me.pos).Magnitude, "hp", me.hp) end end
		P.say("at your own feet: ", me.hp) want(me.hp < 90 and me.hp > 45, "that hurts", me.hp)
		-- rain takes some of it off them; and one that's up to its chest in the sea won't light at all
		local Noise = P.server("Noise")
		local function lit(rain, soaked)
			clearAll() for id in Flares.all do Flares.all[id] = nil end
			carry({ tool("flaregun", 1) }, 1, { flare = 3 })
			local x = Brain.spawn("resident", "resident_logger", Body.feet + V.new(0, 0, -12), V.new(0, 0, 1), "wander") x.prey = nil
			P.run(0.2) P.face(x.pos + V.new(0, 3.4, 0)) P.run(0.1)
			local was = Noise.drops
			Noise.drops = rain
			local light = Fires.light
			Fires.light = function(w, by, secs) Noise.drops = rain if soaked then w.wet = 3 end return light(w, by, secs) end
			fire() P.run(0.15)
			Fires.light, Noise.drops = light, was
			return Fires.burning[x.id] and Fires.burning[x.id].left or 0
		end
		local dry, rained, sea = lit(0), lit(1), lit(0, true)
		P.say("alight for", dry, "in the rain", rained, "soaked", sea)
		want(dry > 0 and rained > 0 and rained < dry * 0.75 and sea == 0, "rain matters", dry, rained, sea)
	elseif part == "pipe" then
		-- how long one lasts, and what's left
		local lasted = {}
		for k = 1, 4 do
			local t = tool("pipe38", 1) t.seed = k * 31
			carry({ t }, 1, { round38 = 60 })
			local n, duds = 0, 0
			while me.slots[1] == t and n < 40 do
				local rev = t.rev
				t.load = Guns.load(1, 0, 0, 0) People.sendBag(me) P.run(0.9)
				fire(0.05) P.run(0.5) n += 1
				if me.slots[1] == t and t.wear == Gun.right.wear and Guns.read(t.load) == 0 then local _, s = Guns.read(t.load) end
			end
			table.insert(lasted, n)
			want(me.slots[1] == nil and Gun.g == nil and Hands.item.name ~= "pipe38", "and then it's in bits", me.slots[1] and me.slots[1].wear, Hands.item.name)
		end
		P.say("pulls it took:", table.concat(lasted, " "))
	elseif part == "block" then
		-- there's nothing to push them off with; there's something to hold up, with the one of them
		local function meet(gap)
			clearAll() me.hp, Body.effort = 100, 0 P.put(4, 300) P.face(V.new(4, Body.cf.Position.Y, 280))
			local w = Brain.spawn("resident", "resident_logger", Body.feet + V.new(0, 0, -gap), V.new(0, 0, 1), "wander") w.prey, w.sure, w.seen = e.player, 1, 0 return w
		end
		carry({ tool("gun38", 3) }, 1)
		if touch then P.run(0.2) want(P.client("Touch").shoveLabel == "BLOCK", "says what it does", P.client("Touch").shoveLabel) end
		local w = meet(3.5) P.run(0.1)
		local was = w.pos
		button(0.05) P.run(0.3)
		want(Hands.shoving == 0 and Gun.g ~= nil, "no shove in it")
		P.say("it moved", (w.pos - was).Magnitude)
		w = meet(7)
		if touch then local x, y = at("shove") P.down(thumb, x, y) else e:key("V", true) end
		P.run(0.5) want(Guard.up and Hands.guard > 0.9, "but it'll block", Guard.up)
		if touch then P.up(thumb) else e:key("V", false) end
		P.run(0.4) want(not Guard.up, "and down again")
		-- a pair of them won't
		carry({ tool("gun38", 3), tool("gun38", 3) }, 1) couple() w = meet(7)
		if touch then local x, y = at("shove") P.down(thumb, x, y) else e:key("V", true) end
		P.run(0.6) want(not Guard.up and me.guard ~= true and Gun.two, "nothing free to block with", Guard.up, Gun.two)
		if touch then P.up(thumb) else e:key("V", false) end
		P.run(0.3) want(Gun.two, "and they're still a pair")
		-- the server says the same to somebody who asks it straight
		asked("guard", true) P.run(0.1)
		want(not (me.guarding or me.guard), "whoever's asking", me.guarding, me.guard)
	end
	if part == "pack" then
		-- put together and taken apart where you'd look for it: tapped, and dragged
		local function find(name) for _, d in e.wrap(e.player.PlayerGui.Hud.Page):FindFirstChild("Pack"):GetDescendants() do if d.Name == name then return d end end end
		local function middle(o) return o.AbsolutePosition.X + o.AbsoluteSize.X / 2, o.AbsolutePosition.Y + o.AbsoluteSize.Y / 2 end
		local function on(o, event, io) local was = e.cx e.cx = "client" e.signal(e.unwrap(o), event):Fire(io) e.cx = was end
		local function poke(name) on(find(name), "Activated") P.run(0.25) end
		local function drag(from, to)
			local o = find(from)
			local a, b = middle(o) local x, y = middle(find(to))
			local io = { UserInputType = K.UserInputType.Touch, KeyCode = 0, Position = V.new(a, b, 0), Delta = V.zero }
			on(o, "InputBegan", io)
			for k = 1, 6 do io.Position = V.new(a + (x - a) * k / 6, b + (y - b) * k / 6, 0) e:fire("UserInputService", "InputChanged", io, false) P.run(0.03) if k == 4 then P.shot("dragging " .. from, 130) end end
			e:fire("UserInputService", "InputEnded", io, false) on(o, "Activated") P.run(0.4)
		end
		carry({ tool("gun38", 6), People.tool("hammer", 1, nil), tool("nailgun", 9), tool("gun38", 2) }, 1, { round38 = 14, nails = 30 })
		P.client("Watch").press() P.run(0.6) on(P.has("PACK") or P.has("I   PACK"), "Activated") P.run(0.6)
		poke("Tool1") P.shot("asked about a revolver")
		want(P.has("PAIR WITH NAIL GUN  ·  3") and P.has("PAIR WITH REVOLVER  ·  4"), "either of them")
		P.press("PAIR WITH NAIL GUN  ·  3") P.run(0.6) P.shot("paired")
		want(me.slots[1].mate and me.slots[1].mate.name == "nailgun" and me.slots[3] == nil, "paired")
		poke("Tool1") P.shot("asked about the pair")
		want(P.has("SPLIT THE PAIR") and not P.has("INSPECT"), "and it can be split")
		P.press("SPLIT THE PAIR") P.run(0.6)
		want(me.slots[1].mate == nil and me.slots[3] and me.slots[3].name == "nailgun", "split")
		drag("Tool4", "Tool3") P.shot("dragged on to it")
		want(me.slots[3].mate and me.slots[3].mate.name == "gun38" and me.slots[4] == nil, "dragged together")
		drag("Tool3", "Tool4") want(me.slots[4] and me.slots[4].mate and me.slots[3] == nil, "and moved, together")
		me.slots[3] = People.tool("axe", 1, nil) People.sendBag(me) P.run(0.4)
		poke("Tool4") P.shot("no room")
		want(P.has("SPLIT  ·  NEEDS A FREE SLOT"), "nowhere for the other one")
		P.press("SPLIT  ·  NEEDS A FREE SLOT") P.run(0.4) want(me.slots[4].mate, "so it stays")
	end
	if part == "butt" then
		-- the stock against two hands with nothing in them but a crowbar, on every one of them, sixty times each
		local shove = 0
		local function many(kind, look, what, n)
			local far, down, hurt, dead = 0, 0, 0, 0
			for _ = 1, n do
				clearAll()
				local at = me.pos + V.new(0, 0, -5)
				local w = Brain.spawn(kind, look, V.new(at.X, me.pos.Y, at.Z), V.new(0, 0, 1), "hunt")
				w.prey, w.mood, w.think = e.player, "hunt", 99
				local hp, z = w.hp, w.pos.Z
				me.lastShove = -1e9
				asked("shove", { w.id }, V.new(0, 0, -1), 1)
				e:frame(1 / 30) e:frame(1 / 30)
				hurt += hp - w.hp
				if w.state == "down" then down += 1 end
				if w.dead then dead += 1 end
				for _ = 1, 12 do e:frame(1 / 30) end
				far += z - w.pos.Z
			end
			return far / n, down / n, hurt / n, dead
		end
		local N = tonumber(env.N or "40")
		for _, x in { { "fresh", "fresh_denim" }, { "resident", "resident_logger" }, { "crusted", "crusted_miller" }, { "dowser", "dowser_usher" }, { "searcher", "searcher_jacket" }, { "doorman", "doorman" } } do
			if env.KIND and env.KIND ~= x[1] then continue end
			local line = {}
			local was
			for _, tool_ in (if env.TOOLS then string.split(env.TOOLS, ",") else { "crowbar", "gun12", "rifle", "hedger", "gun38" }) do
				carry({ People.tool(tool_, 1, nil) }, 1)
				local ok, far, down, hurt, dead = pcall(many, x[1], x[2], tool_, N)
				if not ok then table.insert(line, tool_ .. " " .. tostring(far)) break end
				table.insert(line, string.format("%s %.1f back, %d%% down, %.0f off it%s", tool_, far, down * 100, hurt, if dead > 0 then ", " .. dead .. " dead" else ""))
				if tool_ == "crowbar" then was = { far, down }
				elseif tool_ == "gun38" then want(math.abs(far) < was[1] * 0.3 + 1 and hurt == 0 and down == 0, x[1], "there's nothing of it to push with", far, down, hurt)
				else want(far > was[1] and hurt > 5, x[1], tool_, "further, and it hurts", far, was[1], hurt) end
			end
			P.say(x[1] .. ": " .. table.concat(line, " | "))
		end
	end
	clearAll()
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
