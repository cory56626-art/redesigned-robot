-- A dog and something too big for it. KIND: crusted, resident (the heavy ones), doorman, stander. PLAN: drag or arm.
-- WHERE: out or in. BREED
local process = require("@lune/process")
return function(P)
	local e, V = P.e, P.V
	local People, Brain, Dogs, Lunge = P.server("People"), P.server("Brain"), P.server("Dogs"), P.server("Lunge")
	local Herd, Body = P.client("Herd"), P.client("Body")
	P.server("Director").calm = true
	for _, w in Brain.all do Brain.remove(w) end
	local wrong = 0
	local function want(ok, what, ...) if not ok then wrong += 1 P.say("WRONG: " .. what, ...) end end
	local FLAT, UP = V.new(1, 0, 1), V.new(0, 1, 0)
	local kind, plan = process.env.KIND or "crusted", process.env.PLAN or "drag"
	local indoors = process.env.WHERE == "in"
	local me = People.all[e.player]
	me.hp, me.bornAt, me.graced = 1e5, -100, -100
	local at, out = if indoors then V.new(-7, 13, 9) else V.new(24, 14, 60), if indoors then V.new(0, 0, -1) else V.new(1, 0, 0)
	if process.env.WHERE == "yard" then at = V.new(-14, 14, 36) end
	if kind == "stander" then at = V.new(14, 14, 250) end
	P.put(at.X, at.Z) P.run(0.3)
	local LOOK = { crusted = "crusted_logger", resident = "resident_farmer", doorman = "doorman", stander = "stander_hunter" }
	local d = Dogs.spawn(process.env.BREED or "mastiff", "tan", me.pos - out * 2.5 + V.new(0.4, 0, 2.6), false, e.player, 338)
	d.trust = 0.7
	Dogs.active[e.player], Dogs.kennel[e.player] = d, {}
	Lunge.luck = if plan == "drag" then 0 else 1
	local w = Brain.spawn(kind, LOOK[kind], me.pos + out * (if indoors then 11 else 15), -out, "wander")
	if kind == "resident" then w.k = table.clone(w.k) w.k.heavy = true end
	if kind == "stander" then P.server("Copse").all[w.id] = P.server("Copse").all[w.id] or nil end
	w.prey, w.sure, w.seen, w.interest = e.player, 1, 0, 100
	Brain.become(w, "hunt", "hunt")
	P.run(0.2)
	local blows = 0
	local hurt = People.hurt
	People.hurt = function(p, ...) blows += 1 return hurt(p, ...) end
	local seen, t0 = {}, P.clock
	local began, holding, ended, from, shots = nil, nil, nil, nil, 0
	local hp0, dog0 = w.hp, d.hp
	local far, blowsHeld, last = 0, 0, nil
	local tightest, apart = 1e9, 0
	while P.clock - t0 < 16 do
		-- keep where you are, and look at it
		w.sure, w.seen = 1, 0
		if not Lunge.on[d.w.id] then Dogs.defend(me, w) end
		P.face(w.pos + UP * 3)
		local before = blows
		P.run(1 / 30)
		local go = Lunge.on[d.w.id]
		local what = go and go.what or "-"
		if what ~= last then
			P.say(string.format("%.1f s: %s; it's %s, hp %.0f; dog %.0f hp, %.1f from it, %.1f from you", P.clock - t0, what, w.state, w.hp, d.hp, ((d.w.pos - w.pos) * FLAT).Magnitude, ((w.pos - me.pos) * FLAT).Magnitude))
			last = what
			if what == "leap" then began = began or P.clock end
			if what == "arm" or what == "drag" then holding, from = P.clock, w.pos end
			if what == "-" and holding then ended = P.clock break end
		end
		local h, foe = Herd.all[d.w.id], Herd.all[w.id]
		if go and h and foe and go.what ~= "leap" and P.clock - holding > 0.5 then
			blowsHeld += blows - before
			-- its wrist's between the dog's teeth
			local wr = foe.w.rig
			local hand = wr.world[wr.index[if go.side > 0 then "HandR" else "HandL"]].Position
			apart = math.max(apart, (hand - P.client("Hooves").jaw(h.hoof).Position).Magnitude)
			tightest = math.min(tightest, ((d.w.pos - w.pos) * FLAT).Magnitude)
			far = math.max(far, ((w.pos - from) * FLAT).Magnitude)
		end
		-- looked at from one side
		local function look(name)
			local mid = (w.pos + d.w.pos) / 2
			-- square on to the pair of them, from whichever side there's nothing in the way
			local along = ((w.pos - d.w.pos) * FLAT)
			local CF, best, most = P.CF, nil, -1
			for a = 0, 11 do
				local out_ = CF.Angles(0, a * math.pi / 6, 0).LookVector
				local eye = mid + out_ * 9 + UP * 3.4
				local square = 1 - math.abs(out_:Dot(along.Magnitude > 0.1 and along.Unit or out_))
				local hit = not Brain.clear(mid + UP * 2.5, eye)
				if not hit and square > most then best, most = eye, square end
			end
			if best and P.shots then P.shots:take(CF.lookAt(best, mid + UP * 2), 56, name, 90, P.sea()) else P.shot(name, 62) end
		end
		if go and ((shots == 0 and go.what == "leap" and go.t > go.secs * 0.55) or (shots >= 1 and shots < 4 and go.what ~= "leap" and go.t > ({ 0.35, 1.2, 2.3 })[shots])) then
			shots += 1
			look(go.what .. " " .. shots)
		end
	end
	if process.env.SHORT then return end
	want(began ~= nil, "never went for it")
	want(holding ~= nil, "never got hold of it")
	want(ended ~= nil and ended - (holding or 0) > 1.5, "didn't hold on long enough", ended and holding and ended - holding)
	P.say(string.format("held %.1f s, moved it %.1f; it lost %.0f, the dog lost %.0f; its hand was %.1f from the teeth at most", (ended or 0) - (holding or 0), far, hp0 - w.hp, dog0 - d.hp, apart), "you were hit", blowsHeld, "while it was held")
	want(blowsHeld == 0, "it hit you with a dog on its arm", blowsHeld)
	if plan == "drag" then want(w.state == "down" or w.dead, "it's still on the floor when the dog lets go", w.state) want(far > 2, "hauled it somewhere", far) end
	P.run(4)
	P.say("after", w.state, w.pinned, "dog", d.w.state, d.hp)
	want(not w.pinned and not Lunge.held[w.id], "still pinned")
	want(w.dead or w.state ~= "curious" or w.burst < 1e6, "stuck like that")
	-- called off half way
	if not w.dead then
		d.lungeAt = 0
		local t1 = P.clock
		repeat w.sure, w.seen = 1, 0 Dogs.defend(me, w) P.run(1 / 30) until (Lunge.on[d.w.id] and Lunge.on[d.w.id].what ~= "leap") or P.clock - t1 > 9
		if Lunge.on[d.w.id] then
			Dogs.order(me, "heel") P.run(0.3)
			want(not Lunge.on[d.w.id] and not w.pinned, "FOLLOW didn't call it off")
		else
			P.say("(no second go at it)", w.state)
		end
	end
	People.hurt = hurt
	P.say(if wrong == 0 then "lunge ALL RIGHT" else wrong .. " WRONG")
end
