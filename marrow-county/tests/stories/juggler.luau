-- everything you've got, thrown about: dropped, picked up, put on, taken off, swapped over, paired, into the chest and out of
-- it, and now and then dead with the lot. Nothing's ever made and nothing's ever lost by it, and it's as worn and as loaded
-- as it was. SEED; ACTS: how many; TRACE=1: every one of them. FRIEND=1: two of them at it, after the same things in the
-- same instant and through each other's packs, and one of them walks out every so often, up, down or dead, and comes back.
-- HOLD=1: into the boat's hold and out of it as well, which is everybody's; and that's written down and read back as it goes
local process = require("@lune/process")
return function(P)
	local e, V = P.e, P.V
	local People, Brain, Director, Home, Save, Packs, World, Openings = P.server("People"), P.server("Brain"), P.server("Director"), P.server("Home"), P.server("Save"), P.server("Packs"), P.server("World"), P.server("Openings")
	local Shared = e.game:GetService("ReplicatedStorage").Shared
	local Items, Outfit, Guns, Net = e:require(Shared.Items, "server"), e:require(Shared.Outfit, "server"), e:require(Shared.Guns, "server"), e:require(Shared.Net, "server")
	local Interact, Scrap = P.client("Interact"), e:require(Shared.Scrap, "server")
	local SEED, ACTS = tonumber(process.env.SEED) or 1, tonumber(process.env.ACTS) or 500
	local s = SEED * 7919 + 13
	local function rnd() s = (s * 48271) % 2147483647 return s / 2147483647 end
	local function int(a, b) return a + math.floor(rnd() * (b - a + 1)) % (b - a + 1) end
	local function pick(t) return t[int(1, #t)] end
	local bad, did = 0, {}
	local function wrong(what)
		bad += 1
		if bad > 12 then return end
		P.say("WRONG:", what)
		for i = math.max(1, #did - 3), #did do print("         " .. did[i]) end
	end
	local FRIEND, HOLD = process.env.FRIEND == "1", process.env.HOLD == "1"
	local Boat = P.server("Boat")
	if HOLD then Boat.calm = true Boat.restore({ fit = {}, name = "HER", cracks = 0, hold = {}, at = { 480, 528, 0 } }) Boat.near = function() return true end Boat.open = function() end end
	local mate = false -- whose go it is
	local function me() return People.all[if mate then e.mate else e.player] end
	Director.calm = true
	for _, w in Brain.all do Brain.remove(w) end
	-- the farmhouse is theirs, and they're at the chest in it
	Director.strike(1, 500, World.houses[1].Position)
	Director.houses[1].state = "open"
	if not Director.seal(1) then wrong("couldn't keep the house") end
	P.run(0.5)
	local chest = World.knots[1].chest
	local function stand() P.put(chest.Position.X, chest.Position.Z - 3) me().hp, me().bleed, me().food, me().water = 100, 0, 1, 1 end
	stand()
	if FRIEND then
		e.toMate = function() end
		e:join2("Friend") P.run(0.2) e:say2(Net.Report, "ready") P.run(1.5)
		assert(People.all[e.mate], "where's your friend?")
	end
	-- (nothing touches them but what's meant to: a scratched coat's another coat, as far as the ledger's concerned)
	local touch, hurt = false, People.hurt
	People.hurt = function(...) if touch then hurt(...) end end
	local function besides() -- the other one's with you
		local f = if FRIEND then People.all[e.mate] else nil
		if f and f.alive then f.root.CFrame = P.CF.new(People.all[e.player].root.Position + V.new(1.5, 0, 0)) f.hp, f.bleed, f.food, f.water = 100, 0, 1, 1 end
		P.run(0.1)
	end
	besides()

	local TOOLS, WEAR, THINGS = {}, {}, {}
	for name, x in Items.all do
		if x.kind == "tool" and name ~= "fists" and not (x.gun and x.gun.fault) then table.insert(TOOLS, name)
		elseif x.kind == "wear" then table.insert(WEAR, name)
		elseif (x.kind == "supply" or x.kind == "plank") and me().counts[name] ~= nil then table.insert(THINGS, name) end
	end
	for _, t in { TOOLS, WEAR, THINGS } do table.sort(t) end
	-- how well made it is, and what's bolted on to it
	local Grades = e:require(e.game:GetService("ReplicatedStorage").Shared.Grades, "server")
	local function some_(n)
		if rnd() < 0.4 then return nil end
		local s = tostring(int(1, 4))
		for _, x in Grades.goes(n) do if rnd() < 0.4 then s ..= x.letter end end
		return Grades.sane(n, s)
	end
	-- one of everything there is, more or less, over the course of a run: on the floor round the chest
	local function strew()
		for _ = 1, 4 do
			local n = pick(TOOLS)
			Home.lay(n, me().pos + V.new(rnd() * 4 - 2, 0.05, rnd() * 4 - 2), 1, int(20, 99) / 100, if Items.all[n].gun then int(0, Items.all[n].gun.holds) elseif Items.all[n].made then int(1, 3) else nil, some_(n), e.player)
			Home.lay(pick(WEAR), me().pos + V.new(rnd() * 4 - 2, 0.05, rnd() * 4 - 2), 1, int(20, 99) / 100, nil, nil, e.player)
			local k = pick(THINGS)
			Home.lay(k, me().pos + V.new(rnd() * 4 - 2, 0.05, rnd() * 4 - 2), int(1, 9), nil, nil, nil, e.player)
		end
	end

	-- all there is of everything, wherever it is; but for what's in these packs
	local function ledger(but)
		local out = {}
		local function add(k, n) out[k] = (out[k] or 0) + n end
		local function tool(name, wear, load, kit)
			local x = Items.all[name]
			add(string.format("%s, %.2f, %s%s", name, wear, if x.gun or x.made or name == "backedbow" then tostring(load or 0) else "-", if kit then ", " .. kit else ""), 1)
		end
		local function wear(name, w)
			if name == "wovenpack" then add(name, 1) return end
			local x = Outfit.all[name]
			if x.plain then add("headlamp", 1) name = x.plain end
			add(string.format("%s, %.2f", name, w), 1)
		end
		local function slot(t) tool(t.name, t.wear, t.load, t.kit) if t.mate then slot(t.mate) end end
		local function bag(slots, counts, worn, spare)
			for _, t in slots do slot(t) end
			for k, n in counts do add(k, n) end
			for _, w in worn or {} do wear(w.name, w.wear) end
			for _, w in spare or {} do wear(w.name, w.wear) end
		end
		for _, p in People.all do if p.alive then bag(p.slots, p.counts, p.outfit, p.spare) end end
		for _, x in Packs.all do if not (but and but[x]) then bag(x.bag.slots, x.bag.counts, x.bag.worn, x.bag.spare) end end
		for _, s in Boat.hold do if s.tool then slot(s.tool) elseif s.kind == "wear" then wear(s.name, s.wear) else add(s.name, s.count) end end
		for _, page in Save.pages do
			local c = page.chest
			for _, t in c.tools do local a = People.unrow(t) slot(a) end
			for k, n in c.counts do add(k, n) end
			for _, w in c.clothes or {} do wear(w[1], w[2]) end
		end
		Home.lying(function(x, name, n)
			local it = Items.all[name]
			if not it then return end
			if it.kind == "tool" then tool(name, x:GetAttribute("Wear") or 1, x:GetAttribute("Load"), x:GetAttribute("Kit"))
			elseif it.kind == "wear" then wear(name, x:GetAttribute("Wear") or 1)
			else add(name, n) end
		end)
		for k, n in out do if n == 0 then out[k] = nil end end
		return out
	end
	local function near()
		local out = {}
		Home.lying(function(x, name) if Items.all[name] and (x.Position - me().pos).Magnitude < 11 then table.insert(out, x) end end)
		return out
	end
	local function some(t) local out = {} for k in t do table.insert(out, k) end table.sort(out, function(a, b) return tostring(a) < tostring(b) end) return if #out > 0 then pick(out) else nil end
	local function has(t) local out = {} for k, n in t do if n > 0 then table.insert(out, k) end end table.sort(out) return if #out > 0 then pick(out) else nil end
	local function page() return Save.pages[me().player].chest end
	local function rev() return if rnd() < 0.03 then me().bagRevision - 1 else me().bagRevision end
	-- what'll be different once that's been taken apart: one less of it, and what it comes to. (Anything else that's changed is wrong)
	local hope = nil
	local function parted(key)
		local p = me()
		local t = if type(key) == "number" then p.slots[key] else nil
		local n = if type(key) == "string" then tonumber(string.match(key, "^spare(%d+)$")) else nil
		local w = if n then p.spare[n] else nil
		local name = if t then t.name elseif w then w.name else key
		local bits = if type(name) == "string" and not (t and t.mate) then Scrap.of(name, t and t.load, t and t.kit) else nil
		hope = nil
		if not bits then return key end
		hope = {}
		local function add(k, by) hope[k] = (hope[k] or 0) + by end
		if t then
			local x = Items.all[name]
			add(string.format("%s, %.2f, %s%s", name, t.wear, if x.gun or x.made or name == "backedbow" then tostring(t.load or 0) else "-", if t.kit then ", " .. t.kit else ""), -1)
		elseif w then
			local x = Outfit.all[name]
			if x.plain then add("headlamp", -1) end
			add(string.format("%s, %.2f", x.plain or name, w.wear), -1)
		else add(name, -1) end
		for _, b in bits do
			if Items.all[b.name].kind == "tool" then local on = if t then Grades.sane(b.name, t.kit) else nil add(b.name .. ", 0.60, -" .. (if on then ", " .. on else ""), b.count) else add(b.name, b.count) end
		end
		return key
	end
	local DO = {
		apart = function()
			local r = rnd()
			return parted(if r < 0.35 then int(1, 9) elseif r < 0.55 then "spare" .. int(1, 4) else has(me().counts) or "nails"), rev()
		end,
		equip = function() return int(0, 9) end,
		drop = function() if rnd() < 0.5 then return end local i = int(1, 9) return i, if me().slots[i] then me().slots[i].name else "hammer" end,
		discard = function()
			local r = rnd()
			if r < 0.3 then return int(1, 9), 1, rev() elseif r < 0.5 then return "spare" .. int(1, 4), 1, rev() end
			local k = has(me().counts)
			if not k then return "nails", 1, rev() end
			local n = me().counts[k]
			return k, pick({ 1, n, n // 2, n + 1 }), rev()
		end,
		dress = function() return int(1, math.max(1, #me().spare)), rev() end,
		doff = function() return some(me().outfit) or "head", rnd() < 0.4 end,
		shift = function() return int(1, 9), int(1, 9), rev() end,
		pair = function() local i, j = int(1, 9), int(1, 9) local a, b = me().slots[i], me().slots[j] return i, j, a and a.name, b and b.name end,
		split = function() return int(1, 9) end,
		lamp = function() return if rnd() < 0.5 then "head" else int(1, 3), rev() end,
		put = function()
			local r = rnd()
			if r < 0.3 then return int(1, 9), 1 elseif r < 0.45 then return some(me().outfit) or "body", 1 elseif r < 0.6 then return "spare", int(1, 4) end
			return has(me().counts) or "nails", pick({ 1, 5, 1000, 0, -3, 0.5 })
		end,
		fetch = function()
			local r = rnd()
			if r < 0.35 then return int(1, math.max(1, #page().tools)), 1 elseif r < 0.6 then return "clothes", int(1, math.max(1, #(page().clothes or {}))) end
			return has(page().counts) or "nails", pick({ 1, 5, 1000, 0, -3, 0.5 })
		end,
		take = function() local t = near() return if #t > 0 then pick(t) else nil end,
		chest = function() return end,
		stow = function()
			local r = rnd()
			if r < 0.3 then return int(1, 9), 1 elseif r < 0.45 then return some(me().outfit) or "body", 1 elseif r < 0.6 then return "spare", int(1, 4) end
			return has(me().counts) or "nails", pick({ 1, 5, 1000, 0, -3, 0.5 })
		end,
		unstow = function() return int(1, math.max(1, #Boat.hold)) end,
	}
	-- (there's none of it on a bare head, so there's one in every so often)
	local function hats()
		me().counts.headlamp = 1
		me().outfit.head = { name = pick({ "woolhat", "hardhat", "hockeyhelmet" }), wear = int(20, 99) / 100 }
		People.sendOutfit(me(), "back")
	end
	local ORDER = { "apart", "apart", "take", "take", "take", "take", "equip", "drop", "discard", "discard", "dress", "dress", "doff", "shift", "shift", "pair", "pair", "split", "lamp", "lamp", "put", "put", "fetch", "fetch", "chest" }
	-- SAWYER=1: and somebody who's on a path as often as not (shared/Paths), which never touches what they carry
	local Ways
	if process.env.SAWYER then
		Ways = P.server("Paths")
		Ways.may = function() return true end
		for _ = 1, 4 do table.insert(ORDER, "path") end
	end
	if HOLD then for _ = 1, 8 do table.insert(ORDER, "stow") table.insert(ORDER, "unstow") end end
	local function diff(a, b)
		local out = {}
		for k, n in a do if (b[k] or 0) ~= n then table.insert(out, string.format("[%s] %d, was %d", k, b[k] or 0, n)) end end
		for k, n in b do if not a[k] then table.insert(out, string.format("[%s] %d, was 0", k, n)) end end
		table.sort(out)
		return table.concat(out, "; ")
	end
	local function sound(p)
		for k, n in p.counts do if n < 0 or n % 1 ~= 0 then wrong(`{n} of {k}`) end end
		for i, t in p.slots do if not Outfit.fits(p.outfit, i, t.name) then wrong(`a {t.name} in place {i}, which isn't there`) end end
		if not Items.all[(p.slots[p.hand] or { name = "fists" }).name] then wrong("something odd in hand") end
		if p.outfit.back and (p.counts.wovenpack or 0) > 0 then wrong("two packs on the one back") end
		if p.player ~= e.player then return end
		for k, n in p.counts do if n ~= (Interact.bag.counts[k] or 0) then wrong(`{k}: {n} of them, and the screen says {Interact.bag.counts[k] or 0}`) end end
		for i, t in Interact.bag.tools do local o = p.slots[i] if t.name ~= (if o then o.name else "") then wrong(`slot {i}: {if o then o.name else "nothing"}, and the screen says {t.name}`) end end
	end
	local tally, apart = {}, 0
	local function say(...) if mate then e:say2(Net.Act, ...) else e:say(Net.Act, ...) end end
	local function act(name, ...)
		local args = table.pack(...)
		local said = {}
		for i = 1, args.n do said[i] = if typeof(args[i]) == "Instance" or type(args[i]) == "table" or type(args[i]) == "userdata" then "the " .. tostring(args[i]:GetAttribute("Item")) .. " x" .. tostring(args[i]:GetAttribute("Count") or 1) else tostring(args[i]) end
		local p = me()
		local slots = {}
		for i = 1, 9 do slots[i] = if p.slots[i] then p.slots[i].name .. (if p.slots[i].mate then "+" .. p.slots[i].mate.name else "") else "-" end
		table.insert(did, string.format("%s%s(%s)  hand %d: %s; %d over; %d spare", if mate then "friend: " else "", name, table.concat(said, ", "), p.hand, table.concat(slots, " "), People.over(p), #p.spare))
		if process.env.TRACE then P.say(did[#did]) end
		say(name, ...)
		-- both of them, for the one thing, before either's been told
		if FRIEND and (name == "take" or name == "loot") and rnd() < 0.3 then mate = not mate say(name, ...) mate = not mate end
		P.run(0.05)
	end
	-- dead, and up again. What there was there still is, and at most somebody's old spade besides
	local function lacks(a, b)
		local out = {}
		for k, n in a do if (b[k] or 0) < n then table.insert(out, string.format("[%s] %d, was %d", k, b[k] or 0, n)) end end
		table.sort(out)
		return table.concat(out, "; ")
	end
	strew() P.run(0.3)
	local was = ledger()
	for i = 1, ACTS do
		if i % 60 == 0 and i < ACTS - 60 then mate = false strew() if i % 120 == 0 then hats() end P.run(0.1) stand() besides() was = ledger() end
		mate = FRIEND and rnd() < 0.5
		local name = pick(ORDER)
		local over = People.over(me())
		if name == "path" then
			local on = rnd() < 0.6
			table.insert(did, (if mate then "friend: " else "") .. "the Sawyer " .. (if on then "on" else "off"))
			Ways.turn(me().player, "sawyer", on) P.run(0.1)
		elseif name == "stow" then act("boat", "stow", DO.stow()) elseif name == "unstow" then act("boat", "fetch", DO.unstow()) else act(name, DO[name]()) end
		if HOLD and i % 9 == 0 then
			if #Boat.hold > 12 then wrong("more in the hold than there's room for") end
			table.insert(did, "the boat's written down and read back")
			local serde = require("@lune/serde")
			Boat.restore(serde.decode("json", serde.encode("json", Boat.describe())))
		end
		local now = ledger()
		local d = diff(was, now)
		tally[name] = (tally[name] or 0) + 1
		if d ~= "" and name == "apart" and hope then
			local should = table.clone(was)
			for k, n in hope do should[k] = (should[k] or 0) + n if should[k] == 0 then should[k] = nil end end
			d = diff(should, now)
			if d == "" then apart += 1 end
		end
		if d ~= "" then wrong(name .. " changed what there is: " .. d) end
		if (name == "take" or name == "fetch" or name == "dress") and People.over(me()) > math.max(0, over) then wrong(`{name} put more in the pack than there's room for: {People.over(me())} over, was {over}`) end
		sound(me())
		was = now
		if i % 170 == 0 then
			-- and dead, with all of it; and back for it
			mate = FRIEND and rnd() < 0.5
			Director.calm = false
			table.insert(did, if mate then "friend died" else "died")
			People.die(me(), V.zero, "claw") P.run(1)
			for _ = 1, 60 do if me() and me().alive then break end P.run(0.5) end
			Director.calm = true
			for _ = 1, 20 do local x = Packs.all[1] if not x or x.part then break end if x.w then Brain.struck(x.w, "head", 1e5, V.zero, 0, nil) end P.run(0.3) end
			local x = Packs.all[1]
			if not x or not x.part then wrong("where's what they had on them?") else
				local lost = lacks(was, ledger())
				if lost ~= "" then wrong("dying lost something: " .. lost) end
				local before = ledger()
				for _ = 1, 6 do
					x = Packs.all[1]
					if not x or not x.part then break end
					mate = false
					P.put(x.part.Position.X + 1.5, x.part.Position.Z, x.part.Position.Y - 1) besides()
					mate = FRIEND and rnd() < 0.5
					act("loot", x.part)
				end
				local d2 = diff(before, ledger())
				if d2 ~= "" then wrong("going through it changed what there is: " .. d2) end
			end
			mate = false
			stand() besides()
			was = ledger()
		elseif FRIEND and i % 55 == 0 then
			-- off they go, however they are, and back they come
			local f, how = People.all[e.mate], pick({ "up", "up", "down", "dead", "dead a while" })
			table.insert(did, "friend leaves, " .. how)
			for _, w in Brain.all do Brain.remove(w) end
			if process.env.TRACE then P.say(did[#did]) end
			if how == "down" then
				local on = table.clone(f.outfit)
				for at in on do f.outfit[at] = nil end -- (or it'd be the worse for wear)
				touch = true People.hurt(f, 1e4, f.pos, "claw") touch = false
				for at, w in on do f.outfit[at] = w end
				P.run(0.3)
				if not f.down then wrong("not down") end
			elseif how ~= "up" then People.die(f, V.zero, "claw") P.run(if how == "dead" then 0.4 else 6.5) end
			if process.env.TRACE then P.say(tostring(f.alive), tostring(f.down), next(f.slots) and "tools" or "nothing", tostring(Save.state[f.player])) end
			-- (somebody who's gone goes with the last three packs they've left about the place, and no more: that's the rule)
			local old, theirs, all = {}, 0, ledger()
			for k = #Packs.all, 1, -1 do
				local x = Packs.all[k]
				if x.who == f.player.UserId then theirs += 1 if theirs > 3 then old[x] = true end end
			end
			local rest = ledger(old)
			for k, n in all do was[k] = (was[k] or 0) - (n - (rest[k] or 0)) end
			if process.env.TRACE then P.say("packs of theirs:", theirs) end
			e:leave2() P.run(3)
			e:join2("Friend") P.run(0.2) e:say2(Net.Report, "ready")
			for _ = 1, 40 do P.run(0.5) if People.all[e.mate] then break end end
			P.run(1)
			local g = People.all[e.mate]
			if process.env.TRACE and g then P.say("back:", tostring(g.alive), tostring(g.down), g.hp, tostring(Save.state[g.player]), next(g.slots) and "tools" or "nothing", g.model:GetAttribute("Fell"), g.why, g.deaths) end
			if not g then wrong("they never came back") break end
			local lost = lacks(was, ledger())
			if lost ~= "" then wrong("leaving, " .. how .. ", lost something: " .. lost) end
			local more = lacks(ledger(), was)
			if how == "up" or how == "down" then if more ~= "" then wrong("leaving, " .. how .. ", made something: " .. more) end end
			for _, w in Brain.all do Brain.remove(w) end
			mate = false
			stand() besides()
			was = ledger()
		end
	end
	local t = {}
	for k, n in tally do table.insert(t, k .. " " .. n) end
	table.sort(t)
	P.say(ACTS, "things done:", table.concat(t, ", "), "; and", apart, "really came apart")
	if apart < (if HOLD then 2 else 5) then wrong("hardly anything came apart") end
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
