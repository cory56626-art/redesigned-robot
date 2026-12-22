-- infected where the land stops. PART=push (shoved off the quay), leap (you go over, and it comes after you), wade (as far
-- into the sea as they'll go, and out again as it rises), walk (the length of the pier and back, and up from under the quay)
local process = require("@lune/process")
return function(P)
	local e, V, Land = P.e, P.V, P.Land
	local env = process.env
	local rs = e.game:GetService("ReplicatedStorage")
	local CF = require("@lune/roblox").CFrame
	local Body, Herd, Ear, Tide = P.client("Body"), P.client("Herd"), P.client("Ear"), P.client("Tide")
	local People, Brain, Director, Footing = P.server("People"), P.server("Brain"), P.server("Director"), P.server("Footing")
	local Sea = e:require(rs.Shared.Sea, "server")
	Director.calm = true
	local me = People.all[e.player]
	local bad = 0
	local function want(ok, what) if not ok then bad += 1 P.say("WRONG:", what) end end
	local function well() me.hp, me.bleed, me.arm, me.ankle, me.cold, me.bornAt, me.down = 100, 0, 0, 0, 0, -99, nil Body.effort, Body.pain, Body.daze, Body.loss = 0, 0, 0, 0 end
	local function clean() e.cx = "server" for _, w in Brain.all do Brain.remove(w) end P.run(0.1) end
	local function tide(level, rising)
		for t = 0, 1400, 5 do
			if math.abs(Sea.level(t) - level) < 0.12 and (rising == nil or (Sea.level(t + 10) > Sea.level(t)) == rising) then
				e.workspace:SetAttribute("Began", e.now + 1000 - t)
				return
			end
		end
		error("no such tide")
	end
	local heard = {}
	local play = Ear.play
	Ear.play = function(name, ...) heard[name] = (heard[name] or 0) + 1 return play(name, ...) end
	local function side(note, at, off, wide) if env.SHOTS then P.shots:take(CF.lookAt(at + off, at), wide or 48, note, 60) end end
	local function body(w) local o = Herd.all[w.id] return o and o.w.pose.Pelvis and o.w.pose.Pelvis.Position end
	local function line(w)
		local b = body(w)
		local o = Herd.all[w.id]
		return string.format("%-7s at %.1f,%.2f,%.1f wet %.2f hp %.0f | drawn %s %s", w.state, w.pos.X, w.pos.Y, w.pos.Z, w.wet, w.hp, if b then string.format("%.1f,%.2f,%.1f", b.X, b.Y, b.Z) else "gone", if o and o.dead then "DEAD" else "")
	end
	local part = env.PART or "push"
	local level = tonumber(env.LEVEL or "-2")
	tide(level)
	P.run(0.3)
	if part == "push" then
		for _, kind in string.split(env.KINDS or "fresh:fresh_fisher resident:resident_logger crusted:crusted_pumps", " ") do
			local k, look = kind:match("(.+):(.+)")
			clean() well()
			P.put(500, 294.6)
			P.face(V.new(500, Body.cf.Position.Y - 0.6, 310))
			P.run(0.4)
			e.cx = "server"
			local w = Brain.spawn(k, look, V.new(500, 7, 299.4), V.new(0, 0, -1), "still")
			P.run(0.4)
			P.say(k, "before:", line(w))
			local gone = false
			for try = 1, 9 do
				w.think = 1e9
				Body.effort = 0
				while w.state == "down" or w.state == "rise" do P.run(0.1) end -- (or it'd be a stamp, not a shove)
				P.tap("V")
				local b0 = P.clock
				for i = 1, 26 do
					P.run(0.05)
					if w.fall and not gone then gone = true P.say(string.format("  over, on shove %d", try)) end
					if gone and i % 3 == 1 then side(k .. " " .. i, V.new(w.pos.X, 3, 302), V.new(17, 5, 9), 60) end
					if w.fall == nil and gone and P.clock - b0 > 1.2 then break end
				end
				if gone then break end
				P.put(500, math.min(w.pos.Z - 4.4, 296))
				P.face(V.new(w.pos.X, Body.cf.Position.Y - 0.6, w.pos.Z))
			end
			want(gone, k .. " wouldn't go over")
			P.say("  1 s after:", line(w))
			w.think = 0
			for i = 1, 4 do
				P.run(1.2)
				P.say("  ", line(w))
				side(k .. " later " .. i, V.new(w.pos.X, math.max(w.pos.Y, -3) + 2, w.pos.Z), V.new(13, 6, 7), 60)
			end
			if level > 1 then want(w.dead, "it's still about") else want(not w.dead, "it died of that") want(w.pos.Y < 0, "it's not down there") end
			local b = body(w)
			if b then want(math.abs(b.Y - w.pos.Y) < 5 and ((b - w.pos) * V.new(1, 0, 1)).Magnitude < 7, "its body's somewhere else") end
		end
	elseif part == "leap" then
		well()
		P.put(500, 306, math.max(Land.height(500, 306), level - 4.67) + 2.95)
		P.face(V.new(500, Body.cf.Position.Y + 2, 290))
		P.run(1)
		for _, kind in { { "fresh", "fresh_nurse" }, { "resident", "resident_farmer" } } do
			clean() well()
			e.cx = "server"
			local w = Brain.spawn(kind[1], kind[2], V.new(500, 7, 288), V.new(0, 0, 1), "hunt")
			w.prey, w.sure, w.seen = e.player, 1, 0
			local over = nil
			for i = 1, 100 do
				P.run(0.1)
				well()
				if w.fall and not over then over = i / 10 end
				if (over or w.leap > 0) and (over == nil or i / 10 - over < 1.2) then side(string.format("%s %.1f", kind[1], i / 10 - (over or 0)), V.new(500, 4, 303), V.new(19, 3, 9), 60) end
				if i % 12 == 0 then P.say(" ", kind[1], line(w)) end
			end
			P.say(kind[1], if over then string.format("went over after %.1f s", over) else "stayed up there")
			want((over ~= nil) == (kind[1] == "fresh"), kind[1] .. (if over then " shouldn't have" else " should have"))
		end
	elseif part == "wade" then
		-- you're out of your depth; they're on the beach
		tide(1.2, true)
		P.run(0.2)
		local z = 330
		while Tide.level - Land.height(350, z) < 6 and z < 420 do z += 1 end
		P.put(350, z, 1.2 - 1.7)
		P.face(V.new(350, Body.cf.Position.Y, 280))
		P.run(2)
		P.say(string.format("you: at z %.0f, %s", Body.feet.Z, if Body.swimming then "swimming" else "standing"))
		clean()
		e.cx = "server"
		local a = Brain.spawn("fresh", "fresh_waitress", V.new(344, 5, 296), V.new(0, 0, 1), "hunt")
		local b = Brain.spawn("resident", "resident_teacher", V.new(357, 5, 296), V.new(0, 0, 1), "hunt")
		a.prey, a.sure, a.seen, b.prey, b.sure, b.seen = e.player, 1, 0, e.player, 1, 0
		local most = 0
		for i = 1, 120 do
			P.run(0.1)
			well()
			for _, w in { a, b } do w.prey, w.sure, w.seen = e.player, 1, 0 end -- they don't take their eyes off you
			most = math.max(most, a.wet, b.wet)
			if i % 20 == 0 then P.say("  a", line(a)) P.say("  b", line(b)) end
			if i == 60 then P.shot("at the water's edge", 200) side("from the side", V.new(350, 1, a.pos.Z), V.new(26, 7, 6), 60) end
		end
		want(most > 2.4 and most < 3.6, string.format("the deepest they went was %.2f", most))
		-- and now you're gone, and it rises
		P.put(440, 200)
		for _, w in { a, b } do w.prey, w.sure, w.seen, w.interest = nil, 0, 99, 0 end
		e.workspace:SetAttribute("Began", e.workspace:GetAttribute("Began") - 60)
		for i = 1, 27 do
			P.run(1)
			if i % 9 == 0 then P.say(string.format("  sea %.2f", Footing.sea)) P.say("  a", line(a)) P.say("  b", line(b)) end
		end
		want(a.dead or a.wet < 1.5, "a's still out there") want(b.dead or b.wet < 1.5, "b's still out there")
		want(not a.dead and not b.dead, "the tide got one")
	elseif part == "walk" then
		P.put(470, 290) well()
		P.run(0.3)
		for _, way in { { "resident", "resident_farmer", V.new(478, 7, 290), V.new(478, 7, 428) }, { "fresh", "fresh_denim", V.new(478, 7, 428), V.new(478, 7, 290) }, { "fresh", "fresh_fisher", V.new(500, -1.7, 306), V.new(500, 7, 292) }, { "crusted", "crusted_miller", V.new(560, 7, 292), V.new(384, 6, 292) }, { "fresh", "fresh_nurse", V.new(470, -1.7, 330), V.new(478, 7, 420) } } do
			clean()
			e.cx = "server"
			local w = Brain.spawn(way[1], way[2], way[3], V.new(0, 0, 1), "wander")
			w.k = table.clone(w.k) w.k.walk = 13 w.leave = true w.think = 1e9
			w.state = "hunt"
			Brain.go(w, way[4])
			local fell, secs, low = false, 0, 99
			local last
			for i = 1, 500 do
				e.cx = "server"
				w.state = if w.state == "down" then "down" else "wander"
				P.run(0.1)
				secs += 0.1
				fell = fell or w.fall ~= nil or w.state == "down"
				low = math.min(low, w.pos.Y)
				if (w.pos - way[4]) .Magnitude < 4 and math.abs(w.pos.Y - way[4].Y) < 1.5 then last = true break end
				if not w.target then Brain.go(w, way[4]) end
			end
			P.say(string.format("%s from %s to %s: %s after %.1f s, as low as %.1f%s; now at %s", way[1], tostring(way[3]), tostring(way[4]), if last then "there" else "NOT there", secs, low, if fell then ", and FELL" else "", tostring(w.pos)))
			want(last and not fell, "that's not right")
		end
	end
	local s = {}
	for n, c in heard do if n:find("Splash") or n:find("BodyFall") or n:find("Stroke") or n:find("StepWater") or n:find("Rung") then table.insert(s, n .. " " .. c) end end
	P.say("heard: " .. table.concat(s, ", "))
	P.say(if bad == 0 then "all as it should be" else bad .. " WRONG")
end
