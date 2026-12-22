-- the one thing to do next: does it say the right thing at every point, in time, and does it fit?
-- PART=list (every step of the night) or again (dying, and what you come back to)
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
		told("LAST UNTIL MORNING", 6) P.shot("sealed")
		skip(6.2)
		told("FOLLOW THE ROAD TO TALLOW", 8) P.shot("morning")
		-- stood still, it says it again; not straight away, and not over and over
		last = nil
		local n0 = P.clock
		while not last and P.clock - n0 < 80 do P.run(0.5) end
		P.say(string.format("said again after %.0f s of standing about", P.clock - n0))
		want(P.clock - n0 > 30 and P.clock - n0 < 60, "said again too soon, or never")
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
