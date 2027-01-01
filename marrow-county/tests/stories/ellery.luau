-- Ellery, as somebody has it who's come up the river for the first time: what can be seen of it and what can't, the jetty, the
-- line on the road, what's in their cases, and how to get on the wrong side of them. COUNTY=ellery, always.
-- PART=river, jetty, cases, push, loud, leave, die, home, night or sights; none of them, and it's all but the sights
local process = require("@lune/process")
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local People, Brain, Director, Boat, Queue, Landing, World, Noise = P.server("People"), P.server("Brain"), P.server("Director"), P.server("Boat"), P.server("Queue"), P.server("Landing"), P.server("World"), P.server("Noise")
	local Shared = e.game:GetService("ReplicatedStorage").Shared
	local function shared(name) return e:require(Shared[name], "server") end
	local Hull, Items, Net, Land = shared("Hull"), shared("Items"), shared("Net"), shared("Land")
	local Body, Interact, Mine, Hud, River, Hands, Goal = P.client("Body"), P.client("Interact"), P.client("Boat"), P.client("Hud"), P.client("River"), P.client("Hands"), P.client("Goal")
	local PART = process.env.PART
	local bad = 0
	local function part(name) return PART == nil or PART == name end
	local function wrong(...) bad += 1 P.say("WRONG", ...) end
	local function ok(yes, ...) if not yes then wrong(...) end return yes end
	local me = People.all[e.player]
	Director.calm = true
	local FLAT = V.new(1, 0, 1)
	local function hour(h)
		local Day = shared("Day")
		local t = e.now + 1000 - e.workspace:GetAttribute("Began")
		local _, day = Day.at(t)
		for d = day, day + 1 do if Day.when(d, h) > t then Director.skip(Day.when(d, h) - t) break end end
		P.run(0.3)
	end
	local function clear() for _, w in Brain.all do if not w.companion and not w.queued then Brain.remove(w) end end end
	local function goal() return Goal.key .. ": " .. Goal.head .. " / " .. Goal.line end
	local function state() local out = {} for _, m in Queue.all do table.insert(out, m.n .. m.w.state:sub(1, 2)) end return table.concat(out, " ") end
	-- with a key, or a thumb on the glass: the stick's the left one's, and everything else has a button
	local L, R, held, down = P.finger(1), P.finger(2), {}, false
	local BUTTON, WAY = { LeftControl = "crouch", E = "context", V = "shove", Space = "climb" }, { W = { 0, 1 }, S = { 0, -1 }, A = { -1, 0 }, D = { 1, 0 } }
	local glass = e.player.PlayerGui:FindFirstChild("Touch")
	local function key(k, on)
		if not process.env.TOUCH then
			e:key(k, on)
		elseif WAY[k] or k == "LeftShift" then
			held[k] = on
			local x, y, far = 0, 0, if held.LeftShift then 130 else 62
			for n, w in WAY do if held[n] then x += w[1] y += w[2] end end
			local cx, cy = glass.AbsoluteSize.X * 0.2, glass.AbsoluteSize.Y * 0.75
			if (x ~= 0 or y ~= 0) and not down then down = true P.down(L, cx, cy) P.run(0.05) end
			if x ~= 0 or y ~= 0 then P.move(L, cx + x * far, cy - y * far) elseif down then down = false P.up(L) end
		elseif k == "LeftControl" then
			-- (down with one tap, and up with another)
			local f = glass.crouch
			P.down(R, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2) P.run(0.07) P.up(R) P.run(0.07)
		else
			local f = glass[BUTTON[k]]
			if on then ok(f.Visible, k .. " isn't on the screen") P.down(R, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2) else P.up(R) end
		end
	end
	local function about() local n = 0 for _, w in Brain.all do if not w.dead and not w.queued and w.state ~= "still" then n += 1 end end return n end
	-- out of her and on to the boards, with her tied up
	local function ashore()
		if me.aboard then
			Boat.x, Boat.z, Boat.yaw, Boat.v = -20.5, 7, 0, 0
			P.run(0.4) e:say(Net.Act, "boat", "ashore", V.new(-28, 2.6, 7)) P.run(0.8)
		end
		P.put(-30, 7, Landing.moor.Y + 2.95) P.run(0.5)
		ok(not me.aboard, "still in her")
	end
	local function line(n, side) local p = Landing.line[n] local q = Landing.line[n - 1] or p + V.new(6, 0, 0) local way = ((q - p) * FLAT).Unit return p + way:Cross(V.new(0, 1, 0)) * (side or 0), way end

	if process.env.NOISY then
		local emit = Noise.emit
		Noise.emit = function(at, level, carry, who, kind) if who and level > 50 then P.say("noise", kind, level, string.format("%.0f,%.0f", at.X, at.Z), state()) end return emit(at, level, carry, who, kind) end
	end
	P.run(1)
	ok(me.aboard, "you didn't come in aboard her")
	P.say("in at", string.format("%.0f, %.0f", me.pos.X, me.pos.Z), "; she's at", string.format("%.0f, %.0f", Boat.x, Boat.z), "day", Director.day, "hour", string.format("%.1f", Director.hour), goal())

	if part("river") then
		Boat.calm = process.env.CALM ~= nil
		hour(tonumber(process.env.HOUR or "10"))
		-- (in two halves, or it's a long wait: FROM and TO, in studs from the jetty)
		local FROM, TO = tonumber(process.env.FROM or "1070"), tonumber(process.env.TO or "62")
		if FROM < 1070 then local at, way = Landing.upriver(FROM, 0) Boat.x, Boat.z, Boat.yaw = at.X, FROM, math.atan2(-way.X, -way.Z) P.run(0.3) end
		Body.yaw, Body.pitch = Boat.yaw, -0.06
		P.run(1) P.shot("out of the fog")
		if FROM <= 300 then ok(Goal.key ~= "homeward", "it thinks you've been already:", goal()) end
		P.say("you can see", string.format("%.0f", River.sight), "thick", string.format("%.2f", River.thick))
		local from, z0, held = P.clock, Boat.z, nil
		local cracks, next_ = 0, FROM - 90
		local tried, slow, stops = false, P.clock + 3, 0
		local seen = {}
		while Boat.z > TO and P.clock - from < 240 do
			-- steered for the middle of it; and if she's up against something, back off it first
			if math.abs(Boat.v or 0) > 1.5 then slow = P.clock end
			if P.clock - slow > 1.6 then
				if held then key(held, false) held = nil end
				key("W", false) key("S", true) P.run(2.2) key("S", false) slow, stops = P.clock, stops + 1
			end
			local aim = Landing.upriver(math.max(40, Boat.z - 20), 0)
			local d = V.new(aim.X - Boat.x, 0, aim.Z - Boat.z)
			local want = math.atan2(-d.X, -d.Z)
			local off = (want - Boat.yaw + math.pi) % (2 * math.pi) - math.pi
			local k = if off > 0.06 then "A" elseif off < -0.06 then "D" else nil
			if k ~= held then if held then key(held, false) end if k then key(k, true) end held = k end
			key("W", true)
			for i = 1, 2 do if Boat.grips[i] then Body.yaw = Boat.yaw + (if Boat.grips[i].side < 0 then 1.4 else -1.4) P.tap("V") seen.grips = (seen.grips or 0) + 1 end end
			if not Boat.grips[1] and not Boat.grips[2] then Body.yaw = Boat.yaw end
			P.run(0.25)
			if process.env.NOISY and math.floor(P.clock / 4) ~= math.floor((P.clock - 0.25) / 4) then P.say(string.format("%.0f, %.0f going %.1f, aimed %.0f,%.0f, yaw %.2f for %.2f, logs %d, grips %d, cracks %d, seen %.0f", Boat.x, Boat.z, Boat.v or -1, aim.X, aim.Z, Boat.yaw, want, #Boat.logs, (if Boat.grips[1] then 1 else 0) + (if Boat.grips[2] then 1 else 0), Boat.cracks, River.sight)) end
			if Boat.z < next_ then
				next_ -= 130
				P.shot(string.format("%d from the jetty", Boat.z))
				if not tried and Boat.z < FROM - 200 then tried = true me.torch = true People.sendBag(me) P.run(0.2) Hands.light = true P.run(1.6) P.say("with a light:", string.format("%.0f", River.sight)) P.shot("and with a light up") ok(River.sight > 75, "that made no difference", River.sight) Hands.light = false end
			end
			cracks = math.max(cracks, Boat.cracks)
		end
		if held then key(held, false) end key("W", false)
		P.say(string.format("%.0f seconds up it, %d logs about her now, %d planks gone, ran into something and backed off %d times, shoved %d times, %d hp, hold %d", P.clock - from, #Boat.logs, cracks, stops, seen.grips or 0, me.hp, Mine.hold))
		ok(Boat.z <= TO, "you never got there", Boat.x, Boat.z)
		ok(me.alive and not me.down, "and it killed you")
		P.run(1) P.say(goal()) P.shot("as far as that")
	end

	if part("jetty") then
		clear() hour(15) ashore()
		P.face(Landing.line[1] + V.new(-20, 5, 0)) P.run(1.5)
		ok(#Queue.all == 8, "there aren't eight of them", #Queue.all)
		ok(Queue.phase == "turned", "nobody's looked round", Queue.phase)
		P.run(1.5) P.say(goal()) P.shot("the line")
		P.put(-58, 14) P.face(Landing.line[3] + V.new(0, 5, 0)) P.run(1) P.shot("closer")
		local p = line(4, 5) P.put(p.X, p.Z) P.face(Landing.line[4] + V.new(0, 5, 0)) P.run(3) P.shot("one of them")
		P.say("after standing by it:", state())
		ok(#Queue.all == 8, "looking at them's enough to set them off", #Queue.all)
	end

	if part("cases") then
		clear() hour(11) ashore()
		P.run(1.5)
		-- crouched, all the way along, and through the lot
		local found, went = 0, 0
		key("LeftControl", true)
		for n = 1, #Queue.all do
			local case, far = nil, 9
			for _, s in e.game:GetService("CollectionService"):GetTagged("Use") do
				if s.Name ~= "suitcase" and s.Name ~= "box" then continue end
				local d = ((s.Position - Landing.line[n]) * FLAT).Magnitude
				if d < 4 and d < far then case, far = s, d end
			end
			if ok(case, "no case for", n) then
				local p = line(n)
				local out = ((case.Position - p) * FLAT).Unit
				local at = case.Position + out * 2.6
				P.put(at.X, at.Z) P.face(case.Position) P.run(0.5)
				local c = Interact.choice
				if ok(c and c.key == "search", "can't search", n, c and c.key or "nothing", c and c.label or "") then
					local had = 0 for _, k in me.counts do had += k end
					key("E", true) P.run(4) key("E", false) P.run(0.5)
					local has = 0 for _, k in me.counts do has += k end
					went += 1 if has > had then found += 1 end
				end
			end
		end
		key("LeftControl", false)
		P.say("went through", went, "and", found, "had something;", state(), "up and about:", about())
		ok(#Queue.all >= 7, "they didn't put up with that", #Queue.all)
		P.shot("the last of them")
	end

	if part("push") then
		clear() hour(11) if me.aboard then ashore() P.run(1.5) end
		local n0 = #Queue.all
		local p, way = line(4)
		P.put(p.X + way.X * 2.8, p.Z + way.Z * 2.8) P.face(p + V.new(0, 5, 0)) P.run(2.8)
		local four = nil for _, m in Queue.all do if m.n == 4 then four = m end end
		ok(four and four.warned, "it doesn't mind")
		P.shot("it minds")
		P.run(3)
		P.say("pushed in on number 4:", #Queue.all, "of", n0, "left;", state())
		ok(#Queue.all <= n0 - 1 and #Queue.all >= n0 - 3, "that isn't how many should have")
		P.shot("and that's enough") me.hp = 100
		P.run(1) clear()
	end

	if part("loud") then
		clear() hour(11) if me.aboard then ashore() P.run(1.5) end
		local n0 = #Queue.all
		P.put(-66, 22) P.face(Landing.line[2]) P.run(0.5)
		Noise.emit(me.pos, 108, 1.5, e.player, "gun") P.run(1.5)
		P.say("a shot:", #Queue.all, "of", n0, "left;", state())
		ok(#Queue.all < n0 and #Queue.all > 0, "that isn't some of them")
		clear()
	end

	if part("leave") then
		clear() hour(11) if me.aboard then ashore() P.run(2) end
		ok(#Queue.all > 0, "there's nobody in it") local n0 = #Queue.all
		P.put(-27, 7, Landing.moor.Y + 2.95) P.run(0.3)
		e:say(Net.Act, "boat", "board", 1) P.run(1.2)
		ok(me.aboard == 1, "you aren't in her")
		P.say("before:", goal()) ok(Goal.key == "homeward", "it doesn't know you've been", goal())
		-- away north a little, round, and off down the river
		Boat.yaw = math.pi Body.yaw = math.pi P.run(0.2)
		key("W", true) local t, most, came = 0, 0, 0
		local shot = 0
		while t < 24 do
			P.run(0.5) t += 0.5
			local grips = (if Boat.grips[1] then 1 else 0) + (if Boat.grips[2] then 1 else 0)
			most = math.max(most, grips)
			if t == 3 then Body.yaw = math.pi - 2.2 P.run(0.1) P.shot("they've seen") P.say(goal()) Body.yaw = math.pi end
			if t == 7 or t == 11 then Body.yaw = 1.9 P.run(0.1) P.shot("coming") Body.yaw = math.pi end
			if process.env.FIGHT and grips > 0 then local g = Boat.grips[1] or Boat.grips[2] Body.yaw = Boat.yaw + (if g.side < 0 then 1.4 else -1.4) P.tap("V") end
		end
		key("W", false)
		P.say("she's at", string.format("%.0f, %.0f", Boat.x, Boat.z), "phase", Queue.phase, "left ashore", #Queue.all, "under", Boat.under_, "on her at most", most, "hp", me.hp, state())
		ok(Queue.phase == "come", "they let her go")
		ok(#Queue.all <= 3, "they never got to the end of the jetty", #Queue.all)
		ok(me.alive, "and it killed you")
	end

	if PART == "mate" then
		-- CREW of you (2): a longer line for more of you; all of you away in her; and then one of you still ashore when she goes
		local crew = tonumber(process.env.CREW or "2")
		local mates = {}
		for i = 2, crew do
			local x = e:join2("Friend" .. i) table.insert(mates, x)
			P.run(0.4) e:say2(Net.Report, "ready")
			for _ = 1, 30 do if not People.all[x] then P.run(0.2) end end
			if not People.all[x] then P.say("(they never turned up on their own)") e.cx = "server" People.spawn(x) end P.run(0.4)
		end
		P.run(1)
		for _, x in mates do local p = People.all[x] ok(p and p.aboard, "they didn't come in aboard her") P.say("a friend:", p and p.aboard, p and string.format("%.0f, %.0f", p.pos.X, p.pos.Z)) end
		hour(11) ashore() P.run(2)
		P.say(crew, "of you:", #Queue.all, "in the line") ok(#Queue.all == Queue.count(crew), "there ought to be", Queue.count(crew))
		P.put(-40, 2) P.face(V.new(-70, 5, -4)) P.run(0.5) P.shot("the line for " .. crew)
		local function ride() for _, x in mates do local p = People.all[x] if p and p.aboard then p.model.HumanoidRootPart.CFrame = Boat.berth(p.aboard) * CF.new(0, 2.95, 0) end end end
		local left = if process.env.LEFT then People.all[mates[#mates]] else nil
		for i, x in mates do local p = People.all[x] if p == left then Boat.leave(p) p.model.HumanoidRootPart.CFrame = CF.new(-60, 3.2 + Land.height(-60, 6), 6) elseif not p.aboard then Boat.board(p, i + 1) end end
		P.put(-27, 7, Landing.moor.Y + 2.95) P.run(0.3) e:say(Net.Act, "boat", "board", 1) P.run(1)
		ok(me.aboard == 1, "you aren't in her") Boat.yaw = math.pi Body.yaw = math.pi P.run(0.2)
		local most, hurt = 0, 0
		key("W", true)
		for i = 1, 240 do
			ride() P.run(0.1)
			most = math.max(most, (if Boat.grips[1] then 1 else 0) + (if Boat.grips[2] then 1 else 0))
			if i == 60 then Body.yaw = 1.9 P.run(0.1) P.shot("here they come") Body.yaw = math.pi end
		end
		key("W", false)
		P.say("phase", Queue.phase, "left ashore", #Queue.all, "under", Boat.under_, "on her at most", most, "; hp", me.hp, left and ("theirs " .. left.hp .. " " .. tostring(left.alive)) or "")
		ok(Queue.phase == "come", "they let her go") ok(me.alive, "and it killed you") ok(most > 0 or left, "none of them got to her")
		for _, x in mates do local p = People.all[x] if p ~= left then ok(p and p.alive and p.aboard, "a friend's not in her") end end
	end

	if part("die") then
		clear() hour(11) if me.aboard then ashore() end
		P.put(-90, 6) me.counts.nails = 7 P.run(0.3)
		Brain.spawn("fresh", "fresh_denim", V.new(-94, 0, 8), nil, "hunt")
		People.die(me, V.new(-94, 0, 8), "fresh") P.run(0.5)
		local t = 0
		while not (me ~= People.all[e.player] or me.alive and me.aboard) and t < 40 do P.run(0.5) t += 0.5 me = People.all[e.player] or me end
		me = People.all[e.player] P.run(2)
		ok(me and me.alive and me.aboard, "you didn't wake up in her", me and me.aboard)
		P.say("woke after", t, "at", string.format("%.0f, %.0f", Boat.x, Boat.z), "nails", me.counts.nails or 0, "pack", #P.server("Packs").all, goal())
		P.shot("in the bottom of her")
		P.run(3)
	end

	if part("home") then
		hour(11)
		if not me.aboard then P.put(Boat.x + 3.5, Boat.z, 1) e:say(Net.Act, "boat", "board", 1) P.run(1) end
		Boat.x, Boat.z, Boat.yaw = Landing.upriver(1052, 0).X, 1052, math.pi + 0.3 P.run(0.3) Body.yaw = Boat.yaw
		P.say(goal()) P.shot("back to the fog")
		local calls, to = 0, nil
		e.teleport = function(_, list, o) calls += 1 to = o error("772: it's full") end
		P.server("Crossing").instant = true
		key("W", true) local t = 0
		while t < 30 and calls == 0 do P.run(0.5) t += 0.5 end
		key("W", false) P.run(8)
		P.say("tried", calls, "times after", t, "seconds; lost", Boat.lost, "held", Boat.held, "at", string.format("%.0f, %.0f", Boat.x, Boat.z))
		ok(calls > 0 or process.env.STUDIO, "it never took you") ok(not Boat.held, "she's still held")
		P.run(5) P.shot("put back")
	end

	if part("night") then
		clear() ashore() hour(20.5)
		Director.calm = false
		P.put(-104, -30) P.run(1) P.say(goal()) P.shot("in the waiting room, at night")
		P.run(20) P.say("after a bit:", about(), "about;", state(), "hp", me.hp)
	end

	if part("sleep") then
		-- the lock-keeper's bed, with his door open and with it shut
		clear() ashore() hour(20.5) Director.calm = true
		local Sleep, Openings = P.server("Sleep"), P.server("Openings")
		local bed = nil
		for _, x in e.game:GetService("CollectionService"):GetTagged("Use") do if x:GetAttribute("Bed") and (not bed or (x.Position - V.new(-104, 8, -138)).Magnitude < (bed.Position - V.new(-104, 8, -138)).Magnitude) then bed = x end end
		if ok(bed, "nowhere to lie down") then
			P.put(bed.Position.X + 3.4, bed.Position.Z) P.face(bed.Position) P.run(0.4)
			local house = me.cell // 100
			local one = nil
			for _, s in Openings.all do if s.o.kind == "door" and s.o.house == house and (s.o.a == 0 or s.o.b == 0) then one = s end end
			one.open = 1 Openings.refresh(one)
			local why = Sleep.lie(me, bed)
			P.say("with the door open:", why) ok(why and why:find("door") and not me.bed, "you'd sleep with the door open?")
			one.open = 0 Openings.refresh(one)
			Sleep.luck = "quiet"
			why = Sleep.lie(me, bed)
			P.say("with it shut:", why, me.bed ~= nil) ok(me.bed, "can't lie down in it", why)
			P.run(1) Sleep.settle(me, true)
			local t, h0, day0 = 0, Director.hour, Director.day
			while t < 90 and (Sleep.night or t < 6) do P.run(1) t += 1 Sleep.settle(me, true) end
			P.say(string.format("lay down at %.1f on day %d, up at %.1f on day %d, %d seconds; %d hp; %s", h0, day0, Director.hour, Director.day, t, me.hp, state()))
			ok(Director.day == day0 + 1 and Director.hour > 4, "the night never went by")
			ok(#Queue.all == 8, "and they didn't wait", #Queue.all)
		end
	end

	if PART == "sights" then
		Brain.still = true hour(tonumber(process.env.HOUR or "14")) ashore() P.run(2) if process.env.LIT then P.tap("F") P.run(0.3) end
		-- (stood there, looking there, and how far up what's being looked at is)
		local function see(x, z, ax, az, what, up)
			P.put(x, z)
			local floor = Body.cf.Position.Y - 5.3
			P.face(V.new(ax, floor + (up or 4), az)) P.run(1) P.shot(what)
		end
		see(-52, 6, -90, 0, "up the jetty") see(-78, 22, -104, -23, "the waiting room", 5)
		see(-95, -25.5, -114, -33, "inside it", 3.5) see(-94.5, -26, -99, -27.5, "the ticket window", 3.2) see(-92.6, -34.6, -98, -41, "left luggage", 3)
		see(-84, -128, -104, -138, "the lock-keeper's", 5) see(-99, -136, -95, -128, "his kitchen", 3) see(-97, -143, -96, -150, "his office", 3) see(-107, -131, -112, -128, "his bed", 2)
		see(-60, -150, 0, -182, "the gate", 4) see(-210, 66, -226, 84, "the camp", 1) see(-140, 24, -150, 46, "the ferry shed", 4) see(-270, 30, -316, 36, "the slide", 4)
		for _, n in { 2, 5 } do local p = line(n, 4) see(p.X, p.Z, Landing.line[n].X, Landing.line[n].Z, "number " .. n, 3.4) end
	end
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
