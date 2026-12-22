-- doors, listening, searching, boarding a window with real hammer blows, bracing the front door
return function(P)
	local e = P.e
	local V = P.V
	local Body, Hands, Interact, Doors, Herd, Hud, Breath = P.client("Body"), P.client("Hands"), P.client("Interact"), P.client("Doors"), P.client("Herd"), P.client("Hud"), P.client("Breath")
	local People, Openings, Brain, Director, Noise = P.server("People"), P.server("Openings"), P.server("Brain"), P.server("Director"), P.server("Noise")
	local me = People.all[e.player]
	Director.calm = true
	for id, w in Brain.all do Brain.remove(w) end
	local function c() local x = Interact.active or Interact.choice return x and (x.verb .. " " .. x.label) or "nothing" end
	local function go(x, z, secs)
		-- walk toward a spot
		e:key("W", true)
		P.run(secs or 6, function()
			local d = V.new(x, 0, z) - V.new(Body.feet.X, 0, Body.feet.Z)
			if d.Magnitude > 0.7 then Body.yaw = math.atan2(-d.X, -d.Z) else e:key("W", false) end
		end)
		e:key("W", false)
		P.run(0.2)
	end
	local front = Doors.by[101]
	P.say("front door at", front.at.Position, "feet", Body.feet)
	P.put(1.5, 24)
	P.run(3.5)
	go(1.5, 19.5, 2)
	P.say("on the porch, feet", Body.feet, "surface", Body.surface.name)
	P.face(front.at.Position + V.new(0, 4.5, 0))
	P.run(0.4)
	P.say("sees:", c())
	P.shot("front door", 130)
	e:key("E", true)
	P.run(0.12)
	P.shot("hand on it", 130)
	e:key("E", false)
	P.run(0.25)
	P.shot("opening", 130)
	P.run(1.2)
	P.say("door open", Doors.open(front), "server", Openings.by[101].open)
	P.shot("open", 130)
	go(1.5, 9, 2)
	P.say("inside", Body.feet, Body.surface.name, "leak", P.client("Ambience").leak)
	P.face(front.at.Position + V.new(0, 4.5, 0))
	P.run(0.4)
	P.say("sees:", c())
	P.shot("looking back", 130)
	go(1.5, 12, 1.5)
	P.face(front.at.Position + V.new(0, 4.5, 0))
	P.run(0.3)
	P.say("sees:", c())
	P.tap("E")
	P.run(1.4)
	P.say("shut", Doors.open(front), Openings.by[101].open)
	-- lean on it
	e:key("E", true)
	P.run(1.2)
	P.shot("bracing", 130)
	P.say("bracing", Interact.bracing ~= nil, "server", next(Openings.by[101].brace) ~= nil, "effort", Body.effort)
	-- something hits it
	for i = 1, 3 do
		Openings.bash(Openings.by[101], 14, V.new(1.5, 14, 24))
		P.run(0.1)
		if i == 2 then P.shot("hit", 130) end
		P.run(0.6)
	end
	P.say("after three", Openings.by[101].health, "open", Openings.by[101].open)
	e:key("E", false)
	P.run(0.4)
	P.say("still holding it with your hand off the key", Interact.bracing ~= nil)
	e:key("S", true)
	P.run(0.5)
	e:key("S", false)
	P.run(0.2)
	P.say("stepped back: let go", Interact.bracing == nil and next(Openings.by[101].brace) == nil)
	-- a window
	me.slots = { { name = "hammer", wear = 1 } }
	me.hand = 1
	me.counts.plank, me.counts.nails = 4, 12
	People.sendBag(me)
	P.run(1)
	local win
	for _, w in Doors.list do if w.kind == "window" and w.slots > 0 and w.id == 103 then win = w end end
	P.say("window", win.id, win.at.Position, "width", win.width, "sill", win.sill, "slots", win.slots)
	local inside = win.at.Position
	local n = win.at.ZVector
	-- stand inside of it
	local spot = inside + n * 3.4
	if P.client("Body") and math.abs(spot.X) + math.abs(spot.Z) > math.abs((inside - n * 3.4).X) + math.abs((inside - n * 3.4).Z) then spot = inside - n * 3.4 end
	P.put(spot.X, spot.Z)
	P.face(win.at * V.new(0, 5, 0))
	P.run(0.5)
	P.say("sees:", c(), "use:", Interact.use)
	P.shot("window", 130)
	P.click(1)
	P.run(0.5)
	P.say("boarding", Interact.boarding ~= nil, "use", Interact.use, "planks", me.counts.plank)
	P.shot("holding", 130)
	for i = 1, 5 do
		e:button(1, true)
		P.run(0.07)
		e:button(1, false)
		if i == 2 then for k = 1, 6 do P.run(1 / 30) P.shot("blow " .. k, 130) end else P.run(0.45) end
		local b = Interact.boarding
		if not b then break end
		if b.which == 2 then
			-- move to the other end
			local bd for _, x in win.boards do bd = x end
			local at = Doors.nailAt(bd, 2)
			P.face(at)
			P.run(0.2)
		end
		P.say("blow", i, "which", b.which, "blows", b.blows, "near", b.near, "server nails", Openings.by[103].boards[b.slot] and Openings.by[103].boards[b.slot].nails)
	end
	P.run(0.5)
	P.shot("boarded", 130)
	P.say("boarding over", Interact.boarding == nil, "nails left", me.counts.nails, "boards", Doors.count(win), "loss", win.model:GetAttribute("Loss"))
	-- listening at the wall
	P.put(spot.X + win.at.XVector.X * 5, spot.Z + win.at.XVector.Z * 5)
	P.face((win.at * V.new(0, 5, 0)) + win.at.XVector * 5)
	P.run(0.5)
	P.say("sees:", c())
	e:key("E", true)
	P.run(1.5)
	P.shot("listening", 130)
	P.say("leaning", Body.leaning)
	e:key("E", false)
	P.run(0.5)
	-- a few places to look
	local Nav = e:require(e.game:GetService("ReplicatedStorage").Shared.Nav, "server")
	local done = 0
	for _, d in e.workspace.World.Dress:GetChildren() do
		if d:GetAttribute("Use") == "search" and not d:GetAttribute("Searched") and done < 4 and d.Name ~= "car" and d.Name ~= "mailbox" and d.CFrame.Position.Y > 13 then
			local at = d.CFrame.Position
			local spot = nil
			for k = 0, 15 do
				local a, r = k / 16 * 6.283, 2.2 + math.max(d.Size.X, d.Size.Z) / 2
				local q = V.new(at.X + math.cos(a) * r, 13.7, at.Z + math.sin(a) * r)
				if Nav.cell(q) > 0 then
					e.cx = "client"
					local up = Body.cast(q + V.new(0, 5, 0), V.new(0, -4.6, 0))
					local clear = Body.cast(q + V.new(0, 5, 0), (at - q - V.new(0, 5, 0)) * 0.8)
					if not up and not (clear and clear.Instance ~= d) then spot = q break end
				end
			end
			if spot then
				done += 1
				P.put(spot.X, spot.Z)
				P.face(at)
				P.run(0.4)
				P.say(d.Name, "sees:", c(), "from", Body.feet)
				e:key("E", true)
				P.run(0.7)
				P.shot("searching " .. d.Name, 130)
				P.run(0.9)
				e:key("E", false)
				P.run(0.3)
				P.say("searched", d:GetAttribute("Searched"))
			end
		end
	end
	local bag = {}
	for k, n in me.counts do if n > 0 then table.insert(bag, k .. " " .. n) end end
	P.say("bag", table.concat(bag, ", "))
end
