-- going down with a friend still standing, and being got up again.
-- PART=me (you're the one on the floor), mate (they are, and you go to them), both (nobody left standing), alone (nobody
-- else here), thumbs (with TOUCH=1: all of it from the glass), busy (in the middle of something else),
-- pad (all of it on a controller)
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local process = require("@lune/process")
	local Body, Hands, Others, Interact, Goal, Input, Fallen, Touch = P.client("Body"), P.client("Hands"), P.client("Others"), P.client("Interact"), P.client("Goal"), P.client("Input"), P.client("Fallen"), P.client("Touch")
	local People, Brain, Director, Noise = P.server("People"), P.server("Brain"), P.server("Director"), P.server("Noise")
	local rs = e.game:GetService("ReplicatedStorage")
	local Net = e:require(rs.Shared.Net, "server")
	local touch = process.env.TOUCH ~= nil
	Director.calm = true
	local bad = 0
	local function want(ok, what) if not ok then bad += 1 P.say("WRONG:", what) end end
	local function clean() for _, w in Brain.all do Brain.remove(w) end P.run(0.1) end
	clean()
	P.run(1)
	local part = process.env.PART or "me"
	local mate, other
	local mirror = true
	if part ~= "alone" then
		mate = e:join2("Friend")
		e.toMate = function(name, _, what)
			if name == "Crew" and typeof(what) == "buffer" and mirror then e:say2(Net.Crew, what) end
		end
		e:say2(Net.Report, "ready")
		P.run(0.6)
		other = People.all[mate]
	end
	local me = People.all[e.player]
	local function ready(p) p.bornAt = -99 end
	-- how high your eyes are off the ground
	local function eye() return Body.cf.Position.Y - Body.feet.Y end
	local function use(name, on) -- the same button on whatever's being played with
		if touch then
			Input[on and "press" or "release"](name)
		else
			e:key(({ context = "E", breath = "Q", use = nil })[name], on)
		end
	end
	local died, fell, raised = 0, 0, 0
	P.server("People").died.Event:Connect(function(p, how) if p == e.player then died += 1 end P.say("   died:", p.Name, how) end)
	P.server("People").fell.Event:Connect(function(p, how) if p == e.player then fell += 1 end P.say("   fell:", p.Name, how, People.all[p].left) end)
	P.server("People").raised.Event:Connect(function(p, by) if p == e.player then raised += 1 end P.say("   raised:", p.Name, "by", by.Name) end)
	local function tally()
		for _, d in e.player.PlayerGui:GetDescendants() do
			if d:IsA("TextLabel") and d.Visible and string.match(d.Text, "^%d:%d%d$") and d.TextTransparency < 0.5 then return d.Text end
		end
		return nil
	end
	local function hurt(p, much, from, kind) e.cx = "server" People.hurt(p, much, from, kind or "claw") end

	if part == "alone" then
		ready(me)
		hurt(me, 500, me.pos + V.new(0, 0, -4))
		P.run(0.3)
		want(died == 1 and fell == 0 and not Body.alive, "on your own you should just die")
		P.run(8.5)
		want(People.all[e.player].alive and Body.alive and not Body.fallen, "not back")
	elseif part == "me" then
		-- on the road, with something on you and a friend a way off
		P.put(4, 300) P.face(V.new(4, Body.cf.Position.Y, 280)) P.run(0.5)
		People.give(me, "bat", 1, 1)
		People.give(me, "nails", 6)
		P.run(0.8)
		want(Hands.name == "bat", "no bat to start with: " .. tostring(Hands.name))
		other.root.CFrame = CF.new(14, P.Land.height(14, 180) + 2.95, 180) -- too far to be any use to it
		ready(me) ready(other)
		e.cx = "server"
		local w = Brain.spawn("fresh", "fresh_farmer", me.pos + V.new(0.5, 0, -5), V.new(0, 0, 1), "hunt")
		w.prey, w.sure, w.target = e.player, 1, me.pos
		P.run(0.4)
		P.shot("before", 130)
		hurt(me, 500, w.pos)
		P.run(0.1)
		want(fell == 1 and died == 0 and me.down and me.alive, "didn't go down")
		want(e.player.Character:GetAttribute("Down") == 30, "no clock on it: " .. tostring(e.player.Character:GetAttribute("Down")))
		P.shot("going down", 130)
		P.run(0.25) P.shot("going down 2", 130)
		P.run(0.5) P.shot("down", 130)
		P.run(1)
		P.say(string.format("eyes %.2f off the ground, holding %q, goal %q, time %s, choice %s, use %s, bag still %d nails, slot %s", eye(), Hands.name, Goal.head, tostring(tally()), Interact.choice and Interact.choice.verb or "none", tostring(Interact.use), me.counts.nails or 0, me.slots[1] and me.slots[1].name or "none"))
		want(Body.fallen and Body.alive, "your own body doesn't know")
		want(eye() < 1.8 and eye() > 0.7, "eyes in the wrong place")
		want(Hands.name == "", "still holding something")
		want(Goal.head == "LIE STILL", "goal says " .. Goal.head)
		want(tally() ~= nil, "no clock on the screen")
		want(Interact.choice and Interact.choice.verb == "GIVE UP", "no way to give up")
		want(Interact.use == "SHOUT", "no way to shout")
		P.run(2)
		P.say("the one that did it:", w.state, "prey", tostring(w.prey), "off", (w.pos - me.pos).Magnitude)
		want(w.prey ~= e.player, "it's still after you")
		P.shot("lying still", 130)
		-- does it leave you be?
		local n0 = me.left
		P.run(6)
		P.say("six seconds of lying still:", w.state, "off", (w.pos - me.pos).Magnitude, "clock", me.left, "noticed", me.visible)
		want(math.abs(n0 - me.left - 6) < 0.6, "it was hit while lying still")
		want((w.pos - me.pos).Magnitude > 9, "it's still stood over you")
		clean()
		-- drag yourself along
		local heard = 0
		local emit = Noise.emit
		Noise.emit = function(at, level, carry, who, kind) if who == e.player then heard = math.max(heard, level) end return emit(at, level, carry, who, kind) end
		local from = Body.feet
		P.face(from + V.new(0, 3, 30))
		P.run(0.4)
		local t0 = P.clock
		if touch then Input.stick = nil end
		e:key("W", true)
		local peak = 0
		for i = 1, 8 do
			P.run(0.24, function() peak = math.max(peak, Body.speed) end)
			P.shot(string.format("crawling %.2f", P.clock - t0), 130)
		end
		P.run(2.9, function() peak = math.max(peak, Body.speed) end)
		e:key("W", false)
		local d = (Body.feet - from) * V.new(1, 0, 1)
		P.say(string.format("crawled %.1f studs in %.1f s (%.2f/s, peak %.1f), loudest noise %.0f, noticed %.2f, effort %.2f", d.Magnitude, P.clock - t0, d.Magnitude / (P.clock - t0), peak, heard, me.visible, Body.effort))
		want(d.Magnitude > 5 and d.Magnitude < 14, "crawling's the wrong speed")
		want(heard > 40, "crawling didn't make a sound")
		P.run(1)
		-- can't stand, run, climb or shove your way out of it
		e:key("C", true) P.run(0.1) e:key("C", false) e:key("LeftShift", true) e:key("W", true) P.run(1) e:key("LeftShift", false) e:key("W", false) P.tap("V") P.tap("Space")
		P.run(0.3)
		want(Body.fallen and Body.crouched and eye() < 1.9, "got up by yourself")
		-- shout
		heard = 0
		P.click(1)
		P.run(0.4)
		P.say("shouted:", heard)
		want(heard >= 70, "nobody could hear that")
		P.run(1.5)
		-- the friend gets hold of you, lets go, and tries again
		P.put(Body.feet.X, Body.feet.Z)
		local seat = me.seat
		local at = me.pos
		other.root.CFrame = CF.new(at.X + 2, P.Land.height(at.X + 2, at.Z + 3) + 2.95, at.Z + 3)
		P.run(0.2)
		e:say2(Net.Act, "lift", seat, "on")
		P.run(0.2)
		local c0 = me.left
		P.run(1.4)
		want(me.helped and math.abs(me.left - c0) < 0.05, "the clock didn't stop while they had hold of you")
		P.say(string.format("being helped: lifted %.2f, eyes %.2f", Body.lifted, eye()))
		want(Body.lifted > 0.3, "you can't tell they've got you")
		P.shot("half up", 130)
		e:say2(Net.Act, "lift", seat, "off")
		P.run(0.8)
		want(not me.helped and Body.lifted < 0.1 and me.down, "still being held")
		-- too soon doesn't count
		e:say2(Net.Act, "lift", seat, "on") P.run(0.5) e:say2(Net.Act, "lift", seat, "done") P.run(0.3)
		want(me.down, "up in half a second")
		e:say2(Net.Act, "lift", seat, "off") P.run(0.2)
		e:say2(Net.Act, "lift", seat, "on") P.run(3.25) e:say2(Net.Act, "lift", seat, "done")
		P.run(0.15) P.shot("getting up", 130)
		P.run(0.35) P.shot("getting up 2", 130)
		P.run(1.2) P.shot("up", 130)
		P.say(string.format("up: hp %d, holding %q, eyes %.2f, goal %q, time %s", me.hp, Hands.name, eye(), Goal.head, tostring(tally())))
		want(raised == 1 and not me.down and me.alive and not Body.fallen, "not up")
		want(math.abs(me.hp - 36) < 2, "hp " .. me.hp)
		want(Hands.name == "bat", "didn't get your bat back")
		want(eye() > 4.9, "still down there")
		want(tally() == nil, "the clock's still up")
		want(Goal.head ~= "LIE STILL", "still told to lie still")
		want((me.counts.nails or 0) == 6, "lost your nails")
		-- nothing can touch you for a moment, then it can
		P.run(1)
		hurt(me, 500, me.pos + V.new(0, 0, 4))
		P.run(0.6)
		want(me.down and me.left < 24.1 and me.left > 22, "second time should be 24 s: " .. me.left)
		-- let it run out
		P.run(me.left - 1)
		want(me.alive, "went early")
		P.shot("nearly gone", 130)
		P.run(1.4)
		want(died == 1 and not Body.alive, "should have run out")
		P.run(0.5) P.shot("gone", 130)
		P.run(8.5)
		me = People.all[e.player]
		want(me.alive and Body.alive and not Body.fallen and not me.down and me.falls == 0, "not back properly")
		P.say(string.format("back: eyes %.2f, holding %q, goal %q", eye(), Hands.name, Goal.head))
		want(eye() > 4.5, "came back lying down")
		-- and giving up on purpose
		ready(me)
		hurt(me, 500, me.pos + V.new(0, 0, 4))
		P.run(1.5)
		e:key("E", true) P.run(1.2) P.shot("letting go", 130) P.run(1.4) e:key("E", false)
		P.run(0.2)
		want(died == 2 and not Body.alive, "couldn't let go")
	elseif part == "mate" then
		mirror = false
		-- what their device says: stood, then crouched as it is when you're down
		local tape = nil
		local grab = true
		e.toMate = function(name, _, what) if name == "Crew" and typeof(what) == "buffer" and grab then tape = what e:say2(Net.Crew, what) end end
		P.put(4, 300) P.face(V.new(4, Body.cf.Position.Y, 280)) P.run(0.5)
		local function place(x, z, low) other.root.CFrame = CF.new(x, P.Land.height(x, z) + (low and 1.55 or 2.95), z) * CF.Angles(0, 2.2, 0) end
		place(3, 288)
		People.give(me, "bat", 1, 1)
		People.give(other, "crowbar", 1, 1)
		ready(me) ready(other)
		P.run(1)
		local m = Others.all[mate]
		want(m ~= nil, "no friend")
		local function near() return m.w.pts or {} end
		hurt(other, 500, other.pos + V.new(3, 0, -3))
		local sat = other.pos
		place(3, 288, true)
		for i = 1, 5 do P.run(0.25) P.face(sat + V.new(0, 2, 0)) P.shot(string.format("they go down %.2f", i * 0.25), 130) end
		P.run(1.2)
		P.say("goal:", Goal.head, "|", Goal.line)
		want(m.down and Goal.head == "GET FRIEND UP", "doesn't tell you: " .. Goal.head)
		want(m.held == "" or m.tool == nil, "still holding a crowbar")
		P.shot("the call", 130)
		-- turned away, and a long way off
		Body.yaw += math.pi * 0.8 P.run(0.8) P.shot("turned away", 130)
		P.put(-4, 340) P.face(sat + V.new(0, 3, 0)) P.run(0.8) P.shot("from forty off", 130)
		-- they crawl
		Hands.equip("")
		P.put(5, 292.5) P.face(sat) P.run(0.5)
		local x, z = 3, 288
		local u = 0
		for i = 1, 72 do
			u = (u + (1 / 30) / 0.95) % 1
			local v = if u > 0.22 then 4 * math.sin(math.pi * (u - 0.22) / 0.78) else 0
			local f = CF.Angles(0, 2.2, 0).LookVector
			x += f.X * v / 30 z += f.Z * v / 30
			place(x, z, true)
			local r = e.player.Character.HumanoidRootPart
			r.CFrame = CF.new(x + 2.6, P.Land.height(x + 2.6, z + 3.4) + 2.95, z + 3.4) * r.CFrame.Rotation
			P.face(V.new(x, P.Land.height(x, z) + 0.6, z))
			P.run(1 / 30)
			if i % 9 == 0 then P.shot(string.format("they crawl %.2f", i / 30), 130) end
		end
		P.run(0.6)
		local n = near()[4]
		P.say(string.format("crawled to %.1f,%.1f; their neck is %.1f from where they are, %.1f up", x, z, ((n - m.pos) * V.new(1, 0, 1)).Magnitude, n.Y - m.pos.Y))
		want(((n - m.pos) * V.new(1, 0, 1)).Magnitude < 2.6, "their body's been left behind")
		-- somebody else has hold of them, seen from the side
		e.cx = "server"
		me.pos = me.pos
		P.put(x + 3.4, z + 4) P.face(V.new(x, P.Land.height(x, z) + 1.5, z)) P.run(0.2)
		e.cx = "server"
		People.lift(me, other.seat, "on")
		for i = 1, 6 do P.run(0.5) P.face(V.new(x, P.Land.height(x, z) + 1.5, z)) P.shot(string.format("held %.1f", i * 0.5), 130) end
		e.cx = "server"
		People.lift(me, other.seat, "off")
		for i = 1, 3 do P.run(0.3) P.shot(string.format("let go %.1f", i * 0.3), 130) end
		P.run(0.6)
		want(m.w.rise == 0 and not m.helped, "still half up after being let go")
		-- and now by hand
		P.put(x + 1.5, z + 3.4) P.face(V.new(x, P.Land.height(x, z) + 0.8, z)) P.run(0.6)
		P.say("offered:", Interact.choice and Interact.choice.verb or "nothing", Interact.choice and Interact.choice.label or "")
		want(Interact.choice and Interact.choice.verb == "HELP UP", "not offered")
		P.shot("offered", 130)
		use("context", true)
		for i = 1, 8 do
			P.run(0.4)
			local k = m.w.rig.index
			local l, r = m.w.rig.world[k.UpArmL].Position, m.w.rig.world[k.UpArmR].Position
			P.say(string.format("   %.1f s: progress %.2f, rise %.2f, stoop %.2f, eyes %.2f, their shoulders %.1f up", i * 0.4, Interact.progress, m.w.rise, Body.stooped, eye(), (l.Y + r.Y) / 2 - m.pos.Y))
			P.shot(string.format("helping %.1f", i * 0.4), 130)
		end
		P.run(0.15)
		use("context", false)
		for i = 1, 5 do P.run(0.3) P.shot(string.format("up %.1f", i * 0.3), 130) end
		place(x, z)
		P.run(1.5)
		want(not other.down and other.alive and math.abs(other.hp - 36) < 2, "didn't get them up: " .. other.hp)
		want(Hands.name == "bat", "your bat's gone: " .. Hands.name)
		want(not m.down and not m.fell and m.w.pts == nil, "they still look down: rise " .. tostring(m.w.rise))
		want(Hands.bend == nil and Body.stooped < 0.05 and not Body.crouched, "you're still bent over")
		P.face(V.new(x, P.Land.height(x, z) + 3.5, z)) P.run(0.3)
		P.shot("both up", 130)
		P.say("goal after:", Goal.head)
		want(Goal.head ~= "GET FRIEND UP", "still says to get them up")
		-- down for the second time, and nobody comes
		ready(other) other.graced = 0
		hurt(other, 500, other.pos + V.new(3, 0, -3))
		P.run(other.left + 0.6)
		want(not other.alive, "should have died")
		P.run(1) P.shot("too late", 130)
		P.run(7)
		want(People.all[mate].alive, "they didn't come back")
	elseif part == "busy" then
		local Openings, Doors = P.server("Openings"), P.client("Doors")
		other.root.CFrame = CF.new(14, P.Land.height(14, 180) + 2.95, 180)
		ready(me) ready(other)
		-- up again and able to get about
		local function fine(what)
			P.run(0.9)
			want(Body.fallen and me.down, what .. ": should be down")
			want(Interact.active == nil and Interact.bracing == nil and Interact.boarding == nil, what .. ": still at it")
			e.cx = "server" me.graced = 0 People.raise(me, other) me.graced = 0
			P.run(1.2)
			want(not Body.fallen and eye() > 4.6, what .. ": not back up, eyes at " .. eye())
			local r = e.player.Character.HumanoidRootPart
			want(r.CanCollide, what .. ": nothing's solid any more")
			local from = Body.feet
			e:key("S", true) P.run(1.2) e:key("S", false) P.run(0.3)
			P.say(string.format("%s: walked %.1f afterwards, holding %q", what, ((Body.feet - from) * V.new(1, 0, 1)).Magnitude, Hands.name))
			want(((Body.feet - from) * V.new(1, 0, 1)).Magnitude > 4, what .. ": can't walk")
			me.hp = 100
		end
		local front, s = Doors.by[101], Openings.by[101]
		local at = front.at.Position + V.new(0, 4.4, 0)
		-- holding a door shut
		e.cx = "server" Openings.swing(s, 0, 1)
		P.put(1.5, 10) P.face(at) P.run(1)
		e.cx = "server" Openings.bash(s, 13, V.new(1.5, 14, 24)) P.run(0.2)
		P.tap("E") P.run(0.6)
		want(Interact.bracing == front, "wasn't holding the door")
		hurt(me, 500, me.pos + V.new(0, 0, -4))
		P.run(0.2)
		want(next(s.brace) == nil, "the door's still being held, by nobody")
		fine("holding a door")
		-- with a plank up
		People.give(me, "hammer", 1, 1) People.give(me, "plank", 2) People.give(me, "nails", 8)
		me.hand = 1 People.sendBag(me)
		s.health = 100
		P.put(1.5, 10) P.face(at) P.run(1.2)
		P.click(1) P.run(0.6)
		want(Interact.boarding ~= nil, "no plank up to begin with")
		hurt(me, 500, me.pos + V.new(0, 0, -4))
		P.run(0.4)
		want(me.counts.plank == 2, "lost a plank: " .. tostring(me.counts.plank))
		fine("holding a plank")
		-- half way through a window
		P.put(-7, 18) P.face(V.new(-7, Body.cf.Position.Y - 1, 10)) P.run(0.6)
		P.tap("Space") P.run(0.35)
		P.say("climbing:", Body.climb ~= nil)
		hurt(me, 500, me.pos + V.new(0, 0, -4))
		P.run(0.4)
		want(Body.climb == nil, "still climbing")
		fine("climbing")
		-- in the middle of a swing, and with a shove on the way
		P.put(4, 60) P.face(V.new(4, Body.cf.Position.Y, 80)) P.run(0.6)
		e:button(1, true) P.run(0.3)
		hurt(me, 500, me.pos + V.new(0, 0, -4))
		P.run(0.2) e:button(1, false)
		fine("swinging")
		P.tap("V", 0.04)
		hurt(me, 500, me.pos + V.new(0, 0, -4))
		fine("shoving")
		-- holding your breath, crouched, with the light on
		P.tap("F") P.tap("C") e:key("Q", true) P.run(0.5)
		hurt(me, 500, me.pos + V.new(0, 0, -4))
		P.run(0.3) e:key("Q", false)
		want(not me.light, "the light's still on")
		fine("hiding")
		want(not me.crouch, "the server still thinks you're crouched")
		-- looking for something in a drawer, and pulling them up yourself when it's your turn to go down
		P.put(4, 300) other.root.CFrame = CF.new(4, P.Land.height(4, 297) + 2.95, 297)
		P.face(V.new(4, 14, 297)) P.run(0.4)
		e.cx = "server" hurt(other, 500, other.pos + V.new(3, 0, 0))
		P.run(1)
		e:key("E", true) P.run(1.5)
		want(other.helped, "wasn't helping")
		hurt(me, 500, me.pos + V.new(0, 0, 4))
		P.run(0.3) e:key("E", false)
		want(not me.alive and not other.alive, "both of you should be gone")
		P.run(9)
		want(Body.alive and not Body.fallen and eye() > 4.6 and Hands.bend == nil, "not back properly after that")
	elseif part == "pad" then
		local roblox = require("@lune/roblox")
		local K = roblox.Enum.KeyCode
		local function pad(event, key, x, y, z) e:fire("UserInputService", event, { UserInputType = roblox.Enum.UserInputType.Gamepad1, KeyCode = K[key], Position = V.new(x or 0, y or 0, z or 0), Delta = V.zero }, false) end
		local function press(key, secs) pad("InputBegan", key, 0, 0, 1) P.run(secs) pad("InputEnded", key) P.run(0.2) end
		pad("InputChanged", "Thumbstick2", 0.3, 0) P.run(0.1) pad("InputChanged", "Thumbstick2", 0, 0) P.run(0.2)
		want(Input.device == "pad", "not on a controller: " .. Input.device)
		P.put(4, 300) P.face(V.new(4, Body.cf.Position.Y, 280)) P.run(0.5)
		People.give(me, "bat", 1, 1)
		other.root.CFrame = CF.new(3, P.Land.height(3, 288) + 2.95, 288)
		ready(me) ready(other)
		P.run(1)
		hurt(other, 500, other.pos + V.new(3, 0, -3))
		P.run(1.5)
		P.put(4.5, 291.5) P.face(other.pos + V.new(0, 1, 0)) P.run(0.6)
		want(Interact.choice and Interact.choice.verb == "HELP UP", "no way to help them")
		P.shot("beside them", 130)
		pad("InputBegan", "ButtonX", 0, 0, 1) P.run(1.6) P.shot("helping", 130) P.run(1.75) pad("InputEnded", "ButtonX") P.run(0.3)
		want(not other.down and other.alive, "didn't get them up")
		other.root.CFrame = CF.new(14, P.Land.height(14, 180) + 2.95, 180)
		hurt(me, 500, me.pos + V.new(0, 0, -4))
		P.run(8.5) P.shot("the tip", 130)
		local from = Body.feet
		pad("InputChanged", "Thumbstick1", 0, 1) P.run(2.5) P.shot("dragging", 130) pad("InputChanged", "Thumbstick1", 0, 0) P.run(0.3)
		want(((Body.feet - from) * V.new(1, 0, 1)).Magnitude > 3, "the stick doesn't drag you")
		local loud = 0
		local emit = Noise.emit
		Noise.emit = function(at, level, carry, who, kind) if who == e.player then loud = math.max(loud, level) end return emit(at, level, carry, who, kind) end
		press("ButtonR2", 0.1)
		want(loud >= 70, "no shout: " .. loud)
		pad("InputBegan", "ButtonL1", 0, 0, 1) P.run(0.4) want(Body.held, "couldn't hold your breath") pad("InputEnded", "ButtonL1") P.run(0.3)
		press("ButtonX", 0.4)
		want(me.alive and me.down, "one tap and that was that")
		pad("InputBegan", "ButtonX", 0, 0, 1) P.run(1.2) P.shot("giving up", 130) P.run(1.2) pad("InputEnded", "ButtonX") P.run(0.3)
		want(not me.alive, "couldn't give up")
	elseif part == "thumbs" then
		local gui = e.player.PlayerGui.Touch
		local L, R = P.finger(1), P.finger(2)
		local function at(name) local f = gui[name] return f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2, f end
		local function text(name) return string.gsub(gui[name]:FindFirstChildOfClass("TextLabel").Text, "\n", "/") end
		local function up() local l = {} for _, n in { "use", "context", "shove", "crouch", "breath", "light" } do if gui[n].Visible then table.insert(l, n .. "=" .. text(n)) end end return table.concat(l, " ") end
		P.put(4, 300) P.face(V.new(4, Body.cf.Position.Y, 280)) P.run(0.5)
		People.give(me, "bat", 1, 1) People.give(me, "nails", 6) People.give(me, "plank", 2)
		other.root.CFrame = CF.new(3, P.Land.height(3, 288) + 2.95, 288) * CF.Angles(0, 2.2, 0)
		ready(me) ready(other)
		P.run(1.5)
		-- they go down; you get them up with a thumb
		hurt(other, 500, other.pos + V.new(3, 0, -3))
		P.run(2) P.shot("they're down", 130)
		P.say("goal", Goal.head, "buttons", up())
		Body.yaw += math.pi * 0.8 P.run(0.8) P.shot("turned away", 130)
		P.put(4, 330) P.face(other.pos + V.new(0, 3, 0)) P.run(0.6) P.shot("further off", 130)
		P.put(4.5, 291.5) P.face(other.pos + V.new(0, 1, 0)) P.run(0.6) P.shot("beside them", 130)
		P.say("buttons", up())
		want(text("context") == "HELP UP", "the button says " .. text("context"))
		local x, y = at("context")
		P.down(R, x, y) P.run(1.6) P.shot("helping", 130)
		want(Interact.progress > 0.4, "holding it does nothing: " .. Interact.progress)
		P.run(1.75) P.up(R) P.run(0.2)
		want(not other.down and other.alive, "didn't get them up")
		P.shot("they're up", 130)
		P.run(2)
		-- now you
		other.root.CFrame = CF.new(14, P.Land.height(14, 180) + 2.95, 180)
		me.bornAt = -99
		hurt(me, 500, me.pos + V.new(0, 0, -4))
		P.run(1.2) P.shot("you're down", 130)
		P.say("goal", Goal.head, "buttons", up())
		want(not gui.crouch.Visible and not gui.light.Visible and not gui.shove.Visible, "buttons that do nothing are still there: " .. up())
		want(text("use") == "SHOUT" and text("context") == "GIVE UP" and gui.breath.Visible, "wrong buttons: " .. up())
		P.run(7) P.shot("the tip", 130)
		local from = Body.feet
		local w, h = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
		P.down(L, w * 0.2, h * 0.75) P.run(0.05) P.move(L, w * 0.2, h * 0.75 - 90) P.run(2.5)
		P.shot("dragging", 130)
		P.up(L)
		want(((Body.feet - from) * V.new(1, 0, 1)).Magnitude > 3, "the thumb doesn't drag you: " .. ((Body.feet - from) * V.new(1, 0, 1)).Magnitude)
		x, y = at("breath") P.down(R, x, y) P.run(0.1) P.up(R) P.run(0.3)
		want(Body.held, "couldn't hold your breath")
		P.down(R, x, y) P.run(0.1) P.up(R) P.run(0.3)
		x, y = at("use") P.down(R, x, y) P.run(0.1) P.up(R) P.run(0.3)
		-- a tap on GIVE UP isn't enough
		x, y = at("context") P.down(R, x, y) P.run(0.3) P.up(R) P.run(0.5)
		want(me.alive and me.down, "one tap and that was that")
		P.down(R, x, y) P.run(1.2) P.shot("giving up", 130) P.run(1.2) P.up(R) P.run(0.2)
		want(not me.alive, "couldn't give up")
		P.run(9)
		P.say("back; buttons", up())
		want(gui.crouch.Visible and gui.light.Visible, "buttons didn't come back: " .. up())
	else
		-- they're down; then so are you
		P.put(4, 300) P.face(V.new(4, Body.cf.Position.Y, 280)) P.run(0.5)
		other.root.CFrame = CF.new(3, P.Land.height(3, 288) + 2.95, 288)
		ready(me) ready(other)
		P.run(0.5)
		hurt(other, 500, other.pos + V.new(3, 0, -3))
		P.run(2)
		want(other.down and other.alive, "they should be down")
		hurt(me, 500, me.pos + V.new(3, 0, -3))
		P.run(0.3)
		want(not other.alive and not me.alive and died == 1 and fell == 0, "with nobody standing, that's both of you")
		P.run(9)
		want(People.all[mate].alive and People.all[e.player].alive and Body.alive, "not both back")
		-- they leave while you're down
		me, other = People.all[e.player], People.all[mate]
		ready(me) ready(other)
		hurt(me, 500, me.pos + V.new(3, 0, -3))
		P.run(1)
		want(me.down, "should be down again")
		e:leave2()
		P.run(0.5)
		want(not me.alive, "left lying there with nobody to come")
		P.run(8.5)
		want(Body.alive and not Body.fallen, "not back after they left")
	end
	P.say(bad == 0 and "ALL RIGHT" or bad .. " WRONG")
end
