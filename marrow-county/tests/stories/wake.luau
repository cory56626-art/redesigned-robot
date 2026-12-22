-- dying in a house you've kept, with them in there with you, and waking up in its bed. DATA=build/kept.json for the house.
-- PART=alone, or mate: somebody else is still on their feet in the hall
return function(P)
	local e, V = P.e, P.V
	local process = require("@lune/process")
	local People, Brain, Director, World, Nav = P.server("People"), P.server("Brain"), P.server("Director"), P.server("World"), e:require(e.game:GetService("ReplicatedStorage").Shared.Nav, "server")
	local Net = e:require(e.game:GetService("ReplicatedStorage").Shared.Net, "server")
	local Body = P.client("Body")
	local bad = 0
	local function want(ok, what) if not ok then bad += 1 P.say("WRONG:", what) end end
	Director.calm = true
	e.cx = "server"
	for _, w in Brain.all do Brain.remove(w) end
	want(Director.houses[1].state == "sealed", "the farmhouse is yours to begin with")
	local bed = World.knots[1].bed.Position
	local hall, kitchen = V.new(1.5, 13.6, 4), V.new(-10, 13.6, 8)
	local mate = process.env.PART == "mate"
	local other
	if mate then
		other = e:join2("Friend")
		e.toMate = function(name, _, what)
			if name == "Crew" and typeof(what) == "buffer" then e:say2(Net.Crew, what) end
		end
		e:say2(Net.Report, "ready")
		P.run(0.6)
		local q = People.all[other]
		q.root.CFrame = P.CF.new(4.5, 13.6 + 2.95, 9) -- by the front door, looking down the hall
		P.run(0.3)
		P.say("your friend's at", q.pos, "in", q.cell)
	end
	P.put(1.5, 8) P.run(0.6)
	local me = People.all[e.player]
	People.give(me, "bat", 1, 0.9) People.give(me, "plank", 4)
	e.cx = "server"
	local lot = {}
	for i, at in { hall, V.new(3, 13.6, 2), V.new(-11, 13.6, -7), V.new(-3, 12, 24) } do -- two in the hall, one by your bed, one in the yard
		lot[i] = Brain.spawn(if i == 2 then "resident" else "fresh", if i == 2 then "resident_farmer" else "fresh_denim", at, V.new(0, 0, 1), "wander")
	end
	P.run(0.3)
	me.bornAt = -99
	e.cx = "server"
	People.hurt(me, 500, hall, "claw")
	if mate then
		P.run(0.3)
		People.all[e.player].left = 0.1 -- not in time, this once
	end
	P.run(5.5)
	local spots = {}
	for i, w in lot do spots[i] = w.pos end
	local t = e.now
	while not (People.all[e.player].alive and People.all[e.player] ~= me) and e.now < t + 6 do P.run(0.1) end
	local new = People.all[e.player]
	want(new.alive and (new.pos - bed).Magnitude < 9, string.format("you wake in your bed: %.0f away from it", (new.pos - bed).Magnitude))
	local near, mine, inside = 1e9, nil, 0
	for _, w in Brain.all do
		if w.carrying then mine = w end
		if Nav.cell(w.pos) // 100 == 1 then inside += 1 end
		near = math.min(near, (w.pos - bed).Magnitude)
	end
	want(mine ~= nil and mine.carrying ~= nil, "your body's up and has what you had")
	if mate then
		want((lot[1].pos - spots[1]).Magnitude < 12 and (lot[2].pos - spots[2]).Magnitude < 12, "what your friend can see stays where it is")
	else
		want(inside == 0, inside .. " of them are still in the house")
		want(near > 60, string.format("the nearest is %.0f away", near))
	end
	P.shot("waking", 60)
	local hp, close = new.hp, 1e9
	for _ = 1, 60 do
		P.run(0.2)
		for _, w in Brain.all do if not w.dead then close = math.min(close, (w.pos - new.pos).Magnitude) end end
	end
	if not mate then want(new.hp == hp, string.format("left alone for the first twelve seconds: %.0f of %.0f", new.hp, hp)) end
	want(mine and Brain.all[mine.id] == mine, "your body's still about")
	P.say(string.format("nearest in the first twelve seconds: %.0f; your body's %.0f from the bed; %d about", close, if mine then (mine.pos - bed).Magnitude else -1, Brain.count))
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " wrong")
end
