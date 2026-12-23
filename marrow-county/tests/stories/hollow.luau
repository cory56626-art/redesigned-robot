-- a wall that's been boxed in, knocked through, and what's behind it taken. DEVICE=keys, touch (with TOUCH=1) or pad; TOOL; HOUSE, WALL
local roblox = require("@lune/roblox")
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local env = require("@lune/process").env
	local device = env.DEVICE or "keys"
	local Body, Hands, Interact, Input = P.client("Body"), P.client("Hands"), P.client("Interact"), P.client("Input")
	local People, Hollows, Brain, Director, Home, World = P.server("People"), P.server("Hollows"), P.server("Brain"), P.server("Director"), P.server("Home"), P.server("World")
	local me = People.all[e.player]
	Director.calm = true
	local bad = 0
	local function want(ok, what) if not ok then bad += 1 P.say("WRONG:", what) end end
	e.cx = "server"
	for _, w in Brain.all do Brain.remove(w) end
	local hid = tonumber(env.HOUSE or "1")
	if Director.houses[hid] and Director.houses[hid].state == "knot" then Director.strike(hid, 500, World.houses[hid].Position) Director.houses[hid].state = "open" Director.seal(hid) end
	local K = roblox.Enum.KeyCode
	local function pad(event, key, x, y, z) e:fire("UserInputService", event, { UserInputType = roblox.Enum.UserInputType.Gamepad1, KeyCode = K[key], Position = V.new(x or 0, y or 0, z or 0), Delta = V.zero }, false) end
	local PAD = { context = "ButtonX", use = "ButtonR2" }
	local R = P.finger(2)
	local function tap(name, secs)
		if device == "pad" then
			pad("InputBegan", PAD[name], 0, 0, 1) P.run(secs or 0.08) pad("InputEnded", PAD[name]) P.run(0.05)
		elseif device == "touch" then
			local f = e.player.PlayerGui.Touch[name]
			want(f.Visible, name .. " isn't on the screen")
			P.down(R, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2) P.run(secs or 0.08) P.up(R) P.run(0.05)
		elseif name == "use" then
			P.click(1, secs)
		else
			P.tap("E", secs)
		end
	end
	if device == "pad" then pad("InputChanged", "Thumbstick2", 0.3, 0) P.run(0.1) pad("InputChanged", "Thumbstick2", 0, 0) P.run(0.2) end
	P.say("device", Input.device)
	want(Input.device == device, "the wrong device")
	local house, n = tonumber(env.HOUSE or "1"), tonumber(env.WALL or "3")
	local wall = Hollows.of[house][n]
	me.slots, me.hand = { { name = env.TOOL or "crowbar", wear = 1 } }, 1
	People.sendBag(me)
	local out = wall.at.LookVector
	local p = wall.at.Position + out * 4.4
	P.put(p.X, p.Z, wall.at.Position.Y)
	P.face(wall.at.Position + V.new(0, 4.6, 0))
	P.run(1)
	P.shots:take(Body.cf, Body.fov, "before", 60)
	tap("context", 1.4)
	want(true, "")
	if env.LOUD then
		e.cx = "client"
		Hands.struck.Event:Connect(function(on, power, at) local d = wall.at:PointToObjectSpace(at) P.say(string.format("   struck %s power %.2f at %.2f,%.2f,%.2f, hollow %s", on:GetFullName(), power, d.X, d.Y, d.Z, tostring(on:GetAttribute("Hollow")))) end)
		e.cx = "server"
	end
	local t0 = P.clock
	local k = 0
	while not wall.open and k < 14 do
		k += 1
		P.face(wall.at.Position + V.new(0, 4.6, 0))
		local r = p - me.pos
		if (r * V.new(1, 0, 1)).Magnitude > 0.8 then P.put(p.X, p.Z, wall.at.Position.Y) end
		local best, phases = 99, {}
		local function each()
			if Hands.swing then
				phases[Hands.swing.phase] = true
				if Hands.swing.phase == "strike" and Hands.head then best = math.min(best, -wall.at:PointToObjectSpace(Hands.head).Z - 1.3) end
			end
		end
		tap("use", 0.4) for _ = 1, 22 do P.run(1 / 30) each() end
		if env.LOUD then local s = "" for n_ in phases do s ..= n_ .. " " end P.say(string.format("   phases %s nearest the face %.2f, eye %.2f from it", s, best, -wall.at:PointToObjectSpace(Body.cf.Position).Z - 1.3)) end
		P.shots:take(Body.cf, Body.fov, "swing " .. k, 60)
		if env.LOUD then P.say("  after swing", k, "hits", wall.hits, "bits", #wall.bits, "effort", string.format("%.2f", Body.effort), "swing", Hands.swing and Hands.swing.phase, "me", string.format("%.1f", ((me.pos - wall.at.Position) * V.new(1, 0, 1)).Magnitude)) end
	end
	want(wall.open, "it won't come open")
	P.say(string.format("%d swings of a %s, %.1f s", k, me.slots[1].name, P.clock - t0))
	P.run(1.2)
	P.face(wall.at.Position + V.new(0, 3.4, 0)) P.run(0.2)
	P.shots:take(Body.cf, Body.fov, "through", 60)
	local list = {}
	Home.lying(function(x, item, count) if (x.CFrame.Position - wall.at.Position).Magnitude < 2.6 then table.insert(list, { x = x, item = item, count = count }) end end)
	for _, f in list do P.say("   in there:", f.item, f.count) end
	local got = 0
	for _, f in list do
		if f.x.Parent then
			local had = (me.counts[f.item] or 0) + #me.slots
			P.face(f.x.CFrame.Position) P.run(0.35)
			local c = Interact.choice
			P.say("   offered", c and c.verb, c and c.label)
			tap("context", 0.1) P.run(0.6)
			if not f.x.Parent or (me.counts[f.item] or 0) + #me.slots ~= had then got += 1 end
		end
	end
	want(got >= #list - 1, "took " .. got .. " of " .. #list)
	P.shots:take(Body.cf, Body.fov, "after", 60)
	P.say("the bag:", (function() local t = {} for a, b in me.counts do if b > 0 then table.insert(t, a .. " " .. b) end end for _, s in me.slots do table.insert(t, s.name) end table.sort(t) return table.concat(t, ", ") end)())
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " wrong")
end
