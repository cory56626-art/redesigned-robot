-- two of you: a stand-in friend whose device does whatever yours does, stood where you can see them
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local Body, Hands, Others, Input = P.client("Body"), P.client("Hands"), P.client("Others"), P.client("Input")
	local People, Brain = P.server("People"), P.server("Brain")
	local rs = e.game:GetService("ReplicatedStorage")
	local Net = e:require(rs.Shared.Net, "server")
	P.run(1.5)
	-- they arrive
	local mate = e:join2("Friend")
	local sent, sounds = 0, {}
	local offset, turn, mirror = V.new(-1.6, 0, -6), 2.6, true
	e.toMate = function(name, ...)
		if name == "Crew" then
			local seat, what, at, level = ...
			if typeof(what) == "buffer" then
				sent += 1
				if mirror then e:say2(Net.Crew, what) end
			else
				table.insert(sounds, what)
			end
		end
	end
	e:say2(Net.Report, "ready")
	P.run(0.6)
	local other = People.all[mate]
	P.say("they're in:", other ~= nil, "seat", other and other.seat, "look", other and other.look, "mine", People.all[e.player].seat, People.all[e.player].look)
	-- keeps them beside you, turned so you can see what they're doing
	local function follow()
		local r = e.player.Character.HumanoidRootPart
		local h = r.CFrame
		if other and other.root.Parent and mirror then
			local flat = CF.new(h.Position) * CF.Angles(0, Body.yaw, 0)
			local at = (flat * CF.new(offset)).Position
			local g = P.Land.height(at.X, at.Z)
			at = V.new(at.X, g + 2.95 - 1.4 * Body.crouch, at.Z)
			other.root.CFrame = CF.new(at) * CF.Angles(0, Body.yaw + turn, 0)
		end
	end
	local function run(s) P.run(s, follow) end
	local function shot(note) P.shot(note) end
	run(1)
	local m = Others.all[mate]
	P.say("seen:", m ~= nil, m and m.look, "messages", sent, "name showing", m and m.shown)
	shot("standing")
	Body.pitch = -1.15
	run(0.5)
	shot("looking down")
	Body.pitch = 0
	-- something in the hand
	local p = People.all[e.player]
	People.give(p, "crowbar", 1, 1)
	People.give(other, "crowbar", 1, 1)
	run(1.2)
	shot("a crowbar each")
	P.say("held", m.held, "tool", m.tool ~= nil)
	e:key("W", true)
	run(1.3)
	shot("walking")
	Body.pitch = -1.1
	run(0.35)
	shot("own feet, walking")
	Body.pitch = 0
	P.say("speed", Body.speed, "theirs", m.vel.Magnitude, "steps heard so far", #m.w.steps)
	e:key("LeftShift", true)
	run(1.4)
	shot("running")
	Body.pitch = -1.0
	run(0.2)
	shot("own feet, running")
	Body.pitch = 0
	P.say("speed", Body.speed, "theirs", m.vel.Magnitude, "effort", Body.effort, m.effort)
	e:key("LeftShift", false)
	e:key("W", false)
	run(0.8)
	e:key("C", true) run(0.1) e:key("C", false)
	run(1)
	shot("crouched")
	Body.pitch = -1.0
	run(0.4)
	shot("own knees")
	Body.pitch = 0
	P.say("crouch", Body.crouch, m.crouch)
	e:key("C", true) run(0.1) e:key("C", false)
	run(0.9)
	-- a swing, close together so each part can be seen
	e:button(1, true)
	run(0.45)
	shot("wound back")
	e:button(1, false)
	for i = 1, 6 do
		run(1 / 30)
		shot("strike " .. i)
	end
	run(0.8)
	e:key("F", true) run(0.1) e:key("F", false)
	run(0.8)
	shot("torch")
	P.say("light", Hands.light, m.said and m.said.light, "lamp", m.beam.Brightness)
	People.give(p, "sledge", 1, 1)
	People.give(other, "sledge", 1, 1)
	e:key("Two", true) run(0.1) e:key("Two", false)
	e:say2(Net.Act, "equip", 2)
	run(1.2)
	shot("sledge")
	P.say("sounds passed on", table.concat(sounds, " "))
	-- something gets them
	mirror = false
	run(0.4)
	e.cx = "server"
	People.hurt(other, 20, other.pos + V.new(5, 0, 0), "claw")
	run(0.2)
	shot("clawed")
	run(0.6)
	other.bornAt = -100
	e.cx = "server"
	People.hurt(other, 200, other.pos + V.new(5, 0, 0), "claw")
	P.run(0.4)
	shot("falling")
	P.run(1.6)
	shot("down")
	P.say("fell", m.fell, "alive", other.alive)
	P.run(4.3)
	local list = {}
	for id, w in Brain.all do if w.look == "survivor_" .. other.look then table.insert(list, id .. " " .. w.state) end end
	P.say("what gets up:", table.concat(list, ","), "taken", m.taken)
	shot("about to rise")
	P.run(1.7)
	shot("rising")
	P.run(1.2)
	shot("up")
	P.run(1)
	P.say("they come back as", Others.all[mate] ~= nil, Others.all[mate] and Others.all[mate].look, "fell", Others.all[mate] and Others.all[mate].fell)
	e:leave2()
	P.run(1)
	P.say("after they leave", next(Others.all) == nil)
end
