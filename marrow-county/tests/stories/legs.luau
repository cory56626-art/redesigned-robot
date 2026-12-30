-- your own arms and legs: do they do anything a body couldn't? Read off what's drawn, bone by bone. PART=spent (run until
-- there's nothing left, and keep pushing), edge (walk off something mid-stride), arms (they take turns), boots (none of them
-- jumps), shove (and the next step's with the other foot), trunk (sneaking past a tree, your head stays where it is), fist (a
-- bare hand gets to a punch and back without a jump), rungs (over the top of a ladder, you turn round by
-- degrees, and stop where you like, there's iron in both hands), torch (it comes up
-- from your belt, it isn't just there). TOUCH=1: with thumbs
local process = require("@lune/process")
return function(P)
	local e, V = P.e, P.V
	local Body = P.client("Body")
	local Brain = P.server("Brain")
	P.server("Director").calm = true
	local function clear() for _, w in table.clone(Brain.all) do Brain.remove(w) end end
	clear()
	P.run(2)
	local part = process.env.PART or "all"
	local function doing(p) return part == "all" or part == p end
	local right, wrong = 0, 0
	local function want(ok, what)
		if ok then right += 1 else wrong += 1 end
		P.say((if ok then "right: " else "WRONG: ") .. what)
	end
	local L = P.finger(1)
	local function go(on, run)
		if process.env.TOUCH then
			if on then P.down(L, 150, 280) P.run(1 / 30) P.move(L, 150, if run then 150 else 225) else P.up(L) end
		else
			e:key("W", on) e:key("LeftShift", on and run)
		end
	end
	local function start(x, z, yaw) P.put(x or 0, z or 344) Body.yaw, Body.pitch = yaw or 0, -0.4 P.run(0.6, clear) end
	-- where a bone of yours really is, whatever it was told
	local bodies = e.workspace.World.Bodies
	local function bone(mesh, name)
		local chain, b = {}, mesh:FindFirstChild(name, true)
		while b ~= mesh do table.insert(chain, 1, b) b = b.Parent end
		local cf = mesh.CFrame
		for _, x in chain do cf = cf * x.CFrame * ((e.extra[x] and e.extra[x].tf) or P.CF.new()) end
		return cf
	end
	local steps = {}
	Body.stepped.Event:Connect(function(s) table.insert(steps, { air = not Body.grounded, name = s.name }) end)

	if doing("spent") then
		start(20, 300)
		go(true, true)
		local flips, was, low, high, n, sum = 0, nil, 99, 0, 0, 0
		P.run(34, function(t)
			clear()
			if Body.feet.Z < 200 then P.put(20, 340) Body.yaw = 0 end
			if t > 20 then
				if was ~= nil and was ~= Body.sprinting then flips += 1 end
				was = Body.sprinting
				low, high, n, sum = math.min(low, Body.speed), math.max(high, Body.speed), n + 1, sum + Body.speed
			end
		end)
		go(false)
		want(flips <= 10, string.format("out of breath, you went from a jog to a run or back %d times in 14 s; %.1f to %.1f, %.1f on average", flips, low, high, sum / n))
		P.run(1)
	end

	if doing("edge") then
		-- off the quay, from every point of a stride
		local bad = 0
		for i = 1, 12 do
			P.put(20, 300, P.Land.height(20, 300) + 9)
			Body.phase, Body.speed = 0.05 + i * 0.075, 6.5
			table.clear(steps)
			P.run(1.2, clear)
			for _, s in steps do if s.air then bad += 1 end end
		end
		want(bad == 0, string.format("%d steps taken on thin air, in 12 falls", bad))
	end

	P.dt = 1 / 60
	if doing("arms") then
		local arms = bodies:FindFirstChild("arms")
		for _, run in { false, true } do
			start()
			go(true, run)
			P.run(1.2, clear)
			-- how often each is the one in front, and how far each swings
			local was, turns, first = nil, 0, Body.phase
			local lo, hi = { 9, 9 }, { -9, -9 }
			P.run(1.6, function()
				clear()
				local at = {}
				for k, n in { "HandL", "HandR" } do
					at[k] = -Body.cf:PointToObjectSpace(bone(arms, n).Position).Z
					lo[k], hi[k] = math.min(lo[k], at[k]), math.max(hi[k], at[k])
				end
				if math.abs(at[1] - at[2]) > 0.03 then
					local now = at[1] > at[2]
					if was ~= nil and was ~= now then turns += 1 end
					was = now
				end
			end)
			local took = Body.phase - first
			go(false)
			want(math.abs(turns - took) <= 1.2, string.format("%s: your arms changed over %d times in %.1f steps", if run then "running" else "walking", turns, took))
			local l, r = hi[1] - lo[1], hi[2] - lo[2]
			want(l > 0.08 and math.abs(l - r) < 0.1, string.format("%s: the left swings %.2f and the right %.2f", if run then "running" else "walking", l, r))
			P.run(1, clear)
		end
	end

	if doing("boots") then
		local you = bodies:FindFirstChild("you")
		local all, note = 0, ""
		local function watch(name, secs, each)
			local last, jumps, most = {}, 0, 0
			P.run(secs, function(t)
				clear()
				if each then each(t) end
				for k, n in { "FootL", "FootR" } do
					local at = bone(you, n).Position
					if last[k] then
						-- a boot on its way through goes three times as fast as you do, and a bit
						local d = (at - last[k]).Magnitude
						if d / P.dt > 3.4 * Body.speed + 34 then jumps += 1 end
						most = math.max(most, d)
					end
					last[k] = at
				end
			end)
			all += jumps
			note ..= string.format("\n        %-22s %d jumps, %.2f the furthest in a frame", name, jumps, most)
		end
		local function keys(on, ...) for _, k in { ... } do e:key(k, on) end end
		start() go(true, false) watch("walking", 3) go(false) watch("stopping", 1)
		start() go(true, true) watch("running", 5) go(false) watch("stopping from a run", 1.2)
		if not process.env.TOUCH then
			for i = 1, 6 do
				start() P.run(i * 0.05, clear) keys(true, "W") P.run(0.3 + i * 0.13, clear) keys(false, "W") P.run(0.05 + 0.04 * i, clear)
				keys(true, "W") watch("stop and start " .. i, 0.8) keys(false, "W")
			end
			start() keys(true, "S") watch("backwards", 3) keys(false, "S")
			start() keys(true, "D") watch("sideways", 3) keys(false, "D")
			start() keys(true, "W", "LeftShift") P.run(1.5, clear) watch("zigzag at a run", 3, function(t) Body.yaw = math.sin(t * 5) end) keys(false, "W", "LeftShift")
			start() P.tap("C") watch("going down", 1.2) keys(true, "W") watch("sneaking", 3) keys(false, "W") P.tap("C") watch("getting up", 1.2)
		end
		want(all == 0, string.format("your boots jumped %d times%s", all, note))
	end

	if doing("shove") then
		-- knocked about at every point of a stride, walking and running: a foot comes down for every step, and nothing jumps
		local you = bodies:FindFirstChild("you")
		local lost, twice, n, jumps, most = 0, 0, 0, 0, 0
		for i = 1, 24 do
			local run = i % 2 == 0
			start()
			go(true, run)
			local side, before, last, hit = nil, nil, {}, 0.9 + i * 0.025
			P.run(2, function(t)
				clear()
				local now = math.floor(Body.phase)
				if before and now > before then
					n += 1
					if #Body.steps == 0 then lost += 1 end
				end
				for _, s in Body.steps do
					if side == s.side then twice += 1 end
					side = s.side
				end
				for k, name in { "FootL", "FootR" } do
					local at = bone(you, name).Position
					local d = if last[k] then (at - last[k]).Magnitude else 0
					if d / P.dt > 3.4 * Body.speed + 34 then jumps += 1 end
					most = math.max(most, d)
					last[k] = at
				end
				-- (one goes missing when it's the shove that takes it past where it comes down)
				before = now
				if t >= hit and t - P.dt < hit then Body.stumble(V.new(if i % 4 < 2 then 1 else -1, 0, 0.3).Unit, 0.5) end
			end)
			go(false)
			P.run(0.4, clear)
		end
		want(lost == 0 and twice == 0, string.format("shoved about, %d of %d steps had no foot come down, and %d were with the same foot as the one before", lost, n, twice))
		want(jumps == 0, string.format("shoved about, your boots jumped %d times; %.2f the furthest in a frame", jumps, most))
	end

	if doing("trunk") then
		-- round and round in the wood, crouched and not: brushing past a tree isn't something over your head
		local pops, most, n = 0, 0, 0
		for i = 1, 14 do
			start(50, 284, 7 + (i - 1) * 0.15)
			if i % 2 == 1 then P.tap("C") P.run(1, clear) end
			go(true, false)
			local was, step
			P.run(4, function()
				clear()
				local h = Body.cf.Position.Y - Body.feet.Y
				if was then
					-- (up and down goes by itself: what it doesn't do is go one way in a frame, and back the next)
					local d = h - was
					if step then
						n += 1
						most = math.max(most, math.abs(d - step))
						if math.abs(d - step) > 0.1 then pops += 1 end
					end
					step = d
				end
				was = h
			end)
			go(false)
			if i % 2 == 1 then P.tap("C") end
			P.run(1, clear)
		end
		want(pops == 0, string.format("in among the trees, your view flicked up or down %d times in %d frames; %.3f the most", pops, n, most))
	end

	if doing("fist") then
		local me = P.server("People").all[e.player]
		me.slots, me.hand = {}, 0
		P.server("People").sendBag(me)
		P.run(1.2, clear)
		start()
		local arms = bodies:FindFirstChild("arms")
		local jumps, most, blows, last, going = 0, 0, 0, nil, false
		local Hands = P.client("Hands")
		P.run(4, function(t)
			clear()
			e:button(1, t % 0.9 < 0.1)
			if Hands.swing and not going then blows += 1 end
			going = Hands.swing ~= nil
			local at = Body.cf:PointToObjectSpace(bone(arms, "HandR").Position)
			local d = if last then (at - last).Magnitude else 0
			if d / P.dt > 26 then jumps += 1 end
			most = math.max(most, d)
			last = at
		end)
		e:button(1, false)
		want(blows >= 4 and jumps == 0, string.format("%d punches, and your fist jumped %d times; %.2f the furthest in a frame", blows, jumps, most))
	end

	if doing("rungs") then
		-- off the quay the way you do it: facing the water, and over the edge
		P.put(467, 298.6) Body.yaw, Body.pitch = math.pi, -0.9
		P.run(1, clear)
		local was, most, on = Body.yaw, 0, false
		P.run(3, function(t)
			clear()
			e:key("E", t > 0.2 and t < 0.3)
			on = on or Body.ladder ~= nil
			most = math.max(most, math.abs((Body.yaw - was + math.pi) % (2 * math.pi) - math.pi))
			was = Body.yaw
		end)
		local off = math.abs((Body.yaw + math.pi) % (2 * math.pi) - math.pi)
		want(on and most / P.dt < 6 and off < 0.2, string.format("onto a ladder from the top: %s, never more than %.0f degrees a frame, and %.0f degrees off facing it", if on then "you're on it" else "YOU AREN'T ON IT", math.deg(most), math.deg(off)))
		-- stop anywhere on it, and there's a rung or a rail in each hand, and one under each foot
		local loose, stops, worst = 0, 0, 0
		for i = 1, 16 do
			if not Body.ladder then break end
			e:key(if i <= 8 then "S" else "W", true) P.run(0.05 + i % 4 * 0.05, clear) e:key(if i <= 8 then "S" else "W", false)
			P.run(0.9, clear)
			local l = Body.ladder
			if l then
				for _, x in { { 0, 5.1 }, { 1, 5.1 }, { 0, 0 }, { 1, 0 } } do
					local at, clear_ = Body.rungAt(l, x[1], x[2])
					local rungs = (l.line.Y - 0.35 - at.Y) / 1.1
					-- (over the top there's no rungs, only the rails)
					local between = if rungs < 0 then 0 else math.abs(rungs - math.round(rungs))
					stops += 1
					worst = math.max(worst, clear_, between)
					if clear_ > 0.05 or between > 0.05 then loose += 1 end
				end
			end
		end
		want(stops >= 40 and loose == 0, string.format("stopped on it, %d of %d hands and feet had hold of nothing (%.2f the worst)", loose, stops, worst))
	end

	if doing("torch") then
		-- lit and put out, and from one hand's work to two and back: it comes up from your belt, and goes back down there
		local me, People, Hands = P.server("People").all[e.player], P.server("People"), P.client("Hands")
		start()
		me.slots, me.hand = { People.tool("rifle", 1, 2), { name = "hammer", wear = 1 } }, 2
		People.sendBag(me)
		P.run(1.5, clear)
		Hands.light = false
		P.run(0.5, clear)
		local arms = bodies:FindFirstChild("arms")
		local pops, most, note, seen = 0, 0, "", 0
		for _, act in { { "on", "F" }, { "off", "F" }, { "on again", "F" }, { "to the rifle", "One" }, { "to the hammer", "Two" } } do
			local last, wasOn
			P.run(0.9, function(t)
				clear()
				e:key(act[2], t > 0.1 and t < 0.18)
				local at = Body.cf:PointToObjectSpace(bone(arms, "HandL").Position)
				-- (how high up the screen: -1 is the bottom of it, and a hand's a bit bigger than that)
				local on = at.Z < -0.1 and at.Y / -at.Z / 0.7 > -1.3
				if on then seen += 1 end
				if last and (on or wasOn) then
					local d = (at - last).Magnitude
					most = math.max(most, d)
					if d / P.dt > 26 then pops += 1 note ..= string.format("; %s, %.2f", act[1], d) end
				end
				last, wasOn = at, on
			end)
			P.run(0.4, clear)
		end
		want(seen > 60 and pops == 0, string.format("your torch hand was suddenly somewhere else %d times where you could see it (%.2f the furthest in a frame%s)", pops, most, note))
	end
	P.say(string.format("legs: %d right, %d wrong", right, wrong))
end
