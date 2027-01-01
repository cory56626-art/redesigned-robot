-- the boat, as somebody at the controls has her: what she wants, a bit at a time; her name; down the slip; and out on the bay.
-- PART=finish, launch, sail, ashore, hold, trouble, fog or wall; none of them, and it's all of them
local process = require("@lune/process")
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local People, Brain, Director, Boat, Save = P.server("People"), P.server("Brain"), P.server("Director"), P.server("Boat"), P.server("Save")
	local Shared = e.game:GetService("ReplicatedStorage").Shared
	local function shared(name) return e:require(Shared[name], "server") end
	local Hull, Items, Net, Land = shared("Hull"), shared("Items"), shared("Net"), shared("Land")
	local Body, Interact, Mine, Hud = P.client("Body"), P.client("Interact"), P.client("Boat"), P.client("Hud")
	local PART = process.env.PART
	local bad = 0
	local function part(name) return PART == nil or PART == name end
	local function wrong(...) bad += 1 P.say("WRONG", ...) end
	local function ok(yes, ...) if not yes then wrong(...) end return yes end
	local me = People.all[e.player]
	Director.calm = true
	Boat.allowUnfilteredForTest = true
	Boat.calm = true -- (nothing adrift but what's asked for)
	local function clear() for _, w in Brain.all do if not w.companion then Brain.remove(w) end end end
	clear()
	Brain.still = true
	-- with a key, or a thumb on the glass: the stick's the left one's, and everything else has a button
	local L, R, held, down = P.finger(1), P.finger(2), {}, false
	local BUTTON, WAY = { E = "context", V = "shove", Space = "climb" }, { W = { 0, 1 }, S = { 0, -1 }, A = { -1, 0 }, D = { 1, 0 } }
	local glass = e.player.PlayerGui:FindFirstChild("Touch")
	local function key(k, on)
		if not process.env.TOUCH then
			e:key(k, on)
		elseif WAY[k] or k == "LeftShift" then
			held[k] = on
			local x, y, far = 0, 0, if held.LeftShift then 130 else 62
			for n, w in WAY do if held[n] then x += w[1] y += w[2] end end
			local cx, cy = glass.AbsoluteSize.X * 0.2, glass.AbsoluteSize.Y * 0.75
			if (x ~= 0 or y ~= 0) and not down then down = true P.down(L, cx, cy) P.run(0.05) end
			if x ~= 0 or y ~= 0 then P.move(L, cx + x * far, cy - y * far) elseif down then down = false P.up(L) end
		else
			local f = glass[BUTTON[k]]
			if on then ok(f.Visible, k .. " isn't on the screen") P.down(R, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2) else P.up(R) end
		end
	end
	local function tap(k) key(k, true) P.run(0.07) key(k, false) P.run(0.07) end
	-- held down till that's so, or for so long
	local function hold(secs, till)
		local t = 0
		key("E", true)
		while t < secs and not (till and till()) do P.run(0.25) clear() t += 0.25 end
		key("E", false) P.run(0.4)
		return t
	end
	-- so many hours after the county's clock started, which is as good as picking the tide
	local function tide(high)
		local Sea = shared("Sea")
		for h = 24 * 60, 24 * 60 + 800, 5 do
			if high and Sea.level(h) > 2.9 or not high and Sea.level(h) < -2.7 then
				e.workspace:SetAttribute("Began", e.now + 1000 - h)
				break
			end
		end
		P.run(0.2)
	end
	local function verb() local c = Interact.choice return if c then c.verb .. " " .. c.label else "nothing" end
	local function give(name, n) me.counts[name] = n end
	local function bag() People.sendBag(me) P.run(0.15) end
	local function finish(at, name, cracks, hold)
		local fit = {}
		for _, j in Hull.JOBS do fit[j.key] = j.n end
		Boat.restore({ fit = fit, name = name or "SECOND CHANCE", cracks = cracks or 0, hold = hold or {}, at = at })
		P.run(0.2)
	end
	-- stood beside her in the shed, looking at her
	local function beside() P.put(402 - 5.4, 272, 7.45 + 2.95) P.face(V.new(402, 11, 272)) P.run(0.3) end

	if part("finish") then
		beside()
		P.say("empty handed:", verb())
		ok(string.find(verb(), "SHE WANTS"), "she doesn't say what she wants")
		P.shot("bare")
		tap("E") P.run(0.3)
		P.say("told:", Hud.said)
		-- a plank at a time, for as long as you've got them
		me.slots = { People.tool("hammer", 1) } me.hand = 1
		give("plank", 3) give("nails", 30) bag()
		P.say("three planks and a hammer:", verb())
		ok(string.find(verb(), "PLANK"), "three planks and it isn't planks")
		hold(12)
		P.say("after holding it for twelve seconds:", Boat.fit.planks, "on,", me.counts.plank, "planks and", me.counts.nails, "nails left;", verb())
		ok(Boat.fit.planks == 3 and me.counts.plank == 0 and me.counts.nails == 24, "three planks didn't make three")
		P.shot("three planks")
		give("plank", 9) give("tar", 3) give("cord", 8) bag()
		local t = hold(60, function() return Boat.fit.planks >= 12 and Boat.fit.tar >= 3 and Boat.fit.rope >= 8 end)
		P.say("the rest of the planks, the tar and the rope in", t, "seconds;", verb())
		ok(t < 60, "she never got there", Boat.fit.planks, Boat.fit.tar, Boat.fit.rope)
		P.shot("planked")
		me.slots[2] = People.tool("pole", 1)
		give("oar", 2) give("sailcloth", 1) for _, c in Hull.by.lamp.cost do give(c.name, c.count) end bag()
		t = hold(40, function() return Hull.finished(Boat.fit) end)
		ok(Hull.finished(Boat.fit), "she isn't finished", Boat.fit.oars, Boat.fit.mast, Boat.fit.sail, Boat.fit.lamp)
		ok(me.slots[2] == nil, "and the pole's still in your belt")
		P.say("finished:", verb())
		P.shot("finished")
		ok(string.find(verb(), "PAINT"), "nothing about her name")
		tap("E") P.run(0.4)
		ok(Hud.menu, "no panel for her name")
		P.shot("naming")
		local box = e.player.PlayerGui:FindFirstChild("NameBox", true)
		if ok(box, "no box to type in") then
			box.Text = "Second Chance"
			P.press("PAINT IT ON") P.run(0.5)
		end
		P.say("she's called", Boat.name, "and it's", verb())
		ok(Boat.name == "SECOND CHANCE" and not Hud.menu, "the name didn't take")
		P.shot("named")
		P.put(402 + 1.6, 261, 7.45 + 2.95) P.face(V.new(402, 10.6, 264.6)) P.run(0.4) P.shot("her name")
	end

	if part("wall") or part("finish") then
		P.put(402 - 4, 273.6, 7.45 + 2.95) P.face(V.new(402 - 10.6, 12.6, 273.6)) P.run(0.4)
		P.shot("the wall")
	end

	if part("launch") then
		finish() tide(true) clear() beside()
		P.run(0.3)
		P.say("ready:", verb())
		ok(string.find(verb(), "LAUNCH"), "no launching her")
		for i, x in { { -6, 260 }, { 1, 300 }, { 3, 318 } } do
			local w = Brain.spawn("fresh", "fresh_flannel", V.new(402 + x[1], Land.height(402 + x[1], x[2]), x[2]))
			if w then w.t = 1 end
		end
		key("E", true) P.run(1.8) key("E", false)
		ok(Boat.phase == "going", "she hasn't gone", Boat.phase)
		for i = 1, 7 do P.run(1) P.face(Mine.cf.Position) P.run(0.05) P.shot("going " .. i) P.say("z", math.floor(Mine.cf.Z), "y", string.format("%.2f", Mine.cf.Y), Boat.phase, "bits of them:", #Brain.all) end
		ok(Boat.phase == "out", "she never got to the bottom", Boat.phase)
		P.run(3)
		P.say("lying at", string.format("%.1f,%.1f", Boat.x, Boat.z), "moving", string.format("%.2f", Boat.v), "sea", string.format("%.1f", P.sea()))
	end

	-- out on the water, at the tiller, over there
	local function afloat(x, z, yaw)
		tide(true) clear()
		finish({ x or 402, z or 372, yaw or math.pi })
		P.put(Boat.x + 3.5, Boat.z, P.sea() + 1) P.run(0.2)
		e:say(Net.Act, "boat", "board", 1)
		P.run(1.2)
		ok(me.aboard == 1 and Mine.seat == 1 and Body.seat, "you aren't in her", me.aboard, Mine.seat, Body.seat ~= nil)
	end

	if part("sail") then
		afloat(620, 482, math.pi / 2)
		Body.yaw, Body.pitch = math.pi / 2, -0.1 P.run(0.3)
		P.shot("at the tiller")
		Body.pitch = -0.7 P.run(0.3) P.shot("looking down") Body.pitch = -0.1
		local from = V.new(Boat.x, 0, Boat.z)
		key("W", true) P.run(6) P.shot("under way")
		P.say("six seconds of forward:", string.format("%.1f studs, going %.1f", (V.new(Boat.x, 0, Boat.z) - from).Magnitude, Boat.v))
		ok(Boat.v > 10, "she's slow", Boat.v)
		key("LeftShift", true) P.run(4) P.shot("sculling")
		P.say("with the oar:", string.format("%.1f", Boat.v), "effort", string.format("%.2f", Body.effort))
		ok(Boat.v > 12, "the oar does nothing", Boat.v)
		key("LeftShift", false)
		local yaw, view = Boat.yaw, Body.yaw
		key("A", true) P.run(2) P.shot("turning") key("A", false)
		P.say("two seconds of left:", string.format("she's turned %.0f degrees and you've turned %.0f", math.deg(Boat.yaw - yaw), math.deg(Body.yaw - view)))
		ok(Boat.yaw > yaw + 0.3, "left isn't left")
		key("W", false) P.run(3)
		P.say("let go of it:", string.format("%.1f", Boat.v))
		ok(Boat.v > 2.5 and Boat.v < 5, "she doesn't look after herself", Boat.v)
		key("S", true) P.run(3) P.say("back:", string.format("%.1f", Boat.v)) ok(Boat.v < 0.1, "she won't stop", Boat.v) P.run(2) key("S", false)
		local gap = (Mine.cf.Position - Boat.cf.Position).Magnitude
		P.say("where you see her and where she is:", string.format("%.2f", gap))
		ok(gap < 1, "you see her where she isn't", gap)
		-- the front of her, looking back
		P.server("Boat").board(me, 4) P.run(1) Body.yaw = Boat.yaw + 2.9 Body.pitch = -0.15 P.run(0.3) P.shot("from the bow")
		ok(Mine.seat == 4, "you can't change places")
		-- and the oars
		P.server("Boat").board(me, 2) P.run(1) Body.yaw = Boat.yaw Body.pitch = -0.25
		key("W", true) P.run(4) P.shot("rowing") P.say("rowing, from nothing:", string.format("%.1f", Boat.v)) ok(Boat.v > 2.5, "rowing does nothing", Boat.v) key("W", false)
	end
	local function way() local w = Mine.way() return if w then w.verb else "no way out" end

	if part("ashore") or part("ebb") then
		-- everywhere there is to tie up: what's on offer there, and whether you end up where it says
		for _, x in if part("ashore") then {
			{ "the slip", 402, 335, 0, 0, "GET OUT", true }, { "the pier, from the west", 468, 380, math.pi, -math.pi / 2, "GET OUT", true }, { "the pier, from the east", 487.5, 380, math.pi, math.pi / 2, "GET OUT", true },
			{ "the beach", 275, 400, math.pi / 2, math.pi / 2, "GET OUT", true }, { "the Point", 363, 480, math.pi, math.pi, "GET OUT", true },
		} else {
			{ "the rocks off the Point", 431, 548, math.pi / 2, math.pi / 2, "JUMP IN", false }, { "open water", 560, 500, 0, 0, "JUMP IN", true },
			{ "the slip, at low water", 402, 360, math.pi, 0, "GET OUT", false }, { "the flats, at low water", 440, 380, 0, 0, "GET OUT", false },
		} do
			clear()
			finish({ x[2], x[3], x[4] })
			tide(x[7]) P.run(0.6)
			P.put(Boat.x, Boat.z, Boat.cf.Y + 4) e:say(Net.Act, "boat", "board", 1) P.run(1)
			Body.yaw, Body.pitch = x[5], -0.25 P.run(0.5)
			local had = way()
			P.shot(x[1])
			local to = Mine.out and Mine.out.at
			tap("Space") P.run(1.6)
			local off = if to then ((Body.feet - to) * V.new(1, 0, 1)).Magnitude else -1
			P.say(string.format("%-26s %-10s aboard %s, in a seat %s, swimming %s, %.1f from where it said, feet %.1f", x[1], had, tostring(me.aboard), tostring(Body.seat ~= nil), tostring(Body.swimming), off, Body.feet.Y))
			ok(had == x[6], "that isn't what's there", x[1]) ok(me.aboard == nil and not Body.seat, "still in her", x[1]) ok(off >= 0 and off < 2.5, "and you aren't where it said", x[1])
			-- and back in
			if x[6] == "GET OUT" then
				P.face(Mine.cf * V.new(0, 1.5, -2)) P.run(0.4)
				P.say("   and back:", verb()) tap("E") P.run(1)
				ok(me.aboard ~= nil and Body.seat, "there's no getting back in", x[1])
			end
		end
	end

	if part("hold") then
		afloat(560, 482, math.pi / 2)
		me.slots = { People.tool("hammer", 0.7), People.tool("bat", 0.5) } me.hand = 1
		give("plank", 4) give("nails", 20) give("rags", 3) bag()
		Body.yaw, Body.pitch = math.pi / 2, -0.95 P.run(0.4)
		P.say("looking down:", verb())
		ok(string.find(verb(), "HOLD"), "no hold") tap("E") P.run(0.4) P.shot("the hold")
		ok(Hud.menu, "it doesn't open")
		for i, what in { "plank", "nails", 2, "rags" } do e:say(Net.Act, "boat", "stow", what, 1000) P.run(0.2) end
		P.shot("with things in it")
		local function list() local t = {} for _, s in Boat.hold do table.insert(t, s.name .. " " .. s.count) end return table.concat(t, ", ") end
		P.say("in it:", list(), "| on you:", me.counts.plank, me.counts.nails, me.counts.rags, me.slots[2] and me.slots[2].name)
		ok(#Boat.hold == 4 and me.counts.plank == 0 and not me.slots[2], "it isn't all in there")
		e:say(Net.Act, "boat", "fetch", 1) P.run(0.2)
		P.say("one back:", list(), "| planks on you:", me.counts.plank) ok(me.counts.plank == 4, "they didn't come back")
		Hud.shut("Chest") P.run(0.2)
		local was = Boat.describe()
		finish(was.at, "", 0, was.hold)
		P.say("written down and read back:", list()) ok(#Boat.hold == 3, "it lost something")
	end

	if part("trouble") then
		-- into the side of the pier, as hard as she'll go
		afloat(446, 380, -math.pi / 2)
		me.slots = { People.tool("hammer", 0.7) } me.hand = 1 give("plank", 2) give("nails", 9) bag()
		Body.yaw, Body.pitch = -math.pi / 2, -0.1
		key("W", true) P.run(5) key("W", false)
		P.say("into the pier:", Boat.cracks, "cracked, at", string.format("%.1f", Boat.x)) P.shot("cracked")
		ok(Boat.cracks >= 1, "nothing broke") ok(Boat.x < 472.8 - 8, "and she's under it", Boat.x)
		local Boats = P.client("Boat")
		-- look for it
		local found
		for y = 0, 6.2, 0.3 do for _, p in { -0.9, -0.5, -0.2 } do
			if not found then Body.yaw, Body.pitch = y, p P.run(0.12) if string.find(verb(), "MEND") then found = true end end
		end end
		P.say("mending it:", verb())
		if ok(found, "there's no mending it") then
			P.shot("mending")
			hold(4, function() return Boat.cracks == 0 end)
			ok(Boat.cracks == 0 and me.counts.plank == 1 and me.counts.nails == 7, "it isn't mended", Boat.cracks, me.counts.plank, me.counts.nails)
		end
		-- a log
		afloat(600, 482, math.pi / 2) Body.yaw, Body.pitch = math.pi / 2, -0.15
		local l = Boat.adrift(V.new(Boat.x - 24, 0, Boat.z + 1), V.new(1.5, 0, 0))
		e:say(Net.Act, "boat", "board", 4) P.run(2) P.shot("a log")
		local before = l.way
		for _ = 1, 40 do if Interact.second then break end P.run(0.2) end
		P.say("close enough:", Interact.second and Interact.second.verb)
		tap("V") P.run(0.3)
		P.say("shoved it:", tostring(before), "and now", tostring(l.way), "cracks", Boat.cracks) P.shot("shoved it")
		ok((l.way - before).Magnitude > 1, "the shove did nothing to it")
		-- and something with hands
		afloat(560, 482, math.pi / 2)
		give("plank", 4) bag() e:say(Net.Act, "boat", "stow", "plank", 100) P.run(0.2) Hud.shut("Chest") P.run(0.2)
		P.server("Boat").reach(1, 1, -1)
		P.run(1.4)
		local g = Boat.grips[1]
		if ok(g, "nothing took hold of her") then
			P.face(Mine.cf * V.new(g.side * 2.6, 2.4, g.z)) P.run(0.2) P.shot("something's coming up")
			P.run(1.6) P.face(Mine.cf * V.new(g.side * 2.6, 3, g.z)) P.run(0.45) P.shot("it's got hold of her")
			P.say("to shove it off:", Interact.second and Interact.second.verb, "seat", Boats.seat, "grip", g.side, g.z, "choice", Interact.choice and Interact.choice.verb)
			tap("V") P.run(0.4)
			P.shot("and off it goes")
			ok(Boat.grips[1] == nil, "it won't be shoved off")
			ok(#Boat.hold == 1, "it's had the planks")
		end
		local had = Boat.hold[1] and Boat.hold[1].count or 0
		P.server("Boat").reach(1, 1, -1) P.run(14)
		local left = Boat.hold[1] and Boat.hold[1].count or 0
		P.say("left to it:", had, "planks in the hold, and then", left, "and it's", if Boat.grips[1] then "still there" else "gone")
		ok(left < had, "it never took anything")
	end

	if part("screen") then
		-- the Orpheum's, for a sail
		local Stripping, Scrap, Noise = P.server("Stripping"), e:require(Shared.Scrap, "server"), P.server("Noise")
		local it for on, x in Stripping.pieces do if on.Name == "Picture" then it = x end end
		if ok(it, "there's no screen to cut down") then
			local at = it.part.CFrame * V.new(3, -3.5, 5)
			for _, with in { "fists", "hammer", "hatchet" } do P.say(with, Scrap.secs("Picture", with)) end
			me.slots = { People.tool("hatchet", 0.7) } me.hand = 1 me.counts = {} bag()
			P.put(at.X, at.Z, at.Y) clear() P.run(0.4) P.face(it.part.CFrame * V.new(3, -2.6, 0)) P.run(0.4) P.shot("the picture")
			P.say("at it:", verb())
			ok(string.find(verb(), "CUT IT DOWN"), "you can't", verb())
			local loud, was = 0, Noise.emit
			Noise.emit = function(a, level, ...) loud = math.max(loud, level) return was(a, level, ...) end
			hold(9, function() return it.off ~= nil end) P.run(0.4) P.shot("that's had it")
			Noise.emit = was
			ok(it.off and not it.part.Parent and me.counts.sailcloth == 1, "it's not come down", me.counts.sailcloth) ok(loud > 80, "nobody'd have heard it", loud)
			for d = 1, 40 do Stripping.refill(P.server("Director").day + d) end
			ok(it.off, "there's another one")
			local kept = Stripping.describe()
			local n = 0 for _ in kept do n += 1 end
			P.say("loud:", loud, "written down:", n)
		end
	end

	if part("mate") then
		-- with somebody else at the oars; and then with them at the tiller, and you up the front
		afloat(620, 482, math.pi / 2) Body.yaw, Body.pitch = math.pi / 2, -0.12
		local mate = e:join2("Friend") P.run(0.3) if not People.all[mate] then e.cx = "server" People.spawn(mate) end P.run(1)
		local him = People.all[mate]
		local function ride() if him.aboard then him.model.HumanoidRootPart.CFrame = Boat.berth(him.aboard) * CF.new(0, 2.95, 0) end end
		local function go(secs, x, y, row) for _ = 1, math.ceil(secs / 0.1) do ride() if y then Boat.steer(him, x, y, row) end P.run(0.1) end end
		him.model.HumanoidRootPart.CFrame = CF.new(Boat.x, Boat.cf.Y + 4, Boat.z) P.run(0.2)
		Boat.board(him, 2) go(1) P.say("who's where:", me.aboard, him.aboard) ok(him.aboard == 2, "they aren't in her", him.aboard)
		P.shot("the two of you")
		key("W", true) go(3.5) local alone = Boat.v go(3.2, 0, 1, true) local both = Boat.v P.shot("rowing") go(0.5, 0, 1, true) P.shot("and the other way") key("W", false)
		P.say("your tiller:", string.format("%.1f", alone), "and with them at the oars", string.format("%.1f", both)) ok(both > alone + 2, "the oars do nothing")
		-- and now they've got the tiller
		e:say(Net.Act, "boat", "board", 3) go(0.8) ok(me.aboard == 3, "you can't change places", me.aboard)
		Boat.board(him, 1) ok(him.aboard == 1, "nor can they")
		Body.yaw, Body.pitch = Boat.yaw + math.pi, -0.1 go(1.2, 0.8, 1) Body.yaw = Boat.yaw + math.pi go(0.1, 0.8, 1) P.shot("looking back at the tiller")
		ok(Boat.v > 3 and math.abs(Boat.w) > 0.05, "they can't steer her", Boat.v, Boat.w)
		Boat.cracks = 3 go(0.3, 0, 0) P.shot("and she's cracked")
		-- they're gone, and so's anybody at the tiller
		e:leave2() P.run(1) ok(Boat.seats[1] == nil and me.aboard == 3, "they're still there") P.say("on her own:", string.format("%.1f", Boat.v))
	end

	if part("dog") then
		-- and the dog comes too
		local Dogs = P.server("Dogs")
		local Herd = P.client("Herd")
		Brain.still = false
		finish({ 402, 346, 0 }, "MARGARET", 0) tide(true) P.put(402, 334, 4.2) clear() P.run(0.5)
		local dog = Dogs.spawn("mastiff", "tan", me.pos + V.new(3, 0, -2), false, e.player, 338)
		Dogs.active[e.player], Dogs.kennel[e.player] = dog, {}
		local function off() local o = Herd.all[dog.w.id] local m = Mine.cf * Hull.DOGS[1] return if o then (o.pos - m).Magnitude else 99, o end
		P.run(3) P.say("waiting on the slip:", dog.w.mood, string.format("%.1f", (dog.w.pos - me.pos).Magnitude))
		e:say(Net.Act, "boat", "board", 1) P.run(0.2)
		ok(dog.berth == 1, "it isn't coming") Body.yaw, Body.pitch = Boat.yaw, -0.2
		P.run(0.15) P.shot("in it goes") P.run(1.6) P.shot("sat in the bow")
		local d, o = off() P.say("in her:", dog.berth, "off by", d, "mood", o and o.mood) ok(d < 0.1, "it's not where it should be", d)
		afloat(620, 482, math.pi / 2) Body.yaw, Body.pitch = math.pi / 2, -0.2
		local worst = 0
		key("W", true) for _ = 1, 50 do P.run(0.1) worst = math.max(worst, (off())) end P.shot("under way") key("D", true) for _ = 1, 20 do P.run(0.1) worst = math.max(worst, (off())) end key("D", false) key("W", false)
		P.say("seven seconds of that: off by", string.format("%.2f", worst), "feet", string.format("%.2f", o.hoof.body.legs[1].at.Y - Mine.cf.Y)) ok(worst < 0.1, "it slides about") ok(dog.berth == 1, "it's gone")
		local legs = 0 for _, l in o.hoof.body.legs do legs = math.max(legs, ((l.at - o.pos) * V.new(1, 0, 1)).Magnitude) end ok(legs < 4, "its feet were left behind", legs)
		P.face(o.pos + V.new(0, 1.5, 0)) P.run(0.3) P.shot("as it is now")
		P.server("Boat").reach(1, 1, -1) P.run(1.5) P.face(o.pos + V.new(0, 1.5, 0)) P.shot("it knows") Boat.fend(me, V.new(1, 0, 0)) clear() P.run(0.5)
		afloat(402, 335, 0) Body.yaw = 0 P.run(1) tap("Space") P.run(2.5)
		P.say("out again:", dog.berth, "from you", string.format("%.1f", (dog.w.pos - me.pos).Magnitude), "drawn", o.ride ~= nil, tostring(o.pos - dog.w.pos)) P.face(o.pos + V.new(0, 1.5, 0)) P.run(0.2) P.shot("and out again")
		ok(not me.aboard and not dog.berth and (dog.w.pos - me.pos).Magnitude < 14, "it's still in there") ok(not o.ride and not o.deck, "it's still drawn in there")
		-- left on the quay, and you've gone
		dog.w.pos = V.new(402, 7.4, 285) afloat(560, 482, math.pi / 2) P.run(9) P.say("left behind:", dog.berth) ok(dog.berth, "it never caught you up")
		Dogs.order(me, "stay") afloat(402, 335, 0) P.run(0.5) tap("Space") P.run(2) ok(dog.berth, "it was told to stay there")
		Dogs.order(me, "heel") P.run(1.5) ok(not dog.berth, "and now it won't come")
	end

	if part("chart") then
		for z = tonumber(process.env.Z0) or 180, tonumber(process.env.Z1) or 470, 10 do
			local row = {}
			for x = tonumber(process.env.X0) or 130, tonumber(process.env.X1) or 700, 10 do local h = Hull.ground(x, z) + Hull.DRAFT - 3.1 table.insert(row, if h > 4 then "#" elseif h > 0 then "+" elseif h > -2 then "." else " ") end
			P.say(string.format("%4d ", z) .. table.concat(row))
		end
	end

	if part("fool") then
		-- somebody who can't steer, for hours and hours, tide after tide: she's never on the land, never out of the bay, never stuck for
		-- good, and nobody's ever anywhere but in her
		local HOURS = tonumber(process.env.HOURS) or 30 -- (of the county's)
		local s = (tonumber(process.env.SEED) or 1) * 7919 + 17
		local function rnd() s = (s * 48271) % 2147483647 return s / 2147483647 end
		Boat.onLost = nil -- (and the fog doesn't go anywhere but round. Where it does go's another story: ellery, and tests/save)
		afloat(440, 440, 0)
		local Terms = shared("Day")
		local dt, x, y, row, next_, far, hard = 0.1, 0, 1, false, 0, 0, 0
		local still, longest, worst, was, mended = 0, 0, -9, V.new(Boat.x, 0, Boat.z), 0
		local lowX, highX, lowZ, highZ, rounds, tell = 1e9, -1e9, 1e9, -1e9, 0, Net.Tell
		local secs = HOURS * Terms.CYCLE / 24
		local sat, since = was, 0
		-- (nothing in the bay that she could run into goes anywhere, so it's all looked up the once)
		local all = {}
		for _, p in e.wrap(e.workspace):GetPartBoundsInBox(CF.new(480, 6, 490), V.new(700, 200, 560)) do
			if p.CanCollide and p.Anchored and not p:IsDescendantOf(Boat.model) then local c = p.CFrame.Position table.insert(all, { p, c.X, c.Y, c.Z, p.Size.Magnitude }) end
		end
		e.near = function(cf, size)
			local c, out = cf.Position, {}
			local x0, y0, z0, r = c.X, c.Y, c.Z, size.Magnitude
			for _, o in all do local u, v, w = o[2] - x0, o[3] - y0, o[4] - z0 if u * u + v * v + w * w < ((r + o[5]) / 2) ^ 2 then table.insert(out, o[1]) end end
			return out
		end
		local real = os.clock()
		for i = 1, math.floor(secs / dt) do
			e.now += dt
			next_ -= dt
			if next_ <= 0 then
				next_ = 1 + rnd() * 9
				x, y, row = rnd() * 2 - 1, if rnd() < 0.7 then 1 else rnd() * 2 - 1, rnd() < 0.5
				if rnd() < 0.2 then x = 0 end
			end
			if Boat.cracks > 0 and rnd() < 0.002 then Boat.cracks -= 1 mended += 1 end
			Boat.steer(me, x, y, row)
			Boat.step(dt)
			local at = V.new(Boat.x, 0, Boat.z)
			if Boat.lost > 0 and (at - was).Magnitude > 30 then rounds += 1 end
			far += math.min((at - was).Magnitude, 5)
			lowX, highX, lowZ, highZ = math.min(lowX, at.X), math.max(highX, at.X), math.min(lowZ, at.Z), math.max(highZ, at.Z)
			local sea = shared("Sea").now()
			local over = Hull.shoal(Boat.x, Boat.z, Boat.yaw, sea)
			if over > worst and not Boat.aground then worst = over end
			if over > 6.6 then wrong("she's up on the land", at, string.format("%.1f", over)) break end
			if at.X > 760 or at.X < 200 or at.X < 288 and at.Z < 340 or at.Z < 285 or at.Z > 700 then wrong("she's out of the bay", at) break end
			if Boat.cf.Y < sea - 2 and not Boat.aground or Boat.cf.Y ~= Boat.cf.Y then wrong("she's under it", at, Boat.cf.Y) break end
			if me.aboard ~= 1 or Boat.seats[1] ~= me then wrong("nobody's in her", i) break end
			-- (on the mud, or in a hollow in it with the tide out, there's nothing for it but wait; but not once there's water under her)
			if (at - was).Magnitude < 0.004 and over < -0.5 then still += dt else if still > longest then longest = still end still = 0 end
			if still > 60 then wrong("she's stuck", at, string.format("yaw %.2f, %.1f of water to spare, v %.2f, keel %.1f", Boat.yaw, -over, Boat.v, Boat.cf.Y))
				for _, p in e.near(Boat.cf, V.new(9, 12, 19)) do local l = Boat.cf:PointToObjectSpace(p.CFrame.Position) P.say(string.format("      by %s: %.1f, %.1f, %.1f off her; %.1f x %.1f x %.1f", p:GetFullName(), l.X, l.Y, l.Z, p.Size.X, p.Size.Y, p.Size.Z)) end
				break
			end
			if (at - sat).Magnitude > 5 then sat, since = at, i end
			if (i - since) * dt > 1.6 * 12.42 * Terms.CYCLE / 24 then wrong("she's been there for more than a tide, whatever they do", at, string.format("yaw %.2f, %.1f of water to spare", Boat.yaw, -over)) break end
			was = at
			if process.env.TRACE and i % (tonumber(process.env.EACH) or 150) == 0 then P.say(string.format("%5d  x %.0f z %.0f yaw %.2f v %.1f; cracks %d, sea %.1f, shoal %.1f%s", i, at.X, at.Z, Boat.yaw, Boat.v, Boat.cracks, sea, over, if Boat.aground then ", aground" else "")) end
		end
		P.say(string.format("%d hours of it, %d ft, %d times into the fog, %d planks mended; x %.0f to %.0f, z %.0f to %.0f; stuck for %.0f s at most; %.0f s", HOURS, far, rounds, mended, lowX, highX, lowZ, highZ, longest, os.clock() - real))
		e.near = nil
		ok(far > 1000, "that's no sort of a try")
	end

	if part("cross") then
		-- the test panel's button, and what you see of going from one server to another. (Whether anything's lost on the way is tests/save's)
		afloat(480, 528, 0.3)
		local Panel, Cross = P.client("Command"), P.client("Crossing")
		e.player.Chatted:Fire("/command") P.run(0.6) ok(Panel.open, "the panel isn't open")
		P.press("WORLD") P.run(0.3)
		local b = P.has("TEST THE CROSSING (2 MINUTES)") ok(b, "no button")
		if b then e.wrap(b).Parent.CanvasPosition = P.V2.new(0, math.max(0, b.Position.Y.Offset - 120)) end
		P.run(0.3) P.shot("the panel")
		local calls = 0
		e.teleport = function() calls += 1 error("772: it's full") end
		ok(P.press("TEST THE CROSSING (2 MINUTES)"), "it isn't there to press") e.player.Chatted:Fire("/command")
		P.run(0.9) P.shot("it's coming in") P.run(1.2) P.shot("into the fog")
		ok(Cross.thick == 1 and e.carried and e.carried.Name == "InTheFog", "it isn't over your eyes")
		P.run(3.6 + 1.5) P.shot("and back") P.run(1.5) P.shot("put back") ok(calls == 3 and Cross.thick == 0 and me.aboard == 1, "you aren't where you were", calls, Cross.thick)
		P.run(4)
		Cross.there({ took = { 11.3 }, things = 82, missing = {} }) P.run(1) P.shot("the other side")
		P.run(9) Cross.off() P.run(1.5) ok(not e.player.PlayerGui:FindFirstChild("OtherSide"), "that's still up")
		Cross.home({ took = { 11.3, 14.8 }, things = 82, missing = {}, same = true }) P.run(1) P.shot("home") P.run(1.6) P.shot("home, and clear")
		Hud.shut() P.run(0.2) Cross.home({ took = { 11.3, 14.8 }, things = 80, missing = { "plank 2", "boat tar 1", "dog shepherd 1" }, same = false }) P.run(0.4) P.shot("and if it doesn't work")
	end

	if PART == "button" then
		-- the one on the test panel that goes there without the two hours of it: pressed, from wherever you are, and who's sent where
		local Panel, up = P.client("Command"), process.env.COUNTY == "ellery"
		local label, to, went = if up then "GO HOME TO THE COAST" else "GO TO ELLERY", nil, 0
		if not up then P.put(4, 120) P.run(0.5) end
		e.player.Chatted:Fire("/command") P.run(0.6) ok(Panel.open, "the panel isn't open")
		P.press("WORLD") P.run(0.3)
		local b = P.has(label) ok(b, "no button")
		if b then e.wrap(b).Parent.CanvasPosition = P.V2.new(0, math.max(0, b.Position.Y.Offset - 120)) end
		P.run(0.3) P.shot("the button")
		e.teleport = function(list, _, data) went, to = #list, data return {} end
		ok(P.press(label), "it isn't there to press") P.run(3)
		ok(went == 1 and to and to.county == (if up then "coast" else "ellery"), "it didn't send you", went, to and to.county)
		P.say("sent", went, "to", to and to.county, "; not a test:", to and to.trip and not to.trip.test) ok(to and to.trip and not to.trip.test, "it'll bring you straight back")
	end

	if part("fog") then
		afloat(446, 540, math.pi) Body.yaw, Body.pitch = math.pi, -0.05
		P.shot("by the buoy")
		key("W", true) P.run(4) P.shot("into it") local lost
		for i = 1, 40 do P.run(0.5) if Boat.lost > 0 and not lost then lost = true P.shot("nothing") end if lost and Boat.lost == 0 then break end end
		key("W", false) P.run(2.5)
		P.say("come out at", string.format("%.0f,%.0f", Boat.x, Boat.z), "facing", string.format("%.0f", math.deg(Boat.yaw)))
		ok(lost, "you never got lost") ok(Boat.z < 600 and math.abs(Boat.yaw) < 0.6, "that isn't the way back")
		Body.yaw = Boat.yaw P.run(0.3) P.shot("back again")
		key("W", true) P.run(5) P.shot("and there it is") key("W", false)
	end
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
