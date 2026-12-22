-- what a friend's shove, boot and brace look like from the side: yours are recorded, then their device sends the same
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local Body, Hands, Others, Interact, Doors, Herd = P.client("Body"), P.client("Hands"), P.client("Others"), P.client("Interact"), P.client("Doors"), P.client("Herd")
	local People, Brain, Director, Openings = P.server("People"), P.server("Brain"), P.server("Director"), P.server("Openings")
	local rs = e.game:GetService("ReplicatedStorage")
	local Net = e:require(rs.Shared.Net, "server")
	Director.calm = true
	for _, w in Brain.all do Brain.remove(w) end
	local bad = 0
	local function want(ok, what) if not ok then bad += 1 P.say("WRONG:", what) end end
	P.run(1)
	local mate = e:join2("Friend")
	local tape
	e.toMate = function(name, _, what) if name == "Crew" and typeof(what) == "buffer" and tape then table.insert(tape, { t = P.clock, what = what, root = e.player.Character.HumanoidRootPart.CFrame }) end end
	e:say2(Net.Report, "ready")
	P.run(0.6)
	local other, me = People.all[mate], People.all[e.player]
	local m = nil
	local function record(secs, each)
		tape = {}
		local t0 = P.clock
		P.run(secs, each)
		local out = { from = t0, long = secs, tape = tape }
		tape = nil
		return out
	end
	-- plays it back on the friend, moved by `shift`, taking pictures at the times asked for
	local function play(r, shift, name, times, watch, before)
		local t0, i, n = P.clock, 1, 1
		while P.clock - t0 < r.long do
			local t = P.clock - t0
			if before then before(t) end
			while r.tape[i] and r.tape[i].t - r.from <= t do
				e:say2(Net.Crew, r.tape[i].what)
				other.root.CFrame = r.tape[i].root + shift
				i += 1
			end
			P.run(1 / 30)
			if times[n] and P.clock - t0 >= times[n] then
				P.face(watch)
				P.run(0.001)
				P.shot(string.format("%s %.2f", name, times[n]), 130)
				n += 1
			end
		end
	end
	other.bornAt, me.bornAt = P.clock + 999, P.clock + 999
	-- a shove
	P.put(4, 300) P.face(V.new(4, Body.cf.Position.Y, 280)) P.run(0.6)
	local base = Body.feet
	local w = Brain.spawn("resident", "resident_logger", base + V.new(0, 0, -4), V.new(0, 0, 1), "stagger") w.burst = 99
	P.run(0.3)
	local shove = record(1.2, function() if P.clock - (w.t0 or P.clock) >= 0 and not w.did then w.did = true e:key("V", true) else e:key("V", false) end end)
	want(#shove.tape > 5, "nothing sent while shoving")
	Brain.remove(w) P.run(0.2)
	-- a boot
	P.put(4, 300) P.face(V.new(4, Body.cf.Position.Y, 280)) P.run(0.4)
	w = Brain.spawn("resident", "resident_logger", base + V.new(0, 0, -4), V.new(0, 0, 1), "stagger")
	P.run(0.2)
	e.cx = "server" Brain.shoved(w, V.new(0, 0, -1), 1, 1, e.player)
	P.run(1.4)
	local lies = w.pos
	P.put(lies.X, lies.Z + 3.4) P.face(V.new(lies.X, Body.cf.Position.Y - 1, lies.Z)) P.run(0.3)
	local spot = nil
	local boot = record(1.4, function() if not w.did then w.did = true e:key("V", true) else e:key("V", false) end if Hands.stomping and not spot then spot = Hands.stomping.at end end)
	want(spot ~= nil, "no boot to record")
	Brain.remove(w) P.run(0.2)
	-- holding a door
	local front, s = Doors.by[101], Openings.by[101]
	e.cx = "server" Openings.swing(s, 0, 1)
	P.put(1.5, 10.5) P.face(front.at.Position + V.new(0, 4.4, 0)) P.run(1)
	local hits = { 0.05, 1.2, 1.9, 2.6 }
	local h = 1
	local t0 = P.clock
	local function knocks(t) if hits[h] and t >= hits[h] then h += 1 s.health = 100 e.cx = "server" Openings.bash(s, 24, V.new(1.5, 14, 24)) end end
	local brace = record(3.4, function() local t = P.clock - t0 knocks(t) if t > 0.3 and t < 0.4 then e:key("E", true) else e:key("E", false) end end)
	want(Interact.bracing == front, "wasn't holding the door")
	-- now watch the friend do all three
	m = Others.all[mate]
	want(m ~= nil, "no friend to be seen")
	P.put(10, 298) P.run(0.3)
	w = Brain.spawn("resident", "resident_logger", base + V.new(0, 0, -4), V.new(0, 0, 1), "stagger") w.burst = 99
	P.run(0.2)
	local done = false
	play(shove, V.zero, "shove", { 0.06, 0.12, 0.18, 0.24, 0.34, 0.6 }, base + V.new(0, 3.6, -2), function(t) if t > 0.13 and not done then done = true e.cx = "server" Brain.shoved(w, V.new(0, 0, -1), 1, 0, mate) end end)
	Brain.remove(w)
	w = Brain.spawn("resident", "resident_logger", base + V.new(0, 0, -4), V.new(0, 0, 1), "stagger")
	P.run(0.2) e.cx = "server" Brain.shoved(w, V.new(0, 0, -1), 1, 1, mate) P.run(1.3)
	P.put(lies.X + 6.4, lies.Z + 3) P.run(0.3)
	done = false
	play(boot, V.zero, "boot", { 0.1, 0.2, 0.3, 0.36, 0.45, 0.6 }, lies + V.new(0, 2.2, 1.6), function(t) if not done then done = true e:say2(Net.Act, "boot", spot) end end)
	Brain.remove(w)
	P.put(-1.1, 9.4) h = 1
	P.run(0.3)
	play(brace, V.zero, "brace", { 0.5, 1.0, 1.25, 1.32, 1.6, 2.65 }, V.new(1.6, 16.6, 13), knocks)
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
