-- one that doesn't know you're there. PART=kinds: each sort, with each sort of thing; PART=refuse: when you can't;
-- PART=sneak: whether you can get there at all, low and slow, or walking, or at a run; PART=looks; PART=morning; TOUCH=1
local process = require("@lune/process")
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local Body, Herd, Hands, Touch, Take, Input = P.client("Body"), P.client("Herd"), P.client("Hands"), P.client("Touch"), P.client("Takedown"), P.client("Input")
	local People, Brain, Director, Coroner, Noise = P.server("People"), P.server("Brain"), P.server("Director"), P.server("Coroner"), P.server("Noise")
	local me = People.all[e.player]
	local part, touch = process.env.PART or "kinds", process.env.TOUCH == "1"
	local bad = 0
	local function want(ok, ...) if not ok then bad += 1 P.say("WRONG:", ...) end end
	Director.calm = true
	local LOOKS = { fresh = "fresh_denim", resident = "resident_logger", crusted = "crusted_miller", doorman = "doorman", searcher = "searcher", dowser = "dowser" }
	local loudest = 0
	local emit = Noise.emit
	local feel = Brain.feel
	Brain.feel = function(w, from, strength, who) if process.env.FEEL and strength > 1 then P.say("  felt", w.kind, w.state, string.format("%.1f", strength), tostring(who), (from - w.pos).Magnitude, me.vel.Magnitude) end return feel(w, from, strength, who) end
	Noise.emit = function(at, level, c, who, kind, ...) loudest = math.max(loudest, level) if process.env.TRACE then P.say("    noise", kind, math.floor(level), who and "you" or "") end return emit(at, level, c, who, kind, ...) end
	local function alive()
		local n = 0
		for _, w in Brain.all do if not w.dead and not w.companion then n += 1 end end
		return n
	end
	-- its back to you, gap away
	local function meet(kind, gap, state, face)
		for _, w in Brain.all do Brain.remove(w) end
		me.hp, me.bleed, me.bornAt, me.graced = 100, 0, P.clock - 9, 0
		P.put(18, 330)
		Body.yaw, Body.pitch = 0, 0
		P.run(0.5)
		local at = Body.feet + V.new(0, 0, -gap)
		local w = Brain.spawn(kind, LOOKS[kind], V.new(at.X, P.Land.height(at.X, at.Z), at.Z), face or V.new(0, 0, -1), state or "wander")
		if kind == "dowser" then w.state, w.mood, w.t, w.burst = "curious", "curious", 0, 99 end -- (stood listening. Otherwise it's off to somewhere else directly, and as like as not that's you)
		return w
	end
	local function press()
		if touch then
			local f = e.wrap(e.player.PlayerGui.Touch.use)
			local t = P.finger(7)
			P.down(t, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2) P.run(0.08) P.up(t)
		else
			P.click(1, 0.08)
		end
	end
	local function give(tool)
		for i = 1, 4 do me.slots[i] = nil end
		me.hand = 1
		if tool ~= "fists" then People.give(me, tool, 1, 1) end
		People.sendBag(me)
		P.run(0.8)
	end
	if part ~= "sneak" then P.tap("C") P.run(0.4) end
	if part == "kinds" then
		local Items = e:require(e.game:GetService("ReplicatedStorage").Shared.Items, "server")
		local Moves = e:require(e.game:GetService("ReplicatedStorage").Shared.Moves, "server")
		local list, darts = {}, {}
		for name, item in Items.all do
			if item.kind == "tool" and name ~= "fists" then
				if Moves.family(item) == "dart" then table.insert(darts, name) end
			end
		end
		table.sort(darts)
		P.say("short blades: " .. table.concat(darts, " "))
		for _, tool in { darts[1] or "machete", "crowbar", "axe", "stonespear", "fists", "machete" } do
			local ok = pcall(give, tool)
			if not ok then P.say("(no " .. tool .. ")") continue end
			for _, kind in if process.env.KIND then { process.env.KIND, process.env.KIND } else { "fresh", "resident", "dowser", "searcher" } do
				local w = meet(kind, 3)
				local other = Brain.spawn("fresh", "fresh_denim", w.pos + V.new(16, 0, -10), V.new(1, 0, 0), "wander")
				other.k = table.clone(other.k) other.k.sight = 0
				w.burst, w.t = 9, 0
				for _ = 1, 12 do P.run(0.03) w.vel = V.zero end
				local label = Touch.useLabel
				local sure = true
				if sure then want(Take.mark == w.id, tool, kind, "it isn't offered", tostring(Take.mark), w.state, w.sure) end
				loudest = 0
				local t = P.clock
				press()
				local secs
				for _ = 1, 60 do P.run(0.05) if process.env.TRACE then P.say("  ", w.state, w.mood, "busy", tostring(Take.busy), "numb", w.numb, string.format("%.1f off, sure %.2f, cool %.2f", (w.pos - me.pos).Magnitude, w.sure, w.cool)) end if w.dead then secs = P.clock - t break end end
				P.run(0.5)
				local o = Herd.all[w.id]
				P.say(string.format("%s on a %s: %q, dead in %s, loudest %d, the other one %s (%.2f sure), hp %d", tool, kind, label, secs and string.format("%.2f", secs) or "NEVER", loudest, other.state, other.sure, me.hp))
				if sure then want(secs and secs < 1.9, tool, kind, "it isn't dead", w.state) end
				want(not w.dead or not o or o.dead, "it doesn't look it")
				want(Hands.ending == nil, "your hands are still at it")
				want(not sure or other.state ~= "hunt" or tool == "fists" or tool == "crowbar", "the other one heard that")
				if touch then break end
			end
		end
	elseif part == "refuse" then
		give("machete")
		local function none(what, w)
			P.run(0.4)
			want(Take.mark == nil, what, "it's offered", w and w.state, w and w.sure)
			P.say(what .. ": " .. tostring(Take.mark) .. " " .. tostring(w and w.state))
		end
		none("a Doorman", meet("doorman", 4))
		none("a Crusted", meet("crusted", 3.4))
		local w = meet("fresh", 3, "wander", V.new(0, 0, 1)) none("from in front", w)
		w = meet("fresh", 3, "hunt") w.prey, w.sure = e.player, 1 none("one that's after you", w)
		w = meet("fresh", 7) none("too far off", w)
		-- and the server won't be told otherwise
		local Net = e:require(e.game:GetService("ReplicatedStorage").Shared.Net, "server")
		w = meet("fresh", 3, "wander", V.new(0, 0, 1))
		P.run(0.1)
		e:say(Net.Act, "take", w.id) P.run(1) e:say(Net.Act, "finish", w.id) P.run(0.3)
		want(not w.dead, "it took it from in front")
		w = meet("fresh", 3)
		P.run(0.1)
		e:say(Net.Act, "take", w.id) e:say(Net.Act, "finish", w.id) P.run(0.1)
		want(not w.dead, "and it needn't take any time")
		-- letting go of one: it gets out of it, and it knows who that was
		w = meet("fresh", 3)
		P.run(0.4) press() P.run(0.2)
		want(Take.busy == w.id, "not even started")
		Take.slipped(w.id)
		P.run(1.6)
		P.say("let go of: " .. w.state)
		want(w.state == "hunt" or w.state == "attack", "it doesn't mind")
	elseif part == "sneak" then
		give("machete")
		for _, how in { "low", "walk", "run" } do
			for _, kind in { "fresh", "resident", "dowser" } do
				local got, felt, n = 0, 0, 6
				for i = 1, n do
					local w = meet(kind, 14, "wander")
					w.target, w.burst, w.legs = nil, 30, {}
					local done
					if (how == "low") ~= (Body.crouch > 0.5) then P.tap("C") P.run(0.3) end
					for _ = 1, 160 do
						Body.yaw = math.atan2(-(w.pos - Body.feet).X, -(w.pos - Body.feet).Z)
						if Take.mark == w.id then done = true break end
						if kind == "dowser" and w.state == "curious" then w.burst = 99 end
						if w.state == "hunt" or w.state == "attack" then break end
						if ((w.pos - Body.feet) * V.new(1, 0, 1)).Magnitude > 2.6 then e:key("W", true) if how == "run" then e:key("LeftShift", true) end else e:key("W", false) end
						P.run(0.05)
					end
					e:key("W", false) e:key("LeftShift", false)
					if done then
						press() P.run(1.2)
						if w.dead then got += 1 end
					else felt += 1 end
				end
				P.say(string.format("%s, up behind a %s: %d of %d ended, %d knew", how, kind, got, n, felt))
				if how == "low" and kind ~= "dowser" then want(got >= n - 2, "you can't get near one") end
				if how == "run" then want(got <= 3, "you can just run up to them") end
			end
		end
	elseif part == "morning" then
		give("machete")
		for _ = 1, 3 do
			local w = meet("fresh", 3)
			w.burst, w.t = 9, 0 -- (or it takes it into its head to turn round)
			P.run(0.4) P.say(tostring(Take.mark), w.id, w.state, w.sure, "crouched", Body.crouch) press()
			for i = 1, 12 do P.run(0.1) if process.env.TRACE then P.say("   ", w.state, string.format("%.2f", w.sure), w.dead, "busy", tostring(Take.busy), "swing", Hands.swing and Hands.swing.phase, string.format("%.1f off", (w.pos - me.pos).Magnitude), "hp", w.hp, tostring(w.reeling)) end end
			want(w.dead, "not dead", w.state)
		end
		P.say("tally: quiet " .. tostring(Coroner.tally.quiet))
		want(Coroner.tally.quiet == 3, "he hasn't counted them")
	else
		for _, tool in { process.env.TOOL or "machete", "crowbar", "stonespear", "fists" } do
			give(tool)
			local w = meet("resident", 3.2)
			P.run(0.4)
			P.shot(tool .. ": there", 60)
			press()
			for i = 1, 6 do
				P.run(if tool == "fists" then 0.2 else 0.1)
				P.shot(tool .. " " .. i, 60)
				if i == 3 then
					local at = Herd.all[w.id].pos + V.new(0, 3.4, 0)
					P.shots:take(CF.lookAt(at + V.new(5.5, 1, 1.5), at), 60, tool .. " from the side", 60, P.sea())
				end
			end
			P.run(0.5)
			P.shot(tool .. " after", 60)
		end
	end
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
