-- The dogs you've left at home. PART: patrol, breakin, outside, sleep, swap, away. HOUSE: which (1: the farmhouse). MANY: how
-- many are at home. KIND: what gets in
local process = require("@lune/process")
return function(P)
	local e, V = P.e, P.V
	local People, Brain, Dogs, Director = P.server("People"), P.server("Brain"), P.server("Dogs"), P.server("Director")
	local HouseDogs, DogSense, Openings, Lunge = P.server("HouseDogs"), P.server("DogSense"), P.server("Openings"), P.server("Lunge")
	local Nav = e:require(e.game:GetService("ReplicatedStorage").Shared.Nav, "server")
	local wrong = 0
	local function want(ok, what, ...) if not ok then wrong += 1 P.say("WRONG: " .. what, ...) end end
	local FLAT, UP = V.new(1, 0, 1), V.new(0, 1, 0)
	local function flat(a, b) return ((a - b) * FLAT).Magnitude end
	local part, house, many = process.env.PART or "patrol", tonumber(process.env.HOUSE or "1"), tonumber(process.env.MANY or "1")
	Director.calm = true
	for _, w in Brain.all do Brain.remove(w) end
	local me = People.all[e.player]
	me.hp, me.bornAt, me.graced = 1e5, -100, -100
	local dogs = { { uid = "one", name = "Duke", breed = "mastiff", coat = "tan", seed = 101, active = true, trust = 0.7, hp = 120 }, { uid = "two", name = "Lark", breed = "hound", coat = "tan", seed = 203, trust = 0.6, hp = 70 } }
	if many > 1 then table.insert(dogs, { uid = "three", name = "Moss", breed = "shepherd", coat = "grey", seed = 307, trust = 0.5, hp = 90 }) end
	Dogs.arrive(e.player, { dogs = dogs })
	local function guards()
		local out = {}
		for _, d in Dogs.all do if d.guard then table.insert(out, d) end end
		table.sort(out, function(a, b) return a.uid < b.uid end)
		return out
	end
	want(Director.keep(house) ~= false, "kept")
	local bed = People.beds[house]
	local function inside(n)
		for _, h in Nav.houses do
			if h.id == house then local r = h.plan.rooms[n] return h.cf * V.new((r.x0 + r.x1) / 2, 0, (r.z0 + r.z1) / 2) end
		end
	end
	local at = bed.Position + bed.LookVector * 5
	P.put(at.X, at.Z, bed.Position.Y + 2.2) P.run(1)
	P.say("home", me.cell, "bed", Nav.near(bed.Position))
	local t0 = P.clock
	repeat P.run(0.25) until #guards() == many or P.clock - t0 > 40
	want(#guards() == many, "there's a dog at home", #guards())
	P.say(string.format("%d at home after %.1f s", #guards(), P.clock - t0))
	if #guards() == 0 then return end
	local d = guards()[1]
	Dogs.order(me, "stay") -- the other one keeps out of it
	local function where(g) return string.format("%s in %d %s/%s, %s", g.name, g.w.cell % 100, g.guard and g.guard.doing or "with you", g.guard and g.guard.next or "", g.w.mood) end
	local function look(name, g)
		if not process.env.SHOTS then return end
		g = g or d
		local CF, best, most = P.CF, nil, -1
		for a = 0, 15 do
			local dir = CF.Angles(0, a * math.pi / 8, 0).LookVector
			for _, far in { 9, 6.5, 4.5 } do
				local eye = g.w.pos + dir * far + UP * 4.2
				local s = far * 0.4 - math.abs(dir:Dot(g.w.face)) * 2
				if s > most and Nav.cell(eye) == g.w.cell and Brain.clear(g.w.pos + UP * 2, eye) then best, most = eye, s end
			end
		end
		if best then P.shots:take(CF.lookAt(best, g.w.pos + UP * 1.4), 64, name, 60, P.sea()) else P.shot(name, 40) end
	end
	if part == "patrol" then
		local secs = tonumber(process.env.SECS or "150")
		local rooms, doing, doorway, close, moved, last, creaks, stuck = {}, {}, 0, 1e9, 0, {}, 0, 0
		local shotAt, t1, slow, steps, told = {}, P.clock, {}, 0, {}
		while P.clock - t1 < secs do
			P.run(0.1)
			for _, g in guards() do
				rooms[g.w.cell] = (rooms[g.w.cell] or 0) + 0.1
				local what = g.guard.doing
				doing[what] = (doing[what] or 0) + 0.1
				local v = last[g] and flat(g.w.pos, last[g]) or 0
				moved += v
				if v < 0.02 and what ~= "go" and what ~= "idle" and DogSense.doorway(g.w.pos, g.w.cell) then
					doorway += 0.1
					if not told[g] or told[g] ~= what .. tostring(g.w.pos) then P.say(g.name, what, "in a doorway in", g.w.cell, "at", g.w.pos, "wanted", g.guard.at, "aside", g.aside ~= nil, g.w.state) told[g] = what .. tostring(g.w.pos) end
				end
				if what == "go" and v < 0.02 then slow[g] = (slow[g] or 0) + 0.1 stuck = math.max(stuck, slow[g])
					if math.abs(slow[g] - 1.5) < 0.05 or math.abs(slow[g] - 6) < 0.05 then P.say(g.name, "stuck", slow[g], "in", g.w.cell, "at", g.w.pos, "to", g.guard.spot, "next", g.guard.next, "till", g.guard.till and g.guard.till - P.clock, "state", g.w.state, "passing", g.w.passing, "legs", #g.w.legs, g.w.leg, "you're", me.pos) for _, o in guards() do if o ~= g then P.say("  and", o.name, o.guard.doing, "at", o.w.pos) end end end
				else slow[g] = 0 end
				last[g] = g.w.pos
				if not g.w.passing then close = math.min(close, flat(g.w.pos, me.pos)) end -- (going by you in a doorway's all right)
				want(Nav.near(g.w.pos) // 100 == house, "it's gone out", g.w.pos)
				if what ~= "go" and what ~= "idle" and not shotAt[what] and P.clock - t1 > 3 and g.w.vel.Magnitude < 0.3 then
					P.run(1.2)
					shotAt[what] = true
					look(g.name .. " " .. what, g)
				end
			end
		end
		local function list(t) local o = {} for k, v in t do table.insert(o, string.format("%s %.0f", tostring(k), v)) end table.sort(o) return table.concat(o, ", ") end
		local n, all = 0, 0
		for _ in rooms do n += 1 end
		for _, h in Nav.houses do if h.id == house then all = #h.plan.rooms end end
		P.say("rooms:", list(rooms), "| doing:", list(doing))
		P.say(string.format("been in %d of %d rooms, walked %.0f, %.1f s stood in a doorway, nearest to you %.1f, longest stuck %.1f s", n, all, moved, doorway, close, stuck))
		want(n >= math.min(all, 2), "gets about", n)
		want(doorway < 2, "keeps out of doorways", doorway)
		want(close > 2, "keeps its distance", close)
		want(stuck < 4, "walks into something", stuck)
		want(moved > secs * 0.3, "moves", moved)
	elseif part == "breakin" then
		local kind = process.env.KIND or "fresh"
		local LOOK = { fresh = "fresh_denim", crusted = "crusted_logger", resident = "resident_farmer", doorman = "doorman" }
		Lunge.luck = tonumber(process.env.LUCK or "")
		local cells = {}
		for _, h in Nav.houses do if h.id == house then for n in h.plan.rooms do table.insert(cells, n) end end end
		local far, spot = -1, nil
		for _, n in cells do
			local q = inside(n)
			q = P.server("Footing").clear(q, V.zero, house * 100 + n, 1)
			if Nav.cell(q) == house * 100 + n and flat(q, d.w.pos) > far and flat(q, me.pos) > 8 then far, spot = flat(q, d.w.pos), q end
		end
		local hp0 = d.hp
		local w = Brain.spawn(kind, LOOK[kind], spot, V.new(0, 0, 1), "wander")
		Brain.become(w, "wander", "idle")
		P.say(kind, "gets into", w.cell, string.format("%.0f from the dog", far))
		local t1, barked, bit, lunged = P.clock, nil, nil, nil
		local hp, shots, last = w.hp, 0, ""
		while P.clock - t1 < 40 and not w.dead and not d.w.dead do
			P.run(0.1)
			if d.guard and d.guard.alarm and not barked then barked = P.clock - t1 end
			if w.hp < hp and not bit then bit = P.clock - t1 look("bites " .. kind) end
			local go = Lunge.on[d.w.id]
			if go and go.what ~= "leap" and not lunged then lunged = go.what P.run(0.6) look("lunge " .. go.what) end
			local s = string.format("%s; it's %s in %d", where(d), w.state, w.cell % 100)
			if s ~= last and process.env.TELL then P.say(s) last = s end
		end
		P.say(string.format("barked %.1f, bit %s, lunged %s; it's %s with %.0f of %.0f, %.0f s; the dog has %.0f of %.0f%s", barked or -1, tostring(bit and math.floor(bit * 10) / 10), tostring(lunged), if w.dead then "dead" else w.state, w.hp, hp, P.clock - t1, d.hp, hp0, if d.guard and d.guard.beaten then ", and it's had enough" else ""))
		want(barked and barked < 1.5, "barks at it", barked)
		want(bit and bit < 9, "goes for it", bit)
		want(not d.w.dead, "it lived")
		if kind == "crusted" or kind == "doorman" then want(lunged, "lunged") end
		if not w.dead then Brain.remove(w) end
		P.run(12)
		P.say("after:", where(d))
		want(d.w.dead or d.w.vel.Magnitude < 12, "calms down")
	elseif part == "outside" then
		local net = e:require(e.game:GetService("ReplicatedStorage").Shared.Net, "server")
		local bark = 0
		local Ear = P.client("Ear")
		local play = Ear.play
		Ear.play = function(what, ...) if what == "DogAlert" then bark += 1 end return play(what, ...) end
		local way
		for _, s in Openings.all do if s.o.house == house and s.o.kind == "door" and (s.way.a == 0 or s.way.b == 0) then way = way or s end end
		local out = Nav.beside(way.way, 0, 6)
		local w = Brain.spawn("fresh", "fresh_denim", out, (way.o.pos - out) * FLAT, "still")
		w.k = table.clone(w.k) w.k.sight, w.k.walk, w.k.run, w.k.bash = 0, 0.01, 0.01, 0
		P.run(2)
		want(bark == 0, "lets sleepers lie", bark)
		Brain.become(w, "wander", "idle")
		P.run(2.5)
		want(bark == 1, "one warning", bark)
		P.run(5) w.interest = 0
		look("waiting at the door")
		P.say(where(d), string.format("%.1f from the door", flat(d.w.pos, way.o.pos)), "facing it", ((way.o.pos - d.w.pos) * FLAT).Unit:Dot(d.w.face))
		want(d.w.cell == (if way.way.a == 0 then way.way.b else way.way.a) and flat(d.w.pos, way.o.pos) < 13, "waits inside the door")
		want(((way.o.pos - d.w.pos) * FLAT).Unit:Dot(d.w.face) > 0.7, "looks at it")
		want(bark == 1, "no more barking", bark)
		Brain.remove(w)
		P.run(9)
		P.say("after:", where(d))
		want(d.guard.wait == nil, "goes back to what it was doing")
	elseif part == "sleep" then
		me.bleed = 0
		local Net = e:require(e.game:GetService("ReplicatedStorage").Shared.Net, "client")
		for _, q in e.workspace.World.Dress:GetChildren() do
			if q:GetAttribute("Bed") and flat(q.CFrame.Position, bed.Position) < 9 and Nav.near(q.CFrame.Position) // 100 == house then
				q:SetAttribute("Searched", true)
				P.put(q.CFrame.Position.X + 4, q.CFrame.Position.Z, bed.Position.Y + 2.2)
				Net.Act:FireServer("bed", e.wrap(q))
				P.run(0.5)
				if me.bed then break end
			end
		end
		want(me.bed ~= nil, "gets into bed")
		local cell = Nav.near(bed.Position)
		local t1 = P.clock
		repeat P.run(0.25) until guards()[1].guard.doing == "door" or P.clock - t1 > 30
		P.run(3)
		local near = 1e9
		for _, way in Nav.ways do if way.kind ~= "window" and (way.a == cell or way.b == cell) then near = math.min(near, flat(way.pos, d.w.pos)) end end
		look("by the bedroom door")
		P.say(where(d), string.format("%.1f from the bedroom door, after %.0f s", near, P.clock - t1))
		want(d.guard.doing == "door", "settles", d.guard.doing)
		want(near < 9, "by the door", near)
		want(not DogSense.doorway(d.w.pos, d.w.cell), "not in it")
		P.run(12)
		P.say(where(d))
		want(me.bed ~= nil, "in bed all that time")
		Net.Act:FireServer("rise")
		P.run(4)
		want(d.guard.doing ~= "door", "gets up when you do", d.guard.doing)
	elseif part == "swap" then
		local first, before = Dogs.active[e.player], 0
		Dogs.order(me, "heel") P.run(6)
		P.say("active", where(first))
		for _ in Dogs.all do before += 1 end
		want(Dogs.change(me, first.w.id, false), "swapped")
		P.run(1)
		want(Dogs.active[e.player].uid ~= first.uid and first.guard ~= nil and not first.w.dead, "they've changed places")
		local n = 0
		for _ in Dogs.all do n += 1 end
		want(n == before, "no more dogs than there were", n)
		P.run(6)
		P.say("active", where(Dogs.active[e.player]), "|", where(guards()[1]))
		want(flat(Dogs.active[e.player].w.pos, me.pos) < 14, "comes to you")
		local page = {}
		guards()[1].hp -= 20 guards()[1].w.hp = guards()[1].hp
		Dogs.fill(e.player, page)
		want(#page.dogs == many + 1, "all saved", #page.dogs)
		for _, s in page.dogs do P.say(s.uid, s.hp, s.active) end
		want(Dogs.change(me, Dogs.active[e.player].w.id, true), "let go")
		P.run(3)
		want(Dogs.active[e.player] ~= nil and #guards() == many - 1, "the other takes its place", #guards())
		-- the one with you dies: the one at home gets up
		if many > 1 then
			local a = Dogs.active[e.player]
			Brain.struck(a.w, "chest", 999, V.zero, 0, nil)
			P.run(1)
			want(Dogs.active[e.player] and Dogs.active[e.player].uid ~= a.uid and #guards() == 0, "takes over", #guards())
		end
	elseif part == "away" then
		d.hp -= 25 d.w.hp = d.hp
		local hp = d.hp
		Dogs.order(me, "heel")
		P.put(at.X + 170, at.Z + 40) P.run(1.5)
		want(#guards() == 0, "put away while you're gone", #guards())
		P.put(at.X + 40, at.Z + 60) P.run(4)
		want(#guards() == many, "back when you are", #guards())
		local g = guards()[1]
		P.say(g and where(g), g and g.hp, hp, "seen", g and DogSense.watched(g.w.pos))
		want(g and math.abs(g.hp - hp) < 4 and g.w.cell // 100 == house, "the same dog, in the house")
		Dogs.leave(e.player)
		want(#guards() == 0, "gone with you")
	end
	P.say(if wrong == 0 then "house_dog " .. part .. " ALL RIGHT" else wrong .. " WRONG")
end
