-- finding a hammer and putting boards up: what the game tells you, what each tool can do, and what gets in the way.
-- PART=porch, tools, close, stock, or grab (something has hold of you with one half up, or it's slow to arrive)
return function(P)
	local e, V = P.e, P.V
	local process = require("@lune/process")
	local Body, Hands, Interact, Doors, Herd, Hud = P.client("Body"), P.client("Hands"), P.client("Interact"), P.client("Doors"), P.client("Herd"), P.client("Hud")
	local People, Openings, Brain, Director, World = P.server("People"), P.server("Openings"), P.server("Brain"), P.server("Director"), P.server("World")
	local me = People.all[e.player]
	Director.calm = true
	local bad = 0
	local function want(ok, what) if not ok then bad += 1 P.say("WRONG:", what) end end
	local function clean() for _, w in Brain.all do Brain.remove(w) end P.run(0.1) end
	local function c() local x = Interact.active or Interact.choice return x and (if x.label ~= "" then x.verb .. " " .. x.label else x.verb) or "nothing" end
	local function hold(tool, planks, nails)
		me.slots = if tool then { { name = tool, wear = 1 } } else {}
		me.hand = 1
		me.counts.plank, me.counts.nails = planks or 0, nails or 0
		People.sendBag(me)
		P.run(0.7)
	end
	for _, name in { "hint", "note" } do
		local was = Hud[name]
		Hud[name] = function(line, ...) P.say("   " .. name .. ":", line) return was(line, ...) end
	end
	-- presses the big button until the board's up. Returns blows and seconds
	local function nailUp(w, secs)
		local t0, n = P.clock, 0
		while Interact.boarding and P.clock - t0 < (secs or 20) do
			local b = Interact.boarding
			local bd for _, x in w.boards do if x.slot == b.slot then bd = x end end
			if bd then P.face(Doors.nailAt(bd, b.which)) end
			local was = b.blows
			e:button(1, true) P.run(0.07) e:button(1, false)
			P.run(0.1)
			local t1 = P.clock
			while Interact.boarding == b and b.blows == was and P.clock - t1 < 0.8 do P.run(1 / 30) end
			n += 1
		end
		return n, P.clock - t0
	end
	clean()
	local part = process.env.PART or "porch"
	if part == "porch" then
		local win, s = Doors.by[104], Openings.by[104]
		P.say("the window beside the front door:", Doors.count(win), "board,", s.boards[3] and s.boards[3].nails, "nail, hanging", s.boards[3] and s.boards[3].hung, "health", s.boards[3] and s.boards[3].health)
		want(s.boards[3] and s.boards[3].hung and s.boards[3].nails == 1, "no half-done board on it")
		P.put(1.5, 40) P.face(V.new(-3, 17, 15)) P.run(0.5) P.shot("coming up the yard", 150)
		P.put(1.5, 26) P.face(V.new(-4, 15.5, 15)) P.run(0.5) P.shot("at the steps", 150)
		P.put(-6.4, 19) P.face(V.new(-7, 18.5, 15)) P.run(1.2) P.shot("in front of it", 150)
		P.say("sees", c(), "lack", Interact.lack, "use", Interact.use)
		want(Interact.lack == "loose", "didn't notice the loose board")
		local hammer, nails
		for _, x in e.workspace.World.Items:GetChildren() do
			if x:GetAttribute("Porch") then hammer = x end
			if x:GetAttribute("Item") == "nails" and x.CFrame.Position.Z > 14 then nails = x end
		end
		P.say("hammer at", hammer.CFrame.Position, "nails at", nails.CFrame.Position)
		P.face(hammer.CFrame.Position) P.run(0.4) P.shot("the hammer", 150)
		want(c() == "TAKE HAMMER", "at the bench the button says " .. c())
		P.tap("E") P.run(0.8)
		want(me.slots[1] and me.slots[1].name == "hammer", "didn't get the hammer")
		P.face(nails.CFrame.Position) P.run(0.4)
		want(string.find(c(), "TAKE NAILS") ~= nil, "at the nails the button says " .. c())
		P.tap("E") P.run(0.8)
		P.say("bag", me.counts.nails, "nails", me.counts.plank, "planks")
		P.face(V.new(-7, 18.5, 15)) P.run(0.6)
		want(string.sub(c(), 1, 5) == "BOARD" and Interact.use == nil, "with one nail short of done the big button says " .. tostring(Interact.use))
		P.tap("E") P.run(0.6)
		P.say("holding it up", Interact.boarding ~= nil, "nail number", Interact.boarding and Interact.boarding.which, "hung", s.boards[3].hung)
		P.shot("lifting it back up", 150)
		want(Interact.boarding ~= nil and Interact.boarding.which == 2, "not ready for the second nail")
		-- walk off and it swings down again
		e:key("S", true) P.run(2) e:key("S", false) P.run(0.5)
		want(Interact.boarding == nil and s.boards[3] and s.boards[3].hung and me.counts.plank == 0, "walking off didn't let it swing down")
		P.put(-6.4, 19) P.face(V.new(-7, 18.5, 15)) P.run(0.6)
		P.tap("E") P.run(0.6)
		local n, t = nailUp(win)
		P.say(string.format("%d presses, %.1f s: nails %d, health %.0f, nails left %d", n, t, s.boards[3].nails, s.boards[3].health, me.counts.nails))
		want(s.boards[3].nails == 2 and not s.boards[3].hung, "it isn't up")
		P.face(V.new(-7, 18.5, 15)) P.run(0.6) P.shot("up", 150)
		-- and now it wants a plank, and says so
		P.say("then: lack", Interact.lack, "use", Interact.use)
		want(Interact.lack == "plank", "didn't say it wants a plank")
		-- the planks are at the end of the porch
		local planks for _, x in e.workspace.World.Items:GetChildren() do if x:GetAttribute("Item") == "plank" and x.CFrame.Position.Z > 15 and x.CFrame.Position.Z < 30 then planks = x end end
		P.put(-7.5, 18.4) P.face(planks.CFrame.Position) P.run(0.5) P.shot("the planks", 150)
		P.say("sees", c())
		P.tap("E") P.run(0.6)
		P.say("planks", me.counts.plank)
		want(me.counts.plank == 4, "didn't get the planks")
		-- do another from outside
		P.put(-6.4, 19) P.face(V.new(-7, 18.5, 15)) P.run(0.6)
		P.tap("E") P.run(0.6)
		n, t = nailUp(win)
		P.say(string.format("a new board: %d presses, %.1f s; %d boards", n, t, Doors.count(win)))
		want(Doors.count(win) == 2, "no second board")
	elseif part == "tools" then
		local ids = { 105, 103, 106, 107, 109, 110 }
		local at = { [105] = V.new(12.5, 0, 11.4), [103] = V.new(-14.6, 0, 11.6), [106] = V.new(-16.4, 0, 2), [107] = V.new(16.6, 0, 6), [109] = V.new(8, 0, -9.6), [110] = V.new(-9.5, 0, -11.4) }
		for i, tool in { "hammer", "hatchet", "sledge", "axe", "wrench", "crowbar" } do
			local id = ids[i]
			local w, s = Doors.by[id], Openings.by[id]
			hold(tool, 2, 6)
			P.put(at[id].X, at[id].Z) P.face(w.at.Position + V.new(0, 5, 0)) P.run(0.6)
			want(string.sub(c(), 1, 5) == "BOARD" and Interact.use == nil, tool .. " in front of a window says " .. tostring(Interact.use))
			P.tap("E") P.run(0.6)
			if i % 2 == 0 then P.shot("boarding with the " .. tool, 130) end
			local e0 = Body.effort
			local n, t = nailUp(w)
			local b for _, x in s.boards do b = x end
			P.say(string.format("%-8s %d presses, %.1f s, effort +%.2f, nails in %s, health %s, nails used %d", tool, n, t, Body.effort - e0, tostring(b and b.nails), tostring(b and b.health), 6 - me.counts.nails))
			want(b and b.nails == 2, tool .. " didn't finish it")
		end
		P.face(Doors.by[110].at.Position + V.new(0, 5, 0))
		for _, tool in { "bat", "machete", "spade" } do
			hold(tool, 2, 6) P.run(0.3)
			want(Interact.use == nil and string.sub(c(), 1, 5) ~= "BOARD", tool .. " offers " .. tostring(Interact.use))
			P.say(tool, "lack", Interact.lack)
		end
		me.slots = { { name = "bat", wear = 1 }, { name = "hammer", wear = 1 } } People.sendBag(me) P.run(0.6)
		P.say("bat in hand, hammer in the bag: lack", Interact.lack)
		want(Interact.lack == "hand", "didn't say to take the hammer in hand")
	elseif part == "close" then
		local w, s = Doors.by[105], Openings.by[105]
		hold("hammer", 6, 20)
		P.put(12.5, 11.4) P.face(w.at.Position + V.new(0, 5, 0)) P.run(0.5)
		local function one(x, z, kind)
			local o = Brain.spawn(kind or "resident", "resident_logger", V.new(x, 13.6, z), V.new(0, 0, -1), "stagger")
			o.burst, o.mood, o.prey, o.sure = 99, "hunt", e.player, 1
			P.run(0.7)
			return o
		end
		one(12.5, 19)
		P.say("one at the glass outside, 7 studs off: near", Herd.near, "with nothing between", Herd.open, "use", Interact.use)
		P.shot("one outside", 130)
		clean() P.run(0.3)
		one(1.5, 12)
		P.say("one through the wall in the hall: near", Herd.near, "with nothing between", Herd.open, "use", Interact.use)
		want(string.sub(c(), 1, 5) == "BOARD" and Interact.use == nil, "one behind a wall stopped you boarding")
		clean() P.run(0.3)
		one(10, 6.5)
		P.say("one in the room: near", Herd.near, "with nothing between", Herd.open, "use", Interact.use)
		want(Interact.use == nil, "one at your back and it still wants you to do carpentry")
		clean()
		-- one climbing through: no board
		Openings.smash(s, V.new(0, 0, -1)) P.run(0.3)
		local o = Brain.spawn("fresh", "fresh_denim", V.new(12.5, 13.6, 15), V.new(0, 0, -1), "stagger") o.burst = 99
		P.run(0.2)
		local Net = e:require(e.game:GetService("ReplicatedStorage").Shared.Net, "client")
		e.cx = "client" Net.Act:FireServer("board", 105) P.run(0.3)
		want(next(s.boards) == nil, "boarded straight through one of them")
		clean()
		P.run(0.3) P.tap("E") P.run(0.5)
		want(next(s.boards) ~= nil, "couldn't board the broken window afterwards")
	elseif part == "grab" then
		-- whatever it is that makes you let go of it, the plank's back in your arms, and there's nothing left hanging in the window
		-- that nobody can finish and nobody can take down
		local Caught = P.client("Caught")
		local w, s = Doors.by[105], Openings.by[105]
		local function up()
			hold("hammer", 2, 8)
			P.put(12.5, 11.4) P.face(w.at.Position + V.new(0, 5, 0)) P.run(0.6)
			P.tap("E") P.run(0.6)
			want(Interact.boarding ~= nil and next(s.boards) ~= nil and me.counts.plank == 1, "it isn't being held up")
		end
		local function settled(what)
			local left = 0
			for _, b in s.boards do if b.nails == 0 then left += 1 end end
			P.say(what, "holding", Interact.boarding ~= nil, "in the window with no nails in", left, "planks", me.counts.plank)
			want(Interact.boarding == nil, what .. ": still holding it")
			want(left == 0, what .. ": there's one left hanging on nothing")
			want(me.counts.plank == 2, what .. ": the plank's gone")
		end
		up()
		e.cx = "client" Caught.seize(1, function() return Body.feet end) e.cx = "server"
		P.run(0.5)
		settled("grabbed")
		e.cx = "client" Caught.loose() e.cx = "server"
		P.run(1)
		up()
		for q in w.boards do w.boards[q] = nil end
		P.run(2)
		settled("never turned up")
		up()
		local _, secs = nailUp(w)
		local n = 0 for _, b in s.boards do if b.nails == 2 then n += 1 end end
		want(n == 1, "couldn't board it after all that")
	else
		-- the last hammer's gone: one turns up in the shed, but not while anyone's there to see it
		local function lying(name) local n = 0 for _, x in e.workspace.World.Items:GetChildren() do if x:GetAttribute("Item") == name then n += x:GetAttribute("Count") or 1 end end return n end
		P.say("to begin with:", lying("hammer"), "hammers", lying("nails"), "nails", lying("plank"), "planks")
		P.put(4, 200)
		local tags = e.game:GetService("CollectionService")
		local function gone(x) x = e.wrap(x) e.cx = "server" tags:RemoveTag(x, "Use") x:Destroy() end
		for _, x in e.workspace.World.Items:GetChildren() do local n = x:GetAttribute("Item") if n == "hammer" or n == "nails" or n == "plank" then gone(x) end end
		P.run(14)
		P.say("all taken, nobody by the shed, 14 s:", lying("hammer"), lying("nails"), lying("plank"))
		want(lying("hammer") == 1 and lying("nails") == 24 and lying("plank") == 6, "the shed wasn't restocked")
		P.run(14)
		want(lying("hammer") == 1 and lying("nails") == 24, "restocked twice")
		for _, x in e.workspace.World.Items:GetChildren() do if x:GetAttribute("Item") == "hammer" then gone(x) end end
		P.put(47, -9) P.run(14)
		want(lying("hammer") == 0, "a hammer appeared in front of you")
		P.put(4, 200)
		hold("hammer") P.run(13)
		want(lying("hammer") == 0, "a hammer appeared though you're holding one")
		-- dying: something to start again with, and not a crowd of your old selves
		for i = 1, 4 do
			local n0 = 0
			me = People.all[e.player]
			me.bornAt = -99
			me.hp = 1
			People.hurt(me, 50, me.pos + V.new(1, 0, 0), "claw")
			P.run(8.5)
			me = People.all[e.player]
			local mine = 0
			for _, w in Brain.all do if string.find(w.look, "survivor") and not w.dead then mine += 1 end end
			local held = me.slots[me.hand]
			P.say(string.format("death %d: came round at %.0f,%.0f; in your hand: %s; %d of you walking", i, me.pos.X, me.pos.Z, held and string.format("%s, wear %.2f", held.name, held.wear) or "nothing", mine))
			want(held ~= nil and Interact.bag.tools[1].name == held.name, "nothing to start again with")
			P.shot("come round " .. i, 130)
			P.put(4 + i * 25, 190 - i * 30)
		end
	end
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
