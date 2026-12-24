-- low water, and something under one of the heaps. PART: pull (get loose by pulling), hit (with whatever's in HAND), stand (do nothing), far (walk by it),
-- stomp, reach (put your hands in it), prod (put something long in it), leave (it gives up, and goes back under)
return function(P)
	local e, V, CF, Land = P.e, P.V, P.CF, P.Land
	local env = require("@lune/process").env
	local part = env.PART or "pull"
	local Body, Hands, Herd, Caught, Interact, Input = P.client("Body"), P.client("Hands"), P.client("Herd"), P.client("Caught"), P.client("Interact"), P.client("Input")
	local Strand, Brain, People, Director = P.server("Strand"), P.server("Brain"), P.server("People"), P.server("Director")
	local shared = e.game:GetService("ReplicatedStorage").Shared
	local Sea, Wrack = e:require(shared.Sea, "server"), e:require(shared.Wrack, "server")
	Director.calm = true
	Strand.most = 5
	for t = tonumber(env.AFTER or "1000"), 3600, 3 do
		if Sea.level(t) < (tonumber(env.LEVEL or "-2.75")) then
			e.workspace:SetAttribute("Began", e.now + 1000 - t)
			break
		end
	end
	P.run(2.5)
	local me = People.all[e.player]
	local list, best = {}, nil
	for _, h in Strand.heaps do
		table.insert(list, string.format("%s%s %.0f,%.1f,%.0f", h.name, if h.look then "*" else (if h.gull then "^" else ""), h.at.X, h.at.Y, h.at.Z))
		if h.look and h.at.X > 412 and h.at.X < 634 and h.at.Z > 306 and h.at.Z < 400 and (not best or math.abs(h.at.X - 500) < math.abs(best.at.X - 500)) then best = h end
	end
	P.say(#Strand.heaps, "heaps:", table.concat(list, "  "))
	for _, f in Strand.finds do P.say("find", f.part.Name, string.format("%.0f,%.1f,%.0f", f.at.X, f.at.Y, f.at.Z)) end
	if not best then P.say("NOBODY UNDER ANYTHING ON THE FLATS") return end
	if env.HAND then
		me.slots, me.hand = { People.tool(env.HAND, 1, 1004) }, 1 -- (four in it, if it's a gun)
		People.sendBag(me)
		P.run(0.8)
		P.say("holding", tostring(Hands.name))
	end
	local at, start = best.at, tonumber(env.START or "15")
	-- from whichever side there's room on
	local a = tonumber(env.FROM or "0")
	local Footing = P.server("Footing")
	for i = 0, 23 do
		local d = V.new(math.sin(a + i * 0.262), 0, math.cos(a + i * 0.262))
		local clear = true
		for r = 4, start + 4 do
			local p = at + d * r
			local g = V.new(p.X, Land.height(p.X, p.Z), p.Z)
			if (Footing.clear(g, V.zero, 0, 1.6) - g).Magnitude > 0.05 or g.Y < -2.9 then clear = false break end
		end
		if clear then a += i * 0.262 break end
	end
	local from = at + V.new(math.sin(a), 0, math.cos(a)) * start
	P.put(from.X, from.Z)
	P.face(at + V.new(0, 0.7, 0))
	P.run(4)
	local out = env.OUTSIDE
	local function pic(note)
		if out then
			local w = nil
			for _, o in Herd.all do if o.mound then w = o end end
			local mid = if w then w.pos + V.new(math.sin(w.yaw), 0, math.cos(w.yaw)) * 0.8 + V.new(0, 1.1, 0) else at + V.new(0, 1, 0)
			local side = V.new(math.cos(a), 0, -math.sin(a))
			local toward = V.new(math.sin(a), 0, math.cos(a))
			P.shots:take(CF.lookAt(mid + side * (if out == "front" then 1.5 else 8) + toward * (if out == "front" then 7 else 1.5) + V.new(0, if out == "front" then 1.6 else 2.4, 0), mid), if out == "front" then 48 else 44, note, 90, P.sea())
		else
			P.shot(note, 150)
		end
	end
	local function how(note)
		local w
		for id, s in Strand.out do w = s end
		P.say(string.format("%-10s you %.1f,%.1f,%.1f hp %.0f v %.1f %s prog %.2f choice %s stomp %s | %s", note, Body.feet.X, Body.feet.Y, Body.feet.Z, me.hp, Body.speed, if Caught.by then "CAUGHT" else "free", Caught.progress, tostring(Interact.choice and Interact.choice.verb), tostring(Interact.stomp),
			if w then string.format("%s t %.1f hp %.0f cool %.1f %.1f away, held %s pull %.1f", w.w.state, w.w.t, w.w.hp, w.w.cool, ((w.w.pos - Body.feet) * V.new(1, 0, 1)).Magnitude, tostring(w.held), w.pull) else "nothing out"))
	end
	how("before")
	pic("it's breathing")
	if part == "finds" then
		-- everything the tide's brought in, from where you'd be standing
		for _, f in Strand.finds do
			local at = f.part.Position
			P.shots:take(CF.lookAt(at + V.new(4.2, 3.6, 3.4), at), 60, string.format("%s %.0f,%.0f", f.part.Name, at.X, at.Z), 90, P.sea())
			P.shots:take(CF.lookAt(at + V.new(-11, 5, -9), at), 60, "further off", 90, P.sea())
		end
		return
	end
	if part == "mate" then
		-- it's got your friend by the foot, and you've got a hammer
		local rs = e.game:GetService("ReplicatedStorage")
		local Net = e:require(rs.Shared.Net, "server")
		local mate = e:join2("Friend")
		e.toMate = function(name, _, what) if name == "Crew" and typeof(what) == "buffer" then e:say2(Net.Crew, what) end end
		e:say2(Net.Report, "ready")
		P.run(0.6)
		local other = People.all[mate]
		other.bornAt = -99
		local dir = V.new(math.sin(a), 0, math.cos(a))
		local side = V.new(math.cos(a), 0, -math.sin(a))
		local function stand(p, face) other.root.CFrame = CF.lookAt(V.new(p.X, Land.height(p.X, p.Z) + 2.95, p.Z), V.new(face.X, Land.height(p.X, p.Z) + 2.95, face.Z)) end
		me.slots, me.hand = { { name = "hammer", wear = 1 } }, 1
		People.sendBag(me)
		P.put(at.X + dir.X * 6 + side.X * 7, at.Z + dir.Z * 6 + side.Z * 7)
		stand(at + dir * 9, at) P.run(1)
		P.face(at + V.new(0, 1, 0))
		for i = 1, 60 do
			local p = at + dir * (9 - i * 0.11)
			stand(p, at)
			P.run(1 / 15)
			if next(Strand.out) then break end
		end
		local function state(note)
			local s
			for _, x in Strand.out do s = x end
			local o = s and Herd.all[s.w.id]
			P.say(string.format("%-12s friend hp %.0f caught %s | %s", note, other.hp, tostring(other.caught), if s then string.format("%s hp %.0f held %s prey %s, drawn %.1f from where it is, %.1f from their foot", s.w.state, s.w.hp, tostring(s.held), s.prey and s.prey.player.Name or "nobody", if o then ((o.pos - s.w.pos) * V.new(1, 0, 1)).Magnitude else -1, ((s.w.pos - other.pos) * V.new(1, 0, 1)).Magnitude) else "nothing out"))
			return s
		end
		for i = 1, 6 do P.run(0.35) state("seized") P.shot("theirs " .. i, 120) end
		for k = 1, 5 do
			local s = state("before " .. k)
			if not s or s.w.dead then break end
			local d = (s.w.pos - Body.feet) * V.new(1, 0, 1)
			if d.Magnitude > 4.6 then local p = s.w.pos - d.Unit * 4.2 P.put(p.X, p.Z) end
			P.face(s.w.pos + V.new(0, 0.6, 0))
			P.run(0.1)
			e:button(1, true) P.run(0.45) e:button(1, false) P.run(0.35) P.shot("helping " .. k, 120) P.run(0.5)
			state("hit " .. k)
		end
		P.run(1)
		P.say("friend's loose:", other.caught == nil, string.format("hp %.0f", other.hp), "faults with them gone:")
		-- and one that leaves with it still on them
		return
	end
	if part == "breath" then
		for i = 1, 11 do P.run(0.45) pic(string.format("%.1f", i * 0.45)) end
		return
	end
	if part == "prod" then
		e:key("W", true)
		for _ = 1, 200 do P.run(1 / 30) if ((at - Body.feet) * V.new(1, 0, 1)).Magnitude < (tonumber(env.STAND or "5.4")) then break end end
		e:key("W", false)
		P.run(0.7)
		P.face(at + V.new(0, 0.4, 0))
		P.run(0.3)
		how("standing off")
		pic("standing off")
		e:button(1, true) P.run(0.5) e:button(1, false)
		for i = 1, 12 do P.run(0.15) if i % 2 == 0 then how("prodded") end pic("prod " .. i) end
	elseif part == "reach" then
		e:key("W", true)
		for _ = 1, 200 do P.run(1 / 30) if ((at - Body.feet) * V.new(1, 0, 1)).Magnitude < 4.2 then break end end
		e:key("W", false)
		P.run(0.4)
		how("beside it")
		e:key("E", true)
		for i = 1, 8 do P.run(0.2) how("searching") pic("search " .. i) end
		e:key("E", false)
		P.run(1)
		how("after")
	elseif part == "far" then
		local side = V.new(math.cos(a), 0, -math.sin(a))
		Body.yaw = math.atan2(-(at + side * 4.6 - Body.feet).X, -(at + side * 4.6 - Body.feet).Z)
		e:key("W", true)
		for i = 1, 20 do P.run(0.2) if i % 2 == 0 then how("by it") pic("by it " .. i) end end
		e:key("W", false)
	else
		if part == "run" then e:key("LeftShift", true) end
		e:key("W", true)
		for _ = 1, 300 do
			P.run(1 / 30)
			if next(Strand.out) then break end
		end
		how("it's up")
		for i = 1, 9 do
			P.run(1 / 15)
			pic(string.format("%.2f", i / 15))
			if Caught.by and part ~= "pull" and part ~= "run" then e:key("W", false) end
		end
		how("caught?")
		e:key("W", false)
		e:key("LeftShift", false)
		if part == "pull" then
			e:key("S", true)
			for i = 1, 26 do P.run(0.2) if i % 2 == 0 then how("pulling") end if i % 2 == 0 then pic("pulling " .. i) end if not Caught.by then break end end
			how("loose")
			for i = 1, 14 do P.run(0.35) how("backing off") pic("after " .. i) end
			e:key("S", false)
			for i = 1, 6 do P.run(1) how("standing") end
		elseif part == "hit" then
			for k = 1, 5 do
				local w = Herd.where(Caught.by or -1)
				if not w then for _, o in Herd.all do if o.mound and not o.dead then w = o.pos end end end
				if not w then break end
				P.face(w + V.new(0, 0.6, 0))
				P.run(0.1)
				e:button(1, true) P.run(0.45) pic("wound back " .. k) e:button(1, false)
				P.run(0.12) pic("swing " .. k)
				P.run(0.2) pic("landed " .. k)
				P.run(0.4) how("hit " .. k) pic("after " .. k)
			end
		elseif part == "stomp" then
			for k = 1, 5 do
				P.run(0.15)
				how("stomp " .. k)
				P.tap("V", 0.07)
				for i = 1, 4 do P.run(0.16) pic("boot " .. k .. "." .. i) end
				P.run(0.4)
			end
			how("stomped")
		elseif part == "leave" then
			for i = 1, 4 do P.run(0.5) end
			how("letting it")
			P.tap("V", 0.07) P.run(1)
			how("kicked off")
			P.put(from.X, from.Z)
			for i = 1, 40 do
				P.run(1)
				how("going back")
				if i % 3 == 0 then pic("back " .. i) end
				if not next(Strand.out) then break end
			end
			for i = 1, 4 do P.run(0.5) pic("under " .. i) end
		else
			for i = 1, 30 do P.run(0.5) how("standing there") if i % 2 == 0 then pic("held " .. i) end if not me.alive or me.down then break end end
		end
	end
	how("end")
end
