-- down the road: look about, pick up the crowbar, walk, run until it hurts
return function(P)
	local e = P.e
	local Body, Hands, Interact, Herd, Input = P.client("Body"), P.client("Hands"), P.client("Interact"), P.client("Herd"), P.client("Input")
	P.run(3)
	P.shot("start")
	P.say("hour", P.client("Sky").hour, "feet", Body.feet, "speed", Body.speed, "alive", Body.alive, "hands", Hands.name)
	-- to the crowbar
	local bar
	for _, d in e.workspace.World.Items:GetChildren() do if d:GetAttribute("First") then bar = d end end
	local at = bar.CFrame.Position
	P.say("crowbar at", at)
	P.face(P.V.new(at.X, at.Y + 4, at.Z))
	e:key("W", true)
	P.run(2, function()
		if (Body.feet - at).Magnitude < 4 then e:key("W", false) end
	end)
	e:key("W", false)
	P.face(at)
	P.run(0.5)
	P.say("near", (Body.feet - at).Magnitude, "choice", Interact.choice and Interact.choice.verb .. " " .. Interact.choice.label)
	P.shot("the bar")
	P.tap("E")
	P.run(1)
	P.say("holding", Hands.name, "up", Hands.up)
	Body.pitch = -0.1
	P.run(0.5)
	P.shot("in hand")
	Body.yaw = math.atan2(0, 1)
	e:key("W", true)
	P.run(2)
	P.shot("walking")
	P.say("walk speed", Body.speed, "steps", Body.phase)
	e:key("LeftShift", true)
	P.run(4)
	P.shot("running")
	P.say("run speed", Body.speed, "effort", Body.effort)
	P.run(14)
	P.say("winded", Body.speed, "effort", Body.effort, "at", Body.feet)
	e:key("LeftShift", false)
	e:key("W", false)
	P.run(1)
	P.shot("winded")
	P.click(1, 0.5)
	P.run(0.6)
	P.say(P.herd())
end
