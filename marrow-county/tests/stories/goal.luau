-- the one thing to do next: does it say the right thing at every point, in time, and does it fit?
-- PART=list (every step of the night), again (dying, and what you come back to) or held (dying in one house you've held when
-- you've a bed in another: which one to go back to, what it was that gave you away, and how fast you mend)
return function(P)
	local e, V = P.e, P.V
	local process = require("@lune/process")
	local Body, Goal, Hud, Interact, Herd = P.client("Body"), P.client("Goal"), P.client("Hud"), P.client("Interact"), P.client("Herd")
	local People, Openings, Brain, Director, World = P.server("People"), P.server("Openings"), P.server("Brain"), P.server("Director"), P.server("World")
	local Day = e:require(e.game:GetService("ReplicatedStorage").Shared.Day, "server")
	local me = People.all[e.player]
	Director.calm = true
	local bad = 0
	local function want(ok, what) if not ok then bad += 1 P.say("WRONG:", what) end end
	local function clean() for _, w in Brain.all do Brain.remove(w) end P.run(0.1) end
	local last = nil
	local was = Hud.goal
	Hud.goal = function(head, line, secs) last = head P.say("   GOAL:", head, "|", line) return was(head, line, secs) end
	local hint = Hud.hint
	Hud.hint = function(line, ...) P.say("   tip:", line) return hint(line, ...) end
	local say = Hud.say
	Hud.say = function(line, ...) P.say("   say:", line) return say(line, ...) end
	local function skip(hour) Director.began -= Day.untilHour(e.now + 1000 - Director.began, hour) e.workspace:SetAttribute("Began", Director.began) end
	local function told(head, secs)
		local t0 = P.clock
		while last ~= head and P.clock - t0 < (secs or 4) do P.run(0.2) end
		want(last == head, string.format("wanted %q, it says %q", head, tostring(last)))
		P.run(2.2)
	end
	local part = process.env.PART or "list"
	if part == "first" then
		-- what's on the screen, second by second, for somebody who sets off up the road
		local gui = e.player.PlayerGui
		local shown = ""
		e:key("W", true)
		for i = 1, 90 do
			P.run(0.5)
			if i % 4 == 0 then P.face(V.new(P.Land.near and 0 or 0, 14, Body.feet.Z - 30)) end
			local line = ""
			for _, d in gui:GetDescendants() do
				if d:IsA("TextLabel") and d.Text ~= "" and d.TextTransparency < 0.5 and #d.Text > 9 and not d:FindFirstAncestorWhichIsA("TextButton") then
					local ok = true
					local up = d.Parent
					while up and up.ClassName ~= "ScreenGui" do if up:IsA("GuiObject") and not up.Visible then ok = false end up = up.Parent end
					if ok then line ..= d.Text .. " / " end
				end
			end
			if line ~= shown then shown = line P.say("SCREEN", line) end
			if i == 6 or i == 14 or i == 30 then P.shot("after " .. i / 2 .. " s", 120) end
		end
		e:key("W", false)
	elseif part == "list" then
		last = Goal.head -- said before anybody was listening
		told("GET TO THE FARMHOUSE", 14)
		P.shot("the start")
		clean()
		P.put(1.5, 30) P.face(V.new(1, 17, 0))
		told("FIND A HAMMER") P.shot("at the house")
		People.give(me, "hammer", 1)
		told("FIND PLANKS AND NAILS") P.shot("wood")
		People.give(me, "plank", 4) People.give(me, "nails", 12)
		P.put(1.2, 8) P.face(V.new(0.6, 18, -6))
		told("BOARD UP THE BEDROOM") P.shot("in the hall")
		e.cx = "server"
		for _, id in { 117, 110 } do
			local s = Openings.by[id]
			for _ = 1, 2 do
				local slot = Openings.hold(s, V.new(-10, 14, -8))
				if slot then for _ = 1, 40 do if not Openings.blow(s, slot, 1, 1) then break end end end
			end
		end
		P.put(-9.5, -8) P.face(World.knots[1].prop.CFrame.Position)
		told("BREAK THE KNOT") P.shot("the knot")
		e.cx = "server"
		Director.strike(1, 1000, World.knots[1].prop.CFrame.Position)
		told("KEEP THEM OUT") P.shot("it's gone", 60)
		clean()
		P.run(20)
		e.cx = "server"
		P.shot("holding", 60)
		Director.houses[1].till = 0
		told("PACK THE CRACK", 6) P.shot("the crack")
		e.cx = "server"
		Director.seal(1)
		skip(21)
		told("SLEEP, IF YOU CAN", 6) P.shot("sealed")
		P.put(0, 60) -- (and out in the yard there's nowhere to)
		told("LAST UNTIL MORNING", 6) P.shot("out in the yard")
		skip(6.2)
		told("FOLLOW THE ROAD TO TALLOW", 8) P.shot("morning")
		-- stood still, it says it again; not straight away, and not over and over
		last = nil
		local n0 = P.clock
		while not last and P.clock - n0 < 80 do P.run(0.5) end
		P.say(string.format("said again after %.0f s of standing about", P.clock - n0))
		want(P.clock - n0 > 30 and P.clock - n0 < 60, "said again too soon, or never")
	elseif part == "held" then
		local lines = {}
		local words = Hud.epitaph
		Hud.epitaph = function(line, ...) table.insert(lines, line) return words(line, ...) end
		local Noise = P.server("Noise")
		skip(9)
		clean()
		e.cx = "server"
		-- the farmhouse is theirs already
		Director.keep(1)
		-- and they've just held the sheriff's office
		local h = World.houses[6]
		local at = h * V.new(0, 0, 4)
		P.put(at.X, at.Z, at.Y + 3) P.run(1)
		e.cx = "server"
		Director.strike(6, 1000, World.knots[6].prop.CFrame.Position)
		told("KEEP THEM OUT", 6)
		clean()
		e.cx = "server"
		Director.houses[6].till = 0
		told("PACK THE CRACK", 6)
		-- somebody runs down the street, and something thirty feet off hears it
		at = V.new(300, 19, -20)
		P.put(at.X, at.Z, 22) P.run(0.5)
		e.cx = "server"
		local w = Brain.spawn("fresh", "fresh_denim", at + V.new(29, 0, 0), V.new(1, 0, 0), "wander")
		w.burst = 99
		P.run(0.2)
		e.cx = "server"
		Noise.emit(me.pos + V.new(0, 1, 0), 62, 0.4, e.player, "step")
		want(w.woke and w.woke.what == "step", "it doesn't know what woke it")
		me.bornAt = -99
		Brain.hurt(e.player, w, 500, w.pos)
		clean()
		P.run(5.6)
		P.shot("what gave you away", 60)
		local heard = false
		for _, l in lines do if string.find(l, "It heard you running, from 30 feet away.", 1, true) then heard = true end end
		want(heard, "it doesn't say what gave you away")
		P.run(4)
		me = People.all[e.player]
		want(me.alive and me.cell // 100 == 1, "woke up in the farmhouse: " .. me.cell)
		told("GO BACK TO THE SHERIFF'S OFFICE", 14) P.shot("which one", 60)
		-- mending: in a house that's yours, in somebody else's, and out of doors; keeping still and not
		local function mend(x, z, y, moving)
			P.put(x, z, y) P.run(0.3)
			e.cx = "server"
			me.hp, me.bleed, me.hurtAt, me.food, me.water = 20, 0, -99, 1, 1
			if moving then e:key("W", true) end
			local t0 = P.clock
			P.run(6)
			if moving then e:key("W", false) end
			e.cx = "server"
			return (me.hp - 20) / (P.clock - t0), me.cell
		end
		local yours, c1 = mend(-9.5, -8, nil)
		local walking = mend(0, 38, nil, true)
		local out, c2 = mend(20, 60, nil)
		h = World.houses[3]
		at = h * V.new(0, 0, 6)
		local other, c3 = mend(at.X, at.Z, at.Y + 3)
		P.say(string.format("a second gives back %.2f in your own house (%d), %.2f in somebody else's (%d), %.2f out of doors (%d), %.2f on the move", yours, c1, other, c3, out, c2, walking))
		want(yours > 1.4 and other > 0.9 and other < yours and out > 0.6 and out < other and walking < 0.5 and walking > 0.3, "not the way it ought to come back")
		e.cx = "server"
		me.hp = 69 P.run(4) e.cx = "server"
		want(me.hp > 72 and me.hp < 80.1, "indoors it goes on to 80: " .. me.hp)
		skip(21)
		told("LAST UNTIL MORNING", 8) P.shot("at night", 60)
		want(string.find(Goal.line, "the sheriff's office", 1, true) ~= nil, "at night it doesn't say which: " .. Goal.line)
	else
		skip(21)
		clean()
		People.give(me, "bat", 1)
		P.put(3, 100) P.face(V.new(0, 14, 60)) P.run(0.6)
		P.tap("F") P.run(0.6)
		want(me.light, "the torch isn't on")
		-- killed on the road
		e.cx = "server"
		me.bornAt = 0
		People.hurt(me, 500, me.pos + V.new(0, 0, -4), "claw")
		P.run(8.5)
		me = People.all[e.player]
		want(me.alive and me.hp == 100, "not back, or not whole: " .. tostring(me.hp))
		want(me.slots[1] ~= nil, "nothing in hand")
		P.say("came round at", me.pos, "holding", me.slots[1] and me.slots[1].name, "noticed", me.visible)
		P.shot("coming round", 140)
		told("GET BACK TO THE FARMHOUSE", 12) P.shot("what it says", 140)
		local w for _, x in Brain.all do if string.find(x.look, "survivor") then w = x end end
		want(w ~= nil and w.lit, "no body up and about with a torch")
		if w then
			local o = Herd.all[w.id]
			want(o and o.lamp ~= nil, "its torch isn't lit")
			for _, far in { 60, 34, 16 } do
				e.cx = "server"
				P.put(w.pos.X, w.pos.Z + far) P.face(w.pos + V.new(0, 4, 0)) P.run(0.4) P.face(w.pos + V.new(0, 4, 0)) P.run(0.05)
				P.say(string.format("from %d: level %d, lamp %.1f off the ground, %.1f from it", far, o.level, o.lamp.Position.Y - w.pos.Y, ((o.lamp.Position - w.pos) * V.new(1, 0, 1)).Magnitude))
				P.shot("your body from " .. far, 150)
			end
			e.cx = "server"
			Brain.struck(w, "chest", 1e4, V.new(0, 0, -5), 10, e.player)
			e:require(e.game:GetService("ReplicatedStorage").Shared.Net, "server").Tell:FireAllClients("struck", w.id, "chest", V.new(0, 0, -5), 1, "dead", false, e.player)
			P.run(3) P.shot("and down again", 150)
			P.run(6)
			want(o.glow <= 0, "its torch is still on after it's dead: " .. tostring(o.glow))
		end
	end
	P.say(bad == 0 and "ALL RIGHT" or bad .. " WRONG")
end
