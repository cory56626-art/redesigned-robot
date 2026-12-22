-- the bridge has planks missing. Does anything that walks, falls or gets up on it stay on top of it, where you can see it?
return function(P)
	local e, V = P.e, P.V
	local Herd = P.client("Herd")
	local People, Brain, Director, World = P.server("People"), P.server("Brain"), P.server("Director"), P.server("World")
	local me = People.all[e.player]
	Director.calm = true
	local bad = 0
	local function want(ok, what) if not ok then bad += 1 P.say("WRONG:", what) end end
	local function clean() for _, w in Brain.all do Brain.remove(w) end P.run(0.1) end
	local deck = World.bridge
	local function low(w) -- how far the lowest and the middle of the body are below where it's really standing
		local o = Herd.all[w.id]
		if not o then return 99 end
		local hips = o.w.pose.Pelvis and o.w.pose.Pelvis.Position.Y or o.w.z
		return w.pos.Y - math.min(o.w.feet[1].at.Y, o.w.feet[2].at.Y), hips - w.pos.Y
	end
	for _, kind in { "fresh", "resident", "doorman" } do
		clean()
		local look = kind == "doorman" and "doorman" or kind == "fresh" and "fresh_denim" or "resident_logger"
		local a, b = deck * V.new(0.5, 0, 17), deck * V.new(-0.5, 0, -17)
		P.put(b.X, b.Z - 14) P.face(a + V.new(0, 4, 0))
		me.bornAt = e.now + 1e4
		e.cx = "server"
		local w = Brain.spawn(kind, look, a, b - a, "wander")
		w.home = b
		local worst, sunk, t0 = 0, 9, P.clock
		local fell = 0
		while P.clock - t0 < 30 and w.pos.Z > b.Z + 1 do
			e.cx = "server"
			if w.state == "wander" or w.state == "curious" then Brain.become(w, "wander", "idle") w.interest = 0 if not w.target then Brain.go(w, b) end end
			-- once, right over the gap, it goes down
			local along = (deck:Inverse() * w.pos).Z
			if fell == 0 and kind ~= "doorman" and math.abs(along) < 2.5 then
				fell = 1
				Brain.struck(w, "chest", 5, V.new(0, 0, 0), 500, nil)
				e:require(e.game:GetService("ReplicatedStorage").Shared.Net, "server").Tell:FireAllClients("struck", w.id, "chest", V.new(2, 0, 6), 1, "down", false, nil)
				P.shot(kind .. " hit", 90)
			end
			P.run(1 / 30)
			local d, h = low(w)
			if d > worst + 0.4 and d > 1 then
				local o = Herd.all[w.id]
				local l = deck:Inverse() * w.pos
				P.say(string.format("   %s %s for %.2f s, %.1f along the deck: really %.1f high, told %.1f, feet %.1f %.1f, hips %.1f, loose %s, rise %.2f", w.kind, w.state, w.t, l.Z, w.pos.Y, o.pos.Y, o.w.feet[1].at.Y, o.w.feet[2].at.Y, o.w.z, tostring(o.w.pts ~= nil), o.w.rise))
			end
			worst = math.max(worst, d)
			if w.state ~= "down" and w.state ~= "rise" then sunk = math.min(sunk, h) end
			if fell == 1 and w.state == "down" and w.t > 1.2 then fell = 2 P.face(w.pos + V.new(0, 1, 0)) P.run(1 / 30) P.shot(kind .. " down on the bridge", 90) end
		end
		P.say(string.format("%s: feet at most %.1f under the deck, hips never lower than %.1f above it; %.0f s to cross", kind, worst, sunk, P.clock - t0))
		want(worst < 1.3 and sunk > 1.6, kind .. " went through the bridge")
	end
	-- one that's after you comes round by the bridge, not through the bed and up through the planks
	clean()
	local far = V.new(30, P.Land.height(30, 262), 262)
	local mid = deck * V.new(0, 0, -9)
	P.put(mid.X, mid.Z, mid.Y + 2.95) P.face(far + V.new(0, 4, 0)) P.run(0.3)
	e.cx = "server"
	local w = Brain.spawn("resident", "resident_logger", far, V.new(-1, 0, 0), "wander")
	w.prey, w.sure, w.seen = e.player, 1, 0
	Brain.become(w, "hunt", "hunt")
	Brain.go(w, me.pos)
	me.bornAt = e.now + 1e4 -- nothing hurts
	local t0, jump, lowest, was = P.clock, 0, 99, w.pos.Y
	while P.clock - t0 < 26 and w.state ~= "attack" do
		w.sure, w.seen = 1, 0
		P.run(1 / 30)
		jump = math.max(jump, math.abs(w.pos.Y - was)) was = w.pos.Y
		lowest = math.min(lowest, w.pos.Y)
	end
	P.say(string.format("coming for you on the bridge: got there in %.0f s, lowest %.1f, biggest jump in height %.2f, %s at %.0f,%.0f", P.clock - t0, lowest, jump, w.state, w.pos.X, w.pos.Z))
	want(w.state == "attack", "never got to you")
	want(jump < 0.9 and lowest > 6, "went through the creek or up through the deck")
	-- and one that's under it can't lay a hand on you
	clean()
	local under = V.new(me.pos.X, 1.9, me.pos.Z)
	e.cx = "server"
	w = Brain.spawn("resident", "resident_logger", under, V.new(0, 0, 1), "wander")
	w.prey, w.sure, w.seen = e.player, 1, 0
	Brain.become(w, "hunt", "hunt")
	local hits = 0
	local hurt = Brain.hurt
	Brain.hurt = function(...) if math.abs(w.pos.Y - me.pos.Y) > 5 then hits += 1 end return hurt(...) end
	P.say(string.format("one underneath: at %.1f, you at %.1f", w.pos.Y, me.pos.Y))
	want(w.pos.Y < 4, "it's been put on top")
	t0, jump, was = P.clock, 0, w.pos.Y
	while P.clock - t0 < 24 and w.state ~= "attack" do w.sure, w.seen = 1, 0 P.run(1 / 30) jump = math.max(jump, math.abs(w.pos.Y - was)) was = w.pos.Y end
	P.say(string.format("came up by the bank in %.0f s, biggest jump %.2f, hits through the planks %d, now %s at %.1f high", P.clock - t0, jump, hits, w.state, w.pos.Y))
	want(hits == 0 and jump < 0.9, "it reached you through the deck")
	P.say(bad == 0 and "ALL RIGHT" or bad .. " WRONG")
end
