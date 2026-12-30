-- getting something in the way of it. PART=kinds: what gets through, held up and caught, from each side, by each of them;
-- PART=timing: how early and how late still counts, as far off as you like (WIRE=, each way); PART=tap: a tap's still a
-- shove; PART=dead: killed before it lands; PART=gate: what can't be blocked; PART=looks: pictures; PART=thumb: the button, on a phone;
-- PART=died: with your arms up when it got you, and they're not up any more once you've come round
local process = require("@lune/process")
return function(P)
	local e, V = P.e, P.V
	local rs = e.game:GetService("ReplicatedStorage")
	local Body, Hands, Herd, Guard, Touch, Input = P.client("Body"), P.client("Hands"), P.client("Herd"), P.client("Guard"), P.client("Touch"), P.client("Input")
	local People, Brain, Director, Guarding = P.server("People"), P.server("Brain"), P.server("Director"), P.server("Guarding")
	local Moves = e:require(rs.Shared.Moves, "client")
	local Traits = e:require(rs.Shared.Traits, "server")
	local me = People.all[e.player]
	local part = process.env.PART or "kinds"
	local bad = 0
	local function want(ok, ...) if not ok then bad += 1 P.say("WRONG:", ...) end end
	Director.calm = true
	if process.env.WIRE then e.options.wire = tonumber(process.env.WIRE) end
	local LOOKS = { fresh = "fresh_denim", resident = "resident_logger", dowser = "dowser", doorman = "doorman", crusted = "crusted", stander = "stander", searcher = "searcher", wendigo = "wendigo" }
	local X, Z = 18, 330
	local function well() me.hp, me.bleed, me.arm, me.ankle, me.bornAt, me.graced = 100, 0, 0, 0, P.clock - 9, 0 Body.effort, Body.pain, Body.daze, Body.loss, Body.strain = 0, 0, 0, 0, 0 Body.push = V.zero end
	local function clean() for _, w in Brain.all do Brain.remove(w) end P.run(0.1) end
	local function tool(name)
		me.slots = if not name or name == "fists" then {} else { { name = name, wear = 1 } }
		me.hand = 1
		People.sendBag(me)
		P.run(0.9)
	end
	-- somebody stood in front of you, about to swing. round: which way you're facing, from them
	local function meet(kind, gap, round, seat)
		clean() well()
		if not seat then P.put(X, Z) end
		Body.yaw, Body.pitch = math.rad(round or 0), 0
		local at = Body.feet + V.new(0, 0, -gap)
		local w = Brain.spawn(kind, LOOKS[kind] or kind, V.new(at.X, P.Land.height(at.X, at.Z), at.Z), V.new(0, 0, 1), "hunt")
		w.prey, w.sure, w.seen = e.player, 1, 0
		return w
	end
	local GAP = { doorman = 6, wendigo = 7, crusted = 4.5, stander = 5 }
	local function Look(from, to) return require("@lune/roblox").CFrame.lookAt(from, to) end
	local function key(down) e:key("V", down) end
	-- wait for it to be about to land, by your own reckoning. False if it never tried
	local function till(w, left, secs)
		for _ = 1, (secs or 6) * 60 do
			P.run(1 / 60)
			local l = Herd.left(w.id)
			if l and l <= left then return true end
		end
		return false
	end
	P.dt = 1 / 60

	if part == "dead" then
		-- one that's killed, or put on its back, in the moment between its blow coming and landing: that was never going to
		tool("hatchet")
		for _, end_ in { "nothing", "killed", "floored" } do
			local n, late = 0, Guarding.late
			for _ = 1, 4 do
				local w = meet("resident", 3.6)
				w.cool = 0
				for _ = 1, 360 do
					P.run(1 / 60)
					if w.struck or w.state == "rest" then break end
				end
				want(w.struck, "it never swung")
				if end_ == "killed" then Brain.struck(w, "head", 1e4, V.new(0, 0, -4), 0, nil) elseif end_ == "floored" then Brain.topple(w, V.new(0, 0, -1)) end
				P.run(0.4)
				if me.hp < 100 then n += 1 end
			end
			P.say(string.format("%s: hurt %d of 4, %d let go", end_, n, Guarding.late - late))
			want(if end_ == "nothing" then n == 4 else n == 0, end_, "hurt", n)
		end
		P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
		return
	end
	if part == "kinds" then
		tool("crowbar")
		for _, kind in (process.env.KIND and string.split(process.env.KIND, ",")) or { "fresh", "resident", "dowser", "crusted", "doorman", "wendigo" } do
			for _, way in { "nothing", "held", "held, side on", "held, back to it", "caught" } do
				local w = meet(kind, GAP[kind] or 3.6, way == "held, side on" and 105 or way == "held, back to it" and 180 or 0)
				w.cool = 0
				if way ~= "nothing" and way ~= "caught" then key(true) P.run(0.35) end
				-- (these don't do anything without somebody to think for them)
				if kind == "wendigo" or kind == "stander" or kind == "searcher" then
					P.run(0.1)
					e.cx = "server"
					Brain.wind(w)
				end
				local hp, from = me.hp, Body.feet
				local got = till(w, if way == "caught" then 0.15 else 0.02)
				if way == "caught" then key(true) P.run(0.05) key(false) end
				local state, effort, back, lost, state_at = w.state, 0, 0, 0, nil
				for _ = 1, 40 do
					P.run(1 / 60)
					effort = math.max(effort, Body.effort)
					back = math.max(back, ((Body.feet - from) * V.new(1, 0, 1)).Magnitude)
					if me.hp < hp and hp - me.hp > 0 and not state_at then state_at = w.state lost = hp - me.hp end
				end
				state = w.state
				P.say(string.format("%-9s %-17s %s lost %4.1f, breath %.2f, driven back %.1f, it's %s%s", kind, way, got and "" or "(never swung)", lost, effort, back, state, Brain.wide(w, false) and " and wide open" or ""))
				key(false)
				local full = w.k.damage * Brain.aggression * Brain.harm
				if got then
					if way == "nothing" or way == "held, back to it" or way == "held, side on" then want(lost > full * 0.7, "that ought to have hurt")
					elseif way == "held" then want(lost > 0 and lost < full * 0.6, "blocked, that ought to have been far less")
					else want(lost == 0 and Brain.wide(w, false), "caught, and it wasn't") end
				end
			end
		end
	elseif part == "timing" then
		tool("crowbar")
		local row = {}
		for _, at in { 0.42, 0.34, 0.28, 0.2, 0.12, 0.05, 0, -0.04, -0.1 } do
			local n = 0
			for try = 1, 4 do
				local w = meet(if try % 2 == 0 then "fresh" else "resident", 3.6)
				w.cool = 0
				local hp = me.hp
				if till(w, at) then
					key(true) P.run(0.05) key(false)
					P.run(0.55)
					if me.hp == hp and Guard.turned > 0 then n += 1 end
					Guard.turned = 0
				end
			end
			table.insert(row, string.format("%+.2f: %d/4", at, n))
			local far = e.options.wire or 0.05
			if Moves.timely(at - 0.03, false, far) and Moves.timely(at + 0.015, false, far) then want(n == 4, "in good time, and it didn't count", at) end
		end
		P.say("wire", e.options.wire, table.concat(row, "  "))
	elseif part == "tap" then
		-- a tap near one is a shove, at once; a tap at nobody's a shove a moment later; held at nobody, no shove at all
		tool("crowbar")
		local w = meet("resident", 3.6)
		Brain.pin(w)
		P.run(0.3)
		local z = w.pos
		key(true) P.run(0.05) key(false)
		want(Hands.shoving > 0, "no shove")
		P.run(0.8)
		want((w.pos - z).Magnitude > 1.5, "that didn't move it")
		P.say("tapped at somebody: it went", (w.pos - z).Magnitude)
		clean()
		key(true) P.run(0.05) want(Hands.shoving == 0, "it didn't wait") key(false) P.run(0.05)
		want(Hands.shoving > 0, "no shove at nobody")
		P.run(0.8)
		key(true) P.run(0.6)
		want(Guard.up and Hands.shoving == 0, "held, and it isn't up")
		want(me.guarding == true, "and nobody's told the server")
		-- it costs you, and you're slower
		local a = Body.feet
		e:key("W", true) P.run(1) e:key("W", false)
		P.say("walked with it up", (Body.feet - a).Magnitude, "studs in a second")
		-- a swing out of it, and up it goes again
		e:button(1, true) P.run(0.08) e:button(1, false) P.run(0.1)
		want(Hands.swing ~= nil, "can't swing out of it")
		want(not Guard.up, "still up, while you're swinging")
		P.run(1.1)
		want(Guard.up, "and it didn't come back up")
		key(false) P.run(0.3)
		want(not Guard.up and not me.guarding, "let go, and it's still up")
		-- held after a shove at somebody
		w = meet("resident", 3.6)
		Brain.pin(w)
		P.run(0.2)
		key(true) P.run(0.1)
		want(Hands.shoving > 0, "shoves first")
		P.run(0.6)
		want(Guard.up, "then it's up")
		key(false) P.run(0.3)
	elseif part == "double" then
		-- what your next one does to one that's been turned
		for _, name in { "crowbar", "axe" } do
			tool(name)
			local res = {}
			for _, turned in { false, true } do
				local w = meet("resident", 3.8)
				w.cool = 0
				if turned then
					till(w, 0.15)
					key(true) P.run(0.05) key(false)
				else
					Brain.pin(w)
					w.sure = 1
					P.run(0.5)
				end
				local hp, from = w.hp, P.clock
				P.run(0.06)
				e:button(1, true) P.run(0.08) e:button(1, false)
				local at
				for _ = 1, 70 do P.run(1 / 60) if w.hp < hp then at = P.clock - from break end end
				table.insert(res, string.format("%s: %.0f after %.2f s", turned and "turned" or "standing", hp - w.hp, at or -1))
			end
			P.say(name, table.concat(res, "; "))
		end
	elseif part == "crowd" then
		-- two at once, either side of you
		tool("crowbar")
		clean() well()
		P.put(X, Z)
		Body.yaw = 0
		local list = {}
		for _, x in { -1.8, 1.8 } do
			local w = Brain.spawn("resident", "resident_logger", Body.feet + V.new(x, 0, -3.2), V.new(0, 0, 1), "hunt")
			w.prey, w.sure, w.seen, w.cool = e.player, 1, 0, 0
			table.insert(list, w)
		end
		local hp, was = me.hp, nil
		for _ = 1, 60 * 12 do
			P.run(1 / 60)
			-- (you turn to face whichever's nearest, as anybody would)
			local near
			for _, w in list do if not near or (w.pos - Body.feet).Magnitude < (near.pos - Body.feet).Magnitude then near = w end end
			for _, w in list do local l = Herd.left(w.id) if l and l > -0.1 then near = w end end
			local d = near.pos - Body.feet
			local off = (math.atan2(-d.X, -d.Z) - Body.yaw + math.pi) % (2 * math.pi) - math.pi
			Body.yaw += math.clamp(off, -5 / 60, 5 / 60)
			local now = me.hp
			if now < (was or hp) then P.say(string.format("   hurt %.0f. off %.1f up %.2f flail %.2f shoving %.2f effort %.2f", (was or hp) - now, off, Hands.up, Hands.flail, Hands.shoving, Body.effort)) end
			was = now
			if Guard.now and not Input.down.shove then
				local n = Guard.turned
				key(true) P.run(0.05) key(false)
				P.say(string.format("   pressed: %s. %s", Guard.turned > n and "turned" or "no", table.concat((function() local t = {} for _, w in list do table.insert(t, w.state) end return t end)(), " ")))
			end
		end
		P.say(string.format("two of them, twelve seconds, turning whatever could be turned: %d turned, %.0f lost", Guard.turned, hp - me.hp))
	elseif part == "thumb" then
		-- the button itself: it lights up when there's something to catch, and says what it's doing
		local thumb = P.finger(7)
		local function shove(down)
			local f = e.wrap(e.player.PlayerGui.Touch.shove)
			if down then P.down(thumb, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2) else P.up(thumb) end
		end
		local function says() return e.player.PlayerGui.Touch.shove:FindFirstChildOfClass("TextLabel").Text end
		tool("crowbar")
		clean()
		P.down(thumb, 300, 200) P.run(0.05) P.up(thumb) P.run(0.3)
		want(Input.device == "touch", "that's not a thumb")
		local lit, first, n = 0, nil, 0
		for try = 1, 4 do
			local w = meet("resident", 3.6)
			w.cool = 0
			P.run(0.4)
			if try == 1 then P.say("near one, it says", says()) P.shot("near one", 60) end
			-- only when it lights up, and as slow as people are
			local at
			for _ = 1, 60 * 6 do
				P.run(1 / 60)
				if Guard.now then at = Herd.left(w.id) break end
			end
			if at then
				lit += 1
				first = first or at
				if try == 1 then P.run(0.05) P.shot("now", 60) end
				P.run(0.17)
				local hp, k = me.hp, Guard.turned
				shove(true) P.run(0.06) shove(false)
				P.run(0.5)
				if Guard.turned > k and me.hp == hp then n += 1 end
			end
		end
		P.say(string.format("lit %d of 4 times, %.2f s before it lands; pressed a fifth of a second later: %d turned", lit, first or -1, n))
		want(lit == 4 and n >= 3, "too quick for a thumb")
		-- held
		clean() well()
		P.run(0.6)
		local w = meet("resident", 7)
		Brain.pin(w)
		P.run(0.2)
		shove(true) P.run(0.6)
		want(Guard.up and says() == "BLOCK", "held, and it says", says())
		P.shot("held", 60)
		shove(false) P.run(0.3)
		want(not Guard.up, "still up")
	elseif part == "died" then
		tool("hatchet")
		meet("resident", 12) clean()
		key(true) P.run(0.6)
		want(Guard.up, "their arms aren't up to begin with")
		People.hurt(me, 500, me.pos + V.new(0, 0, -3), "claw")
		P.run(0.4) key(false) P.run(9)
		me = People.all[e.player]
		want(me.alive and not Guard.up, "haven't come round, with their arms down")
		tool("hatchet")
		local held = Guarding.stopped
		for _ = 1, 3 do
			local w = meet("resident", 3.6)
			w.cool = 0
			for _ = 1, 360 do P.run(1 / 60) if me.hp < 100 then break end end
			P.say(string.format("arms down, and it hit for %.0f; %d of them blocked", 100 - me.hp, Guarding.stopped - held))
			want(me.hp < 100, "it never hit")
		end
		want(Guarding.stopped == held, "blocked with their arms down")
	elseif part == "gate" then
		-- something running at you, and something that's got hold of you: nothing stops those
		tool("crowbar")
		for _, up in { false, true } do
			local w = meet("crusted", 15)
			w.rush = 0
			local hp, from, ran = me.hp, Body.feet, false
			if up then key(true) end
			for _ = 1, 60 * 8 do
				P.run(1 / 60)
				if w.state == "charge" then ran = true end
				want(not (ran and Guard.now), "it says to block a charge")
				if me.hp < hp then break end
			end
			P.run(0.1)
			P.say(string.format("a charge, with your arms %s: charged %s, lost %.0f", up and "up" or "down", tostring(ran), hp - me.hp))
			want(ran and hp - me.hp > w.k.damage * Brain.aggression * Brain.harm * 0.7, "that ought to have flattened you")
			key(false)
			P.run(0.5)
		end
		for _, how in { "snatch", "drag", "press" } do
			local w = meet("wendigo", 6)
			Brain.pin(w)
			key(true) P.run(0.6)
			want(Guard.up, "not up")
			e.cx = "server"
			local hp = me.hp
			Brain.hurt(e.player, w, 12, w.pos, how)
			P.run(0.5)
			P.say(how, "lost", hp - me.hp)
			want(hp - me.hp > 8, "that got stopped")
			key(false) P.run(0.3)
		end
	elseif part == "door" then
		-- in a doorway, with it on the other side of it
		tool("crowbar")
		local Openings = P.server("Openings")
		local s = Openings.by[101]
		local way = P.server("World").houses[1]
		local at, out = s.o.pos, (s.o.normal * V.new(1, 0, 1)).Unit
		if (at + out - way.Position).Magnitude < (at - way.Position).Magnitude then out = -out end
		e.cx = "server"
		P.put((at - out * 3).X, (at - out * 3).Z)
		P.run(0.3)
		if Openings.shut(s) then e:say(e:require(rs.Shared.Net, "server").Act, "door", 101, 1, 1) P.run(1) end
		P.say("door open", not Openings.shut(s), "outwards is", out)
		local n = { nothing = 0, held = 0, caught = 0 }
		for _, how in { "nothing", "held", "caught" } do
			for try = 1, 3 do
				clean() well()
				local here = at - out * (1 + 0.6 * try)
				P.put(here.X, here.Z)
				Body.yaw, Body.pitch = math.atan2(-out.X, -out.Z), 0
				P.run(0.1)
				local w = Brain.spawn("resident", "resident_logger", at + out * 2.2, -out, "hunt")
				w.prey, w.sure, w.seen, w.cool = e.player, 1, 0, 0
				if how == "held" then key(true) P.run(0.3) end
				local hp, k = me.hp, Guard.turned
				local got = till(w, if how == "caught" then 0.15 else 0.02, 3)
				if how == "caught" and got then key(true) P.run(0.05) key(false) end
				P.run(0.6)
				local lost = hp - me.hp
				key(false)
				P.say(how, try, got and "" or "(never swung)", "lost", lost, "it's at", (w.pos - at):Dot(out), "you're at", (Body.feet - at):Dot(out))
				if got and ((how == "nothing" and lost > 10) or (how == "held" and lost > 0 and lost < 10) or (how == "caught" and lost == 0 and Guard.turned > k)) then n[how] += 1 end
			end
		end
		P.say("in a doorway:", n.nothing, "hurt,", n.held, "held off,", n.caught, "caught, of three each")
		want(n.held == 3 and n.caught == 3, "a doorway gets in the way of it")
	elseif part == "friend" then
		-- somebody else with it up, from over here; and theirs doesn't light up for yours
		local Others, Net = P.client("Others"), e:require(rs.Shared.Net, "server")
		tool("crowbar")
		clean()
		local mate = e:join2("Friend")
		e.toMate = function(name, ...)
			local _, what = ...
			if name == "Crew" and typeof(what) == "buffer" then e:say2(Net.Crew, what) end
		end
		e:say2(Net.Report, "ready")
		P.run(0.6)
		local other = People.all[mate]
		People.give(other, "crowbar", 1, 1)
		local CF = P.CF
		local function follow()
			local at = Body.feet + V.new(-1.4, 0, -6)
			other.root.CFrame = CF.new(at.X, P.Land.height(at.X, at.Z) + 2.95, at.Z) * CF.Angles(0, 2.6, 0)
		end
		P.run(1.2, follow)
		P.shot("a friend", 60)
		key(true) P.run(0.6, follow)
		P.shot("a friend with it up", 60)
		key(false) P.run(0.4, follow)
		local w = Brain.spawn("resident", "resident_logger", other.pos + V.new(0, 0, -3.4), V.new(0, 0, 1), "hunt")
		w.prey, w.sure, w.seen, w.cool = mate, 1, 0, 0
		local lit, hp = 0, other.hp
		e.toMate = nil
		other.bornAt = -100
		for _ = 1, 60 * 4 do
			P.run(1 / 60, follow)
			if Guard.now then lit += 1 end
			if other.hp < hp then break end
		end
		P.say("they were hit for", hp - other.hp, "and yours lit up", lit, "frames")
		want(other.hp < hp, "nobody hit them")
	elseif part == "open" then
		-- what being turned aside looks like, from over there
		tool("crowbar")
		for _, kind in { "fresh", "resident", "crusted", "doorman" } do
			local w = meet(kind, GAP[kind] or 3.6)
			w.cool = 0
			local function from(note)
				local at = Herd.all[w.id].pos + V.new(0, 3.4, 0)
				P.shots:take(Look(at + V.new(6.5, 1.4, 5), at), 60, kind .. " " .. note, 60, P.sea())
			end
			if till(w, 0.12) then
				from("swinging")
				key(true) P.run(0.05) key(false)
				for _, t in { 0.1, 0.2, 0.4, 0.5 } do P.run(t) from("+" .. t) end
			end
		end
	elseif part == "looks" then
		for _, name in { "crowbar", "gun38", "gun12", "rifle", "bow" } do
			tool(name)
			local w = meet("resident", 5)
			Brain.pin(w)
			P.run(0.5)
			Body.yaw, Body.pitch = 0, -0.02
			P.shot(name .. " as it was", 60)
			P.put(X, Z + 4)
			key(true) P.run(0.55)
			P.put(X, Z)
			P.run(0.1)
			P.shot(name .. " held up" .. (Guard.up and "" or " (not up)"), 60)
			key(false)
			w = meet("resident", 3.6)
			w.cool = 0
			if till(w, 0.12) then
				key(true)
				for i = 1, 4 do P.run(0.06) P.shot(string.format("%s turned +%.2f", name, i * 0.06), 60) if i == 1 then key(false) end end
				P.run(0.25)
				P.shot(name .. " wide open", 60)
			end
		end
	end
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
