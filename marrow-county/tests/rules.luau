-- The rules, checked in seconds: nothing here needs a screen or a server.
local fs = require("@lune/fs")
local process = require("@lune/process")
local Engine = require("./engine")
local e = Engine.open("build/x.rbxl", { quiet = true })
local rs = e.game:GetService("ReplicatedStorage")
local sss = e.game:GetService("ServerScriptService").Server
local function shared(n) return e:require(rs.Shared[n], "server") end
local passed, failed = 0, 0
local function check(what, ok, why)
	if ok then passed += 1 else failed += 1 print("FAILED: " .. what .. (if why then "  (" .. tostring(why) .. ")" else "")) end
end
local function near(a, b, by) return math.abs(a - b) <= by end

-- every sound anything asks for is in the bank, and every clip can be found ------------------------------------------
local Bank = shared("SoundBank")
local asked = {}
for _, dir in { "src/client", "src/shared", "src/server", "src/boot" } do
	for _, f in fs.readDir(dir) do
		if fs.isDir(dir .. "/" .. f) then continue end
		local s = fs.readFile(dir .. "/" .. f)
		for n, after in string.gmatch(s, 'Ear%.play%(%s*"(%w+)"%s*(%p?)') do if after ~= "." then asked[n] = f end end
		for n in string.gmatch(s, 'Ear%.play%(if [^\n]- then "(%w+)"') do asked[n] = f end
		for n in string.gmatch(s, 'Ear%.play%(if [^\n]- else "(%w+)"') do asked[n] = f end
		for n in string.gmatch(s, 'step = "(%w+)"') do asked[n] = f end
		for n in string.gmatch(s, 'sound = "(%w+)"') do asked[n] = f end
	end
end
for n, f in asked do check("sound " .. n .. " wanted by " .. f, Bank.sounds[n] ~= nil or Bank.beds[n] ~= nil or Bank.sounds[n .. "0"] ~= nil) end
for _, kind in { "Fresh", "Resident" } do for _, what in { "Idle", "Alert", "Chase", "Attack", "Hurt", "Die" } do check(kind .. what, Bank.sounds[kind .. what] ~= nil) end end
for n, s in Bank.sounds do
	check(n .. " has layers", #s.layers > 0)
	for _, l in s.layers do for _, c in l.clips do check(n .. " clip", type(c.id) == "number" and c.id > 0) end end
end

-- every surface has a step, and quiet ground is quieter ----------------------------------------------------------------
local Surfaces = shared("Surfaces")
for n, s in Surfaces.all do check("step sound for " .. n, Bank.sounds[s.step] ~= nil, s.step) end
check("moss is quieter than leaves", Surfaces.all.moss.loud < Surfaces.all.leaves.loud)
check("leaves are quieter than gravel or the same", Surfaces.all.leaves.loud <= Surfaces.all.gravel.loud + 3)
check("carpet is quieter than bare boards", Surfaces.all.carpet.loud < Surfaces.all.wood.loud)

-- items have models, and what can be found exists --------------------------------------------------------------------------
local Items = shared("Items")
local props = rs.Kit.Props
for n, i in Items.all do
	if i.kind == "tool" and n ~= "fists" then check("model for " .. n, props:FindFirstChild(i.mesh or n) ~= nil) check(n .. " has weight", i.mass > 0) end
end
local Loot = e:require(sss.Loot, "server")
-- every pool any drawing asks for, and the ones the road and the yards use
local pools = { kitchen = true, house = true, bedside = true, hardware = true, scrap = true, car = true }
for _, b in shared("Plans") do
	for _, d in b.dress do if d.pool and d.pool ~= "" then pools[d.pool] = true end end
	for _, it in b.items or {} do
		local n = if it.use == nil then it.prop else it.use
		check("something to pick up in " .. b.name .. " is a real thing", n == "" or Items.all[n] ~= nil, n)
		check("model to pick up in " .. b.name, props:FindFirstChild(it.prop) ~= nil, it.prop)
	end
	for _, d in b.dress do check("furniture in " .. b.name, props:FindFirstChild(d.prop) ~= nil, d.prop) end
	for _, r in b.rest or {} do check("sleeper in " .. b.name, rs.Kit.People:FindFirstChild(r.look) ~= nil, r.look) end
end
for pool in pools do
	for seed = 1, 60 do
		local ok, got = pcall(Loot.roll, pool, seed)
		check("loot " .. pool, ok, got)
		if ok then for _, f in got do check("loot item " .. f.name, Items.all[f.name] ~= nil) check("loot count", f.count > 0) end end
	end
end

-- the clock --------------------------------------------------------------------------------------------------------------------
local Day = shared("Day")
local h, d = Day.at(0)
check("starts at five in the evening", near(h, 17, 0.01) and d == 1)
h, d = Day.at(300)
check("seven o'clock five minutes in", near(h, 19, 0.05))
local last, turns = -1, 0
for t = 0, Day.CYCLE * 2, 1 do
	local x, n = Day.at(t)
	check("hour in range", x >= 0 and x < 24)
	if last > 23 and x < 1 then turns += 1 end
	check("no jumps", last < 0 or near(x, last, 0.1) or (last > 23.5 and x < 0.5) , last .. " to " .. x)
	last = x
end
check("two midnights in two days", turns == 2, turns)
check("dark at midnight, light at noon", Day.dark(0) > 0.99 and Day.dark(12.01) < 0.01)
check("the hum is worst in the small hours", Day.hum(1) > Day.hum(20) and Day.hum(1) > Day.hum(13))
check("dawn is after the night", near((Day.at(300 + 480)), 5.5, 0.05))
for t = 0, Day.CYCLE * 4, 97 do -- and the clock can be set to any hour it's ever shown
	local hour, on = Day.at(t)
	check("back to " .. hour .. " on day " .. on, near(Day.when(on, hour), t, 0.05), Day.when(on, hour) .. " for " .. t)
end

for _, x in { { 0, "twelve o'clock at night", "12:00 at night" }, { 0.75, "twelve forty-five at night", "12:45 at night" }, { 6, "six o'clock in the morning", "6:00 in the morning" }, { 10.5, "ten thirty in the morning", "10:30 in the morning" },
	{ 12.1, "twelve oh five in the afternoon", "12:05 in the afternoon" }, { 17.99, "six o'clock in the evening", "6:00 in the evening" }, { 23.99, "twelve o'clock at night", "12:00 at night" } } do
	check("how you'd say " .. x[1], Day.said(x[1]) == x[2], Day.said(x[1]))
	check("how you'd write " .. x[1], Day.written(x[1]) == x[3], Day.written(x[1]))
end

-- noise: what boards, walls and distance do --------------------------------------------------------------------------------------
local Acoustics = shared("Acoustics")
check("houses and openings can be described", type(Acoustics.houses) == "table" and type(Acoustics.openings) == "table")

-- what a Dowser feels: soft ground and slow feet keep you out of its hands ------------------------------------------------------------
local Noise = e:require(sss.Noise, "server")
local function felt(ground, level, crouched, there)
	-- how far off a step's just felt, in studs
	local g = Surfaces.all[ground]
	local far = 0
	for d = 2, 160 do if Noise.tremor(level + g.loud - (if crouched then 5 else 0), g.carry * (if crouched then 0.5 else 1), d, 0, there or 0) > 0 then far = d end end
	return far
end
local RUN, WALK, CREEP = 60, 43, 34
check("running on boards goes right through a house", felt("wood", RUN) > 60, felt("wood", RUN))
check("a pavement passes on less than boards do", felt("stone", RUN) < felt("wood", RUN) * 0.75)
check("moss hardly passes on a run", felt("moss", RUN) < 14, felt("moss", RUN))
check("nor does carpet", felt("carpet", RUN) < 20, felt("carpet", RUN))
check("walking softly on the road is safe a few steps off", felt("asphalt", WALK) < 20, felt("asphalt", WALK))
for _, g in { "wood", "stone", "asphalt", "dirt", "leaves", "moss", "carpet", "mud", "gravel" } do
	check("slower is safer on " .. g, felt(g, RUN) >= felt(g, WALK) and felt(g, WALK) >= felt(g, CREEP, true), g)
	check("a house keeps its footsteps to itself, on " .. g, felt(g, RUN, false, 3) <= felt(g, RUN) * 0.7)
	check("you can creep past at ten studs on " .. g, felt(g, CREEP, true) < 12, felt(g, CREEP, true))
end

-- the sea: it covers you when there's a wave going over, not when there isn't, and not from far off ----------------------------------
do
	local Shore, Sea, Land = shared("Shore"), shared("Sea"), shared("Land")
	while not Shore.fill(200) do end
	local ears = {}
	local function runs(x, z, away, surf, level)
		-- would something standing there hear you run past that far off?
		local floor = math.max(30, Shore.loud(Shore.far(x, z, level), surf))
		return Acoustics.arrives(RUN, { loss = 0, length = away }) > floor
	end
	for _, level in { Sea.HIGH, 1 } do
		check("on the quay a lull hides nothing", runs(500, 296, 22, 0.05, level), level)
		check("and a big wave hides a run", not runs(500, 296, 10, 1, level), level)
		check("in the street too, a few steps further off", not runs(500, 262, 16, 1, level) and runs(500, 262, 50, 0.05, level), level)
	end
	local function over(level) return Shore.loud(Shore.far(500, 296, level), 0.8) end
	check("at low water there's a lot less to hide in on the quay", over(Sea.LOW) < over(Sea.HIGH) - 10, over(Sea.LOW) .. " and " .. over(Sea.HIGH))
	check("but there is out on the bar", not runs(360, 430, 26, 0.8, Sea.LOW))
	check("in town it's as if it weren't there", Shore.loud(Shore.far(452, -20, 1), 1) < 36, Shore.loud(Shore.far(452, -20, 1), 1))
	local hidden, longest, since = 0, 0, 0
	for t = 0, 1200, 0.1 do
		if Sea.surf(t) > 0.45 then hidden += 1 since = 0 else since += 0.1 longest = math.max(longest, since) end
	end
	check("there's a wave to move on often enough", hidden / 12000 > 0.12 and hidden / 12000 < 0.4, hidden / 12000)
	check("and never too long to wait for one", longest < 60, longest)
	for _, p in Shore.posts do if p.at.X > 330 and p.at.X < 700 and p.at.Z < 470 then check("the shore's a shore: it goes down into the sea", p.high[#p.high] < p.high[1] or p.wall, p.at) end end
end

-- what the tide leaves, and what's under it -----------------------------------------------------------------------------------------
do
	local Wrack, Sea, Traits = shared("Wrack"), shared("Sea"), shared("Traits")
	-- it's laid again once a tide, and only while there's nothing to see of it
	local was, turns, lows = nil, 0, 0
	for t = 0, 5400, 3 do
		e.workspace:SetAttribute("Began", e.now + 1000 - t)
		local now = Sea.ebb()
		if was and now ~= was then
			turns += 1
			check("the strand changes at high water", Sea.level(t) > 2.2, string.format("%.1f at %d s", Sea.level(t), t))
			check("one tide at a time", now == was + 1, tostring(was) .. " to " .. tostring(now))
		end
		if Sea.level(t) < Sea.DRY then lows += 1 end
		was = now
	end
	e.workspace:SetAttribute("Began", nil)
	check("and there's a new one every tide", turns >= 6 and turns <= 9, turns)
	-- breathing: in and out, and nobody's holding it
	for seed = 1, 20 do
		local lo, hi, ups, up, last = 1, 0, 0, false, 0
		for t = 0, 60, 0.05 do
			local b = Wrack.breath(t, seed)
			lo, hi = math.min(lo, b), math.max(hi, b)
			if (b > last) ~= up and b ~= last then up = b > last if up then ups += 1 end end
			last = b
		end
		check("it breathes all the way in and all the way out", lo < 0.01 and hi > 0.99, lo .. " to " .. hi)
		check("like somebody asleep", ups >= 11 and ups <= 16, ups)
	end
	-- whoever walks near enough to bring it up is near enough to be got hold of; whoever stays off isn't
	check("it can reach what it goes for", Wrack.OUT + Wrack.HOLD + 0.8 > Wrack.NEAR + 6.3 * 0.3)
	check("and not what's going past", Wrack.OUT + Wrack.HOLD + 0.8 < 6)
	for _, name in { "kelp1", "kelp2", "net1", "net2" } do
		local size = props[name].Size
		check(name .. " is no wider on its back than a doorway", size.X * Wrack.worn(size) < 4.5, size.X * Wrack.worn(size))
		check(name .. " leaves its head out", Wrack.back(size) - size.Z * Wrack.worn(size) / 2 > 0.2)
		-- stood up straight, how near you have to come before the end of what you're holding is in it
		local function from(item)
			local r, down = Items.stretch(item), 5.3 - size.Y * 0.6
			return if r > down then math.sqrt(r * r - down * down) + math.min(size.X, size.Z) * 0.4 else 0
		end
		check("a boathook finds out what's in " .. name .. " from out of its reach", from(Items.all.boathook) > Wrack.NEAR + 1.5, from(Items.all.boathook))
		check("a hammer doesn't", from(Items.all.hammer) < Wrack.NEAR, from(Items.all.hammer))
	end
	for _, look in { "wrack_oilskin", "wrack_deckhand" } do check("somebody to be under it", rs.Kit.People:FindFirstChild(look) ~= nil, look) end
	for _, what in { "Idle", "Alert", "Chase", "Attack", "Hurt", "Die" } do check("Wrack" .. what, Bank.sounds["Wrack" .. what] ~= nil) end
	check("it has a way of moving", Traits.of("wrack", 3) ~= nil)
	for _, pool in { "tide", "weed", "wrack" } do
		for seed = 1, 60 do for _, f in Loot.roll(pool, seed) do check("something real in " .. pool, Items.all[f.name] ~= nil, f.name) end end
	end
end

-- the board in the harbour office says what the sea's going to do, and the bar's dry in daylight every day of the first two weeks -------
do
	local Works, Sea = e:require(sss.Works, "server"), shared("Sea")
	for day = 1, 14 do
		local said = Works.tides(day)
		local lines = string.split(said, "\n")
		check("day " .. day .. " is on the board", string.find(lines[1], "DAY " .. day) ~= nil, lines[1])
		check("day " .. day .. " fits on it", #lines >= 5 and #lines <= 6 and math.max(#lines[2], #lines[3]) < 24, said)
		local light = 0
		for i = 5, #lines do
			local a, b, c, d = string.match(lines[i], "^(%d+)%.(%d%d) to (%d+)%.(%d%d)$")
			check("day " .. day .. " says from when to when", a ~= nil, lines[i])
			local from, to = tonumber(a) + tonumber(b) / 60, tonumber(c) + tonumber(d) / 60
			for h = from + 0.1, to - 0.1, 0.1 do check("dry when it says so, day " .. day, Sea.tide(day, h) < Sea.DRY + 0.02, h) end
			for h = math.max(from, 6), math.min(to, 18), 0.1 do light += 0.1 end
		end
		check("day " .. day .. " gives you time to get over there and back by daylight", light > 2, light)
	end
end

-- what's grown over a Crusted, and what gets past it --------------------------------------------------------------------------------
local Plates = shared("Plates")
local V = require("@lune/roblox").Vector3
local north, south, east = V.new(0, 0, -1), V.new(0, 0, 1), V.new(1, 0, 0)
check("only the one kind has them", Plates.grown("fresh") == nil and Plates.left(Plates.grown("crusted")) == 4)
local set = Plates.grown("crusted")
check("its skull's covered from in front", Plates.met(set, "head", south, north, false) ~= nil)
check("and from behind", Plates.met(set, "head", north, north, false) ~= nil)
check("its chest isn't", Plates.met(set, "chest", south, north, false) == nil)
check("its back is", string.sub(Plates.met(set, "chest", north, north, false) or "", 1, 4) == "back")
check("nor its belly, nor its legs", Plates.met(set, "belly", south, north, false) == nil and Plates.met(set, "legL", south, north, false) == nil)
local right = Plates.met(set, "head", -east, north, false)
check("a blow from its right lands on the right of its skull", right == "headR", right)
set.headR = nil
check("and with that gone there's bone behind it", Plates.met(set, "head", -east, north, false) == nil)
check("but the other side's still covered", Plates.met(set, "head", east, north, false) == "headL")

-- what gave you away: there's something to say for every noise you can make, and it all reads like a sentence --------------------------
do
	local Undone = shared("Undone")
	local kinds = {}
	for k in string.gmatch(string.match(fs.readFile("src/server/Main.server.luau"), "local MOST[^\n]+"), "(%w+) = %d+") do kinds[k] = true end
	for _, k in { "search", "drip", "hammer", "door" } do kinds[k] = true end
	local said = {}
	for k in kinds do
		for _, level in { 34, 46, 60 } do
			local line = Undone.said("claw", { what = k, level = level, far = 43, kind = "fresh" })
			check("something to say about " .. k, string.find(line, "^It heard you [%a%s]+, from 40 feet away%.$") ~= nil and not string.find(line, "you moving"), line)
			said[line] = true
		end
	end
	check("running isn't walking", Undone.said("claw", { what = "step", level = 60, far = 60, kind = "resident" }) == "It heard you running, from 60 feet away.")
	check("nor is walking creeping", Undone.said("claw", { what = "step", level = 46, far = 5, kind = "resident" }) == "It heard you walking, right beside it.")
	check("a Dowser felt it", Undone.said("claw", { what = "step", level = 60, far = 22, kind = "dowser" }) == "It felt you running, from 20 feet away.")
	check("a Wrack had your foot", string.find(Undone.said("claw", { what = "step", level = 46, far = 2, kind = "wrack" }), "tide") ~= nil or string.find(Undone.said("claw", { what = "step", level = 46, far = 2, kind = "wrack" }), "weed") ~= nil, Undone.said("claw", { what = "step", level = 46, far = 2, kind = "wrack" }))
	for _, how in { "claw", "slab", "ram", "bled", "cold", "starved", "alone", "fall" } do
		check("something to say about " .. how, #Undone.said(how, nil) > 20)
		check("and it fits on the screen", #Undone.said(how, nil) < 110, #Undone.said(how, nil))
	end
end

-- something thrown: it comes down, it doesn't go through things, and it lies where it says it does ----------------------------------
do
	local Flight = shared("Flight")
	local Way = require("@lune/roblox").Vector3
	local function ground(level, wall)
		return function(from, d)
			local to = from + d
			if wall and to.X > wall and from.X <= wall then
				local k = (wall - from.X) / (to.X - from.X)
				return from + d * k, Way.new(-1, 0, 0)
			elseif to.Y < level then
				local k = if d.Y < 0 then math.max(0, (level - from.Y) / d.Y) else 0
				return from + d * k, Way.new(0, 1, 0)
			end
			return nil, nil
		end
	end
	local function dry() return -1e3 end
	local function look(p, low, wall, name)
		local was = nil
		local worst, deep, past = 0, 0, 0
		for i = 0, 400 do
			local t = i / 60
			local at = Flight.at(p, t)
			if was then worst = math.max(worst, (at - was).Magnitude) end
			deep = math.max(deep, low - at.Y)
			if wall then past = math.max(past, at.X - wall) end
			was = at
		end
		check(name .. ": it never jumps", worst < 70 / 60 + 0.4, worst)
		check(name .. ": nor goes into the ground", deep < 0.12, deep)
		check(name .. ": nor through a wall", past < 0.05, past)
		check(name .. ": it's soon still", p.till < 6, p.till)
	end
	for i, going in { Way.zero, Way.new(16, 0, 0), Way.new(-6, 0, 3) } do
		for _, up in { -0.6, 0, 0.35, 1.2 } do
			local name = string.format("thrown %.1f up, %d", up, i)
			local vel = Flight.away(Way.new(math.cos(up), math.sin(up), 0), going)
			local p = Flight.path(Way.new(0, 5.3, 0), vel, ground(0), dry)
			look(p, 0, nil, name)
			check(name .. ": it ends up on the ground", math.abs(p.rest.Y - 0.09) < 0.02, p.rest.Y)
			look(Flight.path(Way.new(0, 5.3, 0), vel, ground(0, 9), dry), 0, 9, name .. " at a wall")
			if up == 0 and i == 1 then
				check("a level throw goes a fair way", p.rest.X > 38 and p.rest.X < 75, p.rest.X)
			end
			local q = Flight.path(Way.new(0, 5.3, 0), vel, ground(-9), function() return 0 end)
			look(q, -9, nil, name .. " into the sea")
			local last = q.arcs[#q.arcs]
			check(name .. ": it goes to the bottom", last.sinks and math.abs(q.rest.Y + 8.91) < 0.05, q.rest.Y)
		end
	end
end

-- the weather: worked out from the clock, the same for everyone -----------------------------------------------------------------------
do
	local W, Day = shared("Weather"), shared("Day")
	local was, jump, most, wetless, dry, minutes = 0, 0, 0, 0, 0, 0
	for t = 0, 1380 * 12, 0.5 do
		local r, c, w = W.rain(t), W.cloud(t), W.wet(t)
		jump = math.max(jump, math.abs(r - was))
		was = r
		most = math.max(most, r, c, w)
		if r > 0.15 and c < r * 0.6 then wetless += 1 end
		if r < 0 or c < 0 or w < 0 then wetless += 1 end
		if r > 0.02 then minutes += 1 else dry += 1 end
	end
	check("rain comes and goes, and never all at once", jump < 0.06, jump)
	check("nothing's ever more than all of it", most <= 1, most)
	check("it never rains out of a clear sky", wetless == 0, wetless)
	check("it's dry more than it's wet, but not by so much you'd forget", minutes / (minutes + dry) > 0.15 and minutes / (minutes + dry) < 0.45, minutes / (minutes + dry))
	local first = W.bout(0)
	local h0, h1 = Day.at(first.from), Day.at(first.till)
	check("the first night's storm comes in the night, and leaves you some of it", h0 > 20.5 and h0 < 23 and h1 > 1 and h1 < 4, h0 .. " to " .. h1)
	-- every bolt's seen once and heard once, however the frames fall
	local rng, seen, heard, last, close = 5, {}, {}, -99, 99
	local function roll() rng = rng * 48271 % 2147483647 return rng / 2147483647 end
	local t, n = 380, 0
	while t < 720 do
		local to = t + 0.005 + 0.12 * roll()
		for _, x in W.bolts(t, to) do seen[x.at] = (seen[x.at] or 0) + 1 n += 1 close = math.min(close, x.at - last) last = x.at end
		for _, x in W.claps(t, to) do
			heard[x.at] = (heard[x.at] or 0) + 1
			check("you hear it after you see it, by as long as it's far", x.at + x.far / W.SOUND > t and x.at + x.far / W.SOUND <= to and x.far > 450)
		end
		t = to
	end
	check("there's a storm the first night", n > 10, n)
	check("never two of them close enough to flicker", close > 2, close)
	local late = 0
	for at, k in seen do if k ~= 1 or (heard[at] or 0) ~= 1 then late += 1 end end
	check("each one's seen once and heard once", late == 0, late)
	-- one flash: two pulses at most, and it's over inside a second
	local up, turns, a = true, 0, 0
	for s = 0, 1.2, 0.01 do
		local b = W.flash(s, 700)
		check("a flash is never brighter than bright", b >= 0 and b <= 1 and (s <= 0.9 or b == 0), b)
		if up and b < a - 1e-6 then up = false turns += 1 elseif not up and b > a + 1e-6 then up = true end
		a = b
	end
	check("twice, and no more", turns <= 2, turns)
	check("thunder's louder than a hammer when it's close, and not when it isn't", W.clap(600) > 78 and W.clap(600) < 90 and W.clap(6000) < 62, W.clap(600) .. " and " .. W.clap(6000))
	local lit = 0
	for q = 425, 660, 0.05 do lit = math.max(lit, W.lit(q)) end
	check("and it lights the place up", lit > 0.6, lit)
end

-- walking: long legs and short, no foot ever further than the leg reaches ---------------------------------------------------------
local Hash = shared("Hash")
for i = 1, 50 do check("hash in range", Hash.at(i, 3, 4) >= 0 and Hash.at(i, 3, 4) < 1) end

-- the land ------------------------------------------------------------------------------------------------------------------------
local Land = shared("Land")
for x = -8, 8, 4 do for z = -8, 8, 4 do check("the yard is level", near(Land.height(x, z), Land.PAD, 0.02)) end end
local steep, where = 0, 0
for z = 40, 350, 2 do
	-- the road can be walked
	local best = 1e9
	for x = -60, 60, 2 do if Land.near(Land.road, x, z) < 2 then best = math.min(best, math.abs(Land.height(x, z + 2) - Land.height(x, z)) / 2) end end
	if best < 1e8 and best > steep then steep = best where = z end
end
check("the road is never steeper than a bank you can scramble up", steep < 1.2, steep .. " at " .. where)
print("steepest bit of road", steep, "at z", where)

-- guns: what's written in the number, and how often each lets you down
local Guns = shared("Guns")
for name, g in Guns.all do
	for live = 0, g.holds do
		for jam = 0, 4 do
			local a, b, c, d = Guns.read(Guns.load(live, math.min(1, g.holds - live), jam, 1))
			check("a " .. name .. "'s load reads back as it was written", a == live and b == math.min(1, g.holds - live) and c == jam and d == 1)
		end
	end
	local bad = {}
	for _, wear in { 1, 0.7, 0.4 } do
		local n = 0
		for seed = 1, 40 do for rev = 1, 50 do if Guns.pull(g, wear, seed * 77, rev, Guns.load(g.holds, 0, 0, 0)) ~= "fire" then n += 1 end end end
		table.insert(bad, n / 2000)
	end
	check(name .. " new: hardly ever lets you down", bad[1] < 0.03 + (g.fickle or 0), bad[1])
	if g.works == "cross" then
		check(name .. " has nothing in it to go wrong", bad[1] + bad[2] + bad[3] == 0, table.concat(bad, " "))
	else check(name .. " worse the more it's worn", bad[1] < bad[2] and bad[2] < bad[3] and bad[3] < 0.2 + (g.fickle or 0), table.concat(bad, " ")) end
	for seed = 1, 60 do
		check(name .. " always works first time, and straight after it's let you down", Guns.pull(g, 0.2, seed, 0, Guns.load(2, 0, 0, 0)) == "fire" and Guns.pull(g, 0.2, seed, 9, Guns.load(2, 0, 0, 1)) == "fire")
		for _, what in { "fire", "dud", "stick", "bind" } do
			local live, spent, jam = Guns.read(Guns.after(g, Guns.load(g.holds, 0, 0, 0), what, seed, 3))
			check(name .. " is never left with more in it than it holds", live + spent <= g.holds and live >= g.holds - 1 and jam <= 5)
		end
	end
	check(name .. " tells you less the further off it is", Guns.reach(g, 10) >= Guns.reach(g, 60) and Guns.reach(g, 60) >= Guns.reach(g, 300))
end

-- one in each hand
do
	local slots = { { name = "gun38" }, { name = "hammer" }, { name = "nailgun" }, { name = "rifle" }, { name = "worn_gun38" } }
	local function with(i) return table.concat(Guns.partners(slots, i), ",") end
	check("a revolver goes with a nail gun", with(1) == "3", with(1))
	check("and the other way about", with(3) == "1", with(3))
	check("a rifle goes with nothing", with(4) == "")
	check("nor does a hammer", with(2) == "")
	check("nor something broken", with(5) == "")
	slots[6] = { name = "pipe38", mate = { name = "gun38" } }
	check("and what's one of two already isn't one of any more", with(6) == "" and with(1) == "3", with(6) .. "/" .. with(1))
	local Items = shared("Items")
	check("what a pair of them's called", Items.both("gun38", "gun38") == "REVOLVER ×2" and Items.both("gun38", "nailgun") == "NAIL GUN + REVOLVER" and Items.both("gun38") == "REVOLVER", Items.both("gun38", "nailgun"))
	for name, g in Guns.all do
		check(name .. " is one or the other", Guns.small(name) == (g.fore == nil), tostring(Guns.small(name)))
		for other, h in Guns.all do
			local a, b = { name = name }, { name = other }
			check(name .. " and " .. other .. " go together, or don't, whichever's first", Guns.match(a, b) == Guns.match(b, a) and Guns.match(a, b) == (g.fore == nil and h.fore == nil and g.fault == nil and h.fault == nil))
			check("and nothing goes with itself", not Guns.match(a, a))
		end
	end
	for _, name in { "pipe38", "flaregun", "nailgun", "lever", "crossbow" } do
		local g, item = Guns.all[name], shared("Items").all[name]
		check(name .. " is something you can have", item and item.gun == g and item.label ~= nil and shared("Items").all[g.ammo] ~= nil)
		check(name .. " there's a model of", props:FindFirstChild(item.mesh) ~= nil)
		check(name .. " sees to itself after it's fired", Guns.read(Guns.after(g, Guns.load(g.holds, 0, 0, 0), "fire", 5, 2)) == g.holds - 1)
	end
end

-- things made out of other things
do
	local Items, Craft = shared("Items"), shared("Craft")
	local made = 0
	for name, item in Items.all do
		if not item.made then continue end
		made += 1
		local h, what = Craft.of(name)
		check(name .. " is what it says it is", h == item.made.handle and what == item.made.head and Items.all[h] ~= nil and (what == "spikes" or Items.all[what] ~= nil))
		local plain = Items.all[h]
		check(name .. " hits harder than what it's made from", item.blunt + item.blade > plain.blunt + plain.blade, item.blunt + item.blade .. " " .. plain.blunt + plain.blade)
		check(name .. " wears out", item.break_ and item.break_ > 0)
		for tie = 1, 3 do
			for _, part in Craft.parts(name, tie, 3) do check(name .. " has all its pieces: " .. part.mesh, props:FindFirstChild(part.mesh) ~= nil) end
			local bag = { nails = 40, plank = 6, rags = 6, tape = 3, wire = 4, weight = 3, saw = 3, knife = 3 }
			local found
			for _, j in Craft.jobs({ name = h, wear = 0.5 }, bag, tie) do if j.gives == name then found = j end end
			check(name .. " can be made", found and found.ok and found.wear > 0.35 and found.wear <= 1)
			for _, c in found and found.cost or {} do check(name .. " out of what you can carry", c.count <= (Items.all[c.name].stack or 1), c.name) end
			for _, j in Craft.jobs({ name = h, wear = 0.5 }, {}, tie) do if j.gives == name then check(name .. " but not out of nothing", not j.ok and j.why ~= nil) end end
			local apart
			for _, j in Craft.jobs({ name = name, wear = 0.2, load = tie }, bag, tie) do if j.id == "apart" then apart = j end end
			check(name .. " comes apart into what it was", apart and apart.gives == h and apart.back ~= nil and apart.back.count <= (if what == "spikes" then 11 else 1))
		end
		check(name .. " loose can be taped, and tight needn't be", Craft.tape({ name = name, wear = 0.1 }) ~= nil and Craft.tape({ name = name, wear = 0.9 }) == nil)
	end
	check("fifteen things to make", made == 15, made)
	for name, item in Items.all do
		local jobs = Craft.jobs({ name = name, wear = 0.3, load = 0 }, {}, 2)
		check(name .. " never has more jobs than there's room for", #jobs <= 5, #jobs)
	end
end

-- what they learn, and what it costs them ------------------------------------------------------------------------------
do
	local Lessons, Plates = shared("Lessons"), shared("Plates")
	local Grown, Crust = shared("Grown"), shared("Crust")
	local lots = rs.Kit.Props
	for _, l in Lessons.LIST do
		check(l.id .. " is all written down", l.now ~= "" and l.cost ~= "" and l.then_ ~= "" and l.past ~= "" and l.row ~= "")
		for name in l.grows or {} do
			local sits = Grown[name] or Crust[name]
			local lot = lots:FindFirstChild(if Crust[name] then "crust" else "grown")
			check(name .. " has a shape and a place", sits ~= nil and lot ~= nil and lot:FindFirstChild(name) ~= nil)
		end
	end
	-- how many have it, and no more than one of them can hold; and whoever had it at one level has it at the next
	for _, l in Lessons.LIST do
		local was
		for level = 1, 3 do
			local got = {}
			local n = 0
			for seed = 1, 4000 do
				local k = Lessons.known("resident", seed * 13, { [l.id] = level })
				if k then n += 1 got[seed] = true end
				if was and was[seed] then check("still knows it", k ~= nil) end
			end
			check(string.format("%s at %d is %.2f of them", l.id, level, n / 4000), near(n / 4000, Lessons.SHARE[level], 0.035))
			was = got
		end
		check(l.id .. " isn't for the Doorman", Lessons.known("doorman", 5, { [l.id] = 3 }) == nil and Lessons.known("goat", 5, { [l.id] = 3 }) == nil and Lessons.known("wendigo", 5, { [l.id] = 3 }) == nil)
	end
	local all, most = {}, 0
	for _, l in Lessons.LIST do all[l.id] = 3 end
	for seed = 1, 2000 do
		local n = 0
		for _ in Lessons.known("fresh", seed * 7, all) or {} do n += 1 end
		most = math.max(most, n)
	end
	check("two things at most", most == Lessons.MOST, most)
	-- every one of them is worse at something for it
	local KINDS = e:require(sss.Brain, "server").KINDS
	local function fit(id, on)
		local known = { [id] = true }
		return Lessons.fit(KINDS.resident, known, if on == false then {} else Lessons.grown(known, nil))
	end
	local r = KINDS.resident
	check("a stiff chest is slow round", fit("chest").turn < r.turn * 0.6)
	check("cased legs are slow, and no good at windows", fit("legs").run < r.run and fit("legs").heavy)
	check("clubs hit harder and start later", fit("arms").damage > r.damage and fit("arms").wind > r.wind * 1.3)
	check("all ears forget sooner", fit("none").memory < r.memory and fit("none").hearing < r.hearing)
	check("rid of it, it's as it was", fit("legs", false).run == r.run and not fit("legs", false).heavy and fit("arms", false).wind == r.wind and fit("chest", false).turn == r.turn)
	check("and nobody else is any different", KINDS.resident.wind == r.wind and KINDS.resident.heavy == nil)
	-- which piece a blow meets
	local F = V.new(0, 0, 1) -- it faces +z
	local function met(id, where, way, down) return Plates.met(Lessons.grown({ [id] = true }, nil), where, way, F, down == true) end
	check("the breast from in front", met("chest", "chest", -F) == "breast")
	check("and not from behind", met("chest", "chest", F) == nil)
	check("nor from the side", met("chest", "chest", V.new(1, 0, 0)) == nil)
	check("nor the belly", met("chest", "belly", -F) == nil)
	check("the skull from anywhere", met("head", "head", F) ~= nil and met("head", "head", -F) ~= nil)
	check("shins", met("legs", "legL", F) == "shinL" and met("legs", "legR", F) == "shinR" and met("legs", "chest", F) == nil)
	check("clubs", met("arms", "armL", F) == "clubL" and met("arms", "armR", F) == "clubR")
	check("scabs", met("cut", "chest", F) == "scabA" and met("cut", "armL", F) == "scabC" and met("cut", "legR", F) == "scabB" and Plates.scab("scabA") and not Plates.scab("breast") and not Plates.scab(nil))
	check("a Crusted is as it was", Plates.met(Plates.grown("crusted"), "chest", F, F, false) == "backR" or Plates.met(Plates.grown("crusted"), "chest", F, F, false) == "backL")
	check("and its breast is as bare", Plates.met(Plates.grown("crusted"), "chest", -F, F, false) == nil)
	check("top-heavy", Plates.top(Lessons.grown({ head = true }, nil)) == 2 and Plates.top(Lessons.grown({ legs = true }, nil)) == 0)
	-- what goes down on the certificate
	check("causes", Lessons.cause("head", "shot", true) == "shot" and Lessons.cause("head", "cut", true) == "floor" and Lessons.cause("head", "cut", false) == "cut" and Lessons.cause("head", "struck", false) == "head"
		and Lessons.cause("legL", "struck", false) == "legs" and Lessons.cause("armR", "struck", false) == "arms" and Lessons.cause("belly", "struck", false) == "chest" and Lessons.cause("sea", nil, false) == nil)
	-- mornings
	local levels, stale = {}, {}
	local function dawn(tally) return Lessons.verdict(levels, stale, tally) end
	local v = dawn({ head = 11, floor = 2, chest = 1 })
	check("eleven by the head", v.n == 14 and v.learnt == "head" and v.level == 1 and v.rows[1].id == "head" and v.rows[1].n == 11 and #v.rows == 3)
	local said = Lessons.said(v)
	check("and says so", said[1] == "The coroner's report. Fourteen residents. Eleven by trauma to the head. They will have noticed.", said[1])
	v = dawn({ head = 5 })
	check("all of them", v.level == 2 and string.find(Lessons.said(v)[1], "Five residents. All of them by trauma", 1, true) ~= nil, Lessons.said(v)[1])
	dawn({ head = 5 }) v = dawn({ head = 5 })
	check("no deeper than three", v.level == 3 and levels.head == 3)
	v = dawn({ floor = 1, chest = 1, legs = 1 })
	check("one of each teaches nobody", v.learnt == nil and levels.head == 3 and #v.forgot == 0)
	v = dawn({ floor = 4 })
	check("two mornings without it and it's going", levels.head == 2 and levels.floor == 1)
	dawn({ floor = 4 }) dawn({ floor = 4 }) check("and going", levels.head == 1 and levels.floor == 3)
	dawn({ cut = 4 }) v = dawn({ cut = 4 })
	check("and gone", levels.head == nil and table.find(v.forgot, "head") ~= nil and string.find(Lessons.said(v)[3] or "", "only bone", 1, true) ~= nil, table.concat(Lessons.said(v), " / "))
	v = dawn({})
	check("a quiet night", v.learnt == "none" and levels.none == 1 and v.n == 0)
	v = dawn({ [""] = 3 })
	check("nobody to blame", v.n == 3 and v.learnt == "none" and levels.none == 2 and string.find(Lessons.said(v)[1], "three lost", 1, true) ~= nil, Lessons.said(v)[1])
	v = dawn({ shot = 2, chest = 2 })
	-- and what they make of what you've got on, which is another matter
	do
		local levels, stale = {}, {}
		local v = Lessons.verdict(levels, stale, { head = 4, pick = 5 })
		check("five that got nowhere aren't enough", v.pick == nil and levels.pick == nil and v.n == 4 and #v.rows == 1 and v.learnt == "head")
		v = Lessons.verdict(levels, stale, { head = 4, pick = 6 })
		check("six are, and nobody's died of it", v.pick == 1 and levels.pick == 1 and levels.head == 2 and v.n == 4 and #v.rows == 1)
		check("and says so after the rest of it", string.find(Lessons.said(v)[3] or "", "what you wear", 1, true) ~= nil, table.concat(Lessons.said(v), " / "))
		v = Lessons.verdict(levels, stale, { pick = 40 })
		check("nobody lost, and that too", v.learnt == "none" and v.pick == 2 and #Lessons.said(v) == 3 and v.n == 0)
		Lessons.verdict(levels, stale, { head = 3, pick = 9 }) Lessons.verdict(levels, stale, { head = 3, pick = 9 })
		check("no deeper than three either", levels.pick == 3)
		for _ = 1, 6 do v = Lessons.verdict(levels, stale, { head = 3 }) end
		check("it goes, once you've taken it off", levels.pick == nil and table.find(v.forgot, "pick") ~= nil)
		check("they look first", fit("pick").wind > KINDS.resident.wind * 1.2 and fit("pick").damage == KINDS.resident.damage)
		local Outfit = shared("Outfit")
		local function all(on) local n = {} for r = 0, 0.999, 0.01 do local at = Outfit.barest(on, r) or "nil" n[at] = (n[at] or 0) + 1 end return n end
		local function on(t) local o = {} for at, name in t do o[at] = { name = name, wear = 1 } end return o end
		check("nothing on, nothing to look for", all({})["nil"] == 100)
		check("all of it plate, the same", all(on({ head = "hockeyhelmet", body = "platevest", arms = "bracers", legs = "chaps", feet = "toecaps" })).legs == 50)
		local n = all(on({ body = "platevest", arms = "bracers" }))
		check("a vest and bracers: it's anywhere else", n.body == nil and n.arms == nil and n.head >= 33 and n.legs >= 33 and n.feet >= 33)
		local torn = on({ head = "hardhat", body = "platevest", arms = "bracers", legs = "chaps", feet = "toecaps" })
		torn.body.wear = 0
		check("and torn's as good as bare", all(torn).body == 100)
	end
	check("a gun's what they'd remember", v.learnt == "shot" and levels.none == 1)
	check("one alone", string.find(Lessons.said(Lessons.verdict({}, {}, { arms = 1 }))[1], "One resident. Lost by injuries to the arms", 1, true) ~= nil, Lessons.said(Lessons.verdict({}, {}, { arms = 1 }))[1])
	-- arrows are their own lesson; dogs and trees are only written down
	check("arrows, dogs and trees", Lessons.cause("head", "arrow", true) == "arrow" and Lessons.cause("chest", "bite", false) == "bite" and Lessons.cause("chest", "timber", true) == "timber")
	do
		local lv, st = {}, {}
		local a = Lessons.verdict(lv, st, { arrow = 5, bite = 6, timber = 1 })
		local line = table.concat(Lessons.said(a), " / ")
		check("arrows are learnt from, whatever the dog's been doing", a.learnt == "arrow" and lv.arrow == 1 and a.n == 12 and a.rows[1].id == "arrow" and a.rows[2].id == "bite" and a.rows[3].id == "timber", line)
		check("and they're all on the radio", string.find(line, "by arrow", 1, true) ~= nil and string.find(line, "Six were bitten by a dog", 1, true) ~= nil and string.find(line, "One was under a tree", 1, true) ~= nil, line)
		local b = Lessons.verdict({}, {}, { bite = 4, timber = 2 })
		line = table.concat(Lessons.said(b), " / ")
		check("nothing's learnt from a dog, or a tree", b.learnt == nil and b.n == 6 and #b.rows == 2 and string.find(line, "nothing in it for them", 1, true) ~= nil, line)
		check("nor from nobody and a dog", Lessons.verdict({}, {}, { [""] = 3, bite = 1 }).learnt == nil)
	end
	local Toss = shared("Toss")
	for _, k in Toss.LIST do
		local hard, soft, last_ = Toss.sounds(k, 5, 0, 34), Toss.sounds(k, 0, 0.9, 34), Toss.sounds(k, 5, 0, 8)
		check(k.id .. " is louder on something hard, and loudest first", hard > soft + 6 and hard > last_ + 5 and hard < (if k.ends then 82 else 70) and soft > (if k.ends == "pops" then 40 else 48), -- (what breaks is louder than what doesn't; and nobody hears a string of firecrackers till they start)
			string.format("%.0f %.0f %.0f", hard, soft, last_))
	end
	check("both", string.find(Lessons.said(Lessons.verdict({}, {}, { cut = 2 }))[1], "Two residents. Both by the blade", 1, true) ~= nil)
end

-- the Repeater: what it takes, and how it gives it back ------------------------------------------------------------------
do
	local R = shared("Repeater")
	local him = {}
	local function said(key, at, who) return { key = key, who = who or him, at = at } end
	local function keys(list) local out = {} for _, x in list or {} do table.insert(out, x.said.key) end return table.concat(out, " ") end
	check("a gun by its own name", R.key("gun", 119, true, "gun38", false, true) == "gun38" and R.key("gun", 119, true, "nosuch", false, true) == nil)
	check("a hammer, a door, a window", R.key("hammer", 80, false, nil, false, false) == "hammer" and R.key("door", 82, false, nil, false, false) == "door" and R.key("glass", 86, false, nil, false, true) == "glass")
	check("a door shut quietly's nothing", R.key("door", 56, false, nil, false, false) == nil and R.key("hammer", 50, false, nil, false, false) == nil)
	check("chopping out of doors, banging in", R.key("hit", 74, true, nil, false, true) == "axe" and R.key("hit", 74, true, nil, false, false) == "wood")
	check("your dog, and nobody else's voice", R.key("voice", 78, false, nil, true, true) == "bark" and R.key("voice", 78, false, nil, false, true) == nil)
	for _, what in { "knock", "bash", "tap", "step", "copy", "breath", "horn" } do check("never " .. what, R.key(what, 95, false, nil, false, true) == nil and R.key(what, 95, true, nil, false, true) == nil) end
	-- in the order it came, with the same waits, and only what belongs together
	local heard = { said("gun38", 10), said("gun38", 10.9), said("glass", 20), said("hammer", 30), said("hammer", 30.6), said("hammer", 31.2), said("door", 33.8), said("axe", 34.5) }
	local list = R.phrase(heard, 40, -1, false, 0)
	check("the latest of it, oldest first, and four at the most", keys(list) == "hammer hammer hammer door", keys(list))
	check("and the same waits, but never a long one", math.abs(list[2].t - 0.6) < 1e-6 and math.abs(list[3].t - 1.2) < 1e-6 and math.abs(list[4].t - 2.7) < 1e-6, list[4].t)
	check("or something from before", keys(R.phrase(heard, 40, -1, false, 0.99)) == "gun38 gun38", keys(R.phrase(heard, 40, -1, false, 0.99)))
	check("not the same twice running", keys(R.phrase(heard, 40, 30, false, 0)) == "glass", keys(R.phrase(heard, 40, 30, false, 0)))
	check("unless it's all there is", keys(R.phrase({ said("glass", 20) }, 40, 20, false, 0)) == "glass")
	check("it forgets", R.phrase(heard, 40 + R.FORGETS, -1, false, 0) == nil and R.phrase({}, 40, -1, false, 0) == nil)
	check("nobody's cry, with somebody on the floor", R.phrase({ said("cry", 30), said("shout", 31) }, 40, -1, true, 0) == nil and keys(R.phrase({ said("cry", 30), said("shout", 31) }, 40, -1, false, 0)) == "cry shout")
	check("in words", R.words("gun38", true) == "your gunshot, but hollow" and R.words("cry", false) == "your friend's voice, but hollow", R.words("gun38", true))
	for _, key in R.LIST do
		local k = R.KINDS[key]
		check(key .. " comes out lower, and no louder than it went in", k.pitch < 1.03 and k.pitch < (if key == "shout" then 1.03 else 0.94) and k.level <= 95 and k.level >= 60, k.pitch)
	end
end

-- the Bellwether: how many, which days, how far off he'd feel you, and what'll break a bell ---------------------------------
do
	local B, Plates, Items = shared("Bells"), shared("Plates"), shared("Items")
	local days, n = {}, 0
	for day = 1, 28 do for roll = 0.05, 1, 0.1 do if B.today(day, roll) then days[day] = (days[day] or 0) + 1 end end end
	check("not before the fourth day, and then for certain", not days[1] and not days[2] and not days[3] and days[4] == 10, days[4])
	check("never when the Hum's coming in", not days[7] and not days[14] and not days[21] and not days[28])
	for day = 5, 27 do if day % 7 ~= 0 then n += days[day] or 0 end end
	check("about every other one, after that", n / 20 > 4 and n / 20 < 6, n / 20)
	check("three behind him to begin with, and never more than five", B.size(1, 0) == 3 and B.size(1, 100) == 5, B.size(1, 100))
	check("and up to eight with friends", B.size(4, 0) <= 8 and B.size(4, 100) == 8 and B.size(2, 0) > B.size(1, 0), B.size(4, 100))
	check("stand still, and there's nothing to feel", B.felt(0, false) == 0 and B.felt(0.5, true) == 0)
	check("creep, and he has to be close", B.felt(4, true) > B.SLAM and B.felt(4, true) < B.felt(7, false) and B.felt(7, false) < B.felt(16, false))
	check("run, and it's as far as the ring goes", math.abs(B.felt(16, false) - B.SPREAD) < 0.01)
	check("there's time to stop", B.LATE[2] >= 0.35 and B.LATE[1] < B.LATE[2])
	-- one of everybody's feet is as good as another's; and no two of them walk in the same place
	for how = 1, 2 do
		local at, foot = {}, B.foot(1000.02, how)
		check("feet by the clock", B.foot(1000.02 + B.BEAT[how], how) == foot + 1, how)
		for i = 1, 10 do
			local back, side = B.place(i, how)
			for _, o in at do check("room to walk", math.abs(o[1] - back) + math.abs(o[2] - side) > 3) end
			table.insert(at, { back, side })
			check("behind it", back > 7)
		end
	end
	for of = 1, 10 do
		local at = {}
		for i = 1, of do
			local a, r = B.ring(i, of)
			local p = require("@lune/roblox").Vector3.new(math.sin(a) * r, 0, math.cos(a) * r)
			for _, o in at do check("and room to stand", (o - p).Magnitude > 2.6, of, (o - p).Magnitude) end
			table.insert(at, p)
		end
	end
	-- what's any good on it
	for _, name in { "sledge", "hammer", "crowbar", "bat", "wrench" } do
		local item = Items.all[name]
		local n_ = math.ceil(Plates.BELL / Plates.weight("bell", item.blunt, item.blade, item.blade > item.blunt))
		check(name .. ": that'd break it, given a few goes", n_ >= 1 and n_ <= (if name == "sledge" then 2 else 5), n_)
	end
	check("nothing with an edge", Plates.weight("bell", 40, 90, true) == 0)
	check("nor your knuckles", Plates.weight("bell", Items.all.fists.blunt, 0, false) == 0)
	check("a hand bell's a dozen rings", Items.all.handbell.break_ == 12 and Items.all.handbell.bell == true)
	check("and there's a sound for all of it", Bank.sounds.HandBell ~= nil)
end

-- what a fight's made of ------------------------------------------------------------------------------------------------
do
	local Moves, Items = shared("Moves"), shared("Items")
	local FAMILY = { fists = "fists", hammer = "crush", crowbar = "crush", bat = "crush", sledge = "crush", wrench = "crush", spade = "crush", axe = "cleave", hatchet = "cleave", machete = "cleave", stonespear = "drive", boathook = "drive", leg_knife = "dart" }
	for name, family in FAMILY do
		local item = Items.all[name]
		if not item then print("  (no " .. name .. ")") continue end
		check(name .. " is for " .. family, Moves.family(item) == family, Moves.family(item))
	end
	for name, item in Items.all do
		if item.kind ~= "tool" or item.gun then continue end
		local h = Moves.heavy(item)
		check(name .. ": a heavy one's worth it, and costs you", h ~= nil and h.hurt > 1.3 and h.hurt <= 2 and Moves.cost(item, true) > 1.5 * Moves.cost(item, false))
		check(name .. ": and it's slower", Moves.back(item) + Moves.CHARGE + Moves.after(item, true, true) > Moves.back(item) + Moves.after(item, false, true) + 0.25)
		check(name .. ": and slower again if there's nothing there", Moves.after(item, true, false) > Moves.after(item, true, true))
		-- (the server oughtn't to turn away anything a hand can do)
		check(name .. ": nobody's told they were too quick", Moves.soonest(item) < Moves.back(item) + Moves.CHARGE)
	end
	for _, kind in { "fresh", "resident", "dowser" } do check(kind .. " goes over", Moves.ordinary(kind)) end
	for _, kind in { "doorman", "wendigo", "crusted", "stander", "wrack" } do check(kind .. " doesn't", not Moves.ordinary(kind)) end
	-- what gets through
	for _, damage in { 8, 13, 22, 34, 60 } do
		local s = Moves.stop("resident", "claw", damage)
		check("most of a blow's kept off you", s ~= nil and s.share > 0.15 and s.share < 0.4 and s.open > 1 and s.tires > 0)
	end
	local slab = Moves.stop("doorman", "slab", 46)
	check("he drives you back", slab ~= nil and slab.back > 2 * (Moves.stop("resident", "claw", 22) :: any).back)
	for _, how in { "ram", "snatch", "drag", "press", "fall", "cold", "bleed" } do check("nothing stops " .. how, Moves.stop("crusted", how, 20) == nil) end
	-- however far off you are, a press that counts here has time to be heard there
	for ping = 0, 0.4, 0.01 do
		local last
		for left = 0.9, -0.3, -0.005 do
			if Moves.timely(left, false, ping) then last = left end
			check("a thumb's never worse off", not Moves.timely(left, false, ping) or Moves.timely(left, true, ping))
		end
		check("there's always some time to do it in", last ~= nil and Moves.timely(last + 0.17, false, ping), last)
		-- it lands there `left` after it does here, less the wire each way; and waits
		check(string.format("%.2f s off, the last moment that counts still gets there", ping), -last + 2 * ping <= Moves.grace(ping) + 1e-6, string.format("%.3f of %.3f", -last + 2 * ping, Moves.grace(ping)))
		check("and nothing waits longer than it ought", Moves.grace(ping) <= Moves.WAIT and Moves.grace(ping) >= 0.1)
	end
end

-- nothing you can ask the server for has two answers: the second one of a name would quietly do away with the first
do
	local had, n = {}, 0
	for line in string.gmatch(fs.readFile("src/server/Main.server.luau"), "[^\n]+") do
		local left = string.match(line, "^function ACTS%.(%w+)")
		local names = if left then { left } else {}
		if not left and string.match(line, "^ACTS%.") then
			for x in string.gmatch(string.match(line, "^(.-)%s=%s") or "", "ACTS%.(%w+)") do table.insert(names, x) end
		end
		for _, x in names do
			n += 1
			check("only one thing's called " .. x, not had[x])
			had[x] = true
		end
	end
	check("and they're all there", n > 40 and had.take and had.neck, n)
end

-- what you've learnt: nothing's nothing, everything's in there, and nothing you can learn is silly -----------------------------
do
	local Skills = shared("Skills")
	local none = Skills.sum(nil)
	for name, kind in Skills.KINDS do check(name .. " is nothing to begin with", none[name] == (if kind == "x" then 1 else 0)) end
	for name, x in Skills.sum(Skills.none()) do check(name .. " is still nothing", x == none[name]) end
	local ids, used = {}, {}
	for _, t in Skills.all do
		check(t.id .. " has three ways at each fork", #t.habits == #Skills.AT)
		for name in t.each do used[name] = true check(t.id .. " gets better at something real", Skills.KINDS[name] ~= nil, name) end
		for tier, list in t.habits do
			check("three of them", #list == 3)
			for _, h in list do
				check(h.id .. " is only the once", ids[h.id] == nil)
				ids[h.id] = true
				check(h.id .. " fits", #h.label <= 18 and #h.says <= 64, h.says)
				for name, x in h.gives do used[name] = true check(h.id .. " does something real", Skills.KINDS[name] ~= nil and x ~= 0, name) end
			end
		end
		check(t.id .. " shows", #Skills.shows(t, 5) > 3 and not string.find(Skills.shows(t, 5), "%%d"))
	end
	for name in Skills.KINDS do check(name .. " can be learnt", used[name]) end
	for r = 0, Skills.TOP do
		check("rank " .. r, Skills.rank(Skills.need(r)) == r and (r == 0 or Skills.rank(Skills.need(r) - 0.5) == r - 1))
		check("along " .. r, Skills.along(Skills.need(r)) == (if r == Skills.TOP then 1 else 0))
	end
	-- the best anybody could be at each thing
	for pick = 1, 3 do
		local k = Skills.none()
		for _, t in Skills.all do
			k.xp[t.id] = 1e9
			for tier in Skills.AT do
				check("they may", Skills.may(k, t.id, tier))
				k.habits[Skills.slot(t.id, tier)] = t.habits[tier][pick].id
				check("and then they mayn't", not Skills.may(k, t.id, tier))
			end
		end
		check("nothing left to settle", Skills.waiting(k) == 0)
		for name, x in Skills.sum(k) do
			if Skills.KINDS[name] == "x" then check("the best there is at " .. name, x >= 0.39 and x <= 1.6, x) end
		end
		local back = Skills.kept(Skills.keep(k))
		for name, x in Skills.sum(k) do check(name .. " keeps", math.abs(Skills.sum(back)[name] - x) < 1e-9) end
	end
	for _, w in Skills.was do for trade, n in w.starts do check(w.id .. " was something", Skills.by[trade] ~= nil and n >= 1 and n < Skills.AT[1]) end end
end

-- what there is to wear, and how much you can carry -------------------------------------------------------------------
do
	-- how big a dog it is: harder and slower, and likelier to put something over, but never sure to
	local Dog = shared("Dog")
	local last, wait, hit = -1, 0, 0
	for _, breed in { "cur", "hound", "shepherd", "mastiff" } do
		local h = Dog.heft(breed)
		local harder, every = Dog.bites(h)
		local over = Dog.topples(0.9, h, 0.7, 1, false)
		check(breed .. " is likelier to than anything smaller", over > last and wait < every and hit < harder, over)
		check(breed .. " isn't sure of it", Dog.topples(0.9, h, 1, 1, false) < 0.65 and Dog.topples(0.62, h, 1, 1, false) < 0.45 and over > 0.1, over)
		check(breed .. " does about as much in the end", math.abs(Dog.BREEDS[breed].bite * harder / every - 1.12) < 0.24, Dog.BREEDS[breed].bite * harder / every)
		last, wait, hit = over, every, harder
	end
end

do
	local Outfit, Items, Craft, Recipes = shared("Outfit"), shared("Items"), shared("Craft"), shared("Recipes")
	local at, holds = {}, {}
	for name, x in Outfit.all do
		local item = Items.all[name]
		check(name .. " can be picked up", item ~= nil and item.kind == "wear" and e.wrap(rs.Kit.Props):FindFirstChild(item.mesh) ~= nil)
		check(name .. " can be mended", Items.all[x.mend.name] ~= nil and x.mend.count > 0)
		check(name .. " goes somewhere", Outfit.CALLED[x.place] ~= nil and table.find(Outfit.PLACES, x.place) ~= nil)
		at[x.place] = (at[x.place] or 0) + 1
		holds[x.place] = math.max(holds[x.place] or 0, x.holds)
		-- nothing's warm and tough and quiet all at once
		check(name .. " isn't good at everything", not (x.tough >= 2 and x.warm >= 0.3 and x.loud <= 0), x.warm)
	end
	for name, item in Items.all do if item.kind == "wear" then check(name .. " is something", Outfit.all[name] ~= nil) end end
	-- whatever's made goes wherever there's room for it, and that's all of them, not the first four
	do
		local Fittings = shared("Fittings")
		local belt
		for _, x in Outfit.all do if x.tools > 0 and x.place ~= "back" then belt = belt or x end end
		local full = {}
		for i = 1, Outfit.HANDS do full[i] = { name = "hammer", wear = 1 } end
		for i = Outfit.HANDS + 1, Outfit.SLOTS do full[i] = { name = "", wear = 0 } end
		local bag = { mechanism = 1, metal = 4, plank = 4, rags = 9, cloth = 9, tape = 3, wood = 6, stone = 6, cord = 6 }
		local on = { [(belt :: any).place] = { name = (belt :: any).name, wear = 1 } }
		local tray = Fittings.by.tray
		check("nowhere for a hedger", Fittings.maximum(tray, false, bag, full, Outfit.more({})) == 0)
		check("a hedger goes in the belt", Fittings.maximum(tray, false, bag, full, Outfit.more(on)) == 1)
		check("the book says so too", Recipes.card(Recipes.by["workshop/tray"], { tools = full, counts = bag, more = Outfit.more(on) }).why == nil and Recipes.card(Recipes.by["workshop/tray"], { tools = full, counts = bag, more = Outfit.more({}) }).why == "FREE A TOOL SLOT")
		check("and it's where it would go", Outfit.vacant(full, Outfit.more(on), "hedger") == Outfit.free({ full[1], full[2], full[3], full[4] }, on, "hedger"))
		full[6] = { name = "gun38", wear = 0.5 }
		local card = Recipes.card(Recipes.by["gun38/suppress"], { tools = full, counts = { emptytin = 2, wire = 1 }, more = Outfit.more(on) })
		check("what's in the belt can be worked on", card.why == nil, card.why)
	end
	local most = Outfit.POCKETS
	for _, p in Outfit.PLACES do check("something for the " .. p, (at[p] or 0) >= 1) most += holds[p] end
	check("ten to begin with", Outfit.room({}) == 10)
	check("and there's a place on the screen for all it could ever be", most == Outfit.MOST, most)
	-- bare, it's as it always was
	local s = Outfit.sum({}, 1)
	check("nothing on is nothing", s.warm == 0 and s.dry == 0 and s.wade == 0 and s.loud == 0 and s.weight == 0 and s.slow == 0 and s.kick == 1)
	for _, kind in { "claw", "slab", "ram", "rake", "blast", "fall", "bled", "guard" } do
		local takes, opens = Outfit.met(nil, kind)
		check("a " .. kind .. " on bare skin", takes == 0 and opens == 1)
	end
	-- where they land: it all adds up, and a hand up is a hand in the way
	local n = {}
	for i = 0, 999 do local p = Outfit.where("claw", i / 1000) n[p] = (n[p] or 0) + 1 end
	check("claws find all of you", n.body == 400 and n.head == 150 and n.arms >= 299 and n.legs >= 109 and n.feet >= 39, n.arms)
	check("a hand up", Outfit.where("guard", 0.1) == "arms")
	check("falling isn't a blow", Outfit.where("fall", 0.1) == nil)
	-- tough: each step's better than the last, and only the best shuts claws out altogether
	for i = 1, 3 do check("tough " .. i, Outfit.TAKES[i] > Outfit.TAKES[i - 1] and Outfit.OPENS[i] < Outfit.OPENS[i - 1]) end
	local vest = { name = "platevest", wear = 1 }
	local t1, o1 = Outfit.met(vest, "claw")
	local t2, o2 = Outfit.met(vest, "slab")
	check("plate", t1 == Outfit.TAKES[3] and o1 == 0 and t2 == t1 * Outfit.BIG and o2 == 0.5)
	-- and all of it together: worth having from the first piece, and never the whole of a blow
	local suit = {}
	check("bare is bare", Outfit.armour(nil) == 0 and Outfit.armour({}) == 0)
	local last = 0
	for _, name in { "workcoat", "wraps", "hockeyhelmet", "platevest", "bracers", "chaps", "toecaps" } do
		suit[Outfit.all[name].place] = { name = name, wear = 1 }
		local n = Outfit.armour(suit)
		check(name .. " is worth putting on", n > last + 0.015, n) last = n
	end
	check("the lot", last > 0.55 and last < 0.7, last)
	suit.body.wear = 0
	check("rags are nothing", Outfit.armour(suit) < last - 0.2)
	check("torn is no use", Outfit.met({ name = "platevest", wear = 0 }, "claw") == 0)
	check("and it wears", Outfit.after(vest, 42) < 1 and Outfit.after(vest, 1e4) == 0)
	-- the cold: not before the third night, not in a coat and hat, and never enough to kill you
	check("two nights' grace", Outfit.night(2, 1, 0) == 0)
	local fast, far = Outfit.night(3, 1, 0)
	check("then it's cold", fast > 0 and far > 0.3 and far < 0.8, far)
	check("not in a coat and a hat", Outfit.night(40, 1, 0.85) == 0)
	local _, worst = Outfit.night(400, 1, 0)
	check("it won't kill you", worst <= 0.7, worst)
	-- on and off a page, and off somebody's model
	local on = { head = { name = "woolhat", wear = 0.5 }, body = { name = "workcoat", wear = 0 }, back = { name = "rucksack", wear = 1 } }
	local back = Outfit.kept(Outfit.keep(on))
	check("it comes back off the page", back.head.name == "woolhat" and back.body.wear == 0 and back.back.name == "rucksack" and back.legs == nil)
	local read = Outfit.read(Outfit.write(on))
	check("and off a model", read.head == "woolhat" and read.body == "workcoat" and read.back == "rucksack" and string.find(Outfit.write(on), "workcoat~", 1, true) ~= nil)
	check("rubbish on a page is nothing", next(Outfit.kept({ head = 5, body = { "bus", 1 }, legs = { "chaps", 0 / 0 } })) == nil and #Outfit.unfold({ { "bus", 1 }, { "chaps", 0.4 }, 7 }) == 1)
	for a in Outfit.all do for b in Outfit.all do
		if Outfit.all[a].place == Outfit.all[b].place then
			local said = Outfit.compare(a, { name = b, wear = 1 })
			check("something to say about " .. a .. " for " .. b, #said > 3 and #said < 48, said)
		end
	end end
	-- places in your pack
	local counts = { nails = 5, plank = 2, food = 0, rags = 0, wovenpack = 0, quiver = 1 }
	check("as much as you like, if nobody's counting", Items.limit("food", counts) == 5)
	Items.rooms[counts] = { n = 2 }
	check("two things, and room for two", Items.used(counts) == 2 and Items.limit("food", counts) == 0 and Items.limit("nails", counts) == 60)
	check("but the last of something gives up its place", Items.limit("food", counts, { { name = "plank", count = 2 } }) == 5 and Items.limit("food", counts, { { name = "plank", count = 1 } }) == 0)
	counts.wovenpack = 1
	check("a woven pack's five more", Items.room(counts) == 7 and Items.limit("food", counts) == 8)
	counts.wovenpack = 0
	Items.rooms[counts] = { n = 12, back = true }
	check("there's only one of your back", Items.limit("wovenpack", counts) == 0)
	-- everything to wear that can be made can be found in the book, and says what it wants
	for _, j in Craft.HAND do
		if Outfit.all[j.gives] then
			check(j.gives .. " is in the book", Recipes.by[j.id] ~= nil and Recipes.by[j.id].section == "CLOTHING" and #j.cost <= 3)
			local can = false
			for _, c in j.cost do can = Items.limit(c.name) >= c.count check(j.gives .. " can be carried for: " .. c.name, can) end
		end
	end
end

print(string.format("%d passed, %d failed", passed, failed))
process.exit(if failed > 0 then 1 else 0)
