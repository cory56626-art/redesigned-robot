-- The foghorn: with nothing to put in it, with a can, while it's going, and what there is once it's stopped. PART=swell: on a
-- night when they all come. PART=woods: them that climb, a long way off from it
return function(P)
	local e, V = P.e, P.V
	local CF = require("@lune/roblox").CFrame
	local rs = e.game:GetService("ReplicatedStorage")
	local Body, Hud, Goal, Interact, Ear, Blast = P.client("Body"), P.client("Hud"), P.client("Goal"), P.client("Interact"), P.client("Ear"), P.client("Horn")
	local Brain, Director, Harbour, People, Horn, Night, World = P.server("Brain"), P.server("Director"), P.server("Harbour"), P.server("People"), P.server("Horn"), P.server("Swell"), P.server("World")
	local Day, Rules, Land, Footing = e:require(rs.Shared.Day, "server"), e:require(rs.Shared.Horn, "server"), e:require(rs.Shared.Land, "server"), P.server("Footing")
	local me = People.all[e.player]
	local FLAT = V.new(1, 0, 1)
	local bad = 0
	local function want(ok, what, ...) if not ok then bad += 1 P.say("WRONG", what, ...) end end
	local function to(day, hour)
		Director.began = e.now + 1000 - Day.when(day, hour)
		e.workspace:SetAttribute("Began", Director.began)
		P.run(1.2)
	end
	local function clear() e.cx = "server" for _, w in Brain.all do Brain.remove(w) end end
	local function deep(w) return Footing.deep(w.pos, w.pos.Y) end
	local played, play = {}, Ear.play
	Ear.play = function(name, where, o) played[name] = (played[name] or 0) + 1 return play(name, where, o) end

	local part = require("@lune/process").env.PART or "sound"
	if part == "sound" then
	-- the rules of it
	want(Rules.blast(0) == 0 and Rules.blast(3.3) == 1 and Rules.blast(3.2 + 13.6) == 2 and Rules.blast(75) == Rules.BLASTS, "when each of them comes")
	want(Rules.at(Rules.BLASTS) + 5 < Rules.LONG, "the last one's over before it is")
	want(Rules.callers(0, 1) == 1 and Rules.callers(40, 4) == 4, "how many come up")
	want(World.spares.fuel ~= nil, "there's a can at Dunmore's")
	local cans = 0
	for _, x in e.workspace.World.Items:GetChildren() do if x:GetAttribute("Item") == "fuel" then cans += 1 local at = x.CFrame.Position P.say("a can at", string.format("%.0f, %.1f, %.0f", at.X, at.Y, at.Z), Land.country(at)) end end
	want(cans == 2, "two to be found", cans)

	Director.calm = true
	to(3, 20.6)
	clear()
	local lever = Harbour.lever
	P.put(375.4, 549.6)
	P.face(lever.CFrame.Position)
	P.run(1)
	want(lever:GetAttribute("Ready") == true, "there's air in it")
	local c = Interact.choice
	want(c and c.key == "horn" and c.verb == "NO FUEL", "dry", c and c.verb)
	P.shot("nothing to put in it", 74)
	e.cx = "server"
	People.give(me, "fuel", 2)
	People.sendBag(me)
	P.run(0.5)
	c = Interact.choice
	want(c and c.key == "horn" and c.verb == "SOUND IT", "with a can", c and c.verb)

	-- some of them about: two up here with you and after you, two in the harbour, one that's blind, and one up in the town
	e.cx = "server"
	local ws, hits = {}, 0
	Brain.hurt = (function(was) return function(p, w, ...) if not w.free and w.kind ~= "dowser" then hits += 1 P.say("hit by", w.kind, w.state, w.called ~= nil) end return was(p, w, ...) end end)(Brain.hurt)
	local function bring(them)
		e.cx = "server"
		for name, a in them do ws[name] = Brain.spawn(a[1], a[2], V.new(a[3], Land.height(a[3], a[4]) + 0.1, a[4])) end
	end
	bring({ here = { "fresh", "fresh_fisher", 366, 530 }, there = { "resident", "resident_logger", 392, 536 }, blind = { "dowser", "dowser_usher", 360, 480 } })
	me.hp, me.bornAt = 100, -99
	e:key("E", true)
	P.run(1.1)
	P.shot("pouring", 74)
	P.run(1.4)
	P.shot("the lever", 74)
	P.run(0.9)
	e:key("E", false)
	want(Horn.going and Director.called, "it's going")
	want(me.counts.fuel == 1, "it took a can", me.counts.fuel)
	want(lever:GetAttribute("Ready") == false, "and all its air")
	local before
	P.run(3)
	-- (nothing's ever about that far from anybody: so not till it's sounded)
	bring({ quay = { "fresh", "fresh_denim", 420, 262 }, street = { "crusted", "crusted_pumps", 500, 262 }, town = { "fresh", "fresh_nurse", 470, 180 } })
	-- (one with its light, that's after you already)
	local Searchers = P.server("Searchers")
	local m = Searchers.raise(V.new(396, Land.height(396, 540), 540), V.new(-1, 0, 0))
	Searchers.rouse(m, me)
	ws.light = m.w
	Horn.step(1)
	P.run(0.5)
	want((played.Horn or 0) == 1, "the first of it", played.Horn)
	want(Blast.going and Goal.key == "horn", "what it says to do", Goal.key)
	P.shot("the first of it", 74)
	e.cx = "server"
	for name, w in ws do want((w.called ~= nil) == (name ~= "blind"), "who hears it", name) end
	before = hits
	me.hp = 100
	Director.calm = false
	-- walk about among them
	P.put(370, 520)
	local met, closest = 0, 1e9
	for i = 1, 60 do
		P.run(1)
		e.cx = "server"
		if Horn.going then
			for name, w in Brain.all do
				local d = ((w.pos - me.pos) * FLAT).Magnitude
				closest = math.min(closest, d)
				if (w.called or w == ws.light) and (w.state == "hunt" or w.state == "attack") then met += 1 P.say("after you:", w.kind, w.state) end
			end
		end
		if i % 12 == 0 then
			local n, wet, near = 0, 0, 0
			for _, w in Brain.all do if not w.dead then n += 1 if deep(w) > 0.4 then wet += 1 end if ((w.pos - Land.POINT) * FLAT).Magnitude < 130 then near += 1 end end end
			P.say(string.format("%d s: %d about, %d by the Point, %d in the water, tide %.1f, tally %s", i, n, near, wet, P.sea(), Goal.key))
			for name, w in ws do P.say("  ", name, w.state, string.format("%.0f, %.1f, %.0f deep %.1f", w.pos.X, w.pos.Y, w.pos.Z, deep(w)), if w.called then "called" else "") end
			P.put(370, 506)
			P.face(V.new(372, 0, 470))
			P.run(0.2)
			P.shot("from the top of the path " .. i, 150)
			P.shots:take(CF.lookAt(V.new(350, 26, 508), V.new(384, -2, 470)), 74, "the water " .. i, 160)
		end
	end
	want(hits == before, "nobody laid a hand on you", hits - before)
	want(met == 0, "nor thought of it", met)
	want(ws.here.pos.Y < 8, "it came down off the top", ws.here.pos)

	-- hit one, and it remembers you
	e.cx = "server"
	local w = ws.here
	P.put(w.pos.X + 3, w.pos.Z)
	P.face(w.pos)
	P.run(0.5)
	e.cx = "server"
	want(w.called ~= nil and not w.dead, "still stood there")
	Brain.struck(w, "chest", 6, V.new(0, 0, -3), 6, e.player)
	P.run(1.5)
	want(w.called == nil and (w.state == "hunt" or w.state == "attack" or w.state == "stagger"), "that one's awake, and it's after you", w.state)
	P.say("the one you hit:", w.state)
	if not w.dead then e.cx = "server" Brain.remove(w) end

	-- and it stops
	local n = 0
	while Horn.going and n < 40 do P.run(0.5) n += 1 end
	P.run(1)
	want(not Horn.going and not Blast.going, "it stops")
	want((played.Horn or 0) == Rules.BLASTS, "how many of them there were", played.Horn)
	e.cx = "server"
	local up = 0
	for _, x in Brain.all do want(x.called == nil, "nobody's still listening", x.kind) if x.state == "curious" or x.state == "hunt" then up += 1 end end
	P.say("coming up to see:", up)
	want(m.w.dead or m.stage == "walk" or m.stage == "round", "the one with the light's gone back to looking", m.stage, m.w.state)
	if not m.w.dead then Brain.remove(m.w) end -- (what that one does to you after is its own story)
	want(up >= 1, "somebody comes to see")
	want(Director.quiet(), "and it's quiet for a while", Director.emptied, e.now + 1000 - Director.began)
	want(not Horn.sound(e.player), "there's no more air in it")
	P.put(375.4, 549.6)
	P.face(lever.CFrame.Position)
	P.run(1.5)
	c = Interact.choice
	want(c and c.key == "horn" and c.verb == "NO AIR LEFT", "spent", c and c.verb)
	P.shot("spent", 74)
	for i = 1, 25 do me.hp = 100 P.run(1) end
	local about = 0
	for _, x in Brain.all do if not x.dead then about += 1 P.say("  left:", x.kind, x.state, string.format("%.0f, %.1f, %.0f", x.pos.X, x.pos.Y, x.pos.Z)) end end
	P.shot("afterwards", 74)
	local laid = Director.laid()
	want(laid.horn == 3 and laid.quiet > Day.when(3, 20.6), "it's written down", laid.horn, laid.quiet)
	-- (somebody who's left and come back to it finds it the same)
	local at = e.now + 1000 - Director.began
	Director.horned, Director.emptied = 0, 0
	Director.lay(laid, at)
	want(Director.horned == 3 and Director.quiet(), "and read back", Director.horned, Director.emptied)
	Director.horned, Director.emptied = 0, 0
	Director.lay(laid, laid.quiet + 60)
	want(Director.horned == 3 and Director.emptied == 0, "but not for ever", Director.horned, Director.emptied)
	Director.lay(laid, at)
	Director.calm = true
	clear()
	to(4, 11)
	want(lever:GetAttribute("Ready") == false, "not by the morning")
	to(4, 13)
	want(lever:GetAttribute("Ready") == true, "by noon")
	want(not Director.quiet(), "and they're back")

	elseif part == "woods" then
	-- a long way off, in the trees: one that's come down after you, and one that's still up there
	local Climbers, Logging = P.server("Climbers"), P.server("Logging")
	Director.calm = true
	to(3, 20.6)
	clear()
	local trees = {}
	for _, t in Logging.trees do if t.cut == 0 and Climbers.suits(t) and Land.country(t.root) == "woods" then table.insert(trees, t) end end
	local first = trees[1]
	table.sort(trees, function(a, b) return (a.root - first.root).Magnitude < (b.root - first.root).Magnitude end)
	local second for _, t in trees do if (t.root - first.root).Magnitude > 16 then second = t break end end
	local mid = (first.root + second.root) / 2
	P.put(mid.X, mid.Z)
	P.face(first.root)
	P.run(1)
	e.cx = "server"
	me.bornAt = -99
	Director.calm = false
	local up, down = Climbers.add(first, 9), Climbers.add(second, 9)
	local u, d = Climbers.all[up.id], Climbers.all[down.id]
	Climbers.rouse(d, me, "for the story")
	for _ = 1, 8 do me.hp = 100 P.run(0.5) end
	P.say("before it:", up.state, u.mode, down.state, d.mode)
	want(d.mode == "ground" and (down.state == "hunt" or down.state == "attack"), "it's down, and after you", down.state, d.mode)
	e.cx = "server"
	want(Horn.sound(e.player), "sounded, from the other end of the county")
	for _ = 1, 9 do me.hp = 100 P.run(0.5) end
	want(down.called ~= nil, "it's called", down.state)
	want(up.called == nil and up.aloft ~= nil, "and that one's holding on", up.state)
	local hits = 0
	Brain.hurt = (function(was) return function(p, w, ...) if not w.free then hits += 1 P.say("hit by", w.kind, w.state, w.called ~= nil) end return was(p, w, ...) end end)(Brain.hurt)
	local from, high = down.pos, u.high
	for i = 1, 40 do
		me.hp = 100
		P.put(mid.X + math.sin(i) * 6, mid.Z + math.cos(i) * 6)
		P.run(1)
		if i % 10 == 0 then P.say(i, "up:", up.state, u.mode, string.format("%.1f", u.high), "down:", down.state, d.mode, string.format("%.0f, %.0f", down.pos.X, down.pos.Z)) end
	end
	want(hits == 0, "nobody laid a hand on you", hits)
	want(u.mode == "up" and math.abs(u.high - high) < 0.1, "it hasn't stirred", u.mode, u.high)
	want((down.pos - from).Magnitude > 60, "it's well on its way", (down.pos - from).Magnitude)
	e.cx = "server"
	Horn.stop()
	for _ = 1, 24 do me.hp = 100 P.run(0.5) end
	P.say("after it:", up.state, u.mode, down.state, d.mode)
	want(u.mode ~= "up" or u.rest ~= nil, "and it's got its wits back")

	else
	-- on a night when they all come
	P.put(375.4, 549.6)
	P.face(Harbour.lever.CFrame.Position)
	e.cx = "server"
	Director.houses[1].state = "sealed"
	me.counts.fuel = 0
	to(7, 20.4)
	P.run(14)
	to(7, 20.98)
	clear()
	Director.calm = false
	local from = P.clock
	while Night.phase ~= "wave" and P.clock - from < 25 do me.hp = 100 P.run(0.5) end
	want(Night.phase == "wave", "they're coming", Night.phase)
	for _ = 1, 14 do me.hp = 100 P.run(1) end
	local all, sent = Night.all, Night.sent
	e.cx = "server"
	want(Horn.sound(e.player), "sounded in the middle of it")
	P.run(1)
	want(Night.phase == "in", "that's them called off", Night.phase)
	P.say("there were", all, "to come and", sent, "had; next at", e.workspace:GetAttribute("SwellNext"))
	me.hp = 100
	local hits, before = 0, 0
	Brain.hurt = (function(was) return function(p, w, ...) if not w.free then hits += 1 P.say("hit by", w.kind, w.state, w.called ~= nil) end return was(p, w, ...) end end)(Brain.hurt)
	for i = 1, 70 do P.run(1) if i == 6 then before = hits end end
	want(hits == before, "and nobody lays a hand on you", hits - before)
	P.shot("on the seventh night", 74)
	P.say("phase", Night.phase, Hud.hinting)
	from = P.clock
	while Night.phase == "in" and P.clock - from < 60 do me.hp = 100 P.run(0.5) end
	P.say("they're back after", string.format("%.0f s", P.clock - from), Night.all, "of them")
	want(Night.phase == "wave" and Night.wave == 1 and Night.all < all and Night.all > 0, "half of them come back", Night.phase, Night.all, all)
	end
	P.say(if bad == 0 then "all as it should be" else bad .. " wrong")
end
