-- two thumbs: walk, look, pick up the crowbar, swing it with a drag, crouch, hold breath, run off the edge of the ring
return function(P)
	local e = P.e
	local V = P.V
	local Body, Hands, Interact, Input, Touch, Breath = P.client("Body"), P.client("Hands"), P.client("Interact"), P.client("Input"), P.client("Touch"), P.client("Breath")
	P.run(2)
	P.say("device", Input.device)
	local gui = e.player.PlayerGui.Touch
	local function at(name)
		local f = gui[name]
		return f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2, f
	end
	local function shown()
		local list = {}
		for _, n in { "use", "context", "shove", "crouch", "breath", "light" } do
			local x, y, f = at(n)
			table.insert(list, string.format("%s '%s' %d,%d r%d %s %.2f", n, f:FindFirstChildOfClass("TextLabel").Text, x, y, f.AbsoluteSize.X / 2, tostring(f.Visible), f.BackgroundTransparency))
		end
		return table.concat(list, " | ")
	end
	P.say(shown())
	P.shot("arrived")
	local L, R = P.finger(1), P.finger(2)
	-- walk forward, half push, looking right a little with the other thumb
	P.down(L, 150, 280)
	P.run(0.1)
	P.move(L, 150, 245)
	P.run(1)
	P.say("half push: speed", Body.speed, "move", Input.move)
	P.move(L, 150, 215)
	P.run(1)
	P.say("full push: speed", Body.speed, "run", Input.run)
	P.shot("walking")
	P.move(L, 150, 180)
	P.run(1.5)
	P.say("past the edge: speed", Body.speed, "run", Input.run)
	local yaw = Body.yaw
	P.down(R, 600, 180)
	for i = 1, 10 do P.move(R, 600 + i * 8, 180) P.run(1 / 30) end
	P.up(R)
	P.say("looked right by", math.deg(yaw - Body.yaw), "degrees for 80 px")
	P.up(L)
	P.run(0.8)
	P.say("let go: speed", Body.speed)
	-- nobody else about, for this
	P.server("Director").calm = true
	for _, w in P.server("Brain").all do P.server("Brain").remove(w) end
	-- the bar
	local bar
	for _, d in e.workspace.World.Items:GetChildren() do if d:GetAttribute("First") then bar = d end end
	local b = bar.CFrame.Position
	P.put(b.X + 1, b.Z + 2.6)
	P.face(b)
	P.run(0.5)
	P.say("context:", Touch.context, shown())
	P.shot("the crowbar")
	local x, y = at("context")
	P.down(R, x, y)
	P.run(0.1)
	P.up(R)
	P.run(1.2)
	P.say("holding", Hands.name, "use label", Touch.useLabel)
	P.shot("picked up")
	Body.pitch = 0
	-- swing: press, drag left, let go
	x, y = at("use")
	P.down(R, x, y)
	P.run(0.1)
	P.move(R, x - 40, y + 10)
	P.run(0.2)
	P.say("swinging", Hands.swing and Hands.swing.phase, "swipe", Input.swipe)
	P.up(R)
	P.run(0.12)
	P.say("then", Hands.swing and Hands.swing.phase)
	P.run(1)
	x, y = at("crouch")
	P.down(R, x, y) P.run(0.05) P.up(R)
	P.run(0.8)
	P.say("crouched", Body.crouched, Body.crouch)
	x, y = at("breath")
	P.down(R, x, y) P.run(0.05) P.up(R)
	P.run(0.5)
	P.say("breath held", Body.held)
	P.run(24)
	P.say("after 24 s: held", Body.held, "down", Input.down.breath)
	x, y = at("light")
	P.down(R, x, y) P.run(0.05) P.up(R)
	P.run(0.2)
	P.say("light", Hands.light)
	P.say(shown())
	P.shot("light")
	-- the settings
	P.press("≡")
	P.run(0.5)
	P.shot("settings")
	P.press("BACK")
	P.run(0.5)
end
