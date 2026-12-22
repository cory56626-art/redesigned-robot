-- every tool, held, and one full swing of a few of them, frame by frame
return function(P)
	local e = P.e
	local Body, Hands, Interact = P.client("Body"), P.client("Hands"), P.client("Interact")
	local People = P.server("People")
	local me = People.all[e.player]
	P.server("Director").calm = true
	P.put(18, 330)
	P.run(4)
	Body.yaw, Body.pitch = 0, -0.05
	P.run(0.4)
	P.shot("empty", 60)
	local function hold(name)
		me.slots = { { name = name, wear = 1 } }
		me.hand = 1
		People.sendBag(me)
		P.run(1.2)
	end
	for _, n in string.split(P.what or "crowbar,hammer,hatchet,machete,wrench,bat,axe,spade,sledge", ",") do
		hold(n)
		P.shot(n, 60)
	end
end
