-- a bot with thumbs that fights whoever comes, over and over, and counts what goes wrong: swings that were for somebody and
-- met nobody; blows it saw land that the server never took; shots that were as good as on them and went by.
-- PART=swings (TOOLS=crowbar,knife), PART=shots (how far off the aim forgives), PART=guns (GUNS=nailgun,gun38). JITTER=0.5: over
-- a wire that keeps stopping and starting. TOUCH=1: with thumbs. SAY=1 for each miss
local process = require("@lune/process")
return function(P)
	local e, V = P.e, P.V
	local rs = e.game:GetService("ReplicatedStorage")
	local Body, Hands, Herd, Gun, Input = P.client("Body"), P.client("Hands"), P.client("Herd"), P.client("Gun"), P.client("Input")
	local People, Brain, Director = P.server("People"), P.server("Brain"), P.server("Director")
	local Guns = e:require(rs.Shared.Guns, "client")
	local Items = e:require(rs.Shared.Items, "client")
	local me = People.all[e.player]
	Director.calm = true
	local part = process.env.PART or "swings"
	local LOOKS = { fresh = "fresh_denim", resident = "resident_logger", crusted = "crusted", dowser = "dowser" }
	local R = P.finger(3)
	local gui = e.player.PlayerGui:FindFirstChild("Touch")
	local function press(name, on)
		if gui and Input.device == "touch" then
			local f = e.wrap(gui[name])
			if on then P.down(R, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2) else P.up(R) end
		else
			e:button(1, on)
		end
	end
	local help
	local function clean() for _, w in Brain.all do Brain.remove(w) end P.run(0.1) end
	local function well() me.hp, me.bleed, me.arm, me.ankle, me.bornAt = 100, 0, 0, 0, P.clock - 9 Body.effort, Body.pain, Body.daze, Body.loss, Body.strain = 0, 0, 0, 0, 0 end
	local rng = 7
	local function dice(a, b) rng = (rng * 16807) % 2147483647 return a + (b - a) * (rng / 2147483647) end
	local function spawn(kind, far, round)
		local a = Body.yaw + math.rad(round)
		local x, z = Body.feet.X - math.sin(a) * far, Body.feet.Z - math.cos(a) * far
		local w = Brain.spawn(kind, LOOKS[kind], V.new(x, P.Land.height(x, z), z), V.new(math.sin(a), 0, math.cos(a)), "hunt")
		w.prey, w.sure, w.seen = e.player, 1, 0
		return w
	end
	P.put(18, 330) P.run(3) clean()
	P.dt = 1 / 60
	P.run(0.5)
	P.say("device", Input.device)
	if part ~= "guns" and process.env.JITTER then e.options.wire, e.options.jitter = tonumber(process.env.WIRE or "0.06"), tonumber(process.env.JITTER) end

	-- what the bot sees, and what the server makes of it
	local saw, took = {}, {}
	local hit = Herd.hit
	Herd.hit = function(id, where, ...)
		local w = Brain.all[id]
		local o = Herd.all[id]
		table.insert(saw, { id = id, where = where, at = P.clock, what = if not w then "gone" else string.format("%s, %s, %s on your side%s, %.1f from you", w.kind, if w.dead then "dead already" else w.state, o and o.mood or "-", if o and o.dead then " (dead)" else "", (w.pos - me.pos).Magnitude) })
		return hit(id, where, ...)
	end
	local struck = Brain.struck
	Brain.struck = function(w, ...) table.insert(took, { id = w.id, at = P.clock }) return struck(w, ...) end

	if part == "swings" then
		for _, tool in string.split(process.env.TOOLS or "crowbar,knife,hatchet,hammer,sledge,fists", ",") do
			if tool ~= "fists" and not Items.all[tool] then P.say("no such thing as", tool) continue end
			me.slots = if tool == "fists" then {} else { { name = tool, wear = 1 } }
			me.hand = 1
			People.sendBag(me)
			P.run(1)
			local swings, aimed, met, lost, why, gone, known, other, robbed = 0, 0, 0, 0, {}, {}, 0, 0, 0
			for round = 1, tonumber(process.env.ROUNDS) or 14 do
				clean() well() P.put(18, 330) Body.yaw, Body.pitch = dice(-3, 3), dice(-0.12, 0.05)
				if me.slots[1] then me.slots[1].wear = 1 end
				local kinds = { "fresh", "resident", "crusted", "fresh" }
				local n = if round % 3 == 0 then 3 elseif round % 3 == 1 then 1 else 2
				for i = 1, n do spawn(kinds[(round + i) % 4 + 1], dice(5, 9), dice(-38, 38)) end
				local t0 = P.clock
				while P.clock - t0 < 5 do
					well()
					P.run(1 / 60)
					local at, low, wall = Herd.aim(Body.cf.Position, Body.cf.LookVector, 5.5 + Hands.item.head, 0.7 * 1.3, 0.045)
					if at and not Hands.swing and (at - Body.cf.Position).Magnitude < 5 + Hands.item.head * 0.7 then
						table.clear(saw) table.clear(took)
						press("use", true) P.run(0.05) press("use", false)
						local s, target, far = nil, nil, 0
						local world, least, stop = false, 9, nil
						local trace, hurt0, meant = {}, me.hp, nil
						for _ = 1, 90 do
							P.run(1 / 60)
							s = Hands.swing or s
							if s and s.target and not target then
								-- whoever's got that point on them
								local near = 3
								for id, x in Herd.all do
									if not x.dead then
										for _, bone in { "Head", "Chest", "Spine" } do
											local b = x.w.rig.index[bone]
											local d = if b then (x.w.rig.world[b].Position - s.target).Magnitude else 9
											if d < near then near, meant = d, id end
										end
									end
								end
							end
							if s then target = s.target or target world = world or s.hits.world == true end
							if s and Hands.swing == s and s.phase == "strike" then
								local o
								o = meant and Herd.all[meant]
								local c = o and o.w.rig.world[o.w.rig.index.Chest].Position
								local l = c and Body.cf:PointToObjectSpace(c)
								local h = Body.cf:PointToObjectSpace(Hands.head)
								table.insert(trace, string.format("yaw %.2f feet %.1f %.1f th %.2f w %.0f head %.1f %.1f %.1f%s", Body.yaw, Body.feet.X, Body.feet.Z, s.theta, s.w, h.X, h.Y, h.Z, l and string.format(" chest %.1f %.1f %.1f %s%s", l.X, l.Y, l.Z, o.mood, o.dead and " dead" or "") or ""))
							end
							if s and s.phase == "strike" and s.target then least = math.min(least, (Hands.head - s.target).Magnitude) end
							if s and not Hands.swing then break end
						end
						P.run(if process.env.JITTER then 0.9 else 0.2)
						if s then
							swings += 1
							if target then
								aimed += 1
								if #saw > 0 then met += 1 else
									local d = target - Body.cf.Position
									table.insert(why, string.format("%s%s%.1f off, %.1f from the end of it%s%s", low and "low " or "", "", d.Magnitude, least, world and ", met the world" or "", me.hp < hurt0 and ", hurt" or ""))
									if process.env.SAY then for _, l in trace do table.insert(why, "        " .. l) end end
								end
								if meant and #saw > 0 then
									known += 1
									if saw[1].id ~= meant then
										other += 1
										for _, h in saw do if h.id == meant then robbed += 1 break end end
									end
								end
								for _, h in saw do
									local ok = false
									for _, k in took do ok = ok or k.id == h.id end
									if not ok and not string.find(h.what, "gone") and not string.find(h.what, "dead already") then lost += 1 table.insert(gone, string.format("no. %d of %d in that swing, %.2fs after the first, ", table.find(saw, h), #saw, h.at - saw[1].at) .. h.where .. ": " .. h.what) end
								end
							end
						end
					end
				end
			end
			P.say(string.format("%-8s %d swings, %d for somebody: %d met them, %d didn't; %d landed that the server never took", tool, swings, aimed, met, aimed - met, lost))
			if lost > 0 or robbed > 0 then P.say("WRONG: you saw it land, and it didn't") end
			if swings < 5 then P.say("WRONG: hardly a swing in it") end
			P.say(string.format("     of %d, %d went to somebody else first; in %d of those it got to the one you were hitting, and that didn't count", known, other, robbed))
			for i = 1, math.min(if process.env.SAY then 8 else 0, #gone) do P.say("     not taken:", gone[i]) end
			for i = 1, if process.env.SAY then #why else math.min(4, #why) do P.say("     missed:", why[i]) end
		end
	end

	if part == "shots" then
		-- as far off the line of them as a thumb leaves you, from this near and that
		local Aim = P.client("Aim")
		for _, far in { 3.5, 5, 7, 10, 16, 30 } do
			local said = {}
			for _, wide in { 0.6, 1, 1.5, 2, 3 } do
				local n, on = 0, 0
				for try = 1, 8 do
					clean() Body.yaw, Body.pitch = 0, 0
					P.put(18, 330)
					Body.yaw = 0
					local w = spawn("resident", far, 0)
					w.state = "still"
					P.run(0.25)
					local o = Herd.all[w.id]
					if o then
						local eye = Body.cf.Position
						local ix = o.w.rig.index
						local chest = o.w.rig.world[ix.Chest].Position
						local d = chest - eye
						local side = d:Cross(V.new(0, 1, 0)).Unit * (if try % 2 == 0 then wide else -wide)
						local way = (d + side).Unit
						way = Aim.shot(eye, way, if try > 4 then 1 else 0)
						n += 1
						if #Herd.shot(eye, way, 60) > 0 then on += 1 end
					end
				end
				table.insert(said, string.format("%.1f wide %d/%d", wide, on, n))
			end
			P.say(string.format("%4.1f away: %s", far, table.concat(said, ", ")))
		end
	end

	if part == "guns" then
		-- somebody coming at you, over a wire that isn't even; and a thumb that's a few degrees out and always on the move
		e.options.wire, e.options.jitter = tonumber(process.env.WIRE or "0.06"), tonumber(process.env.JITTER or "0.12")
		local Barrel = P.client("Barrel")
		local Diagnostics = P.client("Diagnostics")
		local did = Barrel.did
		local shots, waits = {}, {}
		Barrel.did = function(o, left, what, after, shot, kind)
			if what == "shoot" then table.insert(shots, { at = P.clock, hits = shot[2], help = help or 0 }) help = nil end
			return did(o, left, what, after, shot, kind)
		end
		local note = Diagnostics.note
		Diagnostics.note = function(kind, text) if kind == "aim" then help = tonumber(string.match(text, "helped (%d+)")) end return note(kind, text) end
		-- and what the server says to each
		local Gunfire = P.server("Gunfire")
		local shoot = Gunfire.shoot
		local refused, came, nobody, last = 0, 0, {}, -9
		Gunfire.shoot = function(p, way, hits, ...)
			local t = me.slots[me.hand]
			local before, n, gap = t and t.rev or 0, #took, P.clock - last
			local load = t and t.load
			shoot(p, way, hits, ...)
			came += 1
			local now = me.slots[me.hand]
			if t and now == t and (t.rev or 0) == before then
				refused += 1
				table.insert(nobody, string.format("round refused, %.2fs after the last, load %s", gap, tostring(load)))
			else
				last = P.clock
				local ids, m = {}, 0
				for _, h in hits do if not ids[h[1]] then ids[h[1]] = true m += 1 end end
				if #took - n < m then
					for id in ids do
						local ok = false
						for i = n + 1, #took do ok = ok or took[i].id == id end
						local w = Brain.all[id]
						if not ok then table.insert(nobody, if not w then "hit one that's gone" elseif w.dead then "hit one that's dead already" else string.format("hit a %s, %s, %.0f away, and it didn't take", w.kind, w.state, (w.pos - me.pos).Magnitude)) end
					end
				end
			end
		end
		for _, name in string.split(process.env.GUNS or "nailgun,gun38,pipe38,gun12", ",") do
			local g = Guns.all[name]
			if not g then P.say("no gun", name) continue end
			table.clear(shots) table.clear(took) table.clear(nobody)
			refused, came = 0, 0
			local t = People.tool(name, 1, 1)
			local seed = 0
			repeat
				seed += 1
				local good = true
				for r = 1, 60 do good = good and Guns.pull(g, 0.9, seed, r, 1) == "fire" end
			until good or seed > 400
			t.seed = seed
			me.slots, me.hand = { t, { name = "hammer", wear = 1 } }, 1
			me.counts[g.ammo] = 40
			People.sendBag(me)
			P.run(1)
			local fired, met, helped, hmiss, lost, late, dead = 0, 0, 0, 0, 0, 0, 0
			local out = {}
			for round = 1, tonumber(process.env.ROUNDS) or 10 do
				clean() well() P.put(18, 330) Body.yaw, Body.pitch = dice(-3, 3), 0
				t.wear = 1
				local n = 1 + round % 3
				for i = 1, n do spawn(({ "fresh", "resident", "crusted", "fresh" })[(round + i) % 4 + 1], dice(10, 24), dice(-25, 25)) end
				local t0, offA, offB, nextOff = P.clock, 0, 0, 0
				while P.clock - t0 < 9 do
					well() me.counts[g.ammo] = 40
					-- after the nearest, not quite on them
					if P.clock > nextOff then nextOff, offA, offB = P.clock + 0.35, math.rad(dice(-5, 5)), math.rad(dice(-3, 3)) end
					local o
					for _, x in Herd.all do if not x.dead and (not o or x.dist < o.dist) then o = x end end
					if not o then if P.clock - t0 > 1 then break end P.run(0.05) continue end
					local d = o.w.rig.world[o.w.rig.index.Chest].Position - Body.cf.Position
					local yaw, pitch = math.atan2(-d.X, -d.Z) + offA, math.asin(math.clamp(d.Unit.Y, -1, 1)) + offB
					local turn = (yaw - Body.yaw + math.pi) % (2 * math.pi) - math.pi
					Body.yaw += math.clamp(turn, -0.08, 0.08)
					Body.pitch += math.clamp(pitch - Body.pitch, -0.05, 0.05)
					P.run(1 / 60)
					if math.abs(turn) < 0.12 then
						local k = P.clock % (g.every + 0.03)
						press("use", k < g.every * 0.5)
					end
				end
				press("use", false)
				P.run(0.3)
				for _, s in shots do
					fired += 1
					helped += if s.help >= 100 then 1 else 0
					if #s.hits > 0 then met += 1 elseif s.help >= 100 then hmiss += 1 end
				end
				table.clear(shots)
			end
			P.say(string.format("%-6s %d let off, %d met somebody; helped all the way %d, and %d of those met nobody; %d rounds got there, %d refused", name, fired, met, helped, hmiss, came, refused))
			if refused > 0 then P.say("WRONG: rounds you'd heard go off, and the server had none of it") end
			if fired < 5 then P.say("WRONG: hardly a shot in it") end
			local many = {}
			for _, w in nobody do
				w = string.gsub(w, "%d+%.%d+s", "a bit") w = string.gsub(w, "%d+ away", "some way")
				many[w] = (many[w] or 0) + 1
			end
			for w, n in many do P.say(string.format("     %d: %s", n, w)) end
			for i = 1, if process.env.SAY then #nobody else 0 do P.say("        ", nobody[i]) end
		end
	end
end
