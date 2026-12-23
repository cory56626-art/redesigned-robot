-- eating and drinking: the barrel by the house, the creek, what's in your bag; and what it's like to go without.
-- PART: barrel | fill | empty | low | creek | bag | words | rain | save
return function(P)
	local e, V, CF, Land = P.e, P.V, P.CF, P.Land
	local env = require("@lune/process").env
	local part = env.PART or "barrel"
	local Body, Hands, Interact, Sky = P.client("Body"), P.client("Hands"), P.client("Interact"), P.client("Sky")
	local Need, Casks, Hud = P.client("Need"), P.client("Barrels"), P.client("Hud")
	local Brain, People, Director, Barrels = P.server("Brain"), P.server("People"), P.server("Director"), P.server("Barrels")
	local shared = e.game:GetService("ReplicatedStorage").Shared
	local Day = e:require(shared.Day, "server")
	local Weather = e:require(shared.Weather, "server")
	Director.calm = true
	local me = People.all[e.player]
	local bad = 0
	local function check(what, ok, ...)
		if not ok then bad += 1 end
		P.say((if ok then "ok    " else "WRONG ") .. what, ...)
	end
	local function hour(t) e.workspace:SetAttribute("Began", e.now + 1000 - t) Director.began = e.now + 1000 - t end
	hour(if env.AT then tonumber(env.AT) else Day.when(2, 14))
	for _, w in Brain.all do Brain.remove(w) end
	local cask
	for c in Barrels.all do if (c.Position - V.new(17.4, 13, 16.5)).Magnitude < 4 then cask = c end end
	local b = Barrels.all[cask]
	local function set(food, water, bag)
		me.food, me.water = food, water
		me.counts = bag or {}
		People.sendBag(me) People.sendBody(me, true)
		P.run(0.4)
	end
	local function stand() P.put(17.2, 19.9) Body.yaw, Body.pitch = 0.05, -0.5 P.run(0.8) end
	local function watch(secs, every, note)
		local t = 0
		while t < secs - 1e-6 do P.run(every) t += every P.shot(string.format("%s %.2f", note, t), 60) end
	end
	local function label() local c = Interact.choice return if c then c.verb .. " / " .. c.label else "-" end
	if part == "barrel" or part == "low" or part == "empty" then
		for c, x in Barrels.all do P.say("a barrel at", c.Position, "level", c:GetAttribute("Water"), "dipper", c:FindFirstChild("Dipper") ~= nil) end
		P.run(1.6) -- (they've to notice what time it is)
		if part ~= "barrel" then b.level = if part == "low" then 2.4 else 1 Barrels.draw(cask) end
		P.put(24, 40) Body.yaw, Body.pitch = 0.27, -0.02 P.run(0.8) P.shot("from the yard", 120)
		set(0.6, 0.3) stand()
		P.say("offered", label()) P.shot("in front of it", 60)
		local was = me.water
		local lv = b.level
		e:key("E", true)
		watch(3, 0.2, "drinking") e:key("E", false) P.run(0.4)
		P.say(string.format("water %.2f -> %.2f, level %.1f -> %.1f", was, me.water, lv, b.level))
		if part == "empty" then check("nothing to be had out of an empty one", me.water <= was) else check("that's a drink", me.water > was + 0.4 and math.abs(lv - b.level - 1) < 0.01) end
		-- let go half way, and it doesn't count
		set(0.6, 0.3) lv = b.level
		P.run(0.4) e:key("E", true) P.run(1.2) e:key("E", false) P.run(0.6)
		check("nothing for half of one", me.water < 0.31 and b.level == lv)
		check("nothing left in hand", e.workspace.Fx:FindFirstChild("dipper") == nil and Hands.bend == nil, cask.Dipper.LocalTransparencyModifier)
	elseif part == "cut" then
		-- called away in the middle of it: walking off, being grabbed at, dying, and somebody else's hands on it at the same time
		local function left() return e.workspace.Fx:FindFirstChild("dipper") == nil and Hands.bend == nil and cask.Dipper.LocalTransparencyModifier == 0 end
		set(0.6, 0.3) stand()
		e:key("E", true) P.run(1) check("begun", cask.Dipper.LocalTransparencyModifier == 1 and Hands.bend ~= nil)
		e:key("S", true) P.run(0.8) e:key("S", false) e:key("E", false) P.run(0.8)
		check("walked away from it", left() and me.water < 0.31, me.water)
		stand() e:key("E", true) P.run(1) Interact.cancel() P.run(1.2) e:key("E", false) P.run(0.5)
		check("knocked out of it", left() and me.water < 0.31, me.water)
		stand() e:key("E", true) P.run(1) People.hurt(me, 300, me.pos + V.new(3, 0, 0), "hit") P.run(1.5) e:key("E", false)
		check("dropped in the middle of it", left(), Body.alive, Body.fallen)
	elseif part == "fill" then
		set(0.6, 0.95) stand()
		P.say("offered", label())
		e:key("E", true) watch(2.6, 0.2, "filling") e:key("E", false) P.run(0.4)
		check("a jug of it", me.counts.water == 1, me.counts.water, b.level)
		me.counts.water = 4 People.sendBag(me) P.run(0.5)
		check("no more than that", label() ~= "FILL A JUG / 4 OF 4", label())
		-- with the torch in your hand, and something in the other
		me.slots, me.hand = { { name = "crowbar", wear = 1 } }, 1
		set(0.6, 0.3) Hands.light = true P.run(1) P.shot("a torch, and a crowbar", 60)
		e:key("E", true) watch(1.6, 0.4, "drinking with your hands full") e:key("E", false) P.run(0.4) P.shot("and back", 60)
	elseif part == "creek" then
		P.put(40, 222) P.run(0.5)
		-- to the edge of it
		local best
		for z = 235, 190, -0.5 do local h = Land.height(40, z) if h < Land.WATER - 0.4 then best = z break end end
		P.say("the edge is at", best)
		P.put(40, best + 1.6) Body.yaw, Body.pitch = 0, -0.75 P.run(0.8)
		set(0.6, 0.3)
		P.say("offered", label(), "feet", Body.feet) P.shot("the creek", 60)
		e:key("E", true) watch(3, 0.3, "out of your hand") e:key("E", false) P.run(0.3)
		check("a drink of it", me.water > 0.45, me.water, me.cold)
		set(0.6, 0.95) P.run(0.3) P.say("offered", label())
		e:key("E", true) watch(2.6, 0.5, "a jug of it") e:key("E", false) P.run(0.3)
		check("and a jug", me.counts.water == 1)
	elseif part == "bag" then
		P.put(24, 60) Body.yaw, Body.pitch = 0.3, 0 P.run(0.6)
		set(0.3, 0.3, { water = 2, food = 2 })
		for _, w in { "water", "food" } do
			local was = me[w]
			P.run(0.3) P.tap("R")
			if env.SIDE then
				P.run(tonumber(env.SIDE))
				local c = Body.cf
				P.say("wrist", c:PointToObjectSpace(Hands.wrist("L").Position), "pose", Hands.poses.L, "palm", c:VectorToObjectSpace(Hands.wrist("L").ZVector), "fingers", c:VectorToObjectSpace(Hands.wrist("L").YVector))
				local thing = e.workspace.Fx:FindFirstChild(if w == "water" then "jug" else "can_old")
				P.say("thing", thing and c:PointToObjectSpace(thing.CFrame.Position))
				P.shots:take(c, 100, w .. ", wide", 40, P.sea())
				P.shots:take(CF.lookAt((c * CF.new(-2.2, 0.1, -0.7)).Position, (c * CF.new(0, -0.55, -0.75)).Position), 50, w .. ", from the left", 40, P.sea())
				P.shots:take(CF.lookAt((c * CF.new(0.2, 0.4, -2.6)).Position, (c * CF.new(0, -0.55, -0.75)).Position), 50, w .. ", from in front", 40, P.sea())
			end
			watch(1.8, 0.2, w)
			check("had some " .. w, me[w] > was + 0.3 and me.counts[w] == 1, me[w])
			P.run(0.5)
		end
		check("nothing left in hand", e.workspace.Fx:FindFirstChild("jug") == nil and e.workspace.Fx:FindFirstChild("can_old") == nil)
	elseif part == "words" then
		P.put(24, 60) Body.yaw, Body.pitch = 0.3, 0 P.run(0.6)
		local column = Hud.paper():FindFirstChild("Need")
		local function said() local out = {} for _, t in column:GetChildren() do if t.Visible then table.insert(out, string.format("%s (%.2f)", t.Text, 1 - t.TextTransparency)) end end return table.concat(out, ", ") end
		set(0.7, 0.7) P.run(1) check("nothing to say", said() == "", said())
		set(0.7, 0.33) P.run(1.5) check("thirsty", string.find(said(), "THIRSTY") ~= nil, said()) P.shot("thirsty", 60)
		P.run(9) P.say("after a while", said()) P.shot("a while later", 60)
		set(0.13, 0.12) me.cold, me.ankle, me.bleed = 0.5, 0.6, 0.3 People.sendBody(me, true) P.run(1.5) P.say("everything", said()) P.shot("everything", 60)
		me.bleed, me.cold, me.ankle = 0, 0, 0
		set(0.13, 0.05) local n = e.sounds and #e.sounds or 0
		P.run(26) P.shot("dry", 60)
		set(0.9, 0.9) P.run(2) check("all better", said() == "", said())
	elseif part == "rain" then
		hour(470) stand() P.run(1.5)
		local lv = b.level
		P.shot("filling", 60)
		P.run(30)
		check("it fills when it rains", b.level > lv + 0.5, string.format("%.2f -> %.2f in 30 s, rain %.2f", lv, b.level, Sky.rain))
		Body.yaw, Body.pitch = 0.4, 0.2 P.put(23, 26) P.run(0.5) P.shot("the pipe", 60)
		hour(900) P.run(1.5) P.say("next morning", b.level) check("fuller by the morning", b.level > lv)
	end
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
