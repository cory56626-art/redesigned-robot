local process = require("@lune/process")
-- both hands in the chest: how far they go, how often they go over, what it costs, and what you can do to one that's down
return function(P)
	local e, V = P.e, P.V
	local Body, Herd, Hands = P.client("Body"), P.client("Herd"), P.client("Hands")
	local People, Brain, Director, Items = P.server("People"), P.server("Brain"), P.server("Director"), nil
	local rs = e.game:GetService("ReplicatedStorage")
	Items = e:require(rs.Shared.Items, "server")
	local Traits = e:require(rs.Shared.Traits, "server")
	Director.calm = true
	local me = People.all[e.player]
	local bad = 0
	local function want(ok, what) if not ok then bad += 1 P.say("WRONG:", what) end end
	local function well() me.hp, me.bleed, me.arm, me.ankle, me.bornAt = 100, 0, 0, 0, P.clock Body.effort, Body.pain, Body.daze, Body.loss = 0, 0, 0, 0 end
	local function clean() for _, w in Brain.all do Brain.remove(w) end P.run(0.1) end
	local LOOKS = { fresh = "fresh_denim", resident = "resident_logger", doorman = "doorman" }
	P.put(4, 300)
	P.face(V.new(4, Body.cf.Position.Y, 280))
	P.run(0.3)
	local at0 = Body.feet
	-- one of them, standing or coming at you, and one shove
	local function meet(kind, gap, state)
		clean() well()
		P.put(4, 300)
		P.face(V.new(4, Body.cf.Position.Y, 280))
		local w = Brain.spawn(kind, LOOKS[kind], Body.feet + V.new(0, 0, -gap), V.new(0, 0, 1), state or "wander")
		w.prey, w.sure, w.seen = e.player, 1, 0
		return w
	end
	local WALK = P.dt
	local Net = e:require(rs.Shared.Net, "server")
	local function lay(kind, gap)
		local w = meet(kind, gap)
		P.run(0.15)
		e.cx = "server"
		Brain.shoved(w, V.new(0, 0, -1), 1, 1, e.player)
		Net.Tell:FireAllClients("shoved", w.id, V.new(0, 0, -18), "down", nil)
		P.run(0.6)
		return w
	end
	-- walk up to it, as anyone would, looking roughly at it
	local function close(w, reach)
		for _ = 1, 40 do
			local o = Herd.all[w.id]
			if not o or w.dead then break end
			local at = o.w.pose.Chest.Position
			local flat = ((at - Body.feet) * V.new(1, 0, 1)).Magnitude
			P.face(at + V.new(0, 1.5, 0))
			if flat < reach then break end
			e:key("W", true)
			P.run(1 / 30)
		end
		e:key("W", false)
	end
	local ONE = process.env.PART or "boots"
	if ONE == "boots" then
		for _, kind in { "fresh", "resident" } do
			local boots, landed, took, ok, tries, rose = 0, 0, 0, 0, 5, 0
			for i = 1, tries do
				local w = lay(kind, 3.4)
				local t0 = P.clock
				for _ = 1, 12 do
					if w.dead then break end
					close(w, 3.4)
					if w.state ~= "down" and w.state ~= "rise" then rose += 1 end
					local hp = w.hp
					me.hp = 100
					P.tap("V", 0.05)
					boots += 1
					P.run(0.72)
					if w.hp < hp - 8 then landed += 1 end
				end
				if w.dead then ok += 1 took += P.clock - t0 end
			end
			P.say(string.format("%-9s on the floor: %d of %d finished with boots alone, %.1f presses each, %d of %d landed, %.1f s each; effort now %.2f", kind, ok, tries, boots / tries, landed, boots, took / math.max(ok, 1), Body.effort))
			want(ok == tries, "boots don't finish a " .. kind)
			want(landed / boots > 0.7, "boots miss a " .. kind)
		end
	else
		-- every tool, on one that's down and on one that's up
		for _, name in string.split(process.env.TOOLS or "hammer crowbar wrench hatchet machete bat axe spade sledge", " ") do
			me.slots = { { name = name, wear = 1 } } me.hand = 1
			People.sendBag(me)
			P.run(0.9)
			local got = {}
			local n, hits = 0, 0
			for _, gap in { 2.6, 3.6 } do
				local w = lay("resident", gap)
				w.hp, w.burst = 5000, 9
				close(w, 3.6)
				for _ = 1, 2 do
					local hp = w.hp
					well()
					if w.state == "down" then w.burst = 9 end
					e:button(1, true) P.run(0.25) e:button(1, false)
					local where
					for _ = 1, 36 do
						P.run(1 / 30)
						if w.hp < hp and not where then where = string.format("%.0f", hp - w.hp) end
					end
					n += 1
					if where then hits += 1 table.insert(got, where) end
				end
			end
			P.say(string.format("%-8s on the floor: %d of %d landed, damage %s", name, hits, n, table.concat(got, " ")))
			want(hits >= n - 1, name .. " misses what's on the floor")
		end
	end
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
