local process = require("@lune/process")
return function(P)
	local e = P.e
	local Body, Hands = P.client("Body"), P.client("Hands")
	local People = P.server("People")
	local me = People.all[e.player]
	P.server("Director").calm = true
	P.put(18, 330)
	P.run(4)
	Body.yaw, Body.pitch = 0, -0.05
	me.slots = { { name = process.env.TOOL or "crowbar", wear = 1 } }
	me.hand = 1
	People.sendBag(me)
	P.run(1.2)
	P.dt = 1 / 60
	e:button(1, true)
	P.run(0.18)
	P.shot("0", 60)
	P.run(0.12)
	P.shot("wound", 60)
	e:button(1, false)
	for i = 1, 14 do
		P.run(if i < 9 then 1 / 60 else 1 / 30)
		P.shot(string.format("%s %.2f", Hands.swing and Hands.swing.phase or "-", Hands.swing and Hands.swing.theta or 0), 60)
	end
end
