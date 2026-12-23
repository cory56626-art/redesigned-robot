-- lifting your wrist to see how you are, on whatever's in your hands; and the red that comes in when you're hurt
-- PART=pose (just the arm), read, red, friend, or all of it. DEVICE=touch|pad|keys
return function(P)
	local e = P.e
	local process = require("@lune/process")
	local part = process.env.PART or "all"
	local device = process.env.DEVICE or "keys"
	local Body, Hands, Watch, Hud = P.client("Body"), P.client("Hands"), P.client("Watch"), P.client("Hud")
	local People, Director = P.server("People"), P.server("Director")
	local me = People.all[e.player]
	Director.calm = true
	P.put(18, 330)
	P.run(3)
	Body.yaw, Body.pitch = 0, -0.05
	P.run(0.4)
	local function on(what) return part == "all" or part == what end
	local function hold(name)
		me.slots, me.hand = { { name = name, wear = 1 } }, 1
		People.sendBag(me)
		P.run(1.2)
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
	local function press(secs)
		P.tap("T", secs or 0.05)
	end

	if on("pose") then
		hour(1000)
		state(100, 0.72, 0.66, 0)
		P.shot("down", 68)
		press()
		for i = 1, 3 do
			P.run(0.09)
			P.shot("up " .. i, Body.fov)
		end
		P.run(0.5)
		P.shot("read", Body.fov)
		P.say("wrist", Body.cf:ToObjectSpace(Hands.wrist("L")).Position, "k", Watch.k, "fov", Body.fov)
		local d = Body.cf:ToObjectSpace(Hands.cuff("L") * CFrame.new(0, 0, -0.2035))
		P.say("dial at", d.Position, "faces", d.LookVector, "up", d.UpVector)
	end
end
