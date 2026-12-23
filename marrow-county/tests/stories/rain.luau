-- the weather: how it looks from where you'd be standing, and what it does to you and to them.
-- PART: look (WHERE = farm | town | slip | woods) | clap | dry | ears;  AT = "day,hour"
return function(P)
	local e, V, CF, Land = P.e, P.V, P.CF, P.Land
	local env = require("@lune/process").env
	local part = env.PART or "look"
	local Body, Hands, Herd, Sky, Rain, Storm, Ambience = P.client("Body"), P.client("Hands"), P.client("Herd"), P.client("Sky"), P.client("Rain"), P.client("Storm"), P.client("Ambience")
	local Brain, People, Director, Noise = P.server("Brain"), P.server("People"), P.server("Director"), P.server("Noise")
	local shared = e.game:GetService("ReplicatedStorage").Shared
	local Day, Weather = e:require(shared.Day, "server"), e:require(shared.Weather, "server")
	Director.calm = true
	local me = People.all[e.player]
	local function hour(t) e.workspace:SetAttribute("Began", e.now + 1000 - t) Director.began = e.now + 1000 - t end
	local function now() return e.now + 1000 - e.workspace:GetAttribute("Began") end
	local function at(day, h) hour(Day.when(day, h)) end
	local function clear() for _, w in Brain.all do Brain.remove(w) end end
	local d, h = string.match(env.AT or "1,23.5", "(%d+),([%d%.]+)")
	at(tonumber(d), tonumber(h))
	clear()
	local function live()
		local n, parts = 0, 0
		for _, m in e.motes do if e.now - m.born < m.look.Lifetime.Max then n += m.n parts += 1 end end
		return n, parts
	end
	if part == "look" then
		local SPOTS = {
			farm = { { "the road", 20, 338, 0.35, 0.02 }, { "the front of the house", 6, 46, 0.12, 0.12 }, { "under the porch", 1.5, 19.5, math.pi, 0 }, { "the window", -14.6, 11.2, math.pi, 0, 10.4 }, { "close to the glass", -13.6, 13.4, math.pi + 0.3, 0, 10.4 }, { "looking up", 30, 60, 0.6, 0.9 }, { "at your feet", 30, 60, 0.6, -0.8 } },
			town = { { "Mill Street", 446, 30, 0.2, 0.03 }, { "across it", 446, -10, -1.4, 0.05 } },
			slip = { { "the quay", 478, 292, math.pi, 0 }, { "off the pier", 473, 400, 2.6, -0.1 }, { "the cannery", 540, 300, 0.4, 0.05 } },
			woods = { { "the trees", -80, 120, 1, 0.03 }, { "the creek", 60, 250, 0.4, -0.15 } },
		}
		for _, s in SPOTS[env.WHERE or "farm"] do
			P.put(s[2], s[3], s[6])
			Body.yaw, Body.pitch = s[4], s[5]
			P.run(1.4)
			local n, parts = live()
			P.say(string.format("%-24s rain %.2f cloud %.2f wet %.2f, %d in the air from %d puffs, over %.1f, house %d, wind %.2f", s[1], Sky.rain, Sky.cloud, Sky.wet, n, parts, Rain.over, Ambience.house, Sky.wind.Magnitude))
			P.shot(s[1], 150)
			if env.LIGHT then
				Hands.light = true P.run(0.6) P.shot(s[1] .. ", torch", 150) Hands.light = false P.run(0.2)
			end
		end
	elseif part == "trees" then
		-- how far they lean, still and blowing, and whether it's more than you'd believe
		local Trees = P.client("Trees")
		P.put(-80, 120) Body.yaw, Body.pitch = 1, 0.25
		for _, when in { { "a still day", Day.when(2, 14) }, { "the storm", 560 } } do
			hour(when[2]) P.run(2.5)
			local plants = {}
			for _, p in e.workspace.World.Plants:GetChildren() do if string.sub(p.Name, 1, 4) == "pine" and (p.CFrame.Position - Body.feet).Magnitude < 95 then table.insert(plants, { p = p, lo = 9, hi = -9 }) end end
			local fast = 0
			P.run(12, function()
				for _, t in plants do
					local u = t.p.CFrame.YVector
					local a = u.X * 0.894 + u.Z * 0.447
					if t.was then fast = math.max(fast, math.abs(a - t.was) * t.p.Size.Y / P.dt) end
					t.was = a
					t.lo, t.hi = math.min(t.lo, a), math.max(t.hi, a)
				end
			end)
			local moved, most, far = 0, 0, 0
			for _, t in plants do if t.hi - t.lo > 0.002 then moved += 1 most, far = math.max(most, (t.hi - t.lo) * t.p.Size.Y), math.max(far, math.deg(t.hi)) end end
			P.say(string.format("%s: wind %.2f, %d pines in reach, %d of them swaying; the furthest leans %.1f degrees, its top moves %.1f studs, never faster than %.1f a second", when[1], Sky.wind.Magnitude, #plants, moved, far, most, fast))
			local c = Body.cf
			for i = 1, 3 do P.shots:take(c, 68, when[1] .. " " .. i, 120, P.sea()) P.run(1.1) end
		end
	elseif part == "ears" then
		-- how far off they hear you, in the dry and in the wet: a run, a walk, a hammer, a creep, and a blind one feeling for your feet
		local SOUND = { { "run", 60, 0.9 }, { "walk", 46, 0.6 }, { "hammer", 84, 1 }, { "creep", 32, 0.3 } }
		for _, when in { { "a dry night", 330 }, { "in the rain", 1900 }, { "in the storm", 604 }, { "on the clap", 0 } } do
			local t = when[2]
			if t == 0 then
				for _, x in Weather.claps(480, 600) do if x.far < 1300 and t == 0 then t = x.at + x.far / Weather.SOUND + 0.4 end end
			end
			local line = {}
			hour(t - 0.2)
			P.run(0.2)
			for _, kind in { "fresh", "resident", "dowser" } do
				for _, s in SOUND do
					local far = 0
					for d = 6, 200, if s[1] == "hammer" then 8 else 4 do
						clear()
						local w = Brain.spawn(kind, if kind == "fresh" then "fresh_denim" elseif kind == "resident" then "resident_logger" else "dowser_usher", V.new(-30 + 0.01, Land.height(-30, 90), 90), 3)
						if not w then break end
						w.wake = 0
						local got = 0
						local was = Brain.hear
						Brain.hear = function(x, what, ...) if x == w then got += 1 end return was(x, what, ...) end
						Noise.emit(V.new(-30 + d, Land.height(-30 + d, 90) + 1, 90), s[2], s[3], me, "step")
						Brain.hear = was
						if got > 0 then far = d else break end
					end
					table.insert(line, string.format("%s %s %d", kind, s[1], far))
				end
			end
			clear()
			P.say(string.format("%-12s t %.0f rain %.2f thunder %.0f dB: %s", when[1], t, Weather.rain(t), Weather.thunder(t), table.concat(line, ", ")))
		end
	elseif part == "clap" then
		-- the storm at its height: what's seen, what's heard, and what they do
		hour(538)
		P.put(20, 70) Body.yaw, Body.pitch = tonumber(env.YAW or "0"), 0.15
		local them = { { 30, 6 }, { 38, 2 }, { 34, 12 }, { 44, 9 } }
		for i, x in them do Brain.spawn("resident", if i % 2 == 0 then "resident_logger" else "resident_teacher", V.new(x[1], Land.height(x[1], x[2]), x[2]), math.pi * 0.5 * i, "wander") end
		local function group(note)
			local mid = V.new(36, Land.height(36, 7) + 3.4, 7)
			P.shots:take(CF.lookAt(mid + V.new(-5, 0.6, 15), mid), 50, note, 90)
		end
		-- one of them, close enough to see where it's looking
		local function face_(note)
			local o = nil
			for _, x in Herd.all do if not o or x.pos.X < o.pos.X then o = x end end
			local mid = o.pos + V.new(0, 4.6, 0)
			local face = V.new(math.sin(o.yaw), 0, math.cos(o.yaw))
			P.shots:take(CF.lookAt(mid + face * 3.4 + V.new(-face.Z, 0, face.X) * 3 + V.new(0, 0.2, 0), mid), 46, note, 60)
		end
		local lit, heard = false, false
		local said = 0
		if env.SERIES then
			P.run(5.4)
			local o = nil
			for _, x in Herd.all do if not o or (x.pos - V.new(34, x.pos.Y, 12)).Magnitude < (o.pos - V.new(34, o.pos.Y, 12)).Magnitude then o = x end end
			for i = 1, 16 do
				P.run(0.22)
				local mid = o.pos + V.new(0, 3.2, 0)
				P.shots:take(CF.lookAt(mid + V.new(-2, 0.6, 11), mid), 42, string.format("clap %.1f s ago, %s, v %.1f", Storm.heard, o.mood, o.vel.Magnitude), 90)
			end
			return
		end
		P.run(8, function()
			if Sky.flash > 0.02 and not lit then lit = true P.say(string.format("t %.2f lit %.2f", now(), Sky.flash)) end
			if lit and Sky.flash > 0.3 and said < 3 then said += 1 P.shot(string.format("lit %.2f", Sky.flash), 150) group(string.format("lit %.2f", Sky.flash)) end
			if Storm.heard < 0.1 and not heard then heard = true P.say(string.format("t %.2f clap: thunder %.0f dB, noise floor at them %.0f", now(), Weather.thunder(now()), Noise.floor)) P.shot("clap", 150) end
			if heard and Storm.heard > 3.5 and said == 9 then said = 10 group("and on they go") face_("and on they go") for _, w in Brain.all do P.say(string.format("   %s %s speed %.2f", w.kind, w.state, w.vel.Magnitude)) end end
			if heard and Storm.heard > 1 and said < 9 then said = 9 group("a second on") face_("a second on")
				for _, w in Brain.all do P.say(string.format("   %s %s speed %.2f", w.kind, w.state, w.vel.Magnitude)) end
			end
		end)
	end
end
