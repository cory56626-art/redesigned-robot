-- a tablet with a keyboard: a key held down while a finger does something else, and a wound with nothing to wrap it in
return function(P)
	local e, V = P.e, P.V
	local Body, Hands, Interact, Input, Breath = P.client("Body"), P.client("Hands"), P.client("Interact"), P.client("Input"), P.client("Breath")
	local People, Brain, Director = P.server("People"), P.server("Brain"), P.server("Director")
	Director.calm = true
	for _, w in Brain.all do Brain.remove(w) end
	local me = People.all[e.player]
	P.run(1)
	local gui = e.player.PlayerGui.Touch
	local function at(name)
		local f = gui[name]
		return f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2, f
	end
	local bad = 0
	local function want(what, ok, ...)
		if not ok then bad += 1 end
		P.say(if ok then "  ok   " else "  WRONG", what, ...)
	end
	local R, L = P.finger(1), P.finger(2)
	-- W held, a finger looks round, then presses the big button: the legs shouldn't notice
	P.tap("W")
	P.run(0.2)
	e:key("W", true)
	P.run(1.2)
	local v = Body.speed
	want("W walks", v > 5.5, v, Input.device)
	local yaw, slowest = Body.yaw, 99
	local vw = e.player.PlayerGui.Touch.AbsoluteSize
	P.down(R, vw.X * 0.62, vw.Y * 0.45)
	for i = 1, 24 do
		P.move(R, vw.X * 0.62 + i * 5, vw.Y * 0.45)
		P.run(1 / 30, function() slowest = math.min(slowest, Body.speed) end)
	end
	want("a finger looks round while W is held", math.abs(yaw - Body.yaw) > 0.3 and slowest > 5, math.deg(yaw - Body.yaw), slowest)
	P.up(R)
	P.run(0.4, function() slowest = math.min(slowest, Body.speed) end)
	want("still walking after the finger lifts", slowest > 5 and Body.speed > 5.5, Body.speed)
	People.give(me, "crowbar", 1, 1)
	P.run(1.2)
	local x, y, f = at("use")
	want("the big button's there for a finger", f.Visible, Input.device)
	P.down(R, x, y)
	P.run(0.35)
	want("big button swings while W is held", Hands.swing ~= nil, Hands.swing and Hands.swing.phase, Body.speed)
	P.up(R)
	P.run(0.3)
	want("and lets go", Hands.swing == nil or Hands.swing.phase ~= "wind", Hands.swing and Hands.swing.phase)
	e:key("LeftShift", true)
	P.run(1)
	want("Shift runs", Body.speed > 13, Body.speed)
	e:key("LeftShift", false)
	e:key("W", false)
	P.run(0.8)
	want("lets go of W and stops", Body.speed < 0.2, Body.speed)
	-- a thumb walks while a key does things
	P.down(L, 150, vw.Y * 0.72)
	P.run(0.1)
	P.move(L, 150, vw.Y * 0.72 - 70)
	P.run(1)
	v = Body.speed
	e:key("C", true) P.run(0.1) e:key("C", false)
	P.run(0.7)
	want("thumb walks, C crouches", v > 6 and Body.crouched, v, Body.speed)
	local cx, cy = at("crouch")
	P.down(R, cx, cy) P.run(0.06) P.up(R)
	P.run(0.6)
	want("the button on the glass stands you up again", not Body.crouched and Body.speed > 6, Body.speed)
	P.down(R, cx, cy) P.run(0.06) P.up(R)
	P.run(0.5)
	want("and crouches you", Body.crouched)
	e:key("C", true) P.run(0.1) e:key("C", false)
	P.run(0.5)
	P.up(L)
	P.run(0.8)
	want("thumb up, stands still", Body.speed < 0.2 and not Body.crouched, Body.speed)
	-- bleeding: two bandages, then nothing but a hand
	me.bleed = 1
	People.sendBody(me, true)
	P.run(0.4)
	P.say("rags", me.counts.rags, "bleed", me.bleed, "offered", Interact.choice and Interact.choice.verb)
	e:key("R", true)
	P.run(2.3)
	e:key("R", false)
	P.run(0.3)
	want("R wraps it", me.bleed < 0.35 and me.counts.rags == 1, me.bleed, me.counts.rags)
	me.counts.rags = 0
	me.bleed = 0.6
	People.sendBag(me)
	People.sendBody(me, true)
	P.run(0.5)
	want("no bandage: PRESS is offered", Interact.choice and Interact.choice.verb == "PRESS", Interact.choice and Interact.choice.verb)
	e:key("R", true)
	P.run(1.3)
	P.shot("pressing")
	P.run(1.7)
	e:key("R", false)
	P.run(0.3)
	want("R presses it", me.bleed < 0.42, me.bleed)
	-- and with a finger on the small button
	P.down(L, 150, vw.Y * 0.72) P.run(0.05) P.up(L)
	P.run(0.4)
	x, y, f = at("context")
	want("the small button says so", f.Visible, f:FindFirstChildOfClass("TextLabel").Text)
	local was = me.bleed
	P.down(R, x, y)
	P.run(3)
	P.up(R)
	P.run(0.3)
	want("a finger presses it", me.bleed < was - 0.15, was, me.bleed)
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
