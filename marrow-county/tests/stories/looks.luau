-- pictures of a shove, a boot and a blow at the floor, from behind your own eyes
return function(P)
	local e, V = P.e, P.V
	local Body, Herd, Hands = P.client("Body"), P.client("Herd"), P.client("Hands")
	local People, Brain, Director = P.server("People"), P.server("Brain"), P.server("Director")
	local rs = e.game:GetService("ReplicatedStorage")
	local Net = e:require(rs.Shared.Net, "server")
	Director.calm = true
	local me = People.all[e.player]
	local function hold(name)
		me.slots = if name == "" then {} else { { name = name, wear = 1 } }
		me.hand = 1
		People.sendBag(me)
		P.run(0.9)
	end
	local function meet(look, gap)
		for _, w in Brain.all do Brain.remove(w) end
		me.hp, me.bleed = 100, 0
		Body.effort, Body.pain, Body.daze = 0, 0, 0
		P.put(-12, 36)
		P.face(V.new(-12, Body.cf.Position.Y - 0.6, 56))
		P.run(0.2)
		return Brain.spawn(if string.find(look, "fresh") then "fresh" else "resident", look, Body.feet + V.new(0, 0, gap), V.new(0, 0, -1), "wander")
	end
	local function film(note, every, count)
		for i = 1, count do
			P.run(every)
			P.shot(string.format("%s %.2f", note, i * every), 60)
		end
	end
	hold("")
	local w = meet("fresh_nurse", 3.8)
	P.run(0.1)
	e:key("V", true)
	film("bare hands", 0.05, 8)
	e:key("V", false)
	hold("crowbar")
	w = meet("resident_teacher", 3.8)
	P.run(0.1)
	e:key("V", true)
	film("crowbar", 0.08, 4)
	e:key("V", false)
	-- on the floor
	local function lay(look, gap)
		w = meet(look, gap)
		P.run(0.15)
		e.cx = "server"
		Brain.shoved(w, V.new(0, 0, 1), 0.7, 1, e.player)
		Net.Tell:FireAllClients("shoved", w.id, V.new(0, 0, 14), "down", nil)
		P.run(0.9)
		w.burst = 9
	end
	lay("fresh_nurse", 3)
	P.shot("down", 60)
	e:key("V", true)
	film("boot", 0.05, 10)
	e:key("V", false)
	hold("hammer")
	lay("fresh_denim", 3)
	e:button(1, true)
	P.run(0.3)
	P.shot("wound back", 60)
	e:button(1, false)
	film("hammer", 0.05, 7)
	hold("bat")
	lay("resident_teacher", 3)
	e:button(1, true)
	P.run(0.3)
	P.shot("wound back", 60)
	e:button(1, false)
	film("bat", 0.05, 7)
end
