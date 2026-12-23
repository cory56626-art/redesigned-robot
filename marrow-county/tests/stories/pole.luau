-- the boathook: carried, run with, brought up short by a wall, put out straight at somebody, and into a heap. PART: carry | stab | probe | room; HAND: what to hold
return function(P)
	local e, V, CF, Land = P.e, P.V, P.CF, P.Land
	local env = require("@lune/process").env
	local part = env.PART or "carry"
	local Body, Hands, Herd, Interact = P.client("Body"), P.client("Hands"), P.client("Herd"), P.client("Interact")
	local Strand, Brain, People, Director = P.server("Strand"), P.server("Brain"), P.server("People"), P.server("Director")
	Director.calm = true
	Strand.most = 5
	local me = People.all[e.player]
	local function hold(name)
		me.slots, me.hand = { { name = name, wear = 1 } }, 1
		People.sendBag(me)
		P.run(1)
	end
	local function where(note)
		local h = Hands.head - Body.cf.Position
		P.say(string.format("%-12s end of it %.1f from your eyes, %.1f in front; %s", note, h.Magnitude, h:Dot(Body.cf.LookVector), if Hands.swing then Hands.swing.phase else "at rest"))
	end
	local function outside(note, side)
		local f = Body.heading(Body.yaw)
		local r = V.new(-f.Z, 0, f.X)
		local mid = Body.feet + V.new(0, 3.6, 0) + f * 1.8
		P.shots:take(CF.lookAt(mid + r * (side or 7) + f * 1.2 + V.new(0, 0.6, 0), mid), 50, note, 60, P.sea())
	end
	local function press() e:button(1, true) P.run(0.34) e:button(1, false) end
	if part == "carry" or part == "stab" then
		P.put(450, 262) P.run(3)
		hold(env.HAND or "boathook")
		Body.yaw, Body.pitch = -1.57, 0
		P.run(0.6)
	end
	if part == "carry" then
		where("standing") P.shot("standing", 80)
		Body.pitch = -0.5 P.run(0.4) P.shot("looking down", 80) Body.pitch = 0
		e:key("W", true)
		for i = 1, 3 do P.run(0.31) P.shot("walking " .. i, 80) end
		e:key("LeftShift", true) P.run(0.9)
		for i = 1, 3 do P.run(0.21) P.shot("running " .. i, 80) end
		e:key("LeftShift", false) e:key("W", false) P.run(0.8)
		P.tap("C") P.run(0.6) P.shot("crouched", 80) P.tap("C") P.run(0.6)
		e:button(1, true) P.run(0.3) P.shot("drawn back", 80) where("drawn back") e:button(1, false)
		for i = 1, 8 do P.run(1 / 20) where("out " .. i) if i % 2 == 0 then P.shot("out " .. i, 80) end end
	elseif part == "room" then
		-- up against things, indoors
		hold(env.HAND or "boathook")
		for _, v in { { "a wall", 470 - 51, 262 - 34, 0 }, { "a doorway", 470 - 22, 262 + 22 + 11, 0 } } do
			P.put(v[2], v[3]) P.run(2)
			for k = 0, 3 do
				Body.yaw = k * 1.57
				P.run(0.7)
				where(v[1] .. " " .. k)
				P.shot(v[1] .. " " .. k, 40)
			end
			press() for i = 1, 4 do P.run(0.06) end
			where("into it") P.shot("into it", 40)
		end
	elseif part == "stab" then
		for n, kind in { { "fresh", "fresh_fisher" }, { "resident", "resident_logger" } } do
			me.hp, me.bleed = 100, 0
			local at = Body.feet + V.new(20, 0, 0)
			local w = Brain.spawn(kind[1], kind[2], V.new(at.X, Land.height(at.X, at.Z), at.Z), V.new(-1, 0, 0), "wander")
			Brain.become(w, "hunt", "hunt")
			w.interest, w.sure = 100, 1
			local from, last, out, hits, hp, near = P.clock, -9, 0, 0, w.hp, 99
			while P.clock - from < 22 and not w.dead and me.alive do
				local o = Herd.all[w.id]
				if o then
					P.face(o.pos + V.new(0, 4.4, 0))
					near = math.min(near, o.dist)
					if o.dist < 11 and P.clock - last > 0.5 then
						-- drawn back and waiting for it
						out += 1
						e:button(1, true) P.run(0.3)
						local t = P.clock
						while P.clock - t < 2 and Herd.all[w.id] and Herd.all[w.id].dist > (tonumber(env.LET or "6.6")) do P.face(Herd.all[w.id].pos + V.new(0, 4.4, 0)) P.run(1 / 30) end
						e:button(1, false)
						last = P.clock
						if out <= 3 then for k = 1, 5 do P.run(1 / 15) P.shot(string.format("%s %d.%d", kind[1], out, k), 60) if k == 3 then outside(string.format("%s %d side", kind[1], out)) end end end
					end
				end
				P.run(1 / 30)
				if w.hp < hp then hits += 1 P.say(string.format("  hit for %.0f, %.1f away, %s", hp - w.hp, ((w.pos - Body.feet) * V.new(1, 0, 1)).Magnitude, w.state)) hp = w.hp end
			end
			P.say(kind[1], "dead", w.dead, "after", string.format("%.1f", P.clock - from), "s; thrusts", out, "landed", hits, "its hp", math.floor(w.hp), "mine", math.floor(me.hp), "nearest it got", string.format("%.1f", near))
			P.run(1)
			Brain.remove(w)
			P.run(0.5)
		end
	else
		local shared = e.game:GetService("ReplicatedStorage").Shared
		local Sea = e:require(shared.Sea, "server")
		for t = 1000, 3600, 3 do
			if Sea.level(t) < -2.75 then e.workspace:SetAttribute("Began", e.now + 1000 - t) break end
		end
		P.run(2.5)
		local best, empty
		for _, h in Strand.heaps do
			if h.at.X > 412 and h.at.X < 634 and h.at.Z > 306 and h.at.Z < 400 then if h.look then best = best or h else empty = empty or h end end
		end
		for _, h in { empty, best } do
			local at = h.at
			hold(env.HAND or "boathook")
			P.put(at.X, at.Z + 13)
			P.face(at + V.new(0, 0.7, 0))
			P.run(1)
			e:key("W", true)
			for _ = 1, 200 do P.run(1 / 30) if ((at - Body.feet) * V.new(1, 0, 1)).Magnitude < (tonumber(env.STAND or "7.4")) then break end end
			e:key("W", false)
			P.run(0.8)
			P.face(at + V.new(0, 0.6, 0))
			P.run(0.4)
			local Touch = P.client("Touch")
			P.say(string.format("%s: %.1f from the middle of it; the button says %s", if h.look then "somebody under it" else "nobody under it", ((at - Body.feet) * V.new(1, 0, 1)).Magnitude, Touch.useLabel))
			P.shot("ready", 80)
			press()
			for i = 1, 14 do P.run(1 / 12) if i % 2 == 1 or i < 6 then P.shot((if h.look then "somebody " else "nobody ") .. i, 80) end end
			local n = 0
			for _, s in Strand.out do n += 1 P.say("it's out:", s.w.state, "held", s.held, string.format("%.1f away", ((s.w.pos - Body.feet) * V.new(1, 0, 1)).Magnitude), "hp", me.hp) end
			if n == 0 then P.say("nothing came out") end
			for i = 1, 5 do P.run(0.5) for _, s in Strand.out do P.say(string.format("  %s t %.1f, %.1f away, held %s, my hp %.0f", s.w.state, s.w.t, ((s.w.pos - Body.feet) * V.new(1, 0, 1)).Magnitude, tostring(s.held), me.hp)) end end
			P.shot("after", 80)
		end
	end
end
