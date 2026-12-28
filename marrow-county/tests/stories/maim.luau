-- where it lands. PART=arms: how many it takes, and what they can do without; PART=legs: down on it, and slow after;
-- PART=looks: what it looks like, from over there
local process = require("@lune/process")
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local Body, Herd = P.client("Body"), P.client("Herd")
	local People, Brain, Director = P.server("People"), P.server("Brain"), P.server("Director")
	local Net = e:require(e.game:GetService("ReplicatedStorage").Shared.Net, "server")
	local me = People.all[e.player]
	local part = process.env.PART or "arms"
	local bad = 0
	local function want(ok, ...) if not ok then bad += 1 P.say("WRONG:", ...) end end
	Director.calm = true
	local LOOKS = { fresh = "fresh_denim", resident = "resident_logger", crusted = "crusted_miller", doorman = "doorman", searcher = "searcher" }
	local function well() me.hp, me.bleed, me.arm, me.bornAt, me.graced = 100, 0, 0, P.clock - 9, 0 end
	local function meet(kind, gap)
		for _, w in Brain.all do Brain.remove(w) end
		well()
		P.put(18, 330)
		Body.yaw, Body.pitch = 0, 0
		local at = Body.feet + V.new(0, 0, -gap)
		local w = Brain.spawn(kind, LOOKS[kind], V.new(at.X, P.Land.height(at.X, at.Z), at.Z), V.new(0, 0, 1), "hunt")
		w.prey, w.sure, w.seen = e.player, 1, 0
		return w
	end
	-- the way the server hears of a blow
	local function hit(w, where, power, n)
		e.cx = "server"
		me.pos = e.player.Character.HumanoidRootPart.Position
		e:say(Net.Act, "hit", w.id, where, power or 0.8, V.new(0, 0, -1), n)
		P.run(0.25)
	end
	People.give(me, "crowbar", 1, 1)
	P.run(1)
	if part == "arms" then
		for _, kind in { "fresh", "resident", "crusted", "searcher", "doorman" } do
			local w = meet(kind, 4)
			Brain.pin(w)
			P.run(0.4)
			local n = 0
			while w.arms[2] < 1 and n < 12 and not w.dead do hit(w, "armR") n += 1 end
			P.say(string.format("%s: right arm after %d with a crowbar, %.0f of %.0f left in it, %s", kind, n, w.hp, w.k.hp, w.state))
			local o = Herd.all[w.id]
			if kind == "doorman" then want(Brain.useless(w) == 0, "a crowbar oughtn't to do that to a Doorman")
			elseif not w.dead then
				want(o.maim and o.maim[2] and not o.maim[1] and o.w.arms[2].limp > 0.95 and o.w.arms[1].limp < 0.9, "it doesn't show")
				-- and what a blow from it's worth now
				local got = {}
				for arms = 1, 2 do
					w.arms[1] = if arms == 2 then 1 else 0
					well()
					w.state, w.t, w.cool = "hunt", 0, 0
					w.pos = Body.feet + V.new(0, 0, -3.4)
					Brain.wind(w)
					P.run(1.6)
					table.insert(got, 100 - me.hp)
				end
				local full = w.k.damage * Brain.aggression * Brain.harm
				P.say(string.format("   hurts you %.0f with both, %.0f with one, %.0f with neither", full, got[1], got[2]))
				want(got[1] > 0 and got[1] < full * 0.75 and got[2] < got[1] * 0.6, "that's not much of a difference")
			end
		end
	elseif part == "legs" then
		for _, kind in { "fresh", "resident", "crusted" } do
			local w = meet(kind, 34)
			local function pace()
				local a, top = w.pos, 0
				for _ = 1, 40 do P.run(0.05) top = math.max(top, w.vel.Magnitude) w.seen, w.sure, w.prey = 0, 1, e.player end
				return top
			end
			P.run(0.5)
			local before = pace()
			w.pos = Body.feet + V.new(0, 0, -4)
			Brain.pin(w)
			P.run(0.3)
			local n = 0
			while w.state ~= "down" and n < 12 and not w.dead do hit(w, "legL") n += 1 end
			P.say(string.format("%s: down after %d to the leg, lame %s, %.0f of %.0f left in it", kind, n, tostring(w.lame), w.hp, w.k.hp))
			if kind ~= "crusted" then want(w.lame or w.dead, "it's not lame") end
			if not w.dead then
				for _ = 1, 160 do P.run(0.05) if w.state ~= "down" and w.state ~= "rise" then break end end
				w.pos = Body.feet + V.new(0, 0, -30)
				w.state = "hunt"
				local after = pace()
				P.say(string.format("   it could do %.1f; now it's %.1f", before, after))
				if w.lame then want(after < before * 0.65, "it's no slower") end
			end
		end
	else
		for _, kind in { "resident", "fresh" } do
			local w = meet(kind, 4)
			Brain.pin(w)
			P.run(0.4)
			local function from(note)
				local at = Herd.all[w.id].pos + V.new(0, 3.2, 0)
				P.shots:take(CF.lookAt(at + V.new(3.6, 0.6, 6.4), at), 60, kind .. " " .. note, 60, P.sea())
			end
			from("as it was")
			w.arms[2] = 1 P.run(0.5) from("one arm")
			w.state, w.t, w.cool = "hunt", 0, 0
			w.pos = Body.feet + V.new(0, 0, -3.6)
			Brain.wind(w) P.run(w.k.wind - 0.1) from("one arm, swinging")
			w.arms[1] = 1 P.run(1.5) from("neither")
			w.pos = Body.feet + V.new(0, 0, -14)
			w.lame, w.limp = true, 0.85
			w.state = "hunt"
			for i = 1, 3 do for _ = 1, 6 do P.run(0.05) w.seen, w.sure, w.prey = 0, 1, e.player end from("coming " .. i) end
		end
	end
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
