-- your hands, sixty times a second: nothing moves them from one place to another without them going there. A jump is a frame
-- they go a lot further in than the one before it and the one after. PART=heavy (swings held back, and let go early and
-- late, with somebody in front of you), hit (it knocks your arms about), aside (knocking an arm away from you), board (a
-- plank up, and a nail in each end of it), crawl (on the floor, an arm at a time), lift (getting a friend up, with something
-- in your hands to put away first)
local process = require("@lune/process")
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local Body, Hands, Interact, Doors = P.client("Body"), P.client("Hands"), P.client("Interact"), P.client("Doors")
	local People, Brain = P.server("People"), P.server("Brain")
	P.server("Director").calm = true
	P.dt = 1 / 60
	local me = People.all[e.player]
	local part = process.env.PART or "all"
	local function doing(p) return part == "all" or part == p end
	local right, wrong = 0, 0
	local function want(ok, what)
		if ok then right += 1 else wrong += 1 end
		P.say((if ok then "right: " else "WRONG: ") .. what)
	end
	local function clear() for _, w in table.clone(Brain.all) do Brain.remove(w) end end
	local function hold(tool, planks, nails)
		me.slots, me.hand = if tool then { { name = tool, wear = 1 } } else {}, 1
		me.counts.plank, me.counts.nails = planks or 0, nails or 0
		People.sendBag(me)
		P.run(1.2, clear)
	end
	-- the test can turn your head and put you somewhere else in no time at all, and that isn't your hands' fault
	local was, look, feet = { L = {}, R = {} }, nil, nil
	local jumps, most, seen, note = 0, 0, 0, ""
	local function fresh() was, look, feet, jumps, most, seen, note = { L = {}, R = {} }, nil, nil, 0, 0, 0, "" end
	local function watch(what)
		local cam = Body.cf
		local moved = look ~= nil and (look:Dot(cam.LookVector) < 0.989 or (feet - Body.feet).Magnitude > 1.5)
		look, feet = cam.LookVector, Body.feet
		for side, q in was do
			local w = Hands.wrist(side)
			if not w then continue end
			local at, rel = cam:PointToObjectSpace(w.Position), w.Position - cam.Position
			-- (how high up the screen: -1 is the bottom of it, and a hand's a bit bigger than that)
			local on = Hands.visible and at.Z < -0.1 and at.Y / -at.Z / 0.7 > -1.3
			-- as you see it, beside you, or in the world: standing still in any one of them's standing still
			local d = if q.at then math.min((at - q.at).Magnitude, (rel - q.rel).Magnitude, (w.Position - q.real).Magnitude) else 0
			if q.jump and d < q.jump * 0.4 and q.before < q.jump * 0.4 then
				jumps += 1
				most = math.max(most, q.jump)
				note ..= string.format("; %s %s %.2f", what, side, q.jump)
			end
			q.jump = nil
			if on then seen += 1 end
			if (on or q.on) and d > 0.4 and not moved then q.jump, q.before = d, q.d or 0 end
			q.at, q.rel, q.real, q.on, q.d = at, rel, w.Position, on, d
		end
	end
	local function done(what)
		want(seen > 60 and jumps == 0, string.format("%s: a hand was suddenly somewhere else %d times (%.2f the furthest%s)", what, jumps, most, string.sub(note, 1, 300)))
		fresh()
	end
	local function start() P.put(20, 300) Body.yaw, Body.pitch = 0, 0 P.run(0.4, clear) end
	clear()
	P.run(1.5, clear)

	if doing("heavy") then
		start()
		for _, name in { "hammer", "hatchet", "bat", "sledge", "" } do
			hold(if name ~= "" then name else nil)
			fresh()
			for _, held in { 0.1, 0.3, 0.45, 1.2 } do
				for round = 1, 3 do
					clear()
					Body.effort = 0
					local w = Brain.spawn("fresh", "logger", Body.feet + V.new(0, 0, -4.2), V.new(0, 0, 1))
					local function still() w.hp, w.freeze, me.hp, me.bleed = 9999, 9, 100, 0 end
					P.run(0.25, function() still() P.face(w.pos + V.new(0, 4, 0)) watch("") end)
					e:button(1, true)
					P.run(1.2 + held, function(t)
						still()
						if t > held then e:button(1, false) end
						watch(string.format("held %.2f", held))
					end)
				end
			end
			clear()
			done("swinging " .. (if name == "" then "your fists" else "the " .. name))
		end
	end
	if doing("hit") then
		start()
		for _, name in { "", "hammer", "bat" } do
			hold(if name ~= "" then name else nil)
			fresh()
			for _ = 1, 3 do
				Hands.flail = 1
				P.run(1.1, function() clear() watch("") end)
			end
			done("hit, with " .. (if name == "" then "nothing" else "the " .. name) .. " in your hands")
		end
	end
	if doing("aside") then
		start()
		for _, name in { "", "hammer", "bat" } do
			hold(if name ~= "" then name else nil)
			fresh()
			for _ = 1, 3 do
				Hands.turn = 0.001
				P.run(0.8, function() clear() watch("") end)
			end
			done("knocking something aside with " .. (if name == "" then "nothing" else "the " .. name) .. " in your hands")
		end
	end
	if doing("board") then
		local w = Doors.by[105]
		for _, name in { "hammer", "sledge", "wrench" } do
			hold(name, 2, 8)
			P.put(12.5, 11.4)
			P.face(w.at.Position + V.new(0, 5, 0))
			P.run(0.6, clear)
			fresh()
			e:key("E", true) P.run(0.05, function() watch("lifting it") end) e:key("E", false)
			P.run(0.7, function() clear() watch("lifting it") end)
			want(Interact.boarding ~= nil, "holding one up, with the " .. name)
			-- your head goes round to each nail as fast as a thumb would take it
			local t0 = P.clock
			while Interact.boarding and P.clock - t0 < 14 do
				local b = Interact.boarding
				local bd
				for _, x in w.boards do if x.slot == b.slot then bd = x end end
				P.run(1 / 60, function()
					clear()
					if bd and b then
						local d = Doors.nailAt(bd, b.which) - Body.cf.Position
						local yaw, pitch = math.atan2(-d.X, -d.Z), math.atan2(d.Y, math.sqrt(d.X * d.X + d.Z * d.Z))
						local turn = (yaw - Body.yaw + math.pi) % (2 * math.pi) - math.pi
						Body.yaw += math.clamp(turn, -0.1, 0.1)
						Body.pitch += math.clamp(pitch - Body.pitch, -0.1, 0.1)
					end
					e:button(1, (P.clock - t0) % 0.5 < 0.08)
					watch("nailing it")
				end)
			end
			e:button(1, false)
			want(Interact.boarding == nil and Doors.count(w) > 0, "it's up")
			P.run(0.6, function() clear() watch("after") end)
			done("boarding a window with the " .. name)
			local s = P.server("Openings").by[105]
			for k in table.clone(s.boards) do P.server("Openings").drop(s, k, false) end
			P.run(0.4, clear)
		end
	end
	if doing("crawl") or doing("lift") then
		local Net = e:require(e.game:GetService("ReplicatedStorage").Shared.Net, "server")
		local mate = e:join2("Friend")
		e.toMate = function(name, _, what)
			if name == "Crew" and typeof(what) == "buffer" then e:say2(Net.Crew, what) end
		end
		e:say2(Net.Report, "ready")
		P.run(0.6, clear)
		local other = People.all[mate]
		local function beside(x, z) other.root.CFrame = CF.new(x, P.Land.height(x, z) + 2.95, z) end
		local function fell(p) p.bornAt = -99 e.cx = "server" People.hurt(p, 500, p.pos + V.new(0, 0, 4), "claw") end
		if doing("crawl") then
			start()
			hold("bat")
			beside(20, 180)
			P.run(0.4, clear)
			fresh()
			fell(me)
			P.run(1.4, function() clear() watch("going down") end)
			want(Body.fallen, "on the floor")
			e:key("W", true)
			P.run(5, function() clear() watch("crawling") end)
			e:key("W", false)
			P.run(1, function() clear() watch("lying still") end)
			done("dragging yourself along")
			beside(Body.feet.X + 2, Body.feet.Z + 3)
			P.run(0.2, clear)
			e:say2(Net.Act, "lift", me.seat, "on") P.run(3.4, function() clear() watch("being got up") end) e:say2(Net.Act, "lift", me.seat, "done")
			P.run(1.5, function() clear() watch("being got up") end)
			want(not Body.fallen and Body.alive, "up again")
			done("being got up")
		end
		if doing("lift") then
			start()
			for _, name in { "bat", "hammer" } do
				hold(name)
				me.hp = 100
				beside(20, 296)
				P.run(0.4, clear)
				fell(other)
				local at = V.new(20, P.Land.height(20, 296) + 1.2, 296)
				P.run(1.2, function() clear() P.face(at) end)
				fresh()
				e:key("E", true)
				P.run(4, function() clear() watch("getting them up") end)
				e:key("E", false)
				P.run(1, function() clear() watch("and yours back out") end)
				want(not other.down, "they're up")
				want(Hands.name == name, "and you've got the " .. name .. " again")
				done("getting a friend up, with the " .. name)
			end
		end
	end
	P.say(string.format("grip: %d right, %d wrong", right, wrong))
end
