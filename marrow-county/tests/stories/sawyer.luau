-- The Sawyer (testers only): a way of fighting with nothing in your hands, and the tree that goes with it. PART=turn: on and off
-- from the test panel, and what he carries; PART=not: somebody who isn't a tester; PART=cut: the two cuts, kerfs, felling;
-- PART=hot: heat, and seizing; PART=world: trees and walls; PART=burn: Slash Burn; PART=tree: points, forks, the page;
-- PART=thumb: all of it with a thumb, from the panel to the fire (TOUCH=1); PART=tools: a tool and back; PART=die: dying with the bar half drawn; PART=mate: what a friend sees; PART=looks: pictures
local process = require("@lune/process")
return function(P)
	local e, V, V2, CF = P.e, P.V, P.V2, P.CF
	local rs = e.game:GetService("ReplicatedStorage")
	local Body, Herd, Hud, Hands, Paths, Sawyer, Interact = P.client("Body"), P.client("Herd"), P.client("Hud"), P.client("Hands"), P.client("Paths"), P.client("Sawyer"), P.client("Interact")
	local Brain, Director, People, PathsS, SawyerS, Command, Fires = P.server("Brain"), P.server("Director"), P.server("People"), P.server("Paths"), P.server("Sawyer"), P.server("Command"), P.server("Fires")
	local Rules, Ways, Net, Items = e:require(rs.Shared.Sawyer, "server"), e:require(rs.Shared.Paths, "server"), e:require(rs.Shared.Net, "server"), e:require(rs.Shared.Items, "server")
	local me = People.all[e.player]
	local part = process.env.PART or "cut"
	local bad = 0
	local function want(ok, what, ...) if not ok then bad += 1 P.say("WRONG:", what, ...) end return ok end
	local function ask(...) e.cx = "client" e:require(rs.Shared.Net, "client").Command:FireServer(...) P.run(0.3) end
	local function clear() e.cx = "server" for _, w in Brain.all do Brain.remove(w) end P.run(0.1) end
	local square
	local function stand(kind, look, off, side)
		e.cx = "server"
		square()
		local f = V.new(-math.sin(Body.yaw), 0, -math.cos(Body.yaw))
		local at = Body.feet + f * off + V.new(-f.Z, 0, f.X) * (side or 0)
		local w = Brain.spawn(kind, look, V.new(at.X, P.Land.height(at.X, at.Z), at.Z), -f, "wander")
		Brain.pin(w)
		w.sure = 1
		-- (it knows he's there, and it can't come)
		w.k = table.clone(w.k)
		w.k.walk, w.k.run = 0.001, 0.001
		P.run(0.3)
		return w
	end
	local function aim(w, up) P.face(w.pos + V.yAxis * (up or 4)) P.run(0.05) end
	local function fresh() me.hp, me.bleed = 100, 0 Body.effort, Body.strain = 0, 0 end
	local function cool() local s = PathsS.of[e.player] s.hot, s.till, s.ready = 0, 0, {} Sawyer.hot, Sawyer.seized = 0, 0 table.clear(Paths.ready) end
	local function rip() e:button(1, true) P.run(0.07) e:button(1, false) P.run(0.35) end
	local function cross() e:button(1, true) P.run(0.36) e:button(1, false) P.run(0.75) end
	local function known() return PathsS.of[e.player].known end
	local function learn(...) for _, id in { ... } do known().extra += Ways.node.sawyer[id].cost e.cx = "client" e:require(rs.Shared.Net, "client").Act:FireServer("learn", id) P.run(0.15) want((known().nodes[id] or 0) > 0, "couldn't learn", id, Ways.shut(known(), id)) end end
	local cuts = {}
	do
		local was = Brain.struck
		Brain.struck = function(w, where, damage, push, knock, by, how, ...) local fate = was(w, where, damage, push, knock, by, how, ...) table.insert(cuts, { w = w, where = where, much = damage, fate = fate, how = how }) return fate end
	end
	Director.calm = true
	clear()
	P.put(18, 330)
	P.run(1)
	-- somewhere with nothing in the way of him for a good long way
	local ahead = 0
	do
		local best = 0
		for i = 0, 71 do
			local a = math.rad(i * 5)
			local clear = 999
			for _, off in { -6, 0, 6 } do
				for _, up in { -2.6, -1, 0.6 } do
					local from, d = Body.cf.Position, V.new(-math.sin(a), 0, -math.cos(a))
					local hit = Body.cast(from + V.new(-d.Z, 0, d.X) * off + V.yAxis * up, d * 64)
					clear = math.min(clear, if hit then hit.Distance else 64)
				end
			end
			if clear > best then best, ahead = clear, a end
		end
		P.say("nothing in the way for", best)
	end
	square = function() Body.yaw, Body.pitch = ahead, 0 end
	square()
	local function begin() ask("path", "on", "sawyer") want(Paths.on and PathsS.on(me), "he isn't on it") P.run(1.2) end

	if part == "turn" then
		me.slots = { { name = "axe", wear = 0.7 }, { name = "gun38", wear = 0.9, load = 6 }, { name = "crowbar", wear = 1 } }
		me.hand = 2
		People.sendBag(me)
		P.run(1)
		local function pack() local t = {} for i = 1, 8 do local s = me.slots[i] t[i] = if s and s.name ~= "" then s.name .. ":" .. tostring(s.wear) .. ":" .. tostring(s.load) else "-" end return table.concat(t, " ") end
		local had = pack()
		P.shot("before")
		e.player.Chatted:Fire("/command") P.run(0.6)
		P.press("YOU") P.run(0.4)
		local b = P.has("START AGAIN") want(b, "nothing about him on the panel")
		if b then e.wrap(b).Parent.CanvasPosition = V2.new(0, 260) P.run(0.2) P.shot("the panel") end
		want(P.press("PLAY AS THE SAWYER"), "no switch") P.run(0.6)
		want(Paths.on and me.hand == 0 and pack() == had, "turned on", Paths.on, me.hand, pack())
		P.shot("on, the panel") e.player.Chatted:Fire("/command") P.run(1.4)
		want(Hud.page == -1, "his moves aren't along the bottom", Hud.page)
		P.shot("on")
		-- a gun's no use to him, and an axe is only for jobs
		P.tap("Two") P.run(0.3) want(me.hand == 0, "he's holding", me.hand)
		e.cx = "server"
		me.hand = 2
		local w = stand("fresh", "denim", 12) local hp = w.hp
		e:say(Net.Act, "shoot", me.eye, (w.pos + V.yAxis * 4 - me.eye).Unit, {}, 2) P.run(0.2)
		e:say(Net.Act, "hit", w.id, "chest", V.new(0, 0, -1), 1, 1) P.run(0.2)
		want(w.hp == hp, "a weapon fought for him", hp, w.hp)
		me.hand = 0 People.sendBag(me) P.run(0.3)
		clear()
		want(pack() == had, "his pack's different", pack())
		ask("path", "off", "sawyer") P.run(0.6)
		want(not Paths.on and Hud.page ~= -1 and not Hud.way and pack() == had, "turned off", Paths.on, Hud.page, pack())
		P.shot("off")
		P.tap("One") P.run(0.9) want(me.hand == 1 and Hands.name == "axe", "the axe doesn't come out", me.hand, Hands.name)
	elseif part == "thumb" then
		-- nobody's turned him on for us, or taught him anything: it's all pressed
		local gui = e.player.PlayerGui.Touch
		local function mid(f) return f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2 end
		local L, R = P.finger(1), P.finger(2)
		local function hold(name, secs) local x, y = mid(gui[name]) P.down(R, x, y) P.run(secs) P.up(R) end
		local function word() return gui.use:FindFirstChildOfClass("TextLabel").Text end
		P.down(L, 150, 200) P.run(0.05) P.up(L)
		me.slots = { { name = "axe", wear = 0.7 }, { name = "gun38", wear = 0.9, load = 6 } } me.hand = 2 People.sendBag(me) P.run(1)
		e.player.Chatted:Fire("/command") P.run(0.6)
		P.press("YOU") P.run(0.3)
		want(P.press("PLAY AS THE SAWYER"), "no switch") P.run(0.5)
		want(P.press("+1 POINT") and P.press("+1 POINT"), "no points") P.run(0.4)
		want(P.press("×"), "can't shut the panel") P.run(1)
		want(Paths.on, "he isn't on") want(Hud.page == -1, "his moves aren't along the bottom")
		P.say("the big button says", word())
		local w = stand("fresh", "denim", 16) aim(w) local hp = w.hp
		hold("use", 0.06) P.run(0.4) want(w.hp < hp, "a tap, and nothing's cut", hp, w.hp)
		clear() cool() w = stand("crusted", "crusted", 7) aim(w) hp = w.hp local n = Sawyer.cuts
		hold("use", 0.4) P.run(0.6) want(Sawyer.cuts == n + 1 and hp - w.hp > 25, "held, and it isn't a crosscut", hp - w.hp) P.shot("a crosscut, with a thumb")
		-- and the tree, from his watch
		clear() local wx, wy = mid(gui.watch) P.down(R, wx, wy) P.run(0.1) P.up(R) P.run(0.6)
		local pack = e.player.PlayerGui:FindFirstChild("PackButton", true) want(pack, "nothing to open the pack with") P.touch(pack) P.run(0.6)
		want(P.press("SKILLS"), "no skills") P.run(0.4)
		local node = e.player.PlayerGui:FindFirstChild("Node_burn", true) want(node and not P.under(node), "can't get at Slash Burn") P.touch(node) P.run(0.3)
		local learnt = e.player.PlayerGui:FindFirstChild("Learn", true) want(learnt, "nothing to learn it with") P.touch(learnt) P.run(0.4) P.shot("learnt")
		want(known().nodes.burn, "not learnt")
		Hud.shut() P.run(0.8)
		cool() w = stand("fresh", "denim", 30) aim(w, 3) hp = w.hp
		local c = e.player.PlayerGui:FindFirstChild("ToolChip1", true) want(c and c.Visible and not P.under(c), "it isn't along the bottom") P.touch(c) P.run(0.2)
		want(Hud.way and Hud.way.picked == 1, "tapped, and not picked") P.say("and now it says", word()) P.shot("picked, with a thumb")
		hold("use", 1.9) P.run(1) want(w.hp < hp, "thrown, and it missed", hp, w.hp) P.shot("thrown, with a thumb")
		-- off again, the same way
		e.player.Chatted:Fire("/command") P.run(0.5) want(P.press("PLAY AS THE SAWYER"), "no switch to turn him off") P.run(0.5) P.press("×") P.run(0.6)
		want(not Paths.on and me.slots[2] and me.slots[2].load == 6, "off, and his gun isn't as he left it")
	elseif part == "not" then
		-- everything he can send, from somebody who may not
		local w = stand("fresh", "denim", 10)
		PathsS.may = function() return false end
		local hp = w.hp
		want(not PathsS.turn(e.player, "sawyer", true), "he was let")
		local d = (w.pos + V.yAxis * 4 - me.eye).Unit
		local function all()
			for _, x in { { "rip", d, { { w.id, "chest" } }, nil, nil, 10, 0 }, { "cross", d, { { w.id, "chest" } }, nil, nil, 0 }, { "draw" }, { "throw", d, w.pos }, { "drop" }, { 7 }, {} } do e:say(Net.Act, "path", table.unpack(x, 1, 7)) P.run(0.2) end
			for _, x in { "burn", "teeth", 4, false } do e:say(Net.Act, "learn", x) P.run(0.05) end
			P.run(1)
		end
		all()
		want(w.hp == hp and not PathsS.of[e.player] and not me.model:GetAttribute("Path"), "something came of it", hp, w.hp)
		-- and somebody who was, and isn't now
		PathsS.may = function() return true end
		PathsS.turn(e.player, "sawyer", true) P.run(0.3)
		PathsS.may = function() return false end
		P.run(0.3) all()
		want(w.hp == hp and not Paths.on and not me.model:GetAttribute("Path"), "taken off the list, and he can still do it", w.hp, Paths.on)
		-- nonsense from somebody who may
		PathsS.may = function() return true end
		PathsS.turn(e.player, "sawyer", true) P.run(0.3)
		local nan = 0 / 0
		for _, x in { { "rip" }, { "rip", 4, 4, 4, 4, 4, 4 }, { "rip", V.new(nan, 0, 0), {}, nil, V.new(nan, 0, 0), nan, nan }, { "rip", d, { 1, 2, "x", { w.id, "nose" }, { "x", "head" } }, me.model, d, d, d },
			{ "cross", d, { { nan, "head" } }, e.workspace, V.new(1e9, 0, 0), {} }, { "throw", d, V.new(nan, 1, 1) }, { "draw", 1 }, { "throw", d, V.new(1e9, 0, 0) }, { "nosuch" } } do e:say(Net.Act, "path", table.unpack(x, 1, 7)) P.run(0.3) end
		want(w.hp == hp, "nonsense hurt it", w.hp)
		-- from behind a wall of distance, and facing the other way
		e:say(Net.Act, "path", "rip", -d, { { w.id, "chest" } }, nil, nil, 10, 0) P.run(0.5)
		want(w.hp == hp, "cut it behind his back")
		-- as quick as they can be sent
		cool() table.clear(cuts)
		for _ = 1, 30 do e:say(Net.Act, "path", "rip", d, { { w.id, "chest" } }, nil, nil, 10, 0) P.run(0.03) end
		want(#cuts <= 4, "thirty in a second, and let through", #cuts)
	elseif part == "cut" then
		begin()
		for _, kind in { { "fresh", "denim" }, { "crusted", "crusted" }, { "stander", "stander" } } do
			for _, how in { "rip", "cross" } do
				cool()
				local w = stand(kind[1], kind[2], if how == "rip" then 24 else 6.5)
				local hp = w.hp
				local n = 0
				table.clear(cuts)
				while not w.dead and n < 30 do cool() fresh() aim(w, if w.state == "down" then 1 else 4) if how == "rip" then rip() else cross() end n += 1 end
				P.say(string.format("%s, %s: %d of them from %.0f (%.0f the first time, in the %s)", kind[1], how, n, hp, if cuts[1] then cuts[1].much else 0, if cuts[1] then cuts[1].where else "?"))
				want(w.dead, "it's still up", kind[1], how, w.hp) clear()
			end
		end
		-- three kerfs, and it's down; and whoever was behind it
		cool() local w = stand("crusted", "crusted", 7) local back = stand("fresh", "denim", 11.5) local hp = back.hp
		aim(w) local n = 0 while SawyerS.kerf(w) < 4 and n < 9 do rip() cool() aim(w) n += 1 end P.say("four kerfs in", n, w.hp)
		want(SawyerS.kerf(w) == 4, "kerfs", SawyerS.kerf(w), w.hp)
		P.run(0.2) P.shot("kerfs in it", 90)
		table.clear(cuts) aim(w) cross()
		local seen = {} for _, c in cuts do table.insert(seen, c.w.kind .. " " .. c.where .. " " .. math.round(c.much) .. " " .. c.fate) end P.say("felled:", table.concat(seen, " | "))
		want(w.dead or w.state == "down", "it didn't go over", w.state) want(back.hp < hp, "nothing came down on the one behind", back.hp)
		want(SawyerS.kerf(w) == 0, "and they're still in it")
		P.shot("felled", 90) clear()
		-- each part of it
		for _, where in { "head", "chest", "belly", "armL", "armR", "legL", "legR" } do cool() local x = stand("fresh", "denim", 14) table.clear(cuts) for _ = 1, 3 do P.face((Herd.ring(x.id, where)).Position) P.run(0.03) end rip() P.say("aimed at", where, "got", cuts[1] and cuts[1].where, cuts[1] and math.round(cuts[1].much)) want(cuts[1], "missed altogether", where) clear() end
		-- three at once, close to
		cool() local three = { stand("fresh", "denim", 6), stand("fresh", "denim", 6, 3), stand("fresh", "denim", 6, -3) } table.clear(cuts) aim(three[1]) cross()
		want(#cuts == 3, "not all three", #cuts) clear()
		-- and not through a wall, nor a friend of his
		cool() local far = stand("fresh", "denim", 52) table.clear(cuts) aim(far) rip() want(#cuts == 0, "further than it goes") learn("teeth", "bar") rip() want(#cuts == 1, "and not as far as it does now", #cuts) clear()
	elseif part == "hot" then
		begin()
		local n, t = 0, P.clock
		local w = stand("doorman", "doorman", 30)
		aim(w, 5)
		while Sawyer.seized <= 0 and n < 60 do rip() n += 1 if n % 4 == 0 then P.say(string.format("%d: %.2f here, %.2f there", n, Sawyer.hot, PathsS.of[e.player].hot)) end if n == 9 then P.shot("running hot") end end
		P.say(string.format("seized after %d, in %.1f seconds", n, P.clock - t))
		want(Sawyer.seized > 0 and PathsS.of[e.player].till > e.now, "it never seized") P.run(0.1) P.shot("seized")
		local c, hp = Sawyer.cuts, w.hp t = P.clock
		for _ = 1, 6 do rip() end
		want(Sawyer.cuts == c and w.hp == hp, "it cuts, seized", Sawyer.cuts - c)
		while Sawyer.seized > 0 and P.clock - t < 9 do P.run(0.1) end
		P.say(string.format("free after %.1f", P.clock - t)) P.run(0.3) rip() want(Sawyer.cuts == c + 1 and w.hp < hp, "and not now it's free", Sawyer.cuts - c, hp - w.hp)
		-- a cut every now and then never gets there
		cool() for _ = 1, 16 do rip() P.run(0.9) end want(Sawyer.seized <= 0 and Sawyer.hot < 0.6, "taking his time, and it's still hot", Sawyer.hot)
		-- and both ends of it agree
		want(math.abs(Sawyer.hot - PathsS.of[e.player].hot) < 0.15, "they don't agree", Sawyer.hot, PathsS.of[e.player].hot)
	elseif part == "world" then
		begin()
		local tree, near, lot = nil, 1e9, nil
		for _, x in P.server("Logging").trees do if x.trunk and not x.day then local d = ((x.trunk.Position - me.pos) * V.new(1, 0, 1)).Magnitude if d < near then tree, near, lot = x.trunk, d, x end end end
		want(tree, "no trees")
		local t = tree.Position
		P.jumped = e.now P.put(t.X, t.Z + 5)
		for i = 0, 11 do
			local a = i * math.pi / 6
			P.jumped = e.now P.put(t.X + math.sin(a) * 6, t.Z + math.cos(a) * 6) P.face(V.new(t.X, Body.cf.Position.Y - 0.5, t.Z)) P.run(0.2)
			local h = Body.cast(Body.cf.Position, Body.cf.LookVector * 11) if h and h.Instance == tree then break end
		end
		local left = tree:GetAttribute("Cuts") local n = 0
		while not lot.day and n < 20 do cool() fresh() cross() n += 1 if n == 1 then P.shot("a cut in a tree", 60) end end
		P.say("a tree of", left, "comes down in", n) want(n == math.ceil(left / 3), "that's", n) P.run(2) P.shot("down it comes", 90)
		P.run(2)
		-- and a house
		cool() P.jumped = e.now P.put(0, 60) P.face(V.new(0, Body.cf.Position.Y, 40)) P.run(0.3) rip() cool() cross() P.run(0.2) P.shot("a house", 90)
	elseif part == "burn" then
		begin() learn("burn")
		local Blaze = P.client("Blaze") local burst = Blaze.burst
		Blaze.burst = function(at, wide) local t = {} for _, w in Brain.all do table.insert(t, string.format("%s %.0f off", w.kind, (w.pos + V.yAxis * 2.5 - at).Magnitude)) end P.say(string.format("down it came %.0f from him, %.1f off the ground:", (at - Body.feet).Magnitude, at.Y - P.Land.height(at.X, at.Z)), table.concat(t, ", ")) return burst(at, wide) end
		want(#Hud.way.moves == 1 and Hud.way.moves[1].label == "SLASH BURN", "it isn't along the bottom") P.run(0.3) P.shot("there to be used")
		local a, b, c, d = stand("fresh", "denim", 34), stand("crusted", "crusted", 34, 5), stand("fresh", "denim", 18, -10), stand("fresh", "denim", 30, 27)
		cool() aim(c, 4) P.run(0.05) aim(c, 4) local seen = Body.cast(Body.cf.Position, Body.cf.LookVector * 40) P.say("him with the kerf:", (c.pos - me.pos).Magnitude, seen and seen.Instance.Name, seen and seen.Distance) rip() cool() want(SawyerS.kerf(c) == 1, "no kerf in it") aim(a, 1.5)
		P.tap("One") want(Hud.way.picked == 1, "not picked") P.shot("picked")
		e:button(1, true) P.run(0.8) want(Sawyer.drawing and Hands.reached("R") , "he isn't drawing it out") P.shot("drawing it", 90) P.run(0.9) P.shot("drawn", 90)
		local hp = { a.hp, b.hp, c.hp, d.hp }
		e:button(1, false) P.run(0.1) P.shot("away it goes", 110) P.run(0.2) P.shot("down it comes", 110) P.run(0.3) P.shot("and after", 110)
		P.say("hurt:", hp[1] - a.hp, hp[2] - b.hp, hp[3] - c.hp, hp[4] - d.hp, "alight:", Fires.burning[a.id] ~= nil, Fires.burning[b.id] ~= nil, Fires.burning[c.id] ~= nil, Fires.burning[d.id] ~= nil)
		want(a.hp < hp[1] and b.hp < hp[2], "it missed") want((Fires.burning[c.id] or c.hp < hp[3]) and d.hp == hp[4], "the one with the kerf in it, and not the other")
		want(Paths.wait("burn") > 40, "he can do it again", Paths.wait("burn")) want(Hud.way.picked == 0, "still picked")
		P.run(1) P.shot("waiting for the next") P.tap("One") want(Hud.way.picked == 0, "picked before it's time")
		-- let go of early: it goes when it's ready
		clear() cool() local x = stand("fresh", "denim", 30) aim(x, 2) hp = x.hp P.tap("One") e:button(1, true) P.run(0.2) e:button(1, false) P.run(0.5) want(Sawyer.drawing and x.hp == hp, "gone already") P.run(1.3) want(not Sawyer.drawing and x.hp < hp, "it never went", Sawyer.drawing, x.hp)
		-- never mind
		clear() cool() x = stand("fresh", "denim", 30) hp = x.hp P.tap("One") P.tap("One") want(Hud.way.picked == 0, "still picked") rip() want(Sawyer.cuts > 0 and not Sawyer.drawing, "he's drawing")
		cool() P.tap("One") e:button(1, true) P.run(0.6) want(Sawyer.drawing, "he isn't") ask("path", "off", "sawyer") e:button(1, false) P.run(1.6) want(not Sawyer.drawing and x.hp >= hp - 40 and not PathsS.of[e.player].it.drawn, "turned off, and it went anyway") ask("path", "on", "sawyer") P.run(0.5)
		-- at his own feet
		clear() cool() fresh() me.bornAt, me.graced = -99, -99 x = stand("fresh", "denim", 5) aim(x, 3) P.tap("One") e:button(1, true) P.run(1.7) e:button(1, false) P.run(0.6) P.say("at five feet, it costs him", 100 - me.hp) want(me.hp < 90 and me.hp > 20, "at his own feet", me.hp)
		-- the other ways it can go
		clear() learn("dry", "pitch", "line") cool() fresh() x = stand("crusted", "crusted", 30) aim(x, 1) P.tap("One") e:button(1, true) P.run(1.7) e:button(1, false) P.run(0.8) P.say("fires:", #(Fires.all or {})) P.shot("a line of it", 110)
	elseif part == "tree" then
		begin()
		local Pack, Watch = P.client("Pack"), P.client("Watch")
		known().xp = 30 PathsS.send(e.player) P.run(0.2)
		local function open() Hud.shut("Pack") P.run(0.3) Watch.up = true Pack.toggle() P.run(0.5) P.press("SKILLS") P.run(0.5) end
		open()
		local function node(id) for _, d in e.player.PlayerGui:GetDescendants() do if d.Name == "Node_" .. id then return d end end return nil end
		local function named(name) for _, d in e.player.PlayerGui:GetDescendants() do if d.Name == name and d:IsA("TextButton") then return d end end return nil end
		for _, n in Ways.by.sawyer.nodes do want(node(n.id), "no box for", n.id) end
		P.shot("the tree")
		P.touch(node("teeth")) P.run(0.2) P.shot("one of them") want(named("Learn").Text:find("LEARN IT"), "can't be learnt", named("Learn").Text)
		P.touch(named("Learn")) P.run(0.4) want(known().nodes.teeth == 1, "not learnt") P.shot("learnt")
		P.touch(named("Learn")) P.run(0.3) want(known().nodes.teeth == 1, "more than he's points for")
		P.touch(node("burn")) P.run(0.2) P.say(named("Learn").Text) P.touch(named("Learn")) P.run(0.3) want(not known().nodes.burn, "burn for nothing")
		P.touch(node("shift")) P.run(0.2) P.shot("not yet") P.say(named("Learn").Text) P.touch(named("Learn")) P.run(0.3) want(not known().nodes.shift, "it isn't ready")
		known().extra = 40 PathsS.send(e.player) P.run(0.2)
		P.touch(node("through")) P.run(0.1) P.touch(named("Learn")) P.run(0.3) want(not known().nodes.through, "before what comes before it")
		for _, id in { "oil", "wide" } do P.touch(node(id)) P.run(0.1) P.touch(named("Learn")) P.run(0.3) want(known().nodes[id], "couldn't", id) end
		P.touch(node("thin")) P.run(0.2) P.touch(named("Learn")) P.run(0.3) want(not known().nodes.thin, "both sides of it") P.say(named("Learn").Text) P.shot("the fork")
		for _, d in e.player.PlayerGui:GetDescendants() do if d.Name == "PathView" then d.CanvasPosition = V2.new(9999, 0) end end P.run(0.2) P.shot("the far end of it")
		P.press("TRADES") P.run(0.4) P.shot("and the trades") want(P.has("THE SAWYER"), "no way back") P.press("THE SAWYER") P.run(0.3) want(node("saw"), "it isn't back")
		Hud.shut("Pack") P.run(0.3)
		ask("path", "all", "sawyer") for _, n in Ways.by.sawyer.nodes do if not n.soon and not n.either then want(known().nodes[n.id] == n.most, "learn it all, but not", n.id, known().nodes[n.id]) elseif n.soon then want(not known().nodes[n.id], "not ready, and learnt", n.id) end end
		open() P.shot("all of it") Hud.shut("Pack") P.run(0.3)
		-- what's kept is what he's got
		local k = Ways.kept(Ways.keep(known())) want(k and k.on and Ways.spent(k) == Ways.spent(known()) and k.extra == known().extra, "it isn't kept")
		ask("path", "again", "sawyer") want(Ways.spent(known()) == 0 and known().xp == 0 and Paths.on, "back to the beginning", Ways.spent(known()))
		-- and what there is to be had for doing it
		local n = 0 for _ = 1, 14 do cool() local w = stand("fresh", "denim", 6) Brain.struck(w, "head", 9999, V.zAxis, 0, e.player, "cut") n += 1 P.run(0.1) if Ways.left(known()) > 0 then break end end
		P.say("a point for", n, "of them") want(Ways.left(known()) >= 1, "nothing for", n) clear()
		ask("path", "off", "sawyer") open() want(not node("saw") and not P.has("THE SAWYER"), "it's there, and he's off it") P.shot("somebody else's skills")
	elseif part == "tools" then
		me.slots = { { name = "hammer", wear = 1 }, { name = "axe", wear = 1 }, { name = "pickaxe", wear = 1 }, { name = "gun38", wear = 1, load = 6 }, { name = "crowbar", wear = 1 } }
		me.hand = 0 People.sendBag(me) P.run(0.5)
		begin()
		P.shot("moves")
		local flip for _, d in e.player.PlayerGui:GetDescendants() do if d.Name == "ToolFlip" then flip = d end end
		P.touch(flip) P.run(0.2) want(Hud.page == 0, "tools", Hud.page) P.shot("tools") P.touch(flip) P.run(0.2) want(Hud.page == -1, "and round again", Hud.page) P.touch(flip) P.run(0.2)
		P.tap("Two") P.run(1) want(me.hand == 2 and Hands.name == "axe", "no axe", me.hand, Hands.name) P.shot("an axe, for a job")
		local w = stand("fresh", "denim", 6) aim(w) local hp = w.hp table.clear(cuts)
		e:button(1, true) P.run(0.1) e:button(1, false) P.run(0.6) want(me.hand == 0 and cuts[1] and cuts[1].how == "cut", "it's an axe he hit it with", me.hand, cuts[1] and cuts[1].how)
		want(Hud.page == -1, "his moves aren't back", Hud.page) clear()
		P.touch(flip) P.run(0.2) P.tap("Four") P.run(0.5) want(me.hand == 0, "a revolver in his hand")
		-- shove's what it always was
		cool() w = stand("fresh", "denim", 4) e.cx = "server" Brain.pin(w) aim(w) local pos = w.pos P.click(2) P.run(0.6) P.say("shoved it", (w.pos - pos).Magnitude, w.state)
	elseif part == "die" then
		begin() learn("burn")
		cool() P.tap("One") e:button(1, true) P.run(0.8) want(Sawyer.drawing, "he isn't drawing it")
		e.cx = "server" me.bornAt, me.graced = -99, -99 People.hurt(me, 500, me.pos, "claw") P.run(1) e:button(1, false)
		want(not Sawyer.drawing and not PathsS.of[e.player].it.drawn, "dead, and still at it") P.shot("down")
		for i = 1, 120 do P.run(0.5) me = People.all[e.player] if i % 4 == 0 then P.say("  ", i, me.alive, me.down, me.hand, PathsS.on(me) ~= nil, me.slots[1] and me.slots[1].name) end if me and me.alive and not me.down and i > 8 and Body.alive then break end if i % 6 == 0 then for _, b in { "GET UP", "WAKE UP", "CARRY ON", "AGAIN", "TRY AGAIN" } do P.press(b) end end end
		P.run(3) me = People.all[e.player]
		want(me.alive and Paths.on and PathsS.on(me) and me.hand == 0, "back, but not as he was", me.alive, Paths.on, me.hand) P.shot("and back")
		cool() local w = stand("fresh", "denim", 10) table.clear(cuts) aim(w) rip() want(#cuts == 1, "and can't cut", #cuts)
	elseif part == "mate" then
		local mate = e:join2("Friend") P.run(0.3) if not People.all[mate] then e.cx = "server" People.spawn(mate) end P.run(1)
		local him = People.all[mate]
		e.cx = "server" PathsS.may = function() return true end
		mate.Character.HumanoidRootPart.CFrame = CF.lookAlong(Body.feet + V.new(4, 2.95, -16), V.new(1, 0, 0)) P.run(0.6)
		PathsS.turn(mate, "sawyer", true) Ways.most(PathsS.of[mate].known) PathsS.of[mate].sum = Ways.sum(PathsS.of[mate].known) P.run(0.6)
		want(him.model:GetAttribute("Path") == "sawyer", "nobody can tell") P.face(him.pos + V.yAxis * 2) P.run(0.3) P.shot("a friend who's one", 90)
		local w = Brain.spawn("fresh", "denim", him.pos + V.new(14, 0, 0), V.new(-1, 0, 0), "wander") Brain.pin(w) P.run(0.3)
		local function his(...) e:say2(Net.Act, "path", ...) end
		local function d() return (w.pos + V.yAxis * 4 - him.eye).Unit end
		P.face(him.pos + V.new(7, 2, 0)) local hp = w.hp
		his("rip", d(), { { w.id, "chest" } }, nil, nil, 13, 0.4) P.run(0.07) P.shot("his cut", 90) P.run(0.4) want(w.hp < hp, "and it did nothing")
		his("draw") P.run(0.9) P.shot("drawing", 90) P.run(0.8) his("throw", d(), w.pos + V.yAxis * 2) P.run(0.15) P.shot("thrown", 90) P.run(0.2) P.shot("there", 90) P.run(1)
		-- in the way of it: and no harm done
		me.bornAt, me.graced = -99, -99 fresh() PathsS.of[mate].ready, PathsS.of[mate].hot, PathsS.of[mate].till = {}, 0, 0
		his("draw") P.run(1.7) his("throw", (me.pos + V.yAxis * 2 - him.eye).Unit, me.pos + V.yAxis * 2) P.run(0.8) want(me.hp == 100, "he burnt you", me.hp)
		e:leave2() P.run(1) want(not e.workspace:FindFirstChild("Spin", true), "his hands are still there")
	elseif part == "looks" then
		begin() learn("burn") P.run(1) P.shot("hands")
		local w = stand("fresh", "denim", 15) aim(w)
		for i, t in { 0.01, 0.05, 0.09, 0.14 } do cool() e:button(1, true) P.run(0.07) e:button(1, false) P.run(t) P.shot("rip " .. t, 80) P.run(0.6) if w.dead then clear() w = stand("fresh", "denim", 15) aim(w) end end
		clear() w = stand("crusted", "crusted", 7) aim(w)
		e:button(1, true) P.run(0.34) P.shot("held back", 80)
		for _, t in { 0.01, 0.05, 0.1, 0.16 } do cool() e:button(1, true) P.run(0.36) e:button(1, false) P.run(t) P.shot("crosscut " .. t, 80) P.run(0.8) if w.dead then clear() w = stand("crusted", "crusted", 7) aim(w) end end
	end
	P.say(if bad == 0 then "ALL RIGHT" else "NOT RIGHT: " .. bad)
end
