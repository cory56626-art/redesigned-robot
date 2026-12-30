-- The seventh night, from the evening to the box on the step
return function(P)
	local e, V = P.e, P.V
	local Body, Hud, Sky, Goal, Swell = P.client("Body"), P.client("Hud"), P.client("Sky"), P.client("Goal"), P.client("Swell")
	local People, Openings, Brain, Director, Night, Sleep, Packs, World = P.server("People"), P.server("Openings"), P.server("Brain"), P.server("Director"), P.server("Swell"), P.server("Sleep"), P.server("Packs"), P.server("World")
	local Shared = e.game:GetService("ReplicatedStorage").Shared
	local Day, Rules, Terms = e:require(Shared.Day, "server"), e:require(Shared.Swell, "server"), e:require(Shared.Terms, "server")
	local me = People.all[e.player]
	local bad = 0
	local function want(ok, what, ...)
		if not ok then bad += 1 P.say("WRONG", what, ...) end
	end
	local function to(day, hour)
		Director.began = e.now + 1000 - Day.when(day, hour)
		e.workspace:SetAttribute("Began", Director.began)
		P.run(1.2)
	end
	local function clear() for _, w in Brain.all do Brain.remove(w) end end
	local function living() local n = 0 for _, w in Brain.all do if w.swell and not w.dead and not w.leave then n += 1 end end return n end

	-- the rules of it
	want(Rules.number(6) == nil and Rules.number(7) == 1 and Rules.number(8) == nil and Rules.number(14) == 2 and Rules.number(0) == nil, "which nights")
	want(Rules.toGo(1) == 6 and Rules.toGo(7) == 0 and Rules.toGo(8) == 6, "how many to go")
	want(string.find(Rules.said(7) or "", "Tonight") and string.find(Rules.said(6) or "", "Tomorrow") and string.find(Rules.said(4) or "", "Three nights"), "the radio", Rules.said(7), Rules.said(6), Rules.said(4))
	local last = 0
	for n = 1, 12 do
		local all, most = 0, 0
		for _, w in Rules.waves(n, 1) do all += w.all most = math.max(most, w.most) end
		want(all >= last, "never easier than the last", n, all, last)
		want(most <= 18, "never too many at once", n, most)
		last = all
		if n < 5 or n == 12 then P.say("number", n, "waves", #Rules.waves(n, 1), "all", all, "at once", most) end
	end

	Director.houses[1].state = "sealed"
	clear()
	Openings.swing(Openings.by[101], 0, 0)
	P.put(1.5, 6)
	P.face(V.new(1.5, 18, 15))
	to(6, 10)
	want(Night.phase == "", "an ordinary day", Night.phase)
	to(7, 9)
	P.run(1)
	P.shot("the morning of it", 74)
	want(Swell.tonight(), "it's tonight")
	to(7, 18.7)
	clear()
	P.run(4)
	want(Night.phase == "eve" and Director.restless, "evening", Night.phase)
	want(Goal.key == "swelleve", "what to do", Goal.key, Goal.head)
	for _, x in e.workspace.World.Dress:GetChildren() do
		if x:GetAttribute("Bed") and Director.houses[1] and (x.Position - World.houses[1].Position).Magnitude < 40 then
			local why = Sleep.lie(me, x)
			want(string.find(why or "", "Not tonight") ~= nil, "no sleeping", why)
			break
		end
	end
	P.shot("the evening", 74)
	to(7, 20.35)
	Director.calm = true clear() Director.calm = false
	local from = P.clock
	while Night.phase == "eve" and P.clock - from < 20 do P.run(0.5) end
	P.run(4)
	want(Night.phase == "hush" and Brain.swell and Sky.still > 0.8, "it's stopped", Night.phase, Sky.still)
	want(Goal.key == "swellhush", "listen", Goal.key)
	P.shot("the hush", 74)
	P.run(8)
	want(Night.phase == "in", "coming in", Night.phase)
	-- outside, and what the sky's doing
	P.put(1.5, 24)
	P.face(V.new(40, 24, 90))
	me.hp = 100
	for _ = 1, 20 do me.hp = 100 P.run(1) end
	want(Goal.key == "swellout", "get indoors", Goal.key)
	want(Sky.swell > 0.5, "the sky", Sky.swell)
	P.shot("outside", 74)
	P.put(1.5, 6)
	P.face(V.new(1.5, 18, 15))
	P.run(1)
	P.shot("getting ready", 74)
	to(7, 20.98)
	from = P.clock
	while Night.phase ~= "wave" and P.clock - from < 20 do P.run(0.5) end
	want(Night.phase == "wave" and Night.wave == 1, "the first of them", Night.phase, Night.wave)
	P.run(1)
	P.shot("here they come", 74)
	local most, came, got, near = 0, 0, 0, 1e9
	from = P.clock
	while P.clock - from < 60 and Night.phase == "wave" do
		me.hp = 100
		P.run(1)
		most = math.max(most, living())
		for _, w in Brain.all do
			if w.swell and not w.dead then near = math.min(near, ((w.pos - me.pos) * V.new(1, 0, 1)).Magnitude) want(w.siege, "knows where you are", w.kind, w.state) end
		end
		if P.clock - from > 25 and got == 0 then got = 1 P.shot("at the door", 74) end
	end
	P.say("in the first", Night.all, "sent", Night.sent, "at once", most, "nearest", string.format("%.0f", near))
	want(most > 0 and most <= Night.most, "how many at once", most, Night.most)
	want(near < 25, "they come to you", near)
	-- kill the lot, and there's a breather
	Director.quick = nil
	for _ = 1, 40 do
		for _, w in Brain.all do if w.swell and not w.dead then Brain.remove(w) end end
		if Night.phase ~= "wave" then break end
		me.hp = 100
		P.run(1)
	end
	want(Night.phase == "in" and Night.wave == 1, "a breather", Night.phase, Night.wave)
	P.run(1)
	want(string.sub(Goal.key, 1, 8) == "swellgap", "mend", Goal.key)
	P.shot("a breather", 74)
	-- the last of them, and then it goes out
	while Night.wave < #Night.waves do Night.hurry() P.run(0.6) end
	for _ = 1, 8 do me.hp = 100 P.run(1) end
	local before = living()
	P.shot("the last of them", 74)
	Night.stop()
	P.run(0.6)
	want(Night.phase == "out" and not Director.restless, "it's gone out", Night.phase)
	want(before > 0, "somebody to stop", before)
	for _, w in Brain.all do if w.swell and not w.dead then want(not w.siege and not w.prey, "they stop", w.kind, w.state) end end
	P.run(2)
	P.shot("gone out", 74)
	for _ = 1, 40 do me.hp = 100 P.run(1) end
	local boxes = {}
	for _, x in Packs.all do if x.box then table.insert(boxes, x) end end
	want(#boxes == 1 and boxes[1].part ~= nil, "a box on the step", #boxes)
	want(Sky.swell < 0.1, "the sky's gone back", Sky.swell)
	to(8, 5.5)
	clear()
	P.run(12)
	if boxes[1] and boxes[1].part then
		local at = boxes[1].part.Position
		P.say("box at", at, "front door", (Director.frontOf(1)))
		P.run(1)
		P.put(at.X, at.Z + 5)
		P.face(at)
		P.run(1)
		P.shot("the box", 60)
		local Interact = P.client("Interact")
		local c = Interact.choice
		want(c and string.find(c.label, "BOX") ~= nil, "take it", c and c.label)
		local had = People.count and People.count(me, "round38") or me.counts.round38 or 0
		Packs.loot(me, boxes[1].part)
		P.run(1)
		want((me.counts.round38 or 0) > had, "and what's in it", me.counts.round38)
	end
	to(8, 22)
	P.run(2)
	want(Night.phase == "", "an ordinary night after", Night.phase)
	-- and never, if that's what's wanted
	local set = table.clone(Terms.now)
	set.swell = 1
	Terms.settle(set, true)
	to(14, 19)
	P.run(2)
	want(Night.phase == "", "never comes", Night.phase)
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
