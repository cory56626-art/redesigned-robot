-- a flare: struck, carried, thrown, and what comes to it. PART: hold | lure | chase | water | friend | heap
return function(P)
	local e, V, CF, Land = P.e, P.V, P.CF, P.Land
	local env = require("@lune/process").env
	local part = env.PART or "hold"
	local Body, Hands, Herd, Flares, Others = P.client("Body"), P.client("Hands"), P.client("Herd"), P.client("Flares"), P.client("Others")
	local Served, Brain, People, Director, Strand = P.server("Flares"), P.server("Brain"), P.server("People"), P.server("Director"), P.server("Strand")
	local Net = e:require(e.game:GetService("ReplicatedStorage").Shared.Net, "server")
	local FLAT = V.new(1, 0, 1)
	Director.calm = true
	local me = People.all[e.player]
	local function hour(t) e.workspace:SetAttribute("Began", e.now + 1000 - t) Director.began = e.now + 1000 - t end
	local function bag(tool, n)
		me.slots, me.hand = if tool then { { name = tool, wear = 1 } } else {}, 1
		me.counts.flare = n
		People.sendBag(me)
		P.run(0.8)
	end
	local function strike() P.tap("F", 0.45) P.run(0.5) end
	local function burning() for _, f in Served.all do return f end end
	local function around(note, at, r, up, yaw)
		local d = V.new(math.sin(yaw or 0.6), 0, math.cos(yaw or 0.6))
		P.shots:take(CF.lookAt(at + d * r + V.new(0, up, 0), at + V.new(0, 1.6, 0)), 60, note, 70, P.sea())
	end
	if env.HOUR then hour(tonumber(env.HOUR)) end
	if part == "hold" then
		P.put(450, 262) P.run(2)
		bag(env.HAND, 3)
		Body.yaw, Body.pitch = -1.57, 0
		P.run(0.5)
		e:key("F", true)
		for i = 1, 14 do P.run(0.08) P.shot("strike " .. i, 80) end
		e:key("F", false)
		P.say("struck:", burning() ~= nil, "in hand", Flares.mine ~= nil and Flares.mine.id, "left in the bag", me.counts.flare, "seen", string.format("%.2f", me.visible))
		P.run(1)
		P.shot("held", 80)
		e:key("W", true) for i = 1, 3 do P.run(0.3) P.shot("walking " .. i, 80) end
		e:key("LeftShift", true) P.run(0.6) for i = 1, 3 do P.run(0.2) P.shot("running " .. i, 80) end e:key("LeftShift", false) e:key("W", false)
		P.run(0.6)
		if env.HAND then
			e:button(1, true) P.run(0.35) P.shot("wound", 80) e:button(1, false) for i = 1, 4 do P.run(0.07) P.shot("swing " .. i, 80) end P.run(0.6)
		end
		Body.pitch = 0.1 P.run(0.2)
		e:key("F", true) P.run(0.05) e:key("F", false)
		for i = 1, 10 do P.run(0.06) P.shot("throw " .. i, 90) end
		local f = burning()
		P.say("thrown:", f ~= nil and f.path ~= nil, "mine now", Flares.mine ~= nil, f and f.path and string.format("%d arcs, still after %.1f s, %.0f away, %.1f off the ground", #f.path.arcs, f.path.till, ((f.path.rest - me.pos) * FLAT).Magnitude, f.path.rest.Y - Land.height(f.path.rest.X, f.path.rest.Z)))
		P.run(2.5)
		local shown
		for _, o in Flares.all do shown = o end
		P.say("shown", string.format("%.2f from where it is", (shown.tip.Position - f.light.at).Magnitude), "light", string.format("%.1f", shown.light.Brightness))
		around("where it lies", f.light.at, 9, 4)
		P.shot("from here", 100)
		-- all the way down
		f.left, shown.left = 4, 4
		for i = 1, 12 do P.run(0.5) if i % 2 == 0 then P.say(string.format("  %.1f s left, light %.2f", shown.left, shown.light.Brightness)) end end
		P.say("burning on the server:", burning() ~= nil, "shown", Flares.count)
		P.run(24)
		P.say("later, shown", Flares.count)
	elseif part == "lure" then
		local x, z = 500, 262
		P.put(450, 262) P.run(2)
		bag("hammer", 2)
		local list = {}
		for i, k in { { "fresh", "fresh_fisher", 40, -8 }, { "resident", "resident_logger", 26, 14 }, { "resident", "resident_farmer", 34, -4 }, { "crusted", "crusted_miller", 24, 0 }, { "dowser", "dowser_usher", 30, 10 }, { "fresh", "fresh_nurse", 70, 4 } } do
			local at = V.new(x + k[3], 0, z + k[4])
			local w = Brain.spawn(k[1], k[2], V.new(at.X, Land.height(at.X, at.Z), at.Z), V.new(1, 0, 0), "wander")
			w.home = w.pos
			table.insert(list, w)
		end
		P.run(1)
		Body.yaw, Body.pitch = -1.57, 0.12
		P.run(0.4)
		strike()
		P.say("holding it, seen", string.format("%.2f", me.visible))
		P.tap("F")
		P.run(1.6)
		local f = burning()
		P.say("it's at", string.format("%.0f, %.0f: %.0f from you", f.light.at.X, f.light.at.Z, ((f.light.at - me.pos) * FLAT).Magnitude), "and it drew", f.drew)
		for i = 1, 10 do
			P.run(3)
			local said = {}
			for _, w in list do table.insert(said, string.format("%s %s%s %.1f", w.kind, w.state, if w.light then "*" else "", ((w.pos - f.light.at) * FLAT).Magnitude)) end
			P.say(string.format("%.0f s left | %s", f.left, table.concat(said, ", ")))
			if i == 5 or i == 8 then
				around("round it " .. i, f.light.at, 13, 5, 0.5)
				around("round it low " .. i, f.light.at, 10, 1.6, -2.2)
				P.shot("from where you are " .. i, 100)
			end
		end
		P.run(10)
		local said = {}
		for _, w in list do table.insert(said, string.format("%s %s%s %.1f from you", w.kind, w.state, if w.light then "*" else "", ((w.pos - me.pos) * FLAT).Magnitude)) end
		P.say("out:", burning() == nil, "|", table.concat(said, ", "))
	elseif part == "chase" then
		-- two of them after you, and a flare to get rid of them with
		local broke, rounds = 0, 0
		for round = 1, 5 do
			P.put(450, 262) P.run(0.6)
			bag(nil, 1)
			me.hp, me.bleed = 100, 0
			Body.yaw, Body.pitch = -1.57, 0.02
			local pair = {}
			for i, k in { { "fresh", "fresh_waitress" }, { "resident", "resident_teacher" } } do
				local at = V.new(450 + 34 + i * 3, 0, 260 + i * 3)
				local w = Brain.spawn(k[1], k[2], V.new(at.X, Land.height(at.X, at.Z), at.Z), V.new(-1, 0, 0), "wander")
				w.prey, w.sure, w.seen = e.player, 1, 0
				Brain.become(w, "hunt", "hunt")
				w.wait = 0
				table.insert(pair, w)
			end
			strike()
			P.tap("F") -- straight at them, and turn and run
			P.run(0.3)
			Body.yaw = 1.57
			e:key("W", true) e:key("LeftShift", true)
			local seen = {}
			for i = 1, 60 do P.run(0.1) for n, w in pair do if w.light then seen[n] = true end end end
			e:key("W", false) e:key("LeftShift", false)
			for n, w in pair do rounds += 1 if seen[n] then broke += 1 end P.say(string.format("  %d: %s %s, %.0f from you, went to it %s", round, w.kind, w.state, ((w.pos - me.pos) * FLAT).Magnitude, tostring(seen[n] == true))) end
			for _, w in pair do Brain.remove(w) end
			for _, f in Served.all do f.left = 0.05 end
			P.run(0.5)
		end
		P.say(string.format("%d of %d were drawn off; my hp %.0f", broke, rounds, me.hp))
	elseif part == "water" then
		P.put(480, 292) P.run(2)
		bag(nil, 1)
		Body.yaw, Body.pitch = math.pi, 0.05
		P.run(0.5)
		strike()
		P.tap("F")
		for i = 1, 12 do P.run(0.2) if i % 3 == 0 then P.shot("in " .. i, 120) end end
		local f = burning()
		P.say(string.format("under %.1f of water, %.0f out; %d arcs, still after %.1f s", P.sea() - f.path.rest.Y, f.path.rest.Z - 292, #f.path.arcs, f.path.till))
		P.run(3) P.shot("on the bottom", 120)
	elseif part == "heap" then
		local shared = e.game:GetService("ReplicatedStorage").Shared
		local Sea = e:require(shared.Sea, "server")
		for t = 1000, 3600, 3 do if Sea.level(t) < -2.75 then hour(t) break end end
		P.run(4)
		local h
		for _, x in Strand.heaps do if x.look and x.at.X > 412 and x.at.X < 634 and x.at.Z > 306 and x.at.Z < 400 then h = h or x end end
		if not h then
			P.say(#Strand.heaps, "heaps, none of them any use; sea", P.sea())
			for _, x in Strand.heaps do if x.at.X > 412 and x.at.X < 634 and x.at.Z > 306 and x.at.Z < 400 then h = x end end
			h.look = h.look or "wrack_oilskin"
		end
		P.put(h.at.X, h.at.Z + 26) P.run(1)
		bag(nil, 1)
		strike()
		P.face(h.at + V.new(0, 0.4, 0))
		-- from there, how steep
		local best, score = 0, 99
		local Flight = e:require(shared.Flight, "server")
		for i = -10, 10 do
			local a = i * 0.05
			local look = CF.Angles(0, Body.yaw, 0) * CF.Angles(a, 0, 0) * V.new(0, 0, -1)
			local p = Flight.path(Body.cf.Position, Flight.away(look, V.zero), function(from, d) local to = from + d local g = Land.height(to.X, to.Z) if to.Y < g then return V.new(to.X, g, to.Z), V.yAxis end return nil, nil end, function() return -99 end)
			local d = (((p.arcs[2] or { at = p.rest }).at - h.at) * FLAT).Magnitude
			if d < score then best, score = a, d end
		end
		Body.pitch = best P.run(0.2)
		P.tap("F")
		P.run(2.5)
		local n = 0
		for _, s in Strand.out do n += 1 P.say("it's out:", s.w.state, string.format("%.0f from you", ((s.w.pos - me.pos) * FLAT).Magnitude)) end
		P.say("came up:", n, "aimed to land", string.format("%.1f", score), "from it")
	elseif part == "siege" then
		-- five of them on the farmhouse, and one flare out of the front door
		for _, w in Brain.all do Brain.remove(w) end
		local World = P.server("World")
		local home = World.houses[1].Position
		P.put(0, 22) P.run(1)
		local list = {}
		for i, k in { "fresh_denim", "fresh_nurse", "resident_logger", "resident_farmer", "resident_teacher" } do
			local at = V.new(-24 + i * 8, 0, 70 + (i % 3) * 5)
			local w = Brain.spawn(if i < 3 then "fresh" else "resident", k, V.new(at.X, Land.height(at.X, at.Z), at.Z), V.new(0, 0, -1), "wander")
			w.siege, w.home, w.drift = true, home, home
			Brain.become(w, "hunt", "hunt")
			table.insert(list, w)
		end
		local function said()
			if env.WHY then for _, w in list do P.say(string.format("    %s %s t %.1f burst %.1f repath %.1f target %s legs %d/%d way %s tries %d wait %.1f cell %d home cell %d prey %s seen %.1f", w.kind, w.state, w.t, w.burst, w.repath, tostring(w.target), w.leg, #w.legs, tostring(w.way ~= nil), w.tries, w.wait, w.cell, home and e:require(e.game:GetService("ReplicatedStorage").Shared.Nav, "server").cell(w.home) or -1, tostring(w.prey), w.seen)) end end
			local out = {}
			for _, w in list do table.insert(out, string.format("%s %s%s %.0f,%.0f", w.kind, w.state, if w.light then "*" else "", w.pos.X, w.pos.Z)) end
			return table.concat(out, " | ")
		end
		bag(nil, 1)
		Body.yaw, Body.pitch = math.pi - 0.9, 0.05 -- off to one side of the yard
		P.run(0.4)
		P.say("coming:", said())
		strike()
		P.tap("F")
		P.run(0.4)
		me.model:PivotTo(CF.new(home.X, 400, home.Z)) -- (you're not there any more)
		me.root.Anchored = true
		local f = burning()
		P.say("it'll lie at", string.format("%.0f,%.0f", f.path.rest.X, f.path.rest.Z))
		for i = 1, 11 do P.run(5) P.say(string.format("%3.0f s left |", f.left), said()) end
		for i = 1, 6 do P.run(5) P.say("after |", said()) end
	elseif part == "sea" then
		-- one off the end of the slip and one off the quay: how far in will they go after it, and do they all come out again
		local shared = e.game:GetService("ReplicatedStorage").Shared
		local Sea = e:require(shared.Sea, "server")
		for t = 1000, 3600, 3 do if math.abs(Sea.level(t) - (tonumber(env.LEVEL) or 1.6)) < 0.1 and Sea.level(t + 30) > Sea.level(t) then hour(t) break end end
		P.run(1)
		for _, w in Brain.all do Brain.remove(w) end
		for _, spot in { { "the quay", 500, 292, 500, 270 }, { "the beach", 340, 300, 340, 284 } } do
			P.put(spot[2], spot[3]) P.run(1)
			local list = {}
			for i, k in { { "fresh", "fresh_denim" }, { "fresh", "fresh_nurse" }, { "resident", "resident_logger" }, { "crusted", "crusted_miller" } } do
				local at = V.new(spot[4] - 12 + i * 5, 0, spot[5])
				table.insert(list, Brain.spawn(k[1], k[2], V.new(at.X, Land.height(at.X, at.Z), at.Z), V.new(0, 0, 1), "wander"))
			end
			bag(nil, 1)
			Body.yaw, Body.pitch = math.pi, 0.02
			strike()
			P.tap("F")
			P.run(0.5)
			me.model:PivotTo(CF.new(spot[2], 400, spot[3]))
			me.root.Anchored = true
			local f = burning()
			local rest = f.path.rest
			P.say(spot[1], string.format("it's under %.1f of water, %.0f out", P.sea() - rest.Y, rest.Z - spot[3]))
			for i = 1, 5 do
				P.run(8.5)
				local out = {}
				for _, w in list do table.insert(out, string.format("%s %s%s %.0f,%.0f in %.1f, %.0f off", w.kind, if w.dead then "DEAD" else w.state, if w.light then "*" else "", w.pos.X, w.pos.Z, w.wet, ((w.pos - rest) * FLAT).Magnitude)) end
				P.say(string.format("  %3.0f s left |", f.left), table.concat(out, " | "))
				if i == 3 then
					P.shots:take(CF.lookAt(V.new(rest.X + 16, P.sea() + 9, rest.Z - 6), V.new(rest.X - 2, P.sea() + 1, (rest.Z + spot[3]) / 2)), 62, spot[1], 80, P.sea())
					P.shots:take(CF.lookAt(V.new(rest.X - 5, P.sea() + 3.4, rest.Z + 9), V.new(rest.X, P.sea() + 3, spot[3])), 62, spot[1] .. " from out there", 80, P.sea())
				end
			end
			P.run(16)
			local wet, dead = 0, 0
			for _, w in list do if w.dead then dead += 1 elseif w.wet > 1 then wet += 1 end end
			P.say("  a while after it's out:", wet, "still in the water,", dead, "dead")
			me.root.Anchored = false
			for _, w in list do Brain.remove(w) end
		end
	elseif part == "buttons" then
		-- the same three things off one button, under a thumb (TOUCH=1), on a pad (PAD=1) or on a key
		local roblox = require("@lune/roblox")
		local Touch, Input = P.client("Touch"), P.client("Input")
		local gui = e.player.PlayerGui.Touch
		local R = P.finger(2)
		local bad = 0
		local function want(ok, what) if not ok then bad += 1 P.say("WRONG:", what) end end
		local function press(on)
			if env.PAD then
				e:fire("UserInputService", if on then "InputBegan" else "InputEnded", { UserInputType = roblox.Enum.UserInputType.Gamepad1, KeyCode = roblox.Enum.KeyCode.ButtonR1, Position = V.new(0, 0, if on then 1 else 0), Delta = V.zero }, false)
			elseif env.TOUCH then
				local b = gui.light
				if on then P.down(R, b.AbsolutePosition.X + b.AbsoluteSize.X / 2, b.AbsolutePosition.Y + b.AbsoluteSize.Y / 2) else P.up(R) end
			else
				e:key("F", on)
			end
		end
		local function tap(secs) press(true) P.run(secs or 0.09) press(false) P.run(0.09) end
		local function label() return gui.light:FindFirstChildOfClass("TextLabel").Text end
		P.put(450, 262) P.run(1.5)
		Body.yaw, Body.pitch = -1.57, 0
		bag(nil, 0)
		tap() want(Hands.light, "a tap puts the torch on")
		press(true) P.run(0.1) want(not Hands.light, "with no flares it goes off as you press it") P.run(0.6) press(false) P.run(0.1)
		want(not Hands.light and Flares.mine == nil, "and holding it does nothing else")
		bag(nil, 2)
		tap() want(Hands.light and not Flares.mine, "with a flare on you a tap's still the torch")
		press(true) P.run(0.2) want(Hands.light and not Flares.mine, "nothing yet") P.run(0.3)
		want(Flares.mine ~= nil and not Hands.light, "held, and it's a flare") press(false) P.run(0.7)
		want(burning() ~= nil and me.flare and me.counts.flare == 1, "and the server knows")
		P.say("device", Input.device, "the button says", label()) want(not env.TOUCH or label() == "THROW", "the button says THROW")
		P.shot("burning", 60)
		press(true) P.run(0.6) press(false) P.run(0.6)
		want(Flares.mine == nil and burning() ~= nil and burning().path ~= nil, "pressed again, it's thrown")
		want(Hands.light, "and your torch is back as it was")
		want(label() == "LIGHT", "and the button says LIGHT, not " .. label())
		want(me.counts.flare == 1, "however long you hold that press, it doesn't strike another")
		-- one that burns down in your hand
		press(true) P.run(0.5) press(false) P.run(0.6)
		for _, f in Served.all do f.left = 0.3 end for _, o in Flares.all do o.left = 0.3 end
		P.run(1)
		want(Flares.mine == nil and Hands.flare == nil and not me.flare and Hands.light, "burnt out in your hand: it's gone, and the torch is back")
		want(me.counts.flare == 0, "and there are none left")
		-- and one that you go down holding
		bag(nil, 1)
		press(true) P.run(0.5) press(false) P.run(0.6)
		People.hurt(me, 500, me.pos + V.new(3, 0, 0), "claw")
		P.run(1.2)
		local f = burning()
		want(f ~= nil and f.path ~= nil and not me.flare and Flares.mine == nil and Hands.flare == nil, "dead: it's on the ground beside you")
		P.say("wrong:", bad)
	elseif part == "friend" then
		local mate = e:join2("Friend")
		e:say2(Net.Report, "ready")
		P.run(0.8)
		local other = People.all[mate]
		P.put(450, 262) P.run(1)
		other.root.CFrame = CF.new(457, Land.height(457, 262) + 2.95, 262) * CF.Angles(0, 1.2, 0)
		e.toMate = function(name, ...) if name == "Crew" then local _, what = ... if typeof(what) == "buffer" then e:say2(Net.Crew, what) end end end
		bag(nil, 1)
		other.counts.flare = 1
		Body.yaw, Body.pitch = -1.57, 0
		P.run(0.5)
		Hands.flare = { t = 0 } -- (their device does what yours does)
		e:say2(Net.Act, "flare")
		for i = 1, 4 do P.run(0.3) P.shot("theirs " .. i, 60) end
		local o
		for _, x in Flares.all do o = x end
		P.say("theirs is lit here:", o ~= nil and o.by == mate, o and string.format("%.1f from them, light %.1f", (o.tip.Position - other.pos).Magnitude, o.light.Brightness))
		Hands.flare = nil
		e:say2(Net.Act, "flare", V.new(0.9, 0.2, 0.4).Unit)
		P.run(2)
		P.say("and thrown", string.format("%.0f from them", (o.tip.Position - other.pos).Magnitude), o.path ~= nil)
		P.shot("thrown", 100)
	end
end
