-- the shift. PART=pull (from the foreman's office, with some of them about on the street: they all come in, stand at the line,
-- and go home), clock (it goes by itself at six; what the tide board says), wake (you're seen; it's not a shift any more)
return function(P)
	local e, V = P.e, P.V
	local env = require("@lune/process").env
	local CF = require("@lune/roblox").CFrame
	local rs = e.game:GetService("ReplicatedStorage")
	local Body, Herd, Interact, Hud, Ear = P.client("Body"), P.client("Herd"), P.client("Interact"), P.client("Hud"), P.client("Ear")
	local Brain, Director, Harbour, Works, People = P.server("Brain"), P.server("Director"), P.server("Harbour"), P.server("Works"), P.server("People")
	local Nav, Day, Sea = e:require(rs.Shared.Nav, "server"), e:require(rs.Shared.Day, "server"), e:require(rs.Shared.Sea, "server")
	Director.calm = true
	local bad = 0
	local function want(ok, what) if not ok then bad += 1 P.say("WRONG:", what) end end
	local cf = CF.new(598, 0, 292) * CF.Angles(0, math.pi, 0)
	local function inside(x, z, y) local p = cf * V.new(x, 0, z) return V.new(p.X, Harbour.pull.Position.Y - 5 + (y or 0), p.Z) end
	local played = {}
	local play = Ear.play
	Ear.play = function(name, where, o) played[name] = (played[name] or 0) + 1 return play(name, where, o) end
	local part = env.PART or "pull"
	local hour = if part == "clock" then 17.9 else 14.2
	e.workspace:SetAttribute("Began", e.now + 1000 - Day.when(2, hour))
	e.cx = "server"
	Director.began = e.workspace:GetAttribute("Began")
	print(#Works.places .. " places at the line of " .. #Harbour.line)
	for _, w in Brain.all do Brain.remove(w) end
	local me = People.all[e.player]
	-- (whoever's in there may well object. It's not what this is about)
	local hits, by = 0, {}
	Brain.hurt = function(_, w, ...) hits += 1 by[w.look] = (by[w.look] or 0) + 1 end
	local ws = {}
	local function line(name, w)
		local legs = {}
		for k = w.leg, math.min(#w.legs, w.leg + 3) do
			local l = w.legs[k]
			table.insert(legs, string.format("%.0f,%.0f%s", l.at.X, l.at.Z, if l.way then "(" .. l.way.kind .. " " .. l.way.id .. ")" else ""))
		end
		return string.format("%-7s %-7s at %.0f,%.0f cell %d%s%s > %s", name, w.state, w.pos.X, w.pos.Z, w.cell, if w.shift then " (shift)" else "", if w.target then string.format(" to %.0f,%.0f", w.target.X, w.target.Z) else "", table.concat(legs, " > "))
	end
	if part == "pull" or part == "wake" or part == "way" then
		local p = inside(10.3, 19.2)
		P.put(p.X, p.Z, p.Y + 2.95)
		P.run(5) -- (time for the ones who live here to be here)
		e.cx = "server"
		for name, a in { ["fisher"] = { "fresh", "fresh_fisher", 500, 262 }, ["logger"] = { "resident", "resident_logger", 446, 262 }, ["pumps"] = { "crusted", "crusted_pumps", 556, 236 }, ["usher"] = { "dowser", "dowser_usher", 530, 262 }, ["denim"] = { "fresh", "fresh_denim", 396, 264 }, ["nurse"] = { "fresh", "fresh_nurse", 470, 148 } } do
			ws[name] = Brain.spawn(a[1], a[2], V.new(a[3], 7, a[4]))
			ws[name].burst = 1e9
		end
		me.hp, me.bornAt = 100, -99
		P.run(0.5)
		-- (anyone who'd seen you come in; and the Director thinks there are too many about for the time of day)
		e.cx = "server"
		for _, w in Brain.all do
			if w.state == "hunt" or w.state == "attack" then P.say(w.look .. " had seen you") Brain.remove(w) end
			w.leave = false
		end
		P.face(Harbour.pull.Position)
		P.run(0.4)
		local c = Interact.choice
		P.say("you could", if c then c.verb .. " " .. c.label else "nothing")
		want(c and c.key == "pull", "the chain can be pulled")
		P.shot("the chain", 30)
		e:key("E", true)
		P.run(0.7)
		P.shot("pulling", 30)
		P.run(0.6)
		e:key("E", false)
		want(Works.over > 0, "it went")
		P.run(0.3)
		c = Interact.choice
		P.say("and now", if c then c.verb .. " " .. c.label else "nothing")
		local n, before = 0, hits
		P.say(hits .. " blows before it went")
		for _, w in Brain.all do if w.shift then n += 1 end end
		P.say(n .. " on their way or there already")
		want(ws.fisher.shift and ws.logger.shift and ws.pumps.shift and ws.denim.shift, "everything on the street heard it")
		want(not ws.usher.shift, "but not the blind one")
		want(not ws.nurse.shift, "nor the one up in the town")
		-- (left to itself it can feel its way along the cannery wall and put a window in, and they'd all go and see what that was)
		Brain.remove(ws.usher)
		ws.usher = nil
		-- down behind the desk, out of sight of the window on to the floor
		e:key("C", true) P.run(0.1) e:key("C", false)
		local q = inside(18, 13.8)
		P.put(q.X, q.Z, q.Y + 1.6)
		P.face(inside(4, 0, 3))
		if part == "way" then
			-- just the first of it, closely
			for i = 1, 16 do
				P.run(1)
				for name, w in { fisher = ws.fisher, logger = ws.logger } do P.say(line(name, w)) end
			end
			return
		end
		for i = 1, (if part == "wake" then 6 else 7) do
			P.run(10)
			local out, there = {}, 0
			for name, w in ws do table.insert(out, line(name, w)) end
			for _, w in Brain.all do if w.state == "work" then there += 1 end end
			table.sort(out)
			P.say(string.format("%d s: %d at work, hp %.0f, fear %.2f\n      %s", i * 10, there, me.hp, Herd.fear, table.concat(out, "\n      ")))
			if i == 2 or i == 6 then
				P.shot("through the window " .. i, 90)
				P.shots:take(CF.lookAt(inside(1.4, 9.4, 8.6), inside(4, -6, 2.4)), 74, "the line", 80)
				P.shots:take(CF.lookAt(inside(-9, 0.4, 4.6), inside(4, 0, 3.4)), 60, "between the lines", 80)
			end
			if i == 6 then
				for k = 1, 5 do
					P.run(0.42)
					P.shots:take(CF.lookAt(inside(7.6, 0.3, 4.2), inside(1, -0.3, 3.4)), 46, "hands " .. k, 60)
				end
				want(ws.fisher.state == "work" and ws.logger.state == "work" and ws.denim.state == "work", "they're all in by now")
				want(ws.pumps.state == "work", "and the slow one")
			end
			if part == "wake" and i == 6 then
				-- hammering on the wall behind them
				local Noise = P.server("Noise")
				e.cx = "server"
				Noise.emit(me.pos, 58, 0.4, e.player, "step")
				P.run(0.2)
				local up = 0
				for _, w in Brain.all do if w.state == "hunt" then up += 1 end end
				P.say("a heavy step: " .. up .. " of them looked round")
				P.run(4)
				break
			end
		end
		-- (what happens at the end of the shift: tests/shift)
		if part == "pull" then
			want(hits == before, "nobody laid a hand on you while they were at it: " .. hits - before)
		end
		for k, n in by do P.say(k .. " hit you " .. n .. " times") end
	elseif part == "clock" then
		P.put(446, 268, 9.95)
		P.run(1)
		e.cx = "server"
		local w = Brain.spawn("resident", "resident_logger", V.new(420, 7, 262))
		print(Harbour.tides.Text)
		local d = P.server("Stage")
		for day = 1, 5 do
			print(string.gsub(Works.tides(day), "\n", " | "))
			for _, t in Sea.turns(day) do print("   ", Day.said(t.hour), if t.low then "low" else "high", string.format("%.2f", Sea.tide(day, t.hour))) end
		end
		P.run(16)
		P.say(string.format("%.2f o'clock, whistle %s, %s", Director.hour, if Works.over > 0 then "blown" else "not blown", line("logger", w)))
		want(Works.over > 0, "it goes by itself at six")
		e:key("Tab", true) P.run(0.1) e:key("Tab", false) P.run(0.6)
		P.shot("watch", 60)
		-- the board
		local at = Harbour.tides.Parent.Parent
		local eye = at.CFrame * CF.new(0, 0, 5.4)
		P.put(eye.Position.X, eye.Position.Z, eye.Position.Y - 2.2)
		P.face(at.Position)
		P.run(0.5)
		P.shot("the board", 40)
	end
	local list = {}
	for k, n in played do table.insert(list, k .. " " .. n) end
	table.sort(list)
	print("played: " .. table.concat(list, ", "))
	P.say(if bad == 0 then "all as it should be" else bad .. " wrong")
end
