-- shoving with whatever's in your hands: a tool or a big gun does, and there's not enough of a small one to. And aiming with a
-- thumb, where the revolver has to do as much as the rifle does. PART=shove|aim
return function(P)
	local e, V = P.e, P.V
	local env = require("@lune/process").env
	local rs = e.game:GetService("ReplicatedStorage")
	local Guns = e:require(rs.Shared.Guns, "client")
	local Body, Hands, Gun, Herd, Input = P.client("Body"), P.client("Hands"), P.client("Gun"), P.client("Herd"), P.client("Input")
	local People, Director, Brain = P.server("People"), P.server("Director"), P.server("Brain")
	local me = People.all[e.player]
	Director.calm = true
	local bad = 0
	local function want(ok, ...) if not ok then bad += 1 P.say("WRONG:", ...) end end
	local touch = env.TOUCH ~= nil
	local thumb = P.finger(7)
	local function press(name, key, secs)
		if touch then
			local f = e.wrap(e.player.PlayerGui.Touch[name])
			P.down(thumb, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2)
			P.run(secs) P.up(thumb)
		else
			P.tap(key, secs)
		end
	end
	local function hold(name)
		local t = People.tool(name, 1, if Guns.all[name] then 3 else nil)
		t.rev = 0
		me.slots, me.hand = { t }, 1
		People.sendBag(me)
		P.run(1)
	end
	local function meet(gap, state)
		for _, w in Brain.all do Brain.remove(w) end
		me.hp, me.bleed, Body.effort, Body.pain = 100, 0, 0, 0
		P.put(4, 300)
		P.face(V.new(4, Body.cf.Position.Y, 280))
		local w = Brain.spawn("resident", "resident_logger", Body.feet + V.new(0, 0, -gap), V.new(0, 0, 1), state or "wander")
		w.prey, w.sure, w.seen = e.player, 1, 0
		return w
	end
	if env.PART == "look" then
		-- what it looks like, frame by frame
		for _, name in { "rifle", "gun38" } do
			hold(name)
			meet(3.9)
			P.run(0.25)
			press("shove", "V", 0.05)
			for k = 1, 5 do P.shot(name .. " " .. k) P.run(0.07) end
		end
		return
	end
	if env.PART == "aim" then
		-- the sights up, a bit off to one side of them, and nobody touching the glass: how near it comes, and whether it lands
		local Settings = P.client("Settings")
		local function run(name, dist, off, high, walk, help)
			hold(name)
			Settings.aimAssist = help
			for _, w in Brain.all do Brain.remove(w) end
			P.put(4, 300)
			P.run(0.2)
			-- wherever there's room
			local out
			for a = 0, 47 do
				local ok = true
				for b = -4, if walk then 12 else 4 do
					local y = (a + b / 3) * math.pi / 24
					local d = V.new(-math.sin(y), -0.03, -math.cos(y))
					ok = ok and Body.cast(Body.cf.Position, d * (dist + 6)) == nil
				end
				if ok then out = a * math.pi / 24 break end
			end
			want(out ~= nil, "no room")
			Body.yaw = out
			local to, side = Body.heading(out), Body.heading(out + math.pi / 2)
			local at = Body.feet + to * dist
			local w = Brain.spawn("resident", "resident_logger", V.new(at.X, P.server("Footing").height(at), at.Z), -to, "still")
			Brain.become(w, "still", "loom")
			P.run(0.2)
			Body.yaw -= off
			Body.pitch = math.atan2((w.pos.Y + high) - Body.cf.Position.Y, dist)
			local hp0 = w.hp
			local me2 = P.finger(8)
			local f = e.wrap(e.player.PlayerGui.Touch.use)
			P.down(me2, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2)
			local first
			for k = 1, 30 do
				P.run(1 / 30)
				if walk then w.pos += side * (walk / 30) end
				if k == 5 then first = Gun.aimed end
			end
			local eye = Body.cf
			local o = Herd.all[w.id]
			local d = eye:PointToObjectSpace((o and o.pos or w.pos) + V.new(0, high, 0)) -- (where you see it)
			local left = math.deg(math.atan2(math.abs(d.X), -d.Z))
			P.up(me2) P.run(0.25)
			local hit = w.hp < hp0
			P.run(0.6)
			Settings.aimAssist = true
			return left, hit, Body.pitch
		end
		for _, name in { "gun38", "rifle" } do
			for _, x in { { 20, 5, 3.5 }, { 20, 9, 3.5 }, { 40, 4, 3.5 }, { 20, 4, 3.5, 5.6 }, { 30, 3, 3.5, 5.6 } } do
				local a, h = run(name, x[1], math.rad(x[2]), x[3], x[4], true)
				local b, g = run(name, x[1], math.rad(x[2]), x[3], x[4], false)
				P.say(string.format("%-6s at %d, %d degrees off%s: %.1f off after a second, %s | without help %.1f, %s", name, x[1], x[2], x[4] and ", walking across" or "", a, h and "hit" or "missed", b, g and "hit" or "missed"))
				want(h, name, "misses", x[1], x[2])
				want(a < b * 0.5, "the sights don't come round")
				want(not g, "and it's no good without")
			end
			-- its legs, if that's what you want
			local w = nil
			local a, h = run(name, 14, math.rad(1), 1.2, nil, true)
			local low = me and Body.pitch
			P.say(string.format("%s at its shins: %s, looking %.0f degrees down", name, h and "hit" or "missed", -math.deg(low)))
		end
		P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
		return
	end
	for _, name in { "hatchet", "rifle", "gun38" } do
		hold(name)
		for _, secs in { 0.05, 0.12, 0.22 } do
			local far, down, n = 0, 0, 5
			for i = 1, n do
				local w = meet(3.9)
				P.run(0.25)
				local from = w.pos
				local swung = 0
				press("shove", "V", secs)
				local most = 0
				for k = 1, 30 do
					P.run(1 / 30)
					swung = math.max(swung, Hands.shoving)
					most = math.max(most, ((w.pos - from) * V.new(1, 0, 1)):Dot(V.new(0, 0, -1)))
					if w.state == "down" then down += 1 break end
					if i == 1 and k == 2 and secs == 0.05 and env.SHOTS then P.shot(name .. " shoves") end
				end
				far += most
			end
			P.say(string.format("%-8s press %.2f: back %.1f, over %d of %d", name, secs, far / n, down, n))
			if name == "gun38" then
				want(far / n < 0.8 and down == 0, name, "shoves, and it oughtn't", secs)
			else
				want(far / n > 1.5 or down >= 2, name, "doesn't shove", secs) -- (one that goes over does not go far)
			end
		end
	end
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
