-- A dog that's following you never gets left behind for good. PART: death, bay, stay, indoors
local process = require("@lune/process")
return function(P)
	local e, V = P.e, P.V
	local People, Brain, Dogs = P.server("People"), P.server("Brain"), P.server("Dogs")
	local Sense = P.server("DogSense")
	P.server("Director").calm = true
	local function clean() for _, w in Brain.all do if w.kind ~= "dog" then Brain.remove(w) end end end
	clean()
	local wrong = 0
	local function want(ok, what, ...) if not ok then wrong += 1 P.say("WRONG: " .. what, ...) end end
	local FLAT = V.new(1, 0, 1)
	local me = People.all[e.player]
	me.hp = 1e4
	local d
	local function dog()
		if d then Dogs.leave(e.player) end
		d = Dogs.spawn("mastiff", "tan", me.pos + V.new(3, 0, 3), false, e.player, 338)
		Dogs.active[e.player], Dogs.kennel[e.player] = d, {}
	end
	local function off() return ((d.w.pos - me.pos) * FLAT).Magnitude end
	-- it's only ever put somewhere while nobody can see either end of it
	local place, moves, woke = Brain.place, 0, -99
	Brain.place = function(w, at)
		if d and w == d.w then
			moves += 1
			if me.alive and People.all[e.player] == me and P.clock > woke + 3 then
				local from, to = Sense.watched(w.pos), Sense.watched(at)
				want(not from and not to, "it was moved in front of you", w.pos, at)
			end
		end
		place(w, at)
	end
	local function die()
		People.die(me, me.pos + V.new(2, 0, 0), "claw")
		local t0 = P.clock
		repeat P.run(0.25) clean() until People.all[e.player] ~= me or P.clock - t0 > 30
		me = People.all[e.player]
		me.hp, woke = 1e4, P.clock
		P.run(1.2)
		P.say("woke at", me.pos, me.cell, "dog", d.w.pos, d.w.cell, d.order, string.format("%.1f", off()))
	end
	local PART = process.env.PART or "death"
	if PART == "death" then
		P.put(365, 539) P.run(0.5)
		dog() P.run(3)
		P.say("at the lighthouse", me.pos, "dog", d.w.pos)
		die()
		want(off() < 16 and d.w.cell // 100 == me.cell // 100, "it isn't there when you wake", off(), d.w.cell, me.cell)
		P.shot("waking up")
		P.run(6)
		want(off() < 12, "it isn't with you", off())
		-- and it's still your dog
		want(Dogs.active[e.player] == d and d.order == "heel", "still yours, following")
		-- told to stay out in the woods somewhere: it comes too. In a house you've kept: it stays
		P.server("Dogs").order(me, "stay")
		P.put(-60, 90) P.run(0.5) place(d.w, me.pos + V.new(4, 0, 0)) d.order, d.orderAt = "stay", d.w.pos
		P.run(1) die()
		want(off() < 16 and d.order == "heel", "left sitting in the woods", off(), d.order)
	elseif PART == "stay" then
		P.put(1.5, 6) P.run(0.5)
		dog() P.run(1)
		People.beds[1] = People.beds[1] or P.CF.new(5, 13, 5)
		place(d.w, V.new(3, 13, 3)) d.order, d.orderAt = "stay", d.w.pos
		local post = d.w.pos
		P.put(-60, 90) P.run(14)
		want(((d.w.pos - post) * FLAT).Magnitude < 3 and d.order == "stay", "it was told to stay", d.w.pos, d.order)
		-- FOLLOW, from the far side of the county
		P.put(120, 330) P.run(1)
		P.server("Dogs").order(me, "heel")
		P.run(5)
		want(off() < 45, "FOLLOW from a long way off", off())
		P.run(8)
		want(off() < 12, "and it's with you", off())
	elseif PART == "bay" then
		-- you swam for it, and it can't
		P.put(365, 539) P.run(0.5)
		dog() P.run(2)
		P.put(447, 297) P.face(me.pos + V.new(0, 5, 50))
		local t0 = P.clock
		-- looking straight at where it's standing: it stays where it is
		repeat P.run(0.5) clean() until off() < 14 or P.clock - t0 > 40
		P.say(string.format("caught up after %.1f s", P.clock - t0), "moved", moves)
		want(off() < 14, "never caught up", off())
		-- close to, but it can't get at you: up on something with only a ladder to it
		moves = 0
		P.run(3)
		P.say("near you", off(), "moved again", moves)
		want(moves == 0, "it's moved about when it had no need to")
		-- and one that can reach you walks: 90 off along the road
		place(d.w, me.pos + V.new(0, 0, -70)) moves = 0
		P.face(me.pos + V.new(0, 5, -50))
		t0 = P.clock
		repeat P.run(0.5) clean() until off() < 14 or P.clock - t0 > 25
		P.say(string.format("came on foot in %.1f s", P.clock - t0), "moved", moves, off())
		want(off() < 14 and moves == 0, "should have come on foot", off(), moves)
	elseif PART == "indoors" then
		-- you're in the farmhouse with the doors shut; it's the other side of the creek
		P.put(1.5, 6) P.run(0.5)
		dog()
		place(d.w, V.new(365, 15, 539)) moves = 0
		local t0 = P.clock
		repeat P.run(0.5) clean() until off() < 14 or P.clock - t0 > 40
		P.say(string.format("in with you after %.1f s", P.clock - t0), "cell", d.w.cell, off(), "moved", moves)
		want(off() < 14 and d.w.cell // 100 == me.cell // 100, "never came in", off(), d.w.cell)
	end
	Brain.place = place
	P.say(if wrong == 0 then "lost_dog ALL RIGHT" else wrong .. " WRONG")
end
