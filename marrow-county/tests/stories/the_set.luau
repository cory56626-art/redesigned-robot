-- The Set, when it's you that's got it. PART: catch, wash, ears, hands, dog, end, save
local process = require("@lune/process")
local R = require("@lune/roblox")
local CFrame = R.CFrame
return function(P)
	local e, V = P.e, P.V
	local rs = e.game:GetService("ReplicatedStorage")
	local People, Brain, Director, TheSet, Dogs, Home = P.server("People"), P.server("Brain"), P.server("Director"), P.server("TheSet"), P.server("Dogs"), P.server("Home")
	local Rules, Nav, Net = e:require(rs.Shared.TheSet, "server"), e:require(rs.Shared.Nav, "server"), e:require(rs.Shared.Net, "server")
	local Body, Hands, Interact, Mine, Herd, Hud = P.client("Body"), P.client("Hands"), P.client("Interact"), P.client("TheSet"), P.client("Herd"), P.client("Hud")
	local wrong = 0
	local function want(ok, what, ...) if not ok then wrong += 1 P.say("WRONG: " .. what, ...) end end
	local FLAT, UP = V.new(1, 0, 1), V.new(0, 1, 0)
	local function flat(a, b) return ((a - b) * FLAT).Magnitude end
	local part = process.env.PART or "catch"
	local me = People.all[e.player]
	Director.calm = true
	for _, w in Brain.all do Brain.remove(w) end
	me.bornAt, me.graced = -100, -100
	me.food, me.water = 1, 1
	local said, old = {}, Hud.hint
	Hud.hint = function(line, ...) table.insert(said, line) return old(line, ...) end
	local function heard(what) for _, l in said do if string.find(l, what, 1, true) then return true end end return false end
	local function has(n) me.counts.vinegar = n People.sendBag(me) end
	local function hurt(kind, n) for _ = 1, n do me.hp, me.hurtAt, me.bleed = 100, -99, 0 People.hurt(me, 5, me.pos + V.new(3, 0, 0), kind) end end

	if part == "catch" then
		-- not on the first night, whatever the luck
		TheSet.luck = 0
		Director.day, Director.hour = 1, 22
		hurt("claw", 40)
		want(me.set == 0, "not on the first evening", me.set)
		Director.day, Director.hour = 2, 3
		hurt("claw", 40)
		want(me.set == 0, "nor the small hours", me.set)
		Director.hour = 12
		hurt("fall", 20) hurt("rake", 20) hurt("cold", 20)
		want(me.set == 0, "only from claws", me.set)
		TheSet.luck = 0.999
		hurt("claw", 40)
		want(me.set == 0, "and only sometimes")
		TheSet.luck = 0
		hurt("claw", 40)
		want(me.set > 0 and me.set < 0.01, "caught", me.set)
		-- how often, if you never do anything about it
		TheSet.luck = nil
		local waits = {}
		for _ = 1, 400 do
			me.set, me.bitten = 0, 0
			local n = 0
			repeat People.wounded(me, "claw") n += 1 until me.set > 0
			table.insert(waits, n)
		end
		table.sort(waits)
		P.say("wounds that bleed before you've got it: half by", waits[200], "nine in ten by", waits[360], "most", waits[400])
		want(waits[200] >= 3 and waits[200] <= 8, "not too soon, nor never")
		-- what it comes to, hour by hour
		for _, k in { 0, 0.05, 0.1, 0.2, 0.35, 0.5, 0.65, 0.8, 0.95, 1 } do
			local every, secs = Rules.locks(k)
			P.say(string.format("%2.0f h: hears %2.0f, hands %.0f%%, louder %.1f, most %.0f, locks every %s for %.1f", k * 72, Rules.ears(k), Rules.deft(k) * 100, Rules.loud(k), Rules.most(k), every and string.format("%.0f", every) or "-", secs))
		end
		-- nobody's told, before there's anything to feel
		TheSet.give(me, 0.004)
		me.bleed = 0
		P.run(2)
		want(Body.set > 0 and Body.deft == 1 and Body.tread == 0 and not heard("setting"), "nothing to feel yet", Body.set, Body.deft)
		want(me.model:GetAttribute("Set") == nil, "nor to see")
		-- and it goes with the clock
		local h0, s0 = Director.day * 24 + Director.hour, me.set
		P.run(20)
		local h1 = Director.day * 24 + Director.hour
		want(math.abs((me.set - s0) - (h1 - h0) / 72) < 0.002, "goes with the clock", me.set - s0, (h1 - h0) / 72)
	elseif part == "wash" then
		local Touch = P.client("Touch")
		-- a wound that's only just been made. Bandage first, and then it can be washed out
		has(3)
		me.counts.rags = 2
		TheSet.luck = 0
		Director.day, Director.hour = 3, 12
		repeat hurt("claw", 1) until me.set > 0
		People.sendBody(me, true) P.run(0.6)
		want(Touch.context ~= "VINEGAR", "the bleeding first", Touch.context)
		P.tap("R") P.run(2.6)
		want(me.bleed < 0.05, "bandaged", me.bleed)
		P.run(0.6)
		want(Interact.choice and Interact.choice.verb == "CLEAN IT", "then the wound", Interact.choice and Interact.choice.verb)
		want(heard("It drew blood"), "and it says so")
		P.shot("clean it")
		P.tap("R") P.run(1) P.shot("pouring") P.run(1.8)
		want(me.set == 0 and me.counts.vinegar == 2, "washed out", me.set, me.counts.vinegar)
		want(Interact.choice == nil or Interact.choice.verb ~= "CLEAN IT", "and that's done with")
		-- early on: one's enough
		TheSet.give(me, 0.2) P.run(0.8)
		want(Interact.choice and Interact.choice.verb == "VINEGAR", "offers it", Interact.choice and Interact.choice.verb)
		P.tap("R") P.run(2.8)
		want(me.set == 0 and me.counts.vinegar == 1, "gone", me.set)
		-- late: pushed back, and held for a while
		TheSet.give(me, 0.9) P.run(0.8)
		P.tap("R") P.run(2.8)
		want(math.abs(me.set - 0.66) < 0.01 and me.counts.vinegar == 0 and me.stayed > 15, "pushed back", me.set, me.stayed)
		has(2) P.run(0.6)
		want(Interact.choice == nil, "not twice running", Interact.choice and Interact.choice.verb)
		local was = me.set
		TheSet.pass(me, 10)
		want(me.set == was, "held", me.set)
		TheSet.pass(me, 13)
		want(math.abs(me.set - was - (23 - 16) / 72) < 0.005, "and then on again", me.set - was)
		-- nothing in it to wash, and it isn't told so
		TheSet.give(me, 0) me.raw = os.clock() + 50
		has(1) People.sendBody(me, true) P.run(0.6)
		P.tap("R") P.run(2.8)
		want(me.counts.vinegar == 0, "used up all the same")
		-- none left
		me.raw = os.clock() + 50 People.sendBody(me, true) P.run(0.6)
		want(Interact.choice == nil or Interact.choice.key ~= "mend", "nothing to clean it with", Interact.choice and Interact.choice.verb)
	elseif part == "ears" then
		-- one the other side of a wall, one in plain sight, one stood still behind a wall
		local house = Nav.houses[1]
		local function room(n) local r = house.plan.rooms[n] return house.cf * V.new((r.x0 + r.x1) / 2, 0, (r.z0 + r.z1) / 2) end
		local at = room(1)
		P.put(at.X, at.Z, house.cf.Position.Y + 2.95) P.run(0.5)
		local list = {}
		for i = 1, 9 do
			local a = i * 0.7
			local q = house.cf.Position + V.new(math.cos(a) * 34, 0, math.sin(a) * 34)
			local w = Brain.spawn("fresh", "fresh_denim", V.new(q.X, P.server("Footing").height(q), q.Z), V.new(1, 0, 0), "wander")
			if w then table.insert(list, w) end
		end
		me.ghost = true
		local rings = e.workspace.World.Bodies.Footfalls
		local function count() local n = 0 for _, r in rings:GetChildren() do if r.Visible then n += 1 end end return n end
		P.run(4)
		want(count() == 0, "nothing without it", count())
		TheSet.give(me, 0.5) P.run(0.5)
		local most, top, seen, t0 = 0, 0, {}, P.clock
		while P.clock - t0 < 12 do
			P.run(0.1)
			most, top = math.max(most, count()), math.max(top, Mine.near)
		end
		P.say("rings at once", most, "heard at once", top, "of", #list)
		want(most > 2, "rings where they walk", most)
		want(top >= 3 and top <= 6, "no more than six", top)
		want(heard("through a wall"), "says what they are")
		want(P.client("Ear").marrow > 0.4, "and walls let more through")
		-- where they are, they're under somebody's feet
		local worst = 0
		for _, r in rings:GetChildren() do
			if r.Visible then
				local least = 1e9
				for _, w in list do least = math.min(least, flat(w.pos, r.CFrame.Position)) end
				worst = math.max(worst, least)
			end
		end
		P.say("furthest ring from one of them", worst)
		want(worst < 9, "under their feet", worst)
		P.shot("through the wall", 90)
		-- standing still, they make none
		for _, w in list do w.stun = 1e9 w.burst = 1e9 end
		local Hear = 0
		for _, w in list do Brain.remove(w) end
		P.run(2.5)
		want(count() == 0, "and none when there's nobody walking", count())
	elseif part == "rings" then
		local house = Nav.houses[1]
		local r1 = house.plan.rooms[1]
		local at = house.cf * V.new((r1.x0 + r1.x1) / 2, 0, (r1.z0 + r1.z1) / 2)
		local rings = e.workspace.World.Bodies.Footfalls
		me.ghost = true
		-- (what draws the pictures knows nothing of these, so they're put there as little blocks up against your eye, where
		-- there's no wall in front of them)
		local function show(note)
			local made, eye = {}, e.camera.CFrame.Position
			local f = 0.09
			local function put(shape, size, cf, clear)
				local b = R.Instance.new("Part")
				b.Shape, b.Size, b.Anchored = shape, size * f, true
				b.CFrame = CFrame.new(eye + (cf.Position - eye) * f) * cf.Rotation
				b.Color, b.Material, b.Transparency = R.Color3.fromRGB(226, 221, 204), R.Enum.Material.Neon, clear
				b.Parent = e.unwrap(e.workspace)
				table.insert(made, b)
			end
			for _, r in rings:GetChildren() do
				if r.Visible and r.Transparency < 0.97 then
					local out, inner = r.Radius, r.InnerRadius or 0
					local at = CFrame.new(r.CFrame.Position)
					if inner <= 0 then
						put(R.Enum.PartType.Cylinder, V.new(0.1, out * 2, out * 2), at * CFrame.Angles(0, 0, math.pi / 2), r.Transparency)
					else
						for i = 1, 24 do
							local a = i / 24 * math.pi * 2
							put(R.Enum.PartType.Block, V.new(out * 0.27, 0.1, out - inner), at * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, (out + inner) / 2), r.Transparency)
						end
					end
				end
			end
			P.shot(note, 90)
			for _, b in made do b:Destroy() end
		end
		for n, k in { 0.1, 0.5, 0.9 } do
			for _, w in Brain.all do Brain.remove(w) end
			TheSet.give(me, k)
			P.put(at.X, at.Z, house.cf.Position.Y + 2.95) P.run(0.5)
			local look = CFrame.Angles(0, n * 2, 0).LookVector
			for i, far in { 16, 24, 34, 48, 66 } do
				local q = me.pos + look * far + look:Cross(V.new(0, 1, 0)) * ((i - 3) * far * 0.12)
				local w = Brain.spawn("fresh", "fresh_denim", V.new(q.X, P.server("Footing").height(q), q.Z), look:Cross(V.new(0, 1, 0)), "wander")
				if w then Brain.heed(w, w.pos + look:Cross(V.new(0, 1, 0)) * -20) end
			end
			P.face(Body.cf.Position + look * 20 - V.new(0, 1.5, 0))
			P.run(2.4)
			show("rings " .. k)
			P.run(0.9)
			show("rings " .. k .. ", on a bit")
		end
	elseif part == "hands" then
		local function swingTime()
			P.run(1.2)
			local t0 = P.clock
			P.click(1, 0.05)
			local began = nil
			while P.clock - t0 < 4 do
				P.run(1 / 60)
				if Hands.swing then began = began or P.clock elseif began then return P.clock - began end
			end
			return -1
		end
		me.slots[1] = People.tool("axe") me.hand = 1 People.sendBag(me)
		P.run(1.5)
		local a = swingTime()
		TheSet.give(me, 0.55) P.run(1)
		local b = swingTime()
		P.say(string.format("a swing: %.2f s, and %.2f s with bad hands", a, b))
		want(a > 0 and b > a * 1.12, "slower", a, b)
		want(Hands.visible, "hands to look at")
		-- louder on your feet
		local loud = {}
		for _, k in { 0, 0.9 } do
			TheSet.give(me, k) P.run(1)
			local most, n = 0, 0
			local Noise = P.server("Noise")
			local oldEmit = Noise.emit
			Noise.emit = function(at, level, carry, who, kind, ...) if kind == "step" then most += level n += 1 end return oldEmit(at, level, carry, who, kind, ...) end
			e:key("W", true) P.run(3) e:key("W", false)
			Noise.emit = oldEmit
			table.insert(loud, most / math.max(1, n))
		end
		P.say(string.format("a step: %.1f dB, and %.1f dB", loud[1], loud[2]))
		want(loud[2] > loud[1] + 4, "louder", loud[1], loud[2])
		-- never as well as you were
		me.hp = 100
		P.run(40)
		P.say("health", me.hp, "most", Rules.most(me.set))
		want(me.hp <= Rules.most(me.set) + 1, "less of you", me.hp)
		-- and they lock
		local shut, creak = 0, heard("creak first")
		local t0 = P.clock
		while P.clock - t0 < 45 do
			P.run(0.1)
			if Body.locked then shut += 0.1 want(Body.deft == 0, "shut") end
		end
		P.say("shut for", shut, "in 45 s")
		want(shut > 0.5 and shut < 8, "locks now and then", shut)
		want(heard("creak first"), "and says")
		for _, k in { 0.2, 0.5, 0.9 } do
			TheSet.give(me, k) P.run(0.6) P.shot("hands " .. k)
			P.tap("T", 0.05) P.run(1.2) P.shot("watch " .. k) P.run(4)
		end
		P.shot("needs")
	elseif part == "look" then
		me.slots[1] = People.tool("axe") me.hand = 1 People.sendBag(me)
		for _, k in { 0.2, 0.4, 0.6, 0.95 } do
			TheSet.give(me, k) P.run(0.8) P.shot("axe " .. k)
			P.tap("T", 0.05) P.run(1.1) P.shot("watch " .. k) P.run(4)
		end
		me.slots[1] = nil People.sendBag(me) P.run(1.5)
		P.click(1, 0.3) P.shot("fists") P.run(1) P.shot("bare")
	elseif part == "friend" then
		local Report = Net.Report
		local mate = e:join2("Friend")
		e:say2(Report, "ready")
		P.run(0.8)
		local other = People.all[mate]
		other.bornAt = P.clock + 999
		P.put(18, 330) Body.yaw, Body.pitch = 0, -0.05
		P.run(0.6)
		local at = e.player.Character.HumanoidRootPart.CFrame + V.new(0, 0, -7)
		for _, k in { 0.3, 0.9 } do
			TheSet.give(other, k) P.run(0.8)
			want(other.model:GetAttribute("Set") == k, "they can see it on you", other.model:GetAttribute("Set"))
			for _, from in { V.new(0.5, 0, -4), V.new(3, 0, -1) } do
				local to = at.Position + from
				P.put(to.X, to.Z) P.face(at.Position + V.new(0, 0.2, 0))
				for _ = 1, 8 do other.root.CFrame = at P.run(0.06) end
				P.shot("a friend, " .. k, 60)
			end
		end
		TheSet.give(other, 0) P.run(0.8)
		want(other.model:GetAttribute("Set") == nil, "nor when it's gone")
		-- going down with it, and being helped up
		other.alive = true
		TheSet.give(me, 1) me.hp = 3 me.food = 0
		local t0 = P.clock
		while me.alive and not me.down and P.clock - t0 < 40 do other.root.CFrame = at P.run(0.3) end
		want(me.down and me.alive, "you go down, with a friend about")
		People.raise(me, other) P.run(1)
		want(me.alive and not me.down and me.hp > 25, "and get up", me.hp)
		has(1) P.run(0.5)
		P.tap("R") P.run(2.8)
		want(me.set < 0.8, "and there's time to wash it", me.set)
	elseif part == "panel" then
		local Command, Panel = P.server("Command"), P.client("Command")
		e.options.creator = 99
		Command.testers[tostring(e.player.UserId)] = "x"
		Net.Command:FireServer("give", "vinegar") P.run(0.4)
		local function tap(name)
			for _, b in e.player.PlayerGui.Command:GetDescendants() do
				if b.ClassName == "TextButton" and b.Text == name then e.wrap(b).Activated:Fire() return true end
			end
			return false
		end
		want(tap("YOU"), "YOU") P.run(0.3)
		for _, b in e.player.PlayerGui.Command:GetDescendants() do
			if b.ClassName == "ScrollingFrame" and b.Visible then e.wrap(b).CanvasPosition = require("@lune/roblox").Vector2.new(0, 200) end
		end
		for name, k in { ["JUST CAUGHT"] = 0.004, EARLY = 0.12, HALFWAY = 0.5, LATE = 0.88, NONE = 0 } do
			want(tap(name), name) P.run(0.7)
			want(math.abs(me.set - k) < 0.01, name, me.set)
			if name == "HALFWAY" then P.shot("the panel") end
		end
		want(tap("+ VINEGAR"), "VINEGAR") P.run(0.4)
		want(me.counts.vinegar == 3, "and a jug or two", me.counts.vinegar)
	elseif part == "dog" then
		Dogs.arrive(e.player, { dogs = { { uid = "one", name = "Duke", breed = "mastiff", coat = "tan", seed = 101, active = true, trust = 0.7, hp = 120 } } })
		P.run(3)
		local d = Dogs.active[e.player]
		local function wait(secs)
			local t0, n, near = P.clock, 0, 1e9
			local was = d.nosed
			while P.clock - t0 < secs do
				P.run(0.1)
				if d.nosed and not was then n += 1 near = math.min(near, flat(d.w.pos, me.pos)) P.shot("nose") end
				was = d.nosed
			end
			return n, near
		end
		local n = wait(35)
		want(n == 0, "nothing the matter with you", n)
		TheSet.give(me, 0.004)
		local m, near = wait(60)
		P.say("smelt your hand", m, "times in 60 s, from", near)
		want(m >= 1 and m <= 4, "it knows", m)
		want(near < 4.5, "at your hand", near)
		want(heard("Your dog won't leave that hand"), "and you're told what that means")
		want(me.set < Rules.FELT, "before you could have")
		TheSet.give(me, 0) d.noseAt = nil
		want(wait(20) == 0, "and leaves you be when it's gone")
	elseif part == "end" then
		Director.day, Director.hour = 5, 12
		TheSet.give(me, 0.86) P.run(1)
		want(heard("hours, not days"), "warned")
		TheSet.give(me, 0.999)
		me.hp = 50
		local t0 = P.clock
		local how
		People.died.Event:Connect(function(_, k) how = k end)
		while me.alive and P.clock - t0 < 200 do P.run(0.5) end
		P.say(string.format("gone %.0f s after it got all the way", P.clock - t0), how)
		want(not me.alive, "it's the end of you")
		P.run(6) P.shot("gone")
		P.run(30)
		local now = People.all[e.player]
		want(now.set == 0, "and you wake without it", now.set)
	elseif part == "save" then
		TheSet.give(me, 0.4321)
		local page = { v = 1 }
		local got
		Home.onFill = function(_, p) got = p end
		Home.fill(e.player, page)
		want(got and got.body and math.abs(got.body.set - 0.432) < 0.001, "saved", got and got.body and got.body.set)
		TheSet.give(me, 0)
		Home.fill(e.player, page)
		want(got.body.set == nil, "and nothing to save when there's nothing")
	end
	P.say("the_set " .. part .. (if wrong == 0 then " ALL RIGHT" else ": " .. wrong .. " WRONG"))
end
