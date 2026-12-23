-- guns: what your hands do with one, what it does to whoever's in front of it, and how it lets you down
-- PART=pose (GUN=gun38|gun12|rifle), feed, jams, fight, rules, friend, or all of it. TOUCH=1: with a thumb; DEVICE=pad: with a controller
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local process = require("@lune/process")
	local part = process.env.PART or "all"
	local device = if process.env.TOUCH then "touch" else process.env.DEVICE or "keys"
	local rs = e.game:GetService("ReplicatedStorage")
	local Guns, Hash = e:require(rs.Shared.Guns, "client"), e:require(rs.Shared.Hash, "client")
	local Body, Hands, Gun, Hud, Herd, Input = P.client("Body"), P.client("Hands"), P.client("Gun"), P.client("Hud"), P.client("Herd"), P.client("Input")
	local People, Director, Brain = P.server("People"), P.server("Director"), P.server("Brain")
	local me = People.all[e.player]
	Director.calm = true
	if part == "pose" or part == "feed" then
		for _, w in Brain.all do Brain.remove(w) end -- (they do come and look)
	end
	P.put(18, 330)
	P.run(3)
	Body.yaw, Body.pitch = 0, -0.02
	P.run(0.4)
	local function on(what) return part == "all" or part == what end
	local function hour(t)
		Director.began = e.now + 1000 - t
		e.workspace:SetAttribute("Began", Director.began)
		P.run(0.3)
	end
	-- seed and rev decide what it does next; so does how worn it is
	local function hold(name, load, spare, wear, seed, rev)
		local t = People.tool(name, wear or 1, load)
		t.seed, t.rev = seed or t.seed, rev or 0
		me.slots, me.hand = { t, { name = "hammer", wear = 1 } }, 1
		local g = Guns.all[name]
		if g then
			me.counts[g.ammo] = spare or 0
		end
		People.sendBag(me)
		P.run(1)
		return t
	end
	-- a seed that'll do this, the time after next
	local function seedFor(name, what, wear, load)
		for s = 1, 9000 do
			if Guns.pull(Guns.all[name], wear, s, 1, load) == what then
				return s
			end
		end
		error("no seed for " .. what)
	end
	local thumb, other = P.finger(7), P.finger(8)
	local function button(name)
		local f = e.wrap(e.player.PlayerGui.Touch[name])
		return f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2
	end
	local R = require("@lune/roblox")
	local function pad(key, down)
		local at = { UserInputType = R.Enum.UserInputType.Gamepad1, KeyCode = R.Enum.KeyCode[key], Position = V.new(0, 0, if down then 1 else 0), Delta = V.zero }
		e:fire("UserInputService", if down then "InputBegan" else "InputEnded", at, false)
	end
	local function trigger(down)
		if device == "touch" then
			if down then P.down(thumb, button("use")) else P.up(thumb) end
		elseif device == "pad" then
			pad("ButtonR2", down)
		else
			e:button(1, down)
		end
	end
	local function aim(down) -- (a thumb hasn't got one of these: it's what holding the big button does)
		if device == "touch" then
			if down then P.down(thumb, button("use")) else Gun.lower() P.up(thumb) end
		elseif device == "pad" then
			pad("ButtonL2", down)
		else
			e:button(2, down)
		end
	end
	local function shoot()
		trigger(true)
		P.run(0.05)
		trigger(false)
	end
	local function see()
		if device == "touch" then
			P.down(other, button("context"))
			P.run(0.06)
			P.up(other)
		elseif device == "pad" then
			pad("ButtonR3", true)
			P.run(0.06)
			pad("ButtonR3", false)
		else
			P.tap("R", 0.06)
		end
	end
	local close = tonumber(process.env.CLOSE or "") -- a narrower look, at whatever your hands are doing
	local function shot(note, near)
		if close and near and process.env.SHOTS then
			local at = (Hands.frame * CF.new(0, 0.15, -0.45)).Position
			P.shots:take(CF.lookAt(e.camera.CFrame.Position, at), close, note, 150, P.sea())
		else
			P.shot(note, Body.fov)
		end
	end
	local function where()
		local c = Body.cf
		local L, Rt = c:PointToObjectSpace(Hands.wrist("L").Position), c:PointToObjectSpace(Hands.wrist("R").Position)
		local f = Hands.frame
		local back = f:PointToObjectSpace(Hands.wrist("L").Position)
		return string.format("left %.2f,%.2f,%.2f (on it %.2f,%.2f,%.2f) right %.2f,%.2f,%.2f", L.X, L.Y, L.Z, back.X, back.Y, back.Z, Rt.X, Rt.Y, Rt.Z)
	end

	if on("pose") then
		hour(1000)
		for _, name in (if process.env.GUN then { process.env.GUN } else { "gun38", "gun12", "rifle" }) do
			local g = Guns.all[name]
			hold(name, 3, 20, 1)
			shot(name .. ": carried")
			P.say(name, "carried", where())
			Body.yaw = 1.75
			e:key("W", true)
			P.run(0.7)
			shot("walking")
			e:key("LeftShift", true)
			P.run(1.1)
			shot("running")
			P.run(0.2)
			shot("running")
			P.say("running", where())
			e:key("LeftShift", false)
			e:key("W", false)
			P.run(1)
			P.put(18, 330)
			Body.yaw, Body.pitch = 0, -0.02
			P.run(0.5)
			-- from the hip
			if device == "touch" then
				shoot()
			else
				trigger(true)
			end
			for i = 1, 5 do
				P.run(1 / 30)
				if i == 3 or i == 5 then shot("from the hip " .. i) end
			end
			trigger(false)
			P.say("hip", where(), "live", Gun.live)
			P.run(1.4)
			aim(true)
			for i = 1, 4 do
				P.run(0.1)
				if i % 2 == 0 then shot("coming up " .. i) end
			end
			P.run(0.4)
			shot("aimed")
			P.say("aimed", where(), "aimed", Gun.aimed, "fov", Body.fov, "sights at", Body.cf:PointToObjectSpace((Hands.frame * CF.new(0, g.sight, g.muzzle.Z)).Position), "back of it", Body.cf:PointToObjectSpace((Hands.frame * CF.new(0, g.sight, -0.1)).Position))
			if device == "touch" then
				trigger(false)
			else
				trigger(true)
			end
			for i = 1, 6 do
				P.run(1 / 30)
				if i == 1 or i == 2 or i == 4 or i == 6 then shot("fired " .. i) end
			end
			if device ~= "touch" then trigger(false) end
			if name ~= "gun38" then
				for i = 1, 5 do
					P.run(0.13)
					shot("working it " .. i, true)
					P.say("working it", where())
				end
			end
			P.run(0.6)
			aim(false)
			P.run(1)
			see()
			for i = 1, 14 do
				P.run(0.24)
				shot("loading " .. i, true)
				local h = Gun.how()
				P.say("loading", i, where(), string.format("open %.2f slide %.2f lift %.2f in %d", h.open, h.slide, h.lift, Gun.live), Gun.busy, h.fingers or "")
			end
			P.run(4)
			shot("loaded")
			P.say("in it", Gun.live, Gun.spent, "left", Gun.pocket, Gun.busy)
			-- something stuck in it
			local bad = if name == "gun38" then "bind" else "stick"
			hold(name, 3, 20, 0.3, seedFor(name, bad, 0.3, 3), 1)
			shoot()
			P.run(0.5)
			shot("stuck")
			P.say("stuck", Gun.jam, Gun.busy)
			trigger(true)
			for i = 1, 6 do
				P.run(0.15)
				shot("clearing " .. i, true)
				P.say("clearing", where(), Gun.jam, Gun.busy)
			end
			P.run(1.5)
			trigger(false)
			P.run(1)
			P.say("clear", Gun.jam, Gun.busy, Gun.live)
		end
	end
end
