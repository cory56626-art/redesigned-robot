-- lifting your wrist to see how you are, whatever's in your hands; and the red that comes in when you're hurt
-- PART=pose (just the arm), read, red, words, rules, or all of it. With TOUCH=1 it's done with a thumb; DEVICE=pad with a controller
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local process = require("@lune/process")
	local part = process.env.PART or "all"
	local device = if process.env.TOUCH then "touch" else process.env.DEVICE or "keys"
	local Body, Hands, Watch, Hud, Input = P.client("Body"), P.client("Hands"), P.client("Watch"), P.client("Hud"), P.client("Input")
	local People, Director = P.server("People"), P.server("Director")
	local me = People.all[e.player]
	Director.calm = true
	P.put(18, 330)
	P.run(3)
	Body.yaw, Body.pitch = 0, -0.05
	P.run(0.4)
	local function on(what) return part == "all" or part == what end
	local function hold(name, torch)
		me.slots, me.hand = { { name = name, wear = 1 } }, 1
		People.sendBag(me)
		P.run(1.2)
		if torch ~= nil and Body.light ~= torch then
			P.tap("F", 0.05)
			P.run(0.4)
		end
	end
	local function state(hp, food, water, cold, bleed, ankle, arm)
		me.hp, me.food, me.water, me.cold, me.bleed, me.ankle, me.arm = hp, food, water, cold, bleed or 0, ankle or 0, arm or 0
		People.sendBody(me, true)
		P.run(0.3)
	end
	local function hour(t)
		Director.began = e.now + 1000 - t
		e.workspace:SetAttribute("Began", Director.began)
		P.run(0.3)
	end
	local thumb = P.finger(7)
	local function press(secs)
		if device == "touch" then
			local f = e.wrap(e.player.PlayerGui.Touch.watch)
			P.down(thumb, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2)
			P.run(secs or 0.05)
			P.up(thumb)
			P.run(0.034)
		elseif device == "pad" then
			local R = require("@lune/roblox")
			local at = { UserInputType = R.Enum.UserInputType.Gamepad1, KeyCode = R.Enum.KeyCode.ButtonSelect, Position = V.zero, Delta = V.zero }
			e:fire("UserInputService", "InputBegan", at, false)
			P.run(secs or 0.05)
			e:fire("UserInputService", "InputEnded", at, false)
			P.run(0.034)
		else
			P.tap("T", secs or 0.05)
		end
	end
	local function look(name)
		press()
		P.run(0.75)
		P.shot(name, Body.fov)
		Watch.lower()
		P.run(0.6)
	end

	if on("pose") then
		hour(1000)
		state(100, 0.72, 0.66, 0)
		P.shot("down", 68)
		press()
		for i = 1, 4 do
			P.run(0.09)
			P.shot("up " .. i, Body.fov)
		end
		P.run(0.4)
		P.shot("read", Body.fov)
		local d = Body.cf:ToObjectSpace(Hands.cuff("L") * CF.new(0, 0, -0.2035))
		P.say("wrist", Body.cf:ToObjectSpace(Hands.wrist("L")).Position, "k", Watch.k, "fov", Body.fov, "dial at", d.Position, "faces", d.LookVector, "up", d.UpVector)
		Watch.lower()
		P.run(0.15)
		P.shot("coming down", Body.fov)
		P.run(0.6)
	end

	if on("read") then
		hour(1000)
		state(41, 0.42, 0.17, 0.3, 0.4, 0.5, 0)
		hold("hammer", false)
		look("hammer, by day, bleeding")
		hold("sledge", false)
		look("both hands on a sledge")
		hour(520)
		state(27, 0.15, 0.5, 0.8, 0, 0, 0.6)
		hold("hammer", false)
		look("at night, no light")
		hold("hammer", true)
		look("at night, torch")
		hold("axe", true)
		look("at night, an axe and a torch")
		-- walking while you look
		e:key("W", true)
		P.run(0.8)
		press()
		P.run(0.8)
		P.shot("walking", Body.fov)
		P.run(0.2)
		P.shot("walking", Body.fov)
		e:key("W", false)
		Watch.lower()
		P.run(0.6)
		if Body.light then
			P.tap("F", 0.05)
		end
	end

	if on("odd") then
		-- with a flare burning in that hand; while you're picking something up; and the settings, which lost a line
		hour(520)
		state(80, 0.6, 0.6, 0)
		hold("hammer", false)
		me.counts.flare = 2
		People.sendBag(me)
		P.run(0.5)
		if device == "touch" then
			P.say("flares are struck with a held press of LIGHT")
		end
		local f = P.finger(8)
		local b = if device == "touch" then e.wrap(e.player.PlayerGui.Touch.light) else nil
		if b then
			P.down(f, b.AbsolutePosition.X + b.AbsoluteSize.X / 2, b.AbsolutePosition.Y + b.AbsoluteSize.Y / 2)
			P.run(1.1)
			P.up(f)
		else
			P.tap("F", 1.1)
		end
		P.run(1.6)
		P.say("a flare in hand", Hands.flare ~= nil)
		P.shot("a flare", Body.fov)
		press()
		P.run(0.8)
		P.say("watch", Watch.up)
		P.shot("a flare, looking", Body.fov)
		Watch.lower()
		P.run(0.5)
		Hud.settings(true)
		P.run(0.5)
		P.shot("settings", Body.fov)
		Hud.settings(false)
		P.run(0.3)
	end

	if on("red") then
		hour(1000)
		hold("hammer", false)
		for _, hp in { 100, 88, 70, 50, 30, 12 } do
			state(hp, 0.7, 0.7, 0)
			P.run(3.2)
			P.shot("hp " .. hp, Body.fov)
		end
		state(30, 0.7, 0.7, 0)
		P.run(3)
		press()
		P.run(0.75)
		P.shot("hp 30, looking", Body.fov)
		Watch.lower()
		P.run(0.6)
		hour(520)
		P.run(1)
		P.shot("hp 30, at night", Body.fov)
	end

	if on("friend") then
		-- your own arm going up is written down, and then it's a friend's device that says it
		local rs = e.game:GetService("ReplicatedStorage")
		local Net = e:require(rs.Shared.Net, "server")
		hour(1000)
		state(100, 0.7, 0.7, 0)
		local mate = e:join2("Friend")
		e:say2(Net.Report, "ready")
		P.run(0.8)
		local other = People.all[mate]
		other.bornAt, me.bornAt = P.clock + 999, P.clock + 999
		for _, name in { "hammer", "sledge" } do
			for _, w in { me, other } do
				w.slots, w.hand = { { name = name, wear = 1 } }, 1
				People.sendBag(w)
			end
			P.put(18, 330)
			Body.yaw, Body.pitch = 0, -0.05
			P.run(1.2)
			local tape, root = {}, e.player.Character.HumanoidRootPart.CFrame
			e.toMate = function(to, _, what) if to == "Crew" and typeof(what) == "buffer" then table.insert(tape, what) end end
			press()
			P.run(1.2)
			e.toMate = nil
			Watch.lower()
			P.run(0.6)
			local at = root + V.new(0, 0, -7)
			for i, w in tape do
				other.root.CFrame = at
				e:say2(Net.Crew, w)
				P.run(0.06)
			end
			for _, from in { V.new(0.5, 0, -5), V.new(-4, 0, -2.6), V.new(-1.4, 0.3, 2.2), V.new(-1.1, 0.4, -2.1) } do
				local to = at.Position + from
				P.put(to.X, to.Z)
				P.face(at.Position + V.new(-0.2, 1.75, 0))
				for _ = 1, 8 do
					other.root.CFrame = at
					e:say2(Net.Crew, tape[#tape])
					P.run(0.06)
				end
				P.shot(name .. ": a friend looks at theirs", 60)
			end
		end
	end

	if on("rules") then
		local fails = 0
		local function check(ok, what, ...)
			if not ok then
				fails += 1
				P.say("NOT RIGHT:", what, ...)
			end
		end
		hour(1000)
		state(100, 0.7, 0.7, 0)
		hold("hammer", false)
		P.run(4)
		check(not Watch.up, "down to begin with")
		-- a tap: up for a few seconds, then down by itself
		press()
		P.run(0.5)
		check(Watch.up and Watch.k > 0.95, "up after a tap", Watch.up, Watch.k)
		check(Body.fov < 46, "leaning in", Body.fov)
		P.run(5)
		check(not Watch.up and Watch.k < 0.02, "down by itself", Watch.up, Watch.k)
		check(math.abs(Body.fov - 68) < 1.5, "and back out", Body.fov)
		-- two taps: up, and down again
		press()
		P.run(0.6)
		press()
		P.run(0.6)
		check(not Watch.up and Watch.k < 0.02, "a second tap puts it away", Watch.up, Watch.k)
		-- held: up for as long as you hold it
		if device ~= "pad" then
			press(6)
			check(Watch.up == false, "let go and it's down", Watch.up)
			P.run(0.6)
		else
			press(0.8)
			check(Hud.menu and not Watch.up, "held, it's the settings", Hud.menu, Watch.up)
			Hud.settings(false)
			P.run(0.6)
			check(not Hud.menu and not Watch.up, "and they shut", Hud.menu, Watch.up)
		end
		-- a swing brings it down
		press()
		P.run(0.6)
		local was = Watch.up
		e:mouse(0, 0)
		if device == "touch" then
			local f = e.wrap(e.player.PlayerGui.Touch.use)
			local r = P.finger(8)
			P.down(r, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2)
			P.run(0.3)
			P.up(r)
		else
			P.click(1, 0.3)
		end
		P.run(0.3)
		check(was and not Watch.up, "swinging puts it away", was, Watch.up)
		P.run(1.5)
		-- being hurt brings it down
		press()
		P.run(0.6)
		was = Watch.up
		me.bornAt = -99
		People.hurt(me, 5, me.pos + V.new(0, 0, -4), "claw")
		P.run(0.2)
		check(was and not Watch.up, "a blow puts it away", was, Watch.up)
		P.run(1)
		-- no looking at it in the water
		me.hp, me.bleed = 100, 0
		People.sendBody(me, true)
		-- a two-handed tool stays in the other hand
		hold("sledge", false)
		press()
		P.run(0.7)
		local r = Body.cf:PointToObjectSpace(Hands.wrist("R").Position)
		check(Watch.up and r.X > 0.1 and r.Y < -0.1, "the other hand keeps hold", Watch.up, r)
		Watch.lower()
		P.run(0.6)
		P.say(if fails == 0 then "RULES ALL RIGHT" else fails .. " NOT RIGHT")
	end
end
