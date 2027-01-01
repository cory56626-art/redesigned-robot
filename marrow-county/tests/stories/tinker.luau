-- somebody who makes whatever they're offered: at the bench, on what's bolted to it, and out of their hands, with anything
-- anywhere on them. If the screen says it can be done then it's done; it costs what it said, it's what it said, it's put
-- where there's a place for it, and nothing else about them has changed. SEED; JOBS: how many; TRACE=1: every one of them
local process = require("@lune/process")
return function(P)
	local e, V = P.e, P.V
	local People, Brain, Director = P.server("People"), P.server("Brain"), P.server("Director")
	local Shared = e.game:GetService("ReplicatedStorage").Shared
	local function shared(name) return e:require(Shared[name], "server") end
	local Items, Outfit, Net = shared("Items"), shared("Outfit"), shared("Net")
	-- (what's on offer goes by what the screen makes of it)
	local Craft, Fittings, Out = e:require(Shared.Craft, "client"), e:require(Shared.Fittings, "client"), e:require(Shared.Outfit, "client")
	local Interact, Worn = P.client("Interact"), P.client("Worn")
	local Skills = e:require(Shared.Skills, "client")
	local Grades, GradesS = e:require(Shared.Grades, "client"), shared("Grades")
	local SEED, JOBS = tonumber(process.env.SEED) or 1, tonumber(process.env.JOBS) or 300
	local s = SEED * 7919 + 13
	local function rnd() s = (s * 48271) % 2147483647 return s / 2147483647 end
	local function int(a, b) return a + math.floor(rnd() * (b - a + 1)) % (b - a + 1) end
	local function pick(t) return t[int(1, #t)] end
	local bad, kinds = 0, {}
	local me = People.all[e.player]
	Director.calm = true
	for _, w in Brain.all do Brain.remove(w) end
	Brain.still = true
	local bench
	for _, b in e.game:GetService("CollectionService"):GetTagged("Use") do
		if b:GetAttribute("Use") == "bench" and (b.Position - V.new(49, 16, -17)).Magnitude < 12 then bench = b end
	end
	local spot = bench.Position + bench.CFrame.LookVector * 2.6
	local function stand() P.put(spot.X, spot.Z) P.face(bench.Position - V.new(0, .3, 0)) end
	stand() P.run(0.6)

	local TOOLS, THINGS = {}, {}
	for name, x in Items.all do
		if x.kind == "tool" and name ~= "fists" then table.insert(TOOLS, name)
		elseif (x.kind == "supply" or x.kind == "plank") and me.counts[name] ~= nil then table.insert(THINGS, name) end
	end
	table.sort(TOOLS) table.sort(THINGS)
	local WORK = { "bow", "backedbow", "gun38", "pipe38", "crossbow", "pickaxe", "haft", "leg", "pipe", "pole", "bat" }
	for _, n in TOOLS do if Items.all[n].gun and Items.all[n].gun.fault then table.insert(WORK, n) table.insert(WORK, n) end end
	local function grade(n)
		if rnd() < 0.4 then return nil end
		local s = tostring(int(1, 4))
		for _, x in GradesS.goes(n) do if rnd() < 0.3 and GradesS.used(s) < GradesS.ROOM[GradesS.read(s)] then s ..= x.letter end end
		return GradesS.sane(n, s)
	end
	local function kit()
		me.outfit = {}
		if rnd() < 0.6 then me.outfit.belt = { name = "toolbelt", wear = 1 } end
		if rnd() < 0.5 then me.outfit.back = { name = "rucksack", wear = 1 } end
		if rnd() < 0.6 then me.outfit.strap = { name = "sling", wear = 1 } end
		me.slots, me.spare, me.counts = {}, {}, table.clone(me.counts)
		for i = 1, Outfit.SLOTS do
			local n = pick(if rnd() < 0.6 then WORK else TOOLS)
			if rnd() < 0.75 and Outfit.fits(me.outfit, i, n) then
				local g = Items.all[n].gun
				me.slots[i] = People.tool(n, int(5, 100) / 100, if g then int(0, g.holds) elseif Items.all[n].made then int(1, 4) elseif n == "backedbow" then int(0, 31) else nil, grade(n))
			end
		end
		for k in me.counts do me.counts[k] = 0 end
		Outfit.pockets(me.counts, me.outfit, me.spare, me.sk.slots)
		for _ = 1, 24 do local k = pick(THINGS) if k ~= "wovenpack" and k ~= "quiver" then me.counts[k] = math.min(Items.limit(k, me.counts), int(1, 12)) end end
		me.hand = int(0, 9)
		People.sendOutfit(me, "back")
		P.run(0.1)
	end
	local function tool(t) return string.format("%s %.2f %s%s", t.name, t.wear, tostring(t.load or 0), if t.kit then " " .. t.kit else "") end
	-- everything about them, but for who made it
	local function all()
		local out = { counts = table.clone(me.counts), slots = {}, wear = {} }
		for i, t in me.slots do out.slots[i] = { name = t.name, wear = t.wear, load = t.load, kit = t.kit, all = tool(t) .. (if t.mate then " + " .. tool(t.mate) else "") } end
		local function wear(w) out.wear[w.name] = (out.wear[w.name] or 0) + 1 end
		for _, w in me.outfit do wear(w) end
		for _, w in me.spare do wear(w) end
		P.server("Home").lying(function(x, name, n)
			if Items.all[name] and (x.Position - me.pos).Magnitude < 9 then
				if Items.all[name].kind == "wear" then out.wear[name] = (out.wear[name] or 0) + n
				elseif Items.all[name].kind == "tool" then table.insert(out, name)
				else out.counts[name] = (out.counts[name] or 0) + n end
			end
		end)
		return out
	end
	local last = ""
	local function wrong(what)
		bad += 1
		if bad <= 14 then P.say("WRONG:", what, "|", last) end
	end
	local function check(was, cost, gives, count, at, what)
		local now = all()
		local owed = table.clone(was.counts)
		for _, c in cost do owed[c.name] = (owed[c.name] or 0) - c.count end
		local x = Items.all[gives]
		local isTool = x and x.kind == "tool"
		if x and not isTool and x.kind ~= "wear" then owed[gives] = (owed[gives] or 0) + count end
		-- (what was on it and won't go on what it's turned into comes back to you)
		local old = if at then was.slots[at] else nil
		if isTool and old and not what.salvage and not what.kit then
			for _, c in GradesS.left(old.kit, gives) do owed[c.name] = (owed[c.name] or 0) + c.count end
		end
		if what.back then owed[what.back.name] = (owed[what.back.name] or 0) + what.back.count end
		local off = {}
		for k, n in now.counts do if n ~= (owed[k] or 0) then table.insert(off, string.format("%s %d, and it should be %d", k, n, owed[k] or 0)) end end
		for k, n in owed do if n ~= 0 and now.counts[k] == nil then table.insert(off, k .. " gone") end end
		if x and x.kind == "wear" and (now.wear[gives] or 0) ~= (was.wear[gives] or 0) + 1 then table.insert(off, "no " .. gives) end
		local seen = 0
		-- (made across your back, and too short for it: wherever there was room, or at your feet)
		if isTool and at and not what.salvage and not Outfit.fits(me.outfit, at, gives) then
			local to = nil
			for _, i in Outfit.ORDER do if i ~= at and not was.slots[i] and Outfit.fits(me.outfit, i, gives) then to = i break end end
			if now.slots[at] then table.insert(off, `{now.slots[at].name} still in place {at}`) end
			if to then at = to elseif now[1] == gives then table.remove(now, 1) at = 0 isTool = false end
		end
		for i = 1, Outfit.SLOTS do
			local a, b = was.slots[i], now.slots[i]
			if i == at then
				if isTool and not what.salvage and (not b or b.name ~= gives) then table.insert(off, `no {gives} in place {i}, but {if b then b.name else "nothing"}`) end
				if isTool and not what.salvage and b then
					local hope = if what.kit then GradesS.sane(gives, what.kit) elseif what.quiet then GradesS.with(gives, old and old.kit, "quiet") elseif old then GradesS.sane(gives, old.kit) else b.kit
					if b.kit ~= hope then table.insert(off, `it's {b.kit}, and it should be {hope}`) end
				end
				if what.salvage and b then table.insert(off, "still got " .. b.name) end
			elseif (a and a.all) ~= (b and b.all) then
				if isTool and not at and not a and b and b.name == gives then seen += 1 else table.insert(off, `place {i} was {if a then a.all else "empty"}, and it's {if b then b.all else "empty"}`) end
			end
			if b and not Outfit.fits(me.outfit, i, b.name) then table.insert(off, `a {b.name} in place {i}, where it won't go`) end
		end
		if isTool and not at and seen ~= 1 then table.insert(off, `{seen} of {gives} made`) end
		if #now > 0 then table.insert(off, "on the floor: " .. table.concat(now, ", ")) end
		for k, n in me.counts do if n > 0 and n > Items.limit(k, me.counts) then table.insert(off, `{n} of {k}, and there's room for {Items.limit(k, me.counts)}`) end end
		if #off > 0 then wrong(table.concat(off, "; ")) end
	end
	local ticket, tally = 1000, {}
	local function sweep()
		local gone = {}
		P.server("Home").lying(function(x) if (x.Position - me.pos).Magnitude < 14 then table.insert(gone, x) end end)
		for _, x in gone do x:Destroy() end
	end
	local done = 0
	for round = 1, 4000 do
		if done >= JOBS then break end
		kit() stand() sweep()
		me.known.xp.hands = pick({ 0, 60, 300, 900 })
		me.hp, me.bleed, me.food, me.water, me.sk.secs, me.sk.keep = 100, 0, 1, 1, 0.05, 0
		local mask = if rnd() < 0.7 then 15 else int(0, 15)
		bench:SetAttribute("Fittings", mask)
		for _, m in bench:GetChildren() do if m:IsA("Model") then m:Destroy() end end
		P.run(1.05)
		-- what's on offer
		local offer = {}
		local bag = Interact.bag
		for _, i in Worn.places() do
			for tie = 1, #Craft.TIES do
				local t = bag.tools[i]
				for _, j in Craft.jobs(if t and t.name ~= "" then t else nil, bag.counts, tie) do
					if j.ok and rnd() < 0.8 and not (j.tray and not Fittings.has(bench, Fittings.by.tray)) and (tie == 1 or j.load == tie) then table.insert(offer, { kind = "bench", slot = i, job = j, tie = tie, name = "bench " .. j.id .. (if t and t.name ~= "" then " " .. t.name else "") }) end
				end
			end
		end
		for _, i in Worn.places() do
			local t = bag.tools[i]
			for _, j in Grades.jobs(if t and t.name ~= "" and not t.mate then t else nil, bag.counts, Skills.rank(me.known.xp.hands or 0), Fittings.has(bench, Fittings.by.tray)) do
				if j.ok then table.insert(offer, { kind = "better", slot = i, job = j, tie = 1, name = "better " .. j.id .. (if j.off then " off" else "") }) end
			end
		end
		for _, f in Fittings.all do
			local fit = not Fittings.has(bench, f)
			local n = Fittings.maximum(f, fit, bag.counts, bag.tools, bag.more)
			if n > 0 then table.insert(offer, { kind = if fit then "fit" else "make", f = f, job = if fit then f.fit else f.make, name = (if fit then "fit " else "make ") .. f.id }) end
		end
		for _, h in Craft.HAND do
			local j = Craft.plan(h.id, bag.counts)
			if h.id ~= "campfire" and h.id ~= "metal" and not Craft.blocked(j, bag.counts, Out.vacant(bag.tools, bag.more, j.gives), bag.tools, false, true) then table.insert(offer, { kind = "hand", job = j, name = "hand " .. j.id }) end
		end
		for _, i in Worn.places() do
			local t = me.slots[i]
			local to = if t then Craft.tape(t) else nil
			if to and bag.counts.tape > 0 then table.insert(offer, { kind = "tape", slot = i, job = { cost = { { name = "tape", count = 1 } }, gives = t.name }, name = "tape " .. t.name }) end
		end
		-- the ones there've been fewest of, first
		if #offer == 0 then continue end
		for _, o in offer do o.by = rnd() end
		table.sort(offer, function(a, b) local x, y = tally[a.name] or 0, tally[b.name] or 0 return if x ~= y then x < y else a.by < b.by end)
		local o = offer[int(1, math.min(#offer, 3))]
		local j = o.job
		done += 1
		tally[o.name] = (tally[o.name] or 0) + 1
		kinds[o.kind] = (kinds[o.kind] or 0) + 1
		last = string.format("%s, in place %s, holding %d", o.name, tostring(o.slot), me.hand)
		if process.env.TRACE then P.say(last) end
		if o.kind == "tape" then e:say(Net.Act, "equip", o.slot) P.run(0.1) end
		local was = all()
		ticket += 1
		if o.kind == "bench" and Craft.timed(j) then
			e:say(Net.Act, "service", ticket, bench, o.slot, j.id, Interact.bag.revision)
			P.run(j.secs * 0.05 + 0.15)
			e:say(Net.Act, "workshop", "finish", ticket)
		elseif o.kind == "bench" or o.kind == "better" then e:say(Net.Act, "work", bench, o.slot, j.id, o.tie)
		elseif o.kind == "hand" then e:say(Net.Act, "hand", j.id)
		elseif o.kind == "tape" then e:say(Net.Act, "tape")
		else
			e:say(Net.Act, "workshop", o.kind, ticket, bench, o.f.id)
			P.run(j.secs * 0.05 + 0.15)
			e:say(Net.Act, "workshop", "finish", ticket)
		end
		P.run(0.2)
		if o.kind == "fit" then
			if not Fittings.has(bench, o.f) then wrong("it isn't there") end
			check(was, j.cost, "", 0, nil, {})
		else
			check(was, j.cost, j.gives, j.count or 1, o.slot, { back = j.back, salvage = j.salvage, kit = j.kit, quiet = j.id == "suppress" })
		end
	end
	local names, k = 0, {}
	for _ in tally do names += 1 end
	for name, n in kinds do table.insert(k, name .. " " .. n) end
	table.sort(k)
	P.say(done, "jobs,", names, "different ones:", table.concat(k, ", "))
	if process.env.TALLY then local t = {} for a, n in tally do table.insert(t, a .. " " .. n) end table.sort(t) P.say(table.concat(t, "; ")) end
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
