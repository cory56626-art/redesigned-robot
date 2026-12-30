-- Everybody else's feet, sixty times a second. A foot's picked up from where you can see it, gets where it's going by the end
-- of the step, and isn't suddenly somewhere else in between; and what a friend's got hold of doesn't tremble in their hand
--   PART=mate   a friend who does everything you do, a few steps off
--   PART=them   every kind of body there is, about and round and stopping, on the flat and over rolling ground
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local process = require("@lune/process")
	local part = process.env.PART or "mate"
	P.dt = 1 / 60
	local function check(ok, what) P.say((if ok then "right: " else "WRONG: ") .. what) end

	-- one of them that goes a long way in one frame, and hardly anywhere in the frames either side
	local function watcher(big)
		local w = { n = 0, far = 0, q = {} }
		function w.see(key, p, from)
			local r = w.q[key] or {}
			w.q[key] = r
			local rel = p - from
			if r.p then
				local d = math.min((p - r.p).Magnitude, (rel - r.rel).Magnitude)
				if r.hold and d < r.hold * 0.45 and (r.before or 0) < r.hold * 0.45 then
					w.n += 1
					w.far = math.max(w.far, r.hold)
				end
				r.hold = nil
				if d > big then r.hold, r.before = d, r.d end
				r.d = d
			end
			r.p, r.rel = p, rel
		end
		return w
	end

	if part == "mate" then
		local Body, Others = P.client("Body"), P.client("Others")
		local People, Brain = P.server("People"), P.server("Brain")
		local Net = e:require(e.game:GetService("ReplicatedStorage").Shared.Net, "server")
		P.server("Director").calm = true
		local function clear() for _, w in table.clone(Brain.all) do Brain.remove(w) end end
		P.run(1.5, clear)
		local mate = e:join2("Friend")
		e.toMate = function(name, _, what) if name == "Crew" and typeof(what) == "buffer" then e:say2(Net.Crew, what) end end
		e:say2(Net.Report, "ready")
		P.run(0.6, clear)
		local me, other = People.all[e.player], People.all[mate]
		P.put(20, 344)
		Body.yaw, Body.pitch = 0, 0
		local round, feet, hands = 0, watcher(0.35), watcher(0.5)
		local shook, still, last = 0, 0, nil
		local wide, splits, steps = 0, 0, 0
		local function each()
			clear()
			me.hp = 100
			local h = Body.feet
			local at = (CF.new(h) * CF.Angles(0, Body.yaw - round, 0) * CF.new(-4, 0, -5)).Position
			other.root.CFrame = CF.new(V.new(at.X, P.Land.height(at.X, at.Z) + 2.95 - 1.4 * Body.crouch, at.Z)) * CF.Angles(0, Body.yaw, 0)
			local m = Others.all[mate]
			if not m then return end
			local ix, wd = m.w.rig.index, m.w.rig.world
			for _, b in { "FootL", "FootR" } do feet.see(b, wd[ix[b]].Position, m.pos) end
			for _, b in { "HandL", "HandR" } do hands.see(b, wd[ix[b]].Position, m.pos) end
			-- how far out from under them a leg's gone: 90 is flat out
			local out = 0
			for _, k in { "L", "R" } do
				local leg = wd[ix["Foot" .. k]].Position - wd[ix["Thigh" .. k]].Position
				out = math.max(out, math.deg(math.atan2((leg * V.new(1, 0, 1)).Magnitude, -leg.Y)))
			end
			wide = math.max(wide, out)
			steps += 1
			if out > 58 then splits += 1 end
			-- back the way it came, every single frame
			local p = wd[ix.HandR].Position - m.pos
			if last then
				local d = p - last.p
				still += 1
				if last.d and d.Magnitude > 0.002 and last.d.Magnitude > 0.002 and d.Unit:Dot(last.d.Unit) < -0.5 then shook += 1 end
				last = { p = p, d = d }
			else
				last = { p = p }
			end
		end
		local function go(secs) P.run(secs, each) end
		local function say(what)
			check(feet.n == 0, string.format("%s: a friend's foot was suddenly somewhere else %d times (%.2f the furthest)", what, feet.n, feet.far))
			check(hands.n == 0, string.format("%s: a friend's hand was suddenly somewhere else %d times (%.2f the furthest)", what, hands.n, hands.far))
			feet.n, feet.far, hands.n, hands.far = 0, 0, 0, 0
		end
		go(1.5)
		feet.n, hands.n = 0, 0
		e:key("W", true) go(3) e:key("W", false) go(1)
		say("walking and stopping")
		e:key("S", true) go(2) e:key("S", false) go(0.8)
		wide, splits, steps = 0, 0, 0
		e:key("A", true) go(3) e:key("A", false) go(0.4) e:key("D", true) go(3) e:key("D", false) go(0.8)
		check(splits == 0, string.format("going sideways: a friend was doing the splits in %d frames of %d (a leg %.0f degrees out at the most)", splits, steps, wide))
		say("backwards and sideways")
		e:key("W", true) e:key("LeftShift", true) go(3) e:key("LeftShift", false) go(0.8) e:key("W", false) go(1)
		say("running and stopping")
		P.run(1.2, function() Body.yaw += 0.06 round += 0.06 each() end)
		P.run(0.8, function() Body.yaw -= 0.15 round -= 0.15 each() end)
		go(1)
		say("turning round on the spot")
		for _, tool in { "hammer", "bat" } do
			for _, p in { me, other } do p.slots, p.hand = { { name = tool, wear = 1 } }, 1 People.sendBag(p) end
			e:say2(Net.Act, "equip", 1)
			go(1.6)
			shook, still = 0, 0
			go(1.5)
			check(shook < still * 0.1, string.format("stood there with a %s: it went back the way it came in %d frames of %d", tool, shook, still))
			e:button(1, true) go(0.9) e:button(1, false) go(1)
			say("swinging a " .. tool)
		end
		return
	end

	local storage = e.game:GetService("ReplicatedStorage")
	local Walker = e:require(storage.Shared.Walker, "client")
	local Rig = e:require(storage.Shared.Rig, "client")
	local people = storage.Kit.People
	for _, land in { "the flat", "rolling ground" } do
		local function height(x, z) return if land == "the flat" then 0 else 3 * math.sin(x / 9) + 2.4 * math.cos(z / 7) end
		local function ground(p) return V.new(p.X, height(p.X, p.Z), p.Z), V.yAxis end
		for _, k in { { "fresh", "fresh_denim", 13 }, { "resident", "resident_farmer", 5 }, { "crusted", "crusted_miller", 6 }, { "doorman", "doorman", 7 }, { "person", "survivor_a", 14 } } do
			local kind, look, fast = k[1], k[2], k[3]
			local n, far = 0, 0
			for seed = 1, 3 do
				local rig = Rig.read(people[look]:Clone())
				local pos, yaw = V.new(20, height(20, 344), 344), 0
				local w = Walker.new(rig, kind, seed * 977, pos, V.new(0, 0, -1), ground)
				local x = seed * 7919
				local function dice() x = (x * 16807) % 2147483647 return x / 2147483647 end
				local vel, want, toward, mood, since = V.zero, 0, 0, "idle", 0
				local feet = watcher(0.35)
				for f = 1, 60 * 30 do
					if f % 90 == 1 then
						-- stop, or walk, or run at something, some other way than it was going
						local a = math.floor(dice() * 4)
						want = if a == 0 then 0 elseif a == 1 then fast * 0.4 else fast
						toward += (dice() - 0.5) * 6
						local m = if kind == "person" then "person" elseif a == 0 then "idle" elseif a == 1 then "wander" else "hunt"
						if m ~= mood then mood, since = m, 0 end
					end
					since += 1 / 60
					yaw += math.clamp(toward - yaw, -5 / 60, 5 / 60)
					local face = V.new(-math.sin(yaw), 0, -math.cos(yaw))
					vel = vel:Lerp(face * want, 1 / 8)
					if vel.Magnitude < 0.05 then vel = V.zero end
					pos += vel / 60
					pos = V.new(pos.X, height(pos.X, pos.Z), pos.Z)
					Walker.step(w, 1 / 60, { pos = pos, vel = vel, face = face, mood = mood, since = since, jaw = 0 }, true)
					for _, b in { "FootL", "FootR" } do feet.see(b, rig.world[rig.index[b]].Position, pos) end
				end
				n += feet.n
				far = math.max(far, feet.far)
			end
			check(n <= 4, string.format("%s, on %s, a minute and a half: a foot was suddenly somewhere else %d times (%.2f the furthest)", kind, land, n, far))
		end
	end
end
