-- everything there is to learn, one at a time: how much better you are at it, measured, against somebody who's learnt nothing
return function(P)
	local e, V = P.e, P.V
	local rs = e.game:GetService("ReplicatedStorage")
	local People, Brain, Director, Openings = P.server("People"), P.server("Brain"), P.server("Director"), P.server("Openings")
	local Body, Breath, Hands, Interact, Learned, Bow = P.client("Body"), P.client("Breath"), P.client("Hands"), P.client("Interact"), P.client("Learned"), P.client("Bow")
	local Skills, Items, net = e:require(rs.Shared.Skills, "server"), e:require(rs.Shared.Items, "server"), e:require(rs.Shared.Net, "server")
	local Moves, Noise = e:require(rs.Shared.Moves, "client"), P.server("Noise")
	local bad, good = 0, 0
	local function want(ok, ...) if ok then good += 1 else bad += 1 P.say("WRONG:", ...) end end
	Director.calm = true
	for _, w in Brain.all do Brain.remove(w) end
	P.put(18, 330)
	P.run(2)
	local me = People.all[e.player]
	local function whole()
		me.hp, me.bleed, me.ankle, me.arm, me.cold, me.wet, me.food, me.water, me.set = 100, 0, 0, 0, 0, 0, 1, 1, 0
		People.sendBody(me, true)
		Body.effort, Body.strain, Body.food, Body.water_, Breath.air, Breath.spent = 0, 0, 1, 1, 1, 0
	end
	-- as you'd be with that and nothing else (nil: with nothing)
	local function know(name, x)
		me.known = Skills.none()
		me.sk, Learned.sum = Skills.sum(nil), Skills.sum(nil)
		if name then me.sk[name], Learned.sum[name] = x, x end
	end
	-- the same thing done twice over: by somebody who's got it, and by somebody who hasn't
	local function twice(name, x, ratio, slack, f, note)
		know(nil) whole()
		local a = f()
		know(name, x) whole()
		local b = f()
		know(nil) whole()
		local r = if a and b and a ~= 0 then b / a else 0/0
		want(math.abs(r - ratio) <= slack, string.format("%s: %s then %s, that's %.3f and not %.3f %s", name, tostring(a), tostring(b), r, ratio, note or ""))
		P.say(string.format("  %-7s x%.2f", name, r))
	end
	local function plus(name, x, more, f)
		know(nil) whole()
		local a = f()
		know(name, x) whole()
		local b = f()
		know(nil) whole()
		want(math.abs(b - a - more) < 0.02, name .. ": from", a, "to", b, "and not", more, "more")
		P.say(string.format("  %-7s %+.2f", name, b - a))
	end
	local function act(...) e:say(net.Act, ...) P.run(0.1) end
	Learned.set = function() end -- (the server's own idea of it, every so often: not in the middle of this)
	-- as many as there are
	local function lying(name) local n = 0 P.server("Home").lying(function(_, item, count) if item == name then n += count end end) return n + (me.counts[name] or 0) end
	local function hold(name) me.slots = if name then { { name = name, wear = 1 } } else {} me.hand = 1 People.sendBag(me) P.run(1.2) end
	local at = me.pos
	local function stand(kind)
		local spot = me.pos + V.new(0, 0, -4)
		local w = Brain.spawn(kind or "resident", "resident_farmer", V.new(spot.X, P.Land.height(spot.X, spot.Z), spot.Z), V.new(0, 0, 1), "wander")
		Brain.pin(w)
		w.sure = 1
		P.run(0.2)
		return w
	end
	local function gone(w) if Brain.all[w.id] then Brain.remove(w) end end

	-- FIGHTING
	hold("bat")
	local function hit() local w = stand() local hp = w.hp P.run(1.5) act("hit", w.id, "chest", 0.6, V.new(0, 0, -1)) local d = hp - w.hp gone(w) return d end
	twice("hurt", 1.15, 1.15, 0.01, hit)
	local function dull() local w = stand() me.slots[1].wear = 1 P.run(1.5) act("hit", w.id, "chest", 0.6, V.new(0, 0, -1)) P.run(0.05) local d = 1 - me.slots[1].wear gone(w) return d end
	twice("wear", 0.67, 0.67, 0.01, dull)
	local function stomp() local w = stand() Brain.struck(w, "chest", 1, V.new(0, 0, -90), 200, e.player) P.run(0.3) w.state = "down" local hp = w.hp P.run(1) w.state = "down" hp = w.hp act("stomp", w.id, "chest", 0.6, V.new(0, 0, -1)) local d = hp - w.hp gone(w) return d end
	twice("boot", 1.5, 1.5, 0.01, stomp)
	local function hurt() me.hp = 35 People.hurt(me, 10, me.pos + V.new(0, 0, 3), "claw") return 35 - me.hp end
	twice("tough", 0.8, 0.8, 0.01, hurt)
	local function well() me.hp = 90 People.hurt(me, 10, me.pos + V.new(0, 0, 3), "claw") return 90 - me.hp end
	twice("tough", 0.8, 1, 0.01, well, "(not while you're all right)")
	for _, big in { false, true } do
		local function swing()
			Body.effort = 0
			e:button(1, true) P.run(if big then 1.1 else 0.1) e:button(1, false)
			local most = 0
			for _ = 1, 30 do P.run(0.03) most = math.max(most, Body.effort) end
			P.run(1.5)
			return most
		end
		twice("swing", 0.8, 0.8, 0.09, swing, if big then "big" else "quick")
		twice("heavy", 0.75, if big then 0.75 else 1, 0.09, swing, if big then "big" else "quick")
	end
	want(not Moves.timely(Moves.EARLY + 0.05, false, 0) and Moves.timely(Moves.EARLY + 0.05, false, 0, 0.08), "early: it's no easier")
	hold(nil)

	-- QUIET
	local heard
	local real = Noise.emit
	Noise.emit = function(p, n, c, by, kind) if by == e.player and kind == "step" then heard = n end return real(p, n, c, by, kind) end
	plus("step", -1.5, -1.5, function() heard = 0 e:say(net.Noise, "step", me.pos, 50, 0) P.run(0.05) return heard end)
	Noise.emit = real
	twice("low", 1.2, 1.2, 0.04, function()
		P.put(18, 330) P.run(0.6)
		Body.crouched = true
		e:key("W", true) P.run(0.8)
		local from = Body.feet
		P.run(2)
		local far = (Body.feet - from).Magnitude
		e:key("W", false) Body.crouched = false P.run(0.8)
		return far
	end)
	twice("seen", 0.82, 0.82, 0.02, function() P.run(1.5) return me.visible end)
	twice("lungs", 1.5, 1.5, 0.05, function()
		Body.effort, Breath.air = 0, 1
		e:key("Q", true) P.run(0.2)
		if not Breath.holding then return nil end
		P.run(3)
		local used = 1 - Breath.air
		e:key("Q", false) P.run(4)
		return 1 / used
	end)

	-- MAKING
	local Wardrobe = P.server("Wardrobe")
	want(Wardrobe ~= nil, "no wardrobe")
	local Forage = P.server("Forage")
	local function left(n) me.counts.stick, me.counts.fibre, me.counts.cord = 5, 20, 0 People.sendBag(me) P.run(1.6) Forage.hand(me, "cord") return me.counts.stick + me.counts.fibre end
	know(nil) local a = left() know("keep", 1) local b = left() know(nil)
	want(b == a + 1, "keep: one of them's put back", a, b)
	twice("mend", 1.5, 1.5, 0.02, function()
		me.outfit = { body = { name = "workcoat", wear = 0.2 } }
		for k in me.counts do me.counts[k] = 0 end
		me.counts.rags, me.counts.cord, me.counts.cloth, me.counts.tape, me.counts.needle = 9, 9, 9, 9, 9
		People.sendBag(me) P.run(1.6)
		act("patch", "body") P.run(0.2)
		local w = me.outfit.body and me.outfit.body.wear or 0
		me.outfit = {}
		return w - 0.2
	end)
	local window
	for id, s in Openings.by do if s.o.kind == "window" and #s.boards == 0 then window = window or s end end
	want(window, "no window to board")
	local function board()
		local s = window
		local slot = Openings.hold(s, s.o.pos, e.player)
		if not slot then return nil, nil end
		local loud = 0
		Noise.emit = function(p, n, c, by, kind) if kind == "hammer" then loud = math.max(loud, n) end return real(p, n, c, by, kind) end
		local done
		for _ = 1, 40 do done = Openings.blow(s, slot, 1, 1, me.sk.boards, me.sk.hammer) P.run(0.05) if s.boards[slot].nails >= 2 then break end end
		Noise.emit = real
		local hp = s.boards[slot].health
		Openings.drop(s, slot, false)
		return hp, loud
	end
	twice("boards", 1.34, 1.34, 0.01, function() return (board()) end)
	plus("hammer", 0.4, -14.4, function() local _, loud = board() return loud end)

	-- LEGS
	twice("run", 0.7, 0.7, 0.03, function()
		P.put(18, 330) P.run(0.6)
		e:key("LeftShift", true) e:key("W", true) P.run(1.2)
		Body.effort = 0.1
		P.run(3)
		local d = Body.effort - 0.1
		e:key("W", false) e:key("LeftShift", false) P.run(0.8)
		return d
	end)
	twice("wind", 1.33, 1.33, 0.03, function() P.run(0.5) Body.effort, Body.strain = 0.9, 0 P.run(2) return 0.9 - Body.effort end)
	twice("ankle", 0.5, 0.5, 0.02, function() e:say(net.Act, "fall", 40) P.run(0.04) local x = me.ankle P.run(0.3) return x end)
	-- (out in the bay, with no bottom to stand on)
	local Land, Sea = e:require(rs.Shared.Land, "server"), e:require(rs.Shared.Sea, "server")
	local wet = V.new(560, 0, 380)
	P.say("  water there", Land.water(wet.X, wet.Z, Sea.now()) - Land.height(wet.X, wet.Z))
	twice("cold", 0.67, 0.67, 0.05, function() P.put(wet.X, wet.Z, Land.water(wet.X, wet.Z, Sea.now()) - 2) P.run(1) local from = me.cold P.run(10) return me.cold - from end)
	P.put(18, 330) P.run(1)
	twice("climb", 0.75, 0.75, 0.01, function()
		Body.startClimb({ height = 3, edge = Body.feet + V.new(0, 3, -1), normal = V.new(0, 0, 1), land = Body.feet + V.new(0, 3, -2), low = false })
		local T = Body.climb and Body.climb.T
		P.run(2)
		return T
	end)

	-- DOCTORING
	twice("heal", 1.3, 1.3, 0.02, function() me.hp, me.counts.medbox = 20, 1 People.mend(me, "medbox") return me.hp - 20 end)
	know(nil) whole() me.counts.rags, me.bleed = 2, 1 People.mend(me, "rags") local two = me.counts.rags
	know("spare", 1) me.counts.rags, me.bleed = 2, 1 People.mend(me, "rags")
	want(two == 1 and me.counts.rags == 2, "spare: the bandage does again", two, me.counts.rags)
	twice("belly", 0.8, 0.8, 0.05, function() me.food = 0.9 P.run(20) return 0.9 - me.food end)
	twice("bleed", 0.67, 0.67, 0.05, function() me.hp, me.bleed = 90, 1 P.run(14) local d = 90 - me.hp me.bleed = 0 return d end)

	local TheSet = P.server("TheSet")
	twice("set", 0.75, 0.75, 0.01, function() me.set, me.stayed = 0.2, 0 TheSet.pass(me, 2) local d = me.set - 0.2 me.set = 0 return d end)

	-- WOODCRAFT
	local Dogs = P.server("Dogs")
	local dog = Dogs.spawn("mastiff", "black", me.pos + V.new(6, 0, 0), false, e.player, 1234)
	P.run(0.5)
	twice("dogs", 0.75, 0.75, 0.01, function() dog.w.hp, dog.hp = dog.maxHp, dog.maxHp Brain.struck(dog.w, "chest", 20, V.new(0, 0, 5), 0, nil) P.run(0.3) return dog.maxHp - dog.hp end)
	twice("draw", 0.75, 1 / 0.75, 0.05, function()
		hold("bow") me.counts.arrows = 5 People.sendBag(me) P.run(1.2)
		Bow.draw = 0
		e:button(1, true) P.run(0.35)
		local d = Bow.draw
		e:button(1, false) P.run(1)
		return d
	end)
	know(nil)
	P.say(string.format("habits: %d right, %d wrong", good, bad))
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
