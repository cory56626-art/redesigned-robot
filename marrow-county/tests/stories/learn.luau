-- what they've learnt, one thing at a time: what it looks like, what it does for them, and what it costs them.
-- PART=looks, fight, gun, dawn, panel (all of them, unless told). TOUCH=1: with thumbs
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local process = require("@lune/process")
	local PART = process.env.PART or "all"
	local function on(part) return PART == part or PART == "all" end
	local Body, Herd, Hands, Hud, Gun = P.client("Body"), P.client("Herd"), P.client("Hands"), P.client("Hud"), P.client("Gun")
	local People, Brain, Director, Coroner, Save = P.server("People"), P.server("Brain"), P.server("Director"), P.server("Coroner"), P.server("Save")
	local rs = e.game:GetService("ReplicatedStorage")
	local Items, Lessons, Plates = e:require(rs.Shared.Items, "server"), e:require(rs.Shared.Lessons, "server"), e:require(rs.Shared.Plates, "server")
	Director.calm = true
	local me = People.all[e.player]
	local right, wrong = 0, 0
	local function want(ok, what, more)
		if ok then right += 1 else wrong += 1 end
		P.say(if ok then "right:" else "WRONG:", what, if more == nil then "" else tostring(more))
	end
	local function well() me.hp, me.bleed, me.arm, me.ankle, me.bornAt = 100, 0, 0, 0, P.clock Body.effort, Body.pain, Body.daze, Body.loss = 0, 0, 0, 0 end
	local function clean() for _, w in Brain.all do Brain.remove(w) end P.run(0.1) end
	local LOOKS = { fresh = { "fresh_denim", "fresh_waitress", "fresh_fisher", "fresh_nurse" }, resident = { "resident_logger", "resident_teacher", "resident_farmer" }, crusted = { "crusted_miller" } }
	local function here()
		P.put(4, 300)
		P.face(V.new(4, Body.cf.Position.Y, 280))
		P.run(0.2)
	end
	-- one of them that's learnt that and nothing else (or nothing at all)
	local function one(kind, id, at, face, state, look)
		Brain.levels = if id then { [id] = 3 } else {}
		for _ = 1, 60 do
			local w = Brain.spawn(kind, look or LOOKS[kind][1], at, face or V.new(0, 0, 1), state or "wander")
			if not id or (w.known and w.known[id]) then return w end
			Brain.remove(w)
		end
		error("nobody learnt " .. tostring(id))
	end
	local function after(w) w.prey, w.sure, w.seen = e.player, 1, 0 end
	local hour = Director.hour

	if on("looks") then
		here() clean()
		Brain.still = true
		for i, l in Lessons.LIST do
			clean()
			local a = one("resident", l.id, Body.feet + V.new(-2.6, 0, -9.5), V.new(0.25, 0, 1), "wander", LOOKS.resident[(i - 1) % 3 + 1])
			local b = one("fresh", l.id, Body.feet + V.new(2.6, 0, -9.5), V.new(-0.7, 0, 0.7), "wander", LOOKS.fresh[(i - 1) % 4 + 1])
			P.run(1.6)
			P.shot(l.id, 50)
			local n = 0
			for _ in Herd.all[a.id].plates do n += 1 end
			local all = 0
			for _ in l.grows or {} do all += 1 end
			want(n == all, l.id .. ": everything it's grown is on it", n)
		end
		-- keeping its head down
		clean()
		for i, kind in { "resident", "fresh", "crusted" } do
			local w = one(kind, "shot", Body.feet + V.new((i - 2) * 3.4, 0, -9.5))
			w.mood = "cower"
		end
		P.run(1.4)
		P.shot("heads down", 50)
		-- and walking at you
		Brain.still = false
		for _, id in { "head", "legs", "arms", "chest", "cut" } do
			clean()
			local w = one(if id == "head" or id == "cut" then "fresh" else "resident", id, Body.feet + V.new(0.5, 0, -17))
			well() after(w)
			P.run(1.1)
			P.shot(id .. " coming", 50)
			P.run(0.5)
			P.shot(id .. " coming", 50)
		end
		clean()
	end

	if on("fight") then
		here()
		-- shoves: how often they go over, and for how long
		local function shoves(kind, id, n)
			local down, long = 0, 0
			for _ = 1, n do
				clean() well()
				local w = one(kind, id, Body.feet + V.new(0, 0, -3.9))
				after(w)
				P.run(0.2)
				P.tap("V", 0.05)
				P.run(0.5)
				if w.state == "down" then
					down += 1
					local t0 = P.clock
					while (w.state == "down" or w.state == "rise") and P.clock - t0 < 9 do P.run(0.1) end
					long += P.clock - t0
				end
			end
			return down / n, if down > 0 then long / down else 0
		end
		local n = 12
		local d0, l0 = shoves("resident", nil, n)
		local d1, l1 = shoves("resident", "head", n)
		local d2, l2 = shoves("resident", "floor", n)
		local d3 = shoves("resident", "legs", n)
		P.say(string.format("shoved over: plain %.0f%% for %.1f s; skullcap %.0f%% for %.1f s; quick %.0f%% for %.1f s; legs %.0f%%", d0 * 100, l0, d1 * 100, l1, d2 * 100, l2, d3 * 100))
		want(d1 > d0 and (l1 > l0 or l0 == 0), "a skullcap goes over more easily, and stays there")
		want(l2 < l1 * 0.7, "one that's learnt to doesn't lie there")
		-- blows: what each takes off it
		local function blow(kind, id, tool, where, way, times)
			clean() well()
			me.slots, me.hand = { [1] = { name = tool, wear = 1 } }, 1
			People.sendBag(me)
			P.run(0.5)
			local w = one(kind, id, Body.feet + V.new(0, 0, -4.4), V.new(0, 0, if way == "back" then -1 else 1), "hunt")
			Brain.still = true
			P.run(0.2)
			local out = {}
			for _ = 1, times or 1 do
				local was = w.hp
				Herd.hit(w.id, where, V.new(0, 0, -1), 1, Items.all[tool], w.pos + V.new(0, 4, 0))
				P.run(0.35)
				table.insert(out, was - w.hp)
			end
			Brain.still = false
			local s = {}
			for _, x in out do table.insert(s, string.format("%.0f", x)) end
			P.say(string.format("%s, %s, in the %s%s: %s (%s)", tool, id or "plain", where, if way then " from behind" else "", table.concat(s, ", "), if w.dead then "dead" else w.hp // 1 .. " left"))
			return out, w
		end
		local tools = {}
		for name, it in Items.all do if it.swing and (it.blunt or 0) + (it.blade or 0) > 0 then table.insert(tools, name) end end
		local axe, sledge = if Items.all.hatchet then "hatchet" else "axe", "sledge"
		want(blow("resident", "head", sledge, "head")[1] < blow("resident", nil, sledge, "head")[1] * 0.6, "a skullcap takes most of the first one")
		local two = blow("resident", "head", sledge, "head", nil, 2)
		want(two[2] > two[1] * 1.5 or #two < 2, "and it isn't there for the second")
		local cut0, cut1 = blow("resident", nil, axe, "chest")[1], blow("resident", "cut", axe, "chest")[1]
		want(cut1 < cut0 * 0.5, "a blade won't go into scabs")
		want(blow("resident", "cut", sledge, "chest")[1] > blow("resident", nil, sledge, "chest")[1] * 1.15, "but a sledge likes them")
		want(blow("resident", "chest", sledge, "chest")[1] < 60 and blow("resident", "chest", sledge, "chest", "back")[1] > 60 * 0.9, "a breastplate's no use from behind")
		P.shot("after")
		-- how long each is over a swing that missed
		local function whiff(id)
			clean() well()
			local w = one("resident", id, Body.feet + V.new(0, 0, -4))
			after(w)
			local t0
			for _ = 1, 60 do P.run(0.05) if w.state == "attack" then t0 = P.clock break end end
			if not t0 then return 0 end
			P.put(4, 306)
			for _ = 1, 160 do P.run(0.05) if w.state ~= "attack" then break end end
			here()
			return P.clock - t0
		end
		local a, b = whiff(nil), whiff("arms")
		want(b > a * 1.5, "clubs take some getting over", string.format("%.1f s against %.1f", b, a))
		-- windows
		do
			clean() well()
			local Nav = e:require(rs.Shared.Nav, "server")
			local home = P.server("World").houses[1].Position
			local out = one("resident", "legs", V.new(26, 0, 330))
			local plain = one("resident", nil, V.new(26, 0, 330))
			local function windows(w)
				local n = 0
				for i = 1, 24 do
					Brain.place(w, home + V.new(44 * math.cos(i / 24 * 6.283), 0, 44 * math.sin(i / 24 * 6.283)))
					Brain.go(w, home)
					for _, l in w.legs do if l.way and l.way.kind == "window" then n += 1 end end
				end
				return n
			end
			-- (every door in the house shut fast, as far as they know)
			local was = {}
			for _, x in Nav.ways do if x.kind == "door" then was[x] = x.cost x.cost += 600 end end
			P.say("windows on the way in:", windows(plain), "or, with its legs cased,", windows(out))
			want(windows(plain) > 0 and windows(out) == 0 and out.k.heavy == true, "no windows for that one")
			for x, cost in was do x.cost = cost end
		end
		-- a noise somewhere else
		local function called(id)
			clean() well() here()
			local w = one("resident", id, Body.feet + V.new(0, 0, -16))
			after(w)
			P.run(0.4)
			P.server("Noise").emit(w.pos + V.new(-24, 3, 0), 74, 0.3, nil, "door")
			P.run(0.3)
			return w.state ~= "hunt" or w.prey == nil, w
		end
		want(not called(nil), "a noise doesn't take a plain one off you")
		local went, w = called("none")
		want(went, "it takes one that's all ears", w.state)
		clean()
	end

	if on("gun") then
		here()
		me.slots, me.hand = { [1] = { name = "gun38", wear = 1, load = 0 } }, 1
		People.sendBag(me)
		P.run(1)
		local function hold(kind, id, aim)
			clean() well()
			me.slots[1].load = 0
			local w = one(kind, id, Body.feet + V.new(0, 0, -24))
			after(w)
			P.face(w.pos + V.new(0, 4, 0))
			if aim then e:button(2, true) end
			local t0, low = P.clock, 0
			local took = nil
			for i = 1, 260 do
				P.face(w.pos + V.new(0, 4, 0))
				P.run(0.05)
				if w.mood == "cower" then low += 0.05 end
				if aim and i == 32 then P.shot(kind .. " with a gun on it", Body.fov) end
				if aim and i == 38 then P.shot(kind .. " with a gun on it", Body.fov) end
				if ((w.pos - me.pos) * V.new(1, 0, 1)).Magnitude < 5 then took = P.clock - t0 break end
			end
			if aim then e:button(2, false) end
			P.run(0.4)
			return took or 13, low
		end
		for _, kind in { "fresh", "resident" } do
			local a = hold(kind, "shot", false)
			local b, low = hold(kind, "shot", true)
			local c, none = hold(kind, nil, true)
			P.say(string.format("%s reaches you in %.1f s; %.1f with an empty gun on it (head down for %.1f); %.1f if it never learnt", kind, a, b, low, c))
			want(b > a + 2.5 and low > 2.5 and none == 0, kind .. ": an empty gun buys time")
			want(b < 13, kind .. ": but not for ever")
		end
		clean()
	end

	if on("pick") then
		-- what they've made of what you've got on: where it lands, how much sooner you see it coming, and what's on the card
		here() clean()
		Brain.still = true
		local Outfit = e:require(rs.Shared.Outfit, "server")
		local function dress()
			for at, name in { body = "platevest", arms = "bracers", head = "hardhat" } do me.outfit[at] = { name = name, wear = 1 } end
		end
		local function blows(id, bare)
			local w = one("resident", id, Body.feet + V.new(0, 0, -30))
			local n, all = {}, 0
			for _ = 1, 400 do
				well() if not bare then dress() end
				me.bornAt, me.graced = -100, -100
				local before = me.hp
				People.hurt(me, 10, w.pos, "claw", false, w.known ~= nil and w.known.pick)
				local at = me.stopped and string.match(me.stopped, "^%a+") or "?"
				n[at] = (n[at] or 0) + 1
				all += before - me.hp
			end
			local said = {}
			for at, k in n do table.insert(said, at .. " " .. k) end
			table.sort(said)
			P.say("  ", id or "nothing learnt", table.concat(said, ", "), string.format("%.1f a blow", all / 400), "winds up for", string.format("%.2f", w.k.wind))
			clean()
			return n, all / 400, w.k.wind
		end
		local a, ha, wa = blows(nil)
		local turned = Coroner.tally.pick or 0
		want(turned > 150, "what's stopped is counted", turned)
		local b, hb, wb = blows("pick")
		local function low(n) return (n.legs or 0) + (n.feet or 0) end
		want(low(b) > 2.5 * low(a), "they go for the legs", low(a), low(b))
		want(hb > ha * 1.15 and hb < 10, "and it costs you", ha, hb)
		want(wb > wa * 1.25, "but you see it coming")
		-- and all the way from one of them swinging
		local w, n = one("resident", "pick", Body.feet + V.new(0, 0, -6)), {}
		for _ = 1, 40 do
			well() dress()
			me.bornAt, me.stopped = -100, nil
			Brain.hurt(e.player, w, 5, w.pos)
			P.run(0.25)
			local at = me.stopped and string.match(me.stopped, "^%a+") or "?"
			n[at] = (n[at] or 0) + 1
		end
		want((n["?"] or 0) == 0 and low(n) >= 16, "it's the same when it swings", low(n), n["?"])
		clean()
		for at in me.outfit do me.outfit[at] = nil end
		Coroner.tally = {}
		local bare = blows("pick", true)
		want(bare["?"] == 400 and Coroner.tally.pick == nil, "nothing on, nothing learnt")
		Brain.levels = {}
		Coroner.tally = { head = 5, pick = 14 }
		local lines, v = Coroner.dawn(6)
		for _, x in lines do P.say("   radio:", x) end
		want(v.pick == 1 and Brain.levels.pick == 1 and Brain.levels.head == 1, "both, by the morning")
		well()
		P.run(2)
		P.shot("the card", Body.fov)
		P.client("Paper").show(9, { n = 23, rows = { { id = "floor", n = 9 }, { id = "legs", n = 6 }, { id = "chest", n = 4 }, { id = "cut", n = 2 }, { id = "arms", n = 1 } }, learnt = "floor", level = 2, forgot = { "cut" }, pick = 3 })
		P.run(2)
		P.shot("the longest card", Body.fov)
		Coroner.tally = { pick = 3 }
		Coroner.restore(Coroner.page())
		want(Brain.levels.pick == 1 and Coroner.tally.pick == 3, "and it's on the page")
		Brain.still = false
		Brain.levels = {}
	end

	if on("dawn") then
		here() clean() well()
		Brain.levels = {}
		local Paper = P.client("Paper")
		local function fell(n, where, how, floor)
			for _ = 1, n do
				local w = Brain.spawn("resident", "resident_logger", Body.feet + V.new(-30, 0, -40), nil, if floor then "down" else "wander")
				if floor then w.state = "down" end
				Brain.struck(w, where, 1e4, V.zero, 0, e.player, how)
			end
		end
		fell(11, "head", "struck") fell(2, "head", "struck", true) fell(1, "legL", "cut")
		local far = one("resident", nil, Body.feet + V.new(0, 0, -180))
		local near = one("resident", nil, Body.feet + V.new(0, 0, -20))
		Brain.levels = {}
		local lines = {}
		local was = Director.say
		Director.say = function(where, l) for _, x in l do table.insert(lines, x) end return was(where, l) end
		-- (through to the morning)
		local Day = e:require(rs.Shared.Day, "server")
		for _ = 1, 40 do
			if string.find(table.concat(lines), "coroner", 1, true) then break end
			Director.skip(60)
			P.run(0.2)
		end
		Director.say = was
		for _, x in lines do P.say("   radio:", x) end
		local all = table.concat(lines, " ")
		want(string.find(all, "Eleven by trauma to the head", 1, true) ~= nil, "it's on the radio")
		want(Brain.levels.head == 1, "and they've learnt it")
		want(near.known == nil, "nobody changes in front of you")
		well()
		P.run(0.9)
		P.shot("the card coming in", Body.fov)
		P.run(0.8)
		P.shot("the card", Body.fov)
		local paper = e.player.PlayerGui:FindFirstChild("Paper", true)
		want(paper ~= nil, "it's on paper")
		if paper then for _, t in paper:GetDescendants() do if t.ClassName == "TextLabel" then P.say("   card:", t.Text) end end end
		-- other cards: the longest there are
		for i, x in {
			{ tally = { none = 0 }, v = { n = 0, rows = {}, learnt = "none", level = 3, forgot = { "legs", "arms" } } },
			{ v = { n = 23, rows = { { id = "floor", n = 9 }, { id = "legs", n = 6 }, { id = "chest", n = 4 }, { id = "cut", n = 2 }, { id = "arms", n = 1 } }, learnt = "floor", level = 2, forgot = { "cut" } } },
			{ v = { n = 3, rows = { { id = "shot", n = 1 }, { id = "legs", n = 1 }, { id = "arms", n = 1 } }, learnt = nil, level = 0, forgot = {} } },
		} do
			Paper.show(4 + i, x.v)
			P.run(1.8)
			P.shot("card " .. i, Body.fov)
		end
		P.run(17)
		want(e.player.PlayerGui:FindFirstChild("Paper", true) == nil, "and it puts itself away")
		-- on and off the page
		Brain.levels, Coroner.stale, Coroner.tally = { head = 2, none = 1 }, { head = 1 }, { cut = 3, [""] = 2 }
		local x = Coroner.page()
		local Http = e.game:GetService("HttpService")
		x = Http:JSONDecode(Http:JSONEncode(x))
		Brain.levels, Coroner.stale, Coroner.tally = {}, {}, {}
		Coroner.restore(x)
		want(Brain.levels.head == 2 and Brain.levels.none == 1 and Coroner.stale.head == 1 and Coroner.tally.cut == 3 and Coroner.tally[""] == 2, "it's all still on the page")
		Coroner.restore({ levels = { head = 99, nonsense = 2, legs = "x" }, tally = 7 })
		want(Brain.levels.head == 3 and Brain.levels.nonsense == nil and Brain.levels.legs == nil and next(Coroner.tally) == nil, "and rubbish isn't")
		Coroner.restore(nil)
		want(next(Brain.levels) == nil, "a new county's never heard of you")
		clean()
	end
	if on("panel") then
		here() clean() well()
		Brain.levels = {}
		local Command, Panel = P.server("Command"), P.client("Command")
		e.player.Chatted:Fire("/command")
		P.run(0.6)
		want(Panel.open == true, "the panel's open", Panel.rank)
		local function press(what)
			for _, b in e.player.PlayerGui:GetDescendants() do
				if b.ClassName == "TextButton" and string.sub(b.Text, 1, #what) == what then
					e.wrap(b).Activated:Fire()
					P.run(0.4)
					return b
				end
			end
			want(false, "a button for " .. what)
			return nil
		end
		press("WORLD")
		Brain.still = true
		local w = Brain.spawn("resident", "resident_logger", Body.feet + V.new(-1.5, 0, -9), V.new(0, 0, 1), "wander")
		press("STONE SKULLS") press("STONE SKULLS")
		local b = press("STONE SKULLS")
		want(Brain.levels.head == 3 and b and b.Text == "STONE SKULLS  3", "three taps, and nearly all of them have it", b and b.Text)
		press("CLUBS")
		for _, x in e.player.PlayerGui:GetDescendants() do
			if x.ClassName == "ScrollingFrame" and x.Visible then for _, c in x:GetChildren() do if c:IsA("GuiObject") then c.Position -= require("@lune/roblox").UDim2.fromOffset(0, 330) end end end
		end
		P.run(0.5)
		P.shot("the panel", Body.fov)
		P.say("that one knows:", w.known and w.known.head, w.known and w.known.arms, "and has on it", Plates.left(w.plates))
		press("REPORT NOW")
		P.run(1.5)
		P.shot("and the report", Body.fov)
		want(e.player.PlayerGui:FindFirstChild("Paper", true) ~= nil, "a report when you ask for one")
		press("FORGET ALL")
		want(next(Brain.levels) == nil and w.known == nil and w.plates == nil, "and all of it forgotten")
		Brain.still = false
		clean()
	end
	P.say(string.format("%d right, %d WRONG", right, wrong))
end
