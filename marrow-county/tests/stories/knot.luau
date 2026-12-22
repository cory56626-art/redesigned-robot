-- every blow at the knot, with each tool: does it land, and what does it do?
return function(P)
	local e, V = P.e, P.V
	local Body, Hands = P.client("Body"), P.client("Hands")
	local People, Brain, Director, World = P.server("People"), P.server("Brain"), P.server("Director"), P.server("World")
	Director.calm = true
	for _, w in Brain.all do Brain.remove(w) end
	local me = People.all[e.player]
	local k = World.knots[1].prop
	local got
	e.signal(e.unwrap(Hands.struck), "Event"):Connect(function(what, power, at) got = string.format("%s %.2f th %.2f", if what == "flesh" then "flesh" else what.Name, power, Hands.swing and Hands.swing.theta or 9) end)
	for _, tool in { "sledge", "crowbar", "bat", "hatchet", "machete", "hammer" } do
		me.slots = { { name = tool, wear = 1 } }
		me.hand = 1
		People.sendBag(me)
		Director.houses[1].state, Director.houses[1].knot = "knot", 9999
		P.put(-11.4, -7.6)
		P.face(k.Position + V.new(0, 1, 0))
		P.run(0.8)
		local list = {}
		for i = 1, 8 do
			P.face(k.Position + V.new(math.sin(i) * 0.8, 1, 0))
			local d = (k.Position - Body.feet) * V.new(1, 0, 1)
			if d.Magnitude > 5.6 then e:key("W", true) P.run(0.2) e:key("W", false) end
			local was = Director.houses[1].knot
			got = nil
			e:button(1, true) P.run(0.45) e:button(1, false)
			P.run(1.1)
			table.insert(list, string.format("%s -> %.0f (%.1f off)", got or "nothing", was - Director.houses[1].knot, ((k.Position - Body.feet) * V.new(1, 0, 1)).Magnitude))
		end
		P.say(tool, table.concat(list, " | "))
		if tool == "sledge" then P.shot("the knot", 60) end
	end
	P.put(-6.5, -4)
	P.face(k.Position + V.new(0, 0.5, 0))
	P.run(0.5)
	P.shot("from the door", 60)
	Director.houses[1].knot = 1
	e.cx = "server"
	Director.strike(1, 50, k.Position)
	P.run(1)
	P.face(k.Position + V.new(0, 1.5, 0))
	P.run(0.1)
	P.shot("fallen", 60)
	Director.houses[1].state = "open"
	P.put(-15.4, -10.6)
	P.face(V.new(-19.5, 16.8, -14.5))
	P.run(0.3)
	P.shot("the crack", 60)
	e.cx = "server"
	P.say("sealed", Director.seal(1), Director.houses[1].state)
	for _, c in e.workspace.World.Dress:GetChildren() do if c.Name == "Crack" then P.say("crack", c.Color, c.Size, c.Material) break end end
	P.run(0.5)
	P.shot("packed", 60)
end
