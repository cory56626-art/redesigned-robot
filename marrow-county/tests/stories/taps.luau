-- one press, one swing: pressed once, twice, over and over, held, and let go again; with every sort of tool and with none
return function(P)
	local e, V = P.e, P.V
	local env = require("@lune/process").env
	local Body, Hands, Interact = P.client("Body"), P.client("Hands"), P.client("Interact")
	local People, Director, Brain = P.server("People"), P.server("Director"), P.server("Brain")
	local me = People.all[e.player]
	Director.calm = true
	for _, w in Brain.all do Brain.remove(w) end
	local bad = 0
	local function want(ok, what) if not ok then bad += 1 P.say("WRONG:", what) end end
	P.put(18, 330) P.run(2)
	Body.yaw, Body.pitch = 0, 0
	for _, tool in string.split(env.TOOLS or "none hammer bat sledge spade boathook", " ") do
		me.slots, me.hand = if tool == "none" then {} else { { name = tool, wear = 1 } }, 1
		People.sendBag(me)
		P.run(1.4)
		local n, last, peak = 0, nil, nil
		local function watch(secs)
			for _ = 1, math.floor(secs * 60 + 0.5) do
				P.run(1 / 60)
				local s = Hands.swing
				if s and s ~= last then n += 1 end
				last = s
			end
		end
		local function press(long, gap) e:button(1, true) watch(long) e:button(1, false) watch(gap) end
		local function fresh() n = 0 Body.effort = 0 watch(1.6) local got = n n = 0 return got end
		want(fresh() == 0, tool .. ": swinging before it's been asked to")
		press(0.06, 2) want(n == 1, string.format("%s: one tap made %d swings", tool, n)) fresh()
		press(0.06, 0.2) press(0.06, 2.4) local two = n want(two == 2 or tool == "sledge" and two == 1, string.format("%s: two quick taps made %d", tool, two)) fresh()
		press(0.6, 2) want(n == 1, string.format("%s: held and let go made %d", tool, n)) fresh()
		for _ = 1, 10 do press(0.06, 0.24) end local during = n watch(2.5) local all = n
		want(all - during <= 1, string.format("%s: %d more after the last of ten taps", tool, all - during))
		fresh()
		e:button(1, true) watch(2.5) local held = n e:button(1, false) watch(2) want(held == 1 and n == 1, string.format("%s: holding it down made %d, and letting go %d", tool, held, n)) 
		want(fresh() == 0, tool .. ": swinging by itself afterwards")
		P.say(string.format("%-9s two taps %d; ten taps in 3 s made %d, %d of them after the last", tool, two, all, all - during))
	end
	P.say("wrong:", bad)
end
