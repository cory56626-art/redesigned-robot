-- Leaving, and coming back. Each visit is a whole server of its own; what's in the store goes from one to the next.
-- PART=path (a path they're on, and what they've learnt), solo (a day's worth of things done, then back twice), friend (somebody who's kept a house walks into another
-- county), pack (what you had on you when you died), workshop (workbench fittings), equipment (finds and attachments), odd (left dead, left down, straight back in, two servers at once, a store that's down), terms (what sort of county it is, and settling it with somebody else there). TITLE=1 runs the screen too.
local process = require("@lune/process")
local fs = require("@lune/fs")
local Engine = require("./engine")
local roblox = require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
local serde = require("@lune/serde")

local bad, good = 0, 0
local function want(ok, what)
	if ok then good += 1 else bad += 1 print("WRONG:", what) end
end
local function same(a, b, what, slack)
	local ok = a == b or (type(a) == "number" and type(b) == "number" and math.abs(a - b) <= (slack or 0.011))
	want(ok, string.format("%s: wanted %s, got %s", what, tostring(b), tostring(a)))
end

-- a server with one player in it. screen: run their side of it as well, and stop at the title
local function visit(o)
	local e = Engine.open(process.env.PLACE or "build/x.rbxl", { reserved = o.reserved, joined = o.joined, others = o.others, arriving = o.arriving, quiet = process.env.LOUD == nil, name = o.name, job = o.job, data = o.data, lag = o.lag or 0.3, uis = { TouchEnabled = true, KeyboardEnabled = false, MouseEnabled = false } })
	e.identity = CF.new()
	local sss, rs = e.game:GetService("ServerScriptService").Server, e.game:GetService("ReplicatedStorage")
	local X = { e = e, rs = rs }
	function X.server(n) return e:require(sss[n], "server") end
	function X.client(n) return e:require(rs.Client[n], "client") end
	function X.shared(n) return e:require(rs.Shared[n], "server") end
	local Land
	local function lie() -- (the shape of the ground, once it's known which county it's the ground of)
		Land = X.shared("Land")
		e.land, e.landMaterial = Land.height, Land.material
		X.server("Build").terrain = function() end
	end
	if o.reserved then e.signal(e.workspace, "attr:County"):Connect(lie) else lie() end
	function X.run(secs) for _ = 1, math.max(1, math.floor(secs * 20 + 0.5)) do e:frame(1 / 20) end e.cx = "server" end
	if o.before then o.before(X) end
	e:start(sss.Main, "server")
	e:join()
	local Net = X.shared("Net")
	X.told = {} -- what the first player's been told, newest last
	if o.screen then
		e:start(e.game:GetService("StarterPlayer").StarterPlayerScripts.Boot.Main, "client")
	end
	function X.texts()
		local out = {}
		for _, g in e.player.PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled then
				for _, d in g:GetDescendants() do
					if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" then out[d.Text] = d end
				end
			end
		end
		return out
	end
	-- waits until there's something that says that, for so long at most
	function X.till(label, secs)
		for _ = 1, (secs or 40) * 10 do
			if X.texts()[label] then return true end
			X.run(0.1)
		end
		return false
	end
	-- through the menus, up to where it's settled what sort of county it's to be
	function X.menus(who)
		want(X.till("PLAY"), "the menu's up")
		X.press("PLAY")
		want(X.till(who, 3), "and asks who with")
		X.press(who)
		X.run(0.6)
	end
	function X.press(label)
		local d = X.texts()[label]
		if d and d:IsA("TextLabel") then d = d.Parent end -- what a chest's button says is a label on top of it
		if not d then want(false, "no button that says " .. label) return end
		e.cx = "client"
		e.signal(e.unwrap(d), "Activated"):Fire()
		e.cx = "server"
	end
	function X.act(...) e:say(rs:FindFirstChild("Act", true), ...) X.run(0.15) end
	function X.report(...) e:say(rs:FindFirstChild("Report", true), ...) end
	for _ = 1, 2400 do
		X.run(0.05)
		if e.game:GetService("Workspace"):GetAttribute("Raised") then break end
	end
	if not o.screen then
		X.report("ready")
		X.run(o.wait or 1.5)
	end
	function X.me() return X.server("People").all[e.player] end
	function X.put(x, z, y)
		local r = X.me().root
		r.CFrame = CF.new(x, (y or ((if X.shared("Nav").cell(V.new(x, 14, z)) > 0 then 13.6 else Land.height(x, z)))) + 2.95, z)
		X.run(0.3)
	end
	function X.page(name)
		local d = e.data.County and e.data.County["p" .. (name or e.player.UserId)]
		return if d then serde.decode("json", d) else nil
	end
	function X.leave() e:leave() X.run(3) end
	function X.faults(note)
		for m, c in e.faults do want(false, note .. ": FAULT x" .. c .. " " .. string.sub(m, 1, 500)) end
		for name, d in e.data do
			for _, v in d do if name == "Flight" then for _, l in serde.decode("json", v).lines do if string.find(l, "fault") then want(false, note .. " " .. l) end end end end
		end
		e.data.Flight = nil
	end
	return X
end

-- how a house stands, in words that can be compared
local function standing(X, id)
	local out = {}
	for _, w in X.server("Openings").describe(id) do
		local b = {}
		for _, y in w[6] do table.insert(b, table.concat(y, "/")) end
		table.sort(b)
		table.insert(out, string.format("%d open %.2f health %d glass %d broken %d [%s]", w[1], w[2], w[3], w[4], w[5], table.concat(b, " ")))
	end
	table.sort(out)
	return table.concat(out, "\n")
end
local function lying(X, id)
	local out = {}
	local Nav = X.shared("Nav")
	X.server("Home").lying(function(p, item, count)
		if Nav.cell(p.Position) // 100 == id then
			table.insert(out, string.format("%s x%d %.1f,%.1f,%.1f", item, count, p.Position.X, p.Position.Y, p.Position.Z))
		end
	end)
	table.sort(out)
	return table.concat(out, "\n")
end
local function calm(X)
	X.server("Director").calm = true
	for _, w in X.server("Brain").all do X.server("Brain").remove(w) end
end
local function skip(X, hour)
	local D, Day = X.server("Director"), X.shared("Day")
	D.began -= Day.untilHour(X.e.now + 1000 - D.began, hour)
	X.e.workspace:SetAttribute("Began", D.began)
	X.run(1)
end
-- keeps a house, the way it would go if everything went well
local function keep(X, id)
	local D = X.server("Director")
	D.strike(id, 500, X.server("World").houses[id].Position)
	same(D.houses[id].state, "siege", "struck hard enough, a knot goes")
	D.houses[id].state = "open"
	want(D.seal(id), "sealing house " .. id)
	X.run(0.2)
end

local part = process.env.PART or "solo"
local t0 = os.clock()

if part == "solo" then
	local data = {}
	local A = visit({ data = data, screen = process.env.TITLE ~= nil, job = "one" })
	local P, D, O, S = A.server("People"), A.server("Director"), A.server("Openings"), A.server("Save")
	if process.env.TITLE then
		A.menus("CO-OP")
		want(A.texts()["START"] ~= nil and A.texts()["CARRY ON"] == nil and A.texts()["NEW COUNTY"] == nil, "there's nothing for somebody new to carry on with")
		A.press("START")
		want(A.till("GO IN", 3), "somebody new gets the three doors, on the way in")
		A.press("GO IN")
		A.run(3)
	end
	same(S.state[A.e.player], "new", "a first visit")
	calm(A)
	local p = A.me()
	want(p ~= nil, "they're in the county")
	P.give(p, "hammer", 1, 0.62) P.give(p, "bat", 1, 0.4)
	P.give(p, "plank", 4) P.give(p, "nails", 33) P.give(p, "food", 2)
	p.hand = 2
	-- something searched, something taken
	local Nav = A.shared("Nav")
	local drawer, thing
	for _, x in A.e.game:GetService("CollectionService"):GetTagged("Use") do
		if x:GetAttribute("Use") == "search" and x.Name == "fridge" and Nav.cell(x.Position) // 100 == 1 then drawer = x end
		if x:GetAttribute("Use") == "take" and x:GetAttribute("Item") == "nails" and Nav.cell(x.Position) // 100 == 5 then thing = x end
	end
	want(drawer ~= nil and thing ~= nil, "something to search and something to take")
	local drawerAt, thingAt = drawer.Position, thing.Position
	A.put(drawerAt.X - 3, drawerAt.Z)
	A.act("search", drawer)
	want(drawer:GetAttribute("Searched") == true, "searched the fridge")
	A.put(thingAt.X + 2, thingAt.Z + 1, thingAt.Y - 0.5)
	local nails = p.counts.nails
	A.act("take", thing)
	want(p.counts.nails > nails, "took the nails off the shelf in Hollis Hardware")
	-- two of the ones who never left, who won't be getting up again
	A.put(A.server("World").rest[1].at.X + 20, A.server("World").rest[1].at.Z, 19)
	D.calm = true
	A.run(1.2)
	local slain = 0
	for _, w in A.server("Brain").all do if slain < 1 and w.state == "still" and not w.dead then w.dead, w.hp = true, 0 slain += 1 end end
	A.run(1.2)
	calm(A)
	-- the farmhouse, and how it's left: boards on two ways, a broken window, a door off its hinges, one ajar
	A.put(-14, -8)
	keep(A, 1)
	for _, at in { 17, 10 } do
		local s = O.by[100 + at]
		if s.o.kind == "door" then s.open = 0 O.refresh(s) end
		O.nailed(s, p.pos, 2)
		same(O.count(s), 2, "two boards on " .. at)
	end
	O.smash(O.by[105], V.new(0, 0, 1))
	O.by[115].open = 0.4 O.refresh(O.by[115])
	for _ = 1, 40 do if O.by[116].broken then break end O.bash(O.by[116], 60, p.pos) end
	want(O.by[116].broken, "a door broken down")
	A.act("drop")
	want(p.slots[2] == nil, "the bat's on the floor")
	p.slots[4] = { name = "pipe_weight", wear = 0.58, load = 3 } -- something they made
	-- two of its walls knocked in, and something living in another
	local W, L = A.server("Hollows"), A.server("Lodgers")
	for _, n in { 1, 3 } do
		local w = W.of[1][n]
		for _ = 1, 20 do if w.open then break end W.strike(w, w.at.Position + V.new(0, 4, 0), 40, A.e.player) end
		want(w.open, "wall " .. n .. " knocked in")
	end
	local guest = L.lodge(1, 2, 41)
	want(guest ~= nil, "it's moved into the second")
	guest.after = 1e9
	-- the chest
	local K = A.server("World").knots[1]
	want(K.chest ~= nil, "there's a chest in the farmhouse bedroom")
	A.put(K.chest.Position.X, K.chest.Position.Z - 3)
	A.act("chest") A.act("put", "nails", 1000) A.act("put", 1, 1000)
	local chest = S.pages[A.e.player].chest
	want((chest.counts.nails or 0) > 30, "nails in the chest")
	same(#chest.tools, 1, "a hammer in it too")
	A.act("fetch", "nails", 12)
	same(p.counts.nails, 12, "and a dozen out again")
	local had = chest.counts.nails
	same(A.server("Home").rob(), "nails", "something goes through it in the night")
	local stolen = math.ceil(had / 2)
	same(chest.counts.nails, had - stolen, "half the nails are gone")
	same(S.pages[A.e.player].taken.counts.nails, stolen, "and it's known who's got them")
	want(A.server("Loot") ~= nil and K.chest:GetAttribute("Use") == "chest", "the tool chest is yours to open now, not to search")
	-- a night and a morning
	skip(A, 2) skip(A, 9.5)
	same(D.day, 2, "it's the second day")
	p.hp, p.food, p.water, p.ankle, p.bleed = 58, 0.44, 0.36, 0.2, 0
	A.put(12, 5)
	p.root.CFrame *= CF.Angles(0, 1, 0)
	A.run(0.1)
	A.report("notebook", { key="bow", on=true })
	A.report("notebook", { key="tripline", pin=true, on=true })
	A.report("notebook", { key="missing", pin=true, on=true })
	p.counts.emptytin, p.counts.pebbles, p.counts.tripline = 2, 3, 1
	p.counts.wovenpack, p.counts.wood = 1, 18
	O.line(O.by[104], 1)
	A.report("told", "swing") A.report("chosen", { bright = 0.35, captions = false, look = 1.4, junk = "x" })
	A.run(0.2)
	-- what they've got better at, and who they were
	A.act("was", "mechanic") P.learn(p, "woods", 300) A.act("habit", "woods", 1, "steady")
	same(p.sk.draw, 0.75, "a steady draw")
	do -- what's been learnt so far, and who's gone since this morning
		local C, Br = A.server("Coroner"), A.server("Brain")
		table.clear(Br.levels) table.clear(C.stale) table.clear(C.tally)
		Br.levels.head, Br.levels.arms, C.stale.arms, C.tally.floor, C.tally[""] = 3, 2, 1, 4, 2
	end
	local mine=A.server("Mine")
	local _,seam=next(mine.seams)
	local panel,vehicle=next(mine.panels)
	mine.strip(panel)
	mine.balance(seam,4,D.day)
	local timber=A.server("Logging")
	local key,tree=next(timber.trees)
	for _=1,tree.cuts do want(timber.chop(p,tree.trunk,1)==true,"cut before leaving") end
	local before = { ways = standing(A, 1), things = lying(A, 1), pos = p.pos, hour = D.hour, food = p.food, hp = p.hp, planks = p.counts.plank }
	want(string.find(before.things, "bat x1") ~= nil, "the bat's lying in the house")
	A.leave()
	local _, bats = before.things:gsub("bat x1", "")
	before.things = lying(A, 1)
	same(select(2, before.things:gsub("bat x1", "")), bats-1, "only the dropped bat went to the chest")
	A.faults("first visit")
	if process.env.KEEP then fs.writeFile(process.env.KEEP, serde.encode("json", data)) end -- for tests/play.luau to come back to
	local page = A.page()
	want(page ~= nil, "there's a page")
	print(string.format("the page: %d bytes; day %d, %.2f; %d gone; kept %s", #data.County.p1, page.day, page.hour, (function() local n = 0 for _ in page.gone do n += 1 end return n end)(), (function() local t = {} for k in page.kept do table.insert(t, k) end return table.concat(t, ", ") end)()))
	same(page.at, "", "nobody's got it open any more")
	want(A.server("People").all[A.e.player] == nil, "they've gone")

	-- back again, on another server
	if process.env.TITLE then
		local lobby = visit({data=data, screen=true, job="lobby"})
		lobby.menus("SOLO")
		want(lobby.texts()["CARRY ON"] and not lobby.me(),"returning player chooses before spawning")
		lobby.leave()
		local after = lobby.page()
		same(after.at,"","released for reservation")
		same(after.bag.counts.plank,page.bag.counts.plank,"unchanged inventory on transfer")
		same(#after.chest.tools,#page.chest.tools,"unchanged chest on transfer")
	end
	local B = visit({ data = data, screen = process.env.TITLE ~= nil, job = "two", reserved="solo" })
	if process.env.TITLE then
		want(B.till("PLAY"), "the menu's up")
		B.press("PLAY") B.run(1)
		local t = B.texts()
		want(t["CO-OP"] == nil and t["DAY 2"] ~= nil and t["THE FARMHOUSE"] ~= nil, "on their own server already: welcomed back with the day and the house")
		for k in t do print("   on the title:", k) end
		B.press("CARRY ON")
		for _ = 1, 60 do B.run(0.1) if B.me() then break end end
		B.run(1)
		same(B.client("Settings").bright, 0.35, "their brightness is as they left it")
		same(B.client("Settings").captions, false, "and no words for sounds")
	end
	local P2, D2, S2 = B.server("People"), B.server("Director"), B.server("Save")
	same(S2.state[B.e.player], "back", "somebody who's been before")
	local q = B.me()
	want(q ~= nil, "they're in")
	want(q.known.was == "mechanic" and q.known.habits.woods1 == "steady" and math.abs((q.known.xp.woods or 0) - p.known.xp.woods) < 0.2 and q.sk.draw == 0.75 and q.sk.secs < 1, "what they're good at came with them")
	same(D2.day, 2, "the same day")
	same(D2.hour, before.hour, "the same time", 0.2)
	same(D2.houses[1].state, "sealed", "the farmhouse is kept")
	local saved = S2.pages[B.e.player]
	local cameBack=B.server("Mine").describe()
	want(cameBack.ore[seam.id] and cameBack.ore[seam.id][1]==4 and cameBack.panels[vehicle],"ore and stripped panel on a second server")
	local cut=B.server("Logging").trees[key]
	want(cut and cut.day and cut.stump and cut.logs[1] and cut.logs[2] and not cut.trunk.CanQuery,"stump and logs carried to another server")
	want(saved.favorites and saved.favorites.bow and saved.pinned=="tripline", "the marked recipes")
	want(q.counts.emptytin==2 and q.counts.pebbles==3 and q.counts.tripline==1, "supplies in the pack")
	want(q.counts.wovenpack==1 and q.counts.wood==18, "the woven pack and a full stack survived the move")
	want(B.server("Openings").by[104].line~=nil, "the line on the farmhouse sill")
	same(standing(B, 1), before.ways, "its doors, windows and boards")
	do
		-- (to within what's written down: a tenth either way)
		local a, b, alike = string.split(lying(B, 1), "\n"), string.split(before.things, "\n"), true
		for i = 1, math.max(#a, #b) do
			local at, bt = string.split(string.gsub(a[i] or "", ".* ", ""), ","), string.split(string.gsub(b[i] or "", ".* ", ""), ",")
			alike = alike and a[i] ~= nil and b[i] ~= nil and string.match(a[i], "^%S+ %S+") == string.match(b[i], "^%S+ %S+")
			for k = 1, 3 do alike = alike and math.abs((tonumber(at[k]) or 1e9) - (tonumber(bt[k]) or -1e9)) < 0.15 end
		end
		want(alike, "what's on its floor")
	end
	want((q.pos - before.pos).Magnitude < 0.5, "stood where they were: " .. tostring(q.pos) .. " not " .. tostring(before.pos))
	same(q.hp, before.hp, "as hurt as they were", 1) same(q.food, before.food, "as hungry") same(q.counts.plank, before.planks, "the planks") same(q.counts.nails, 12, "the nails")
	want(q.slots[1] == nil and q.slots[2] == nil, "the hammer and bat are put away")
	do
		local mine
		for _, t in q.slots do if t.name == "pipe_weight" then mine = t end end
		want(mine ~= nil and math.abs(mine.wear - 0.58) < 0.01 and mine.load == 3, "what they made is still in their hand, tied the way they tied it")
	end
	do
		local C, Br = B.server("Coroner"), B.server("Brain")
		want(Br.levels.head == 3 and Br.levels.arms == 2 and C.stale.arms == 1 and C.tally.floor == 4 and C.tally[""] == 2, "they remember how the last ones went")
		local n = 0
		for i = 1, 20 do
			local w = Br.spawn("resident", "resident_logger", V.new(200 + i * 4, 0, 300), V.new(0, 0, 1), "wander")
			if w.known and w.known.head and Br.all[w.id] then n += 1 end
			Br.remove(w)
		end
		want(n >= 14, string.format("and it shows on %d of the next 20", n))
	end
	local c2 = S2.pages[B.e.player].chest
	same(#c2.tools, 2, "a hammer and the recovered bat")
	same(c2.tools[2] and c2.tools[2][2], "bat", "the bat in the chest")
	same(c2.tools[1] and c2.tools[1][2], "hammer", "which is a hammer") same(c2.tools[1] and c2.tools[1][3], 0.62, "worn as it was")
	same(c2.counts.nails, had - stolen, "what it left of the nails")
	local W2, L2 = B.server("Hollows"), B.server("Lodgers")
	local state = {}
	for n, w in W2.of[1] do state[n] = if w.open then "open" else "whole" end
	same(table.concat(state, " "), "open whole open whole", "the walls")
	local back = L2.of(1)
	want(back ~= nil and back.place.n == 2, "it's still in the second")
	same(back and back.w.hp, 41, "as hurt as it was")
	same(S2.pages[B.e.player].taken.counts.nails, stolen, "with your nails")
	if back then
		B.server("Brain").struck(back.w, "head", 500, V.zero, 100, B.e.player)
		B.run(0.4)
		local found = false
		B.server("Home").lying(function(x, item, count) found = found or (item == "nails" and count == stolen and (x.Position - back.w.pos).Magnitude < 5) end)
		want(found, "and they're all round it once it's dead")
		want(L2.of(1) == nil and next(S2.pages[B.e.player].taken.counts) == nil, "that's the end of it")
	end
	local again, there = nil, nil
	for _, x in B.e.game:GetService("CollectionService"):GetTagged("Use") do
		if x:IsA("BasePart") then
			if (x.Position - drawerAt).Magnitude < 0.05 then again = x end
			if (x.Position - thingAt).Magnitude < 0.05 and x:GetAttribute("Use") == "take" then there = x end
		end
	end
	want(again and again:GetAttribute("Searched") == true, "the fridge is still empty")
	want(there == nil, "the nails aren't back on the shelf")
	want(next(D2.laid()) ~= nil, "one of them isn't getting up again")
	want(P2.beds[1] ~= nil, "they'd wake up in the farmhouse")
	-- the next morning and the one after, some of it's come back
	local empty = 0
	for _, x in B.e.game:GetService("CollectionService"):GetTagged("Use") do if x:GetAttribute("Searched") then empty += 1 end end
	want(empty == 1, "one thing searched, " .. empty)
	want(S2.pages[B.e.player].told.swing == true, "they've had that tip")
	-- the chest opens on their screen
	calm(B)
	local K2 = B.server("World").knots[1]
	B.put(K2.chest.Position.X, K2.chest.Position.Z - 3)
	if process.env.TITLE then
		B.act("chest")
		B.run(0.5)
		local t = B.texts()
		want(t["Your chest"] ~= nil and t["HAMMER"] ~= nil, "the chest's panel, with a hammer in it")
		same(B.client("Hud").menu, true, "and the thumbs are put away")
		B.press("HAMMER") B.run(0.5)
		want(q.slots[1] ~= nil and q.slots[1].name == "hammer", "tap it and it's in your hand")
		B.press("BACK") B.run(0.2)
		same(B.client("Hud").menu, false, "back to the county")
	else
		B.act("fetch", 1, 1) want(q.slots[1] ~= nil and q.slots[1].name == "hammer", "the hammer out of the chest")
	end
	B.leave()
	B.faults("second visit")
	local page2 = B.page()
	want(page2.gone["guest harlan"] ~= nil and page2.kept.harlan.guest == nil and #page2.kept.harlan.walls == 2, "and that's written down")
	want(page2.gone["wall harlan 1"] ~= nil and page2.gone["wall harlan 3"] ~= nil, "the walls with it")

	-- and a clean start
	local C = visit({ data = data, screen = process.env.TITLE ~= nil, job = "three" })
	if process.env.TITLE then
		C.menus("CO-OP")
		C.press("NEW COUNTY") C.run(0.3)
		C.press("START OVER") C.run(0.3)
		want(C.till("TAP AGAIN TO LOSE DAY " .. C.server("Save").pages[C.e.player].day, 1), "it asks twice")
		want(not C.me(), "and hasn't gone anywhere")
		C.press("TAP AGAIN TO LOSE DAY " .. C.server("Save").pages[C.e.player].day)
		C.run(4)
		local D3 = C.server("Director")
		same(D3.day, 1, "the first evening") same(D3.houses[1].state, "knot", "nothing's been kept") same(#C.server("Save").pages[C.e.player].chest.tools, 0, "an empty chest")
		want(C.server("Save").pages[C.e.player].told.swing == true, "but they needn't be told how to swing")
		C.leave()
		C.faults("third visit")
		local last = C.page()
		want(next(last.kept) == nil and last.day == 1, "and that's what's written down")
	end

elseif part == "equipment" then
	local function trial(X) X.server("Finds").trial=true end
	local function find(X,base)
		local items=X.shared("Items").all
		local found
		X.server("Home").lying(function(p,name)
			local g=items[name] and items[name].gun
			if name==base or (g and g.pattern==base and g.fault) then
				want(not found,"unique "..base)
				found=p
			end
		end)
		return found
	end
	local data={}
	local A=visit({data=data,job="one",before=trial})
	calm(A)
	local rifle=find(A,"rifle")
	local hollis=find(A,"gun12")
	local sheriff=find(A,"gun38")
	local gear=find(A,"mechanism")
	assert(rifle and hollis and sheriff and gear)
	-- A search uses the same county seed, regardless of visit order.
	local function searches(X)
		local loot=X.server("Loot")
		local guns=X.shared("Guns").all
		local slots={}
		for i=1,96 do
			for _,f in loot.roll("armoury",i) do
				if guns[f.name] then table.insert(slots,i.."="..f.name) end
			end
		end
		return table.concat(slots,",")
	end
	local rolled=searches(A)
	want(rolled~="","test county can turn up a gun in a search")
	local snapshot=A.server("Finds").describe()
	local function take(p)
		A.put(p.Position.X,p.Position.Z,p.Position.Y)
		A.act("take",p)
		want(not p.Parent,"took "..p.Name)
	end
	take(gear)
	take(rifle)
	local me=A.me()
	local slot=if me.slots[1] and me.slots[1].name==rifle:GetAttribute("Item") then 1 else 2
	local gun=me.slots[slot]
	assert(gun and gun.name==rifle:GetAttribute("Item"))
	me.slots[3]=A.server("People").tool("backedbow",.74,17)
	me.slots[4]=A.server("People").tool("hedger",.62,1)
	me.counts.quiver,me.counts.blunts=1,6
	A.put(12,5)
	A.leave()
	A.faults("leaving with the rifle")
	local B=visit({data=data,job="two",before=trial})
	calm(B)
	local page=B.server("Finds").describe()
	same(page.seed,snapshot.seed,"county seed survives")
	for k,id in snapshot.placed do same(page.placed[k],id,"original roll "..k) end
	same(searches(B),rolled,"search conditions survive a new server")
	same(find(B,"gun12"):GetAttribute("Item"),hollis:GetAttribute("Item"),"Hollis hasn't rerolled")
	same(find(B,"gun38"):GetAttribute("Item"),sheriff:GetAttribute("Item"),"sheriff hasn't rerolled")
	want(not find(B,"mechanism") and not find(B,"rifle"),"no second mechanism or rifle")
	local p=B.me()
	same(p.counts.mechanism,1,"one mechanism")
	same(p.slots[slot].name,gun.name,"condition survives")
	same(p.slots[slot].load,gun.load,"loaded find")
	same(p.slots[3].load,17,"sling survives")
	same(p.slots[4].load,1,"Hedger loaded")
	same(p.counts.quiver,1,"quiver survives")
	same(p.counts.blunts,6,"blunt arrows survive")
	B.server("People").die(p,V.zero,"claw")
	B.run(.3)
	B.leave()
	B.faults("on return")
	local after=visit({data=data,job="after death",before=trial})
	calm(after)
	want(not find(after,"mechanism") and not find(after,"rifle"),"no new finds after a first-night death")
	same(after.server("Finds").describe().seed,snapshot.seed,"death leaves the county's rolls intact")
	after.leave()
	after.faults("after death")
	local old={}
	local C=visit({data=old,job="old"})
	calm(C)
	C.me().slots[2]=C.server("People").tool("gun38",.12,4,true)
	C.leave()
	local D=visit({data=old,job="upgrade",before=trial})
	calm(D)
	same(searches(D),"","old searches keep the original loot table")
	want(D.server("Finds").describe()==nil,"legacy county has no new rolls")
	same(find(D,"rifle"):GetAttribute("Item"),"rifle","old wall rifle stays usable")
	local pistol=D.me().slots[2]
	want(pistol.name=="gun38" and pistol.suppressed and pistol.load==4 and pistol.wear==.12,"old possessions stay intact")
	D.leave()
	D.faults("old county")
elseif part == "workshop" then
	local function shed(X)
		for _,b in X.e.game:GetService("CollectionService"):GetTagged("Use") do
			if b:GetAttribute("Use")=="bench" and (b.Position-V.new(49,16,-17)).Magnitude<12 then return b end
		end
		error("no shed")
	end
	local data = {}
	local A = visit({data=data,job="one"})
	calm(A)
	local bench = shed(A)
	local at = bench.Position + bench.CFrame.LookVector*2.6
	A.put(at.X,at.Z)
	local counts = A.me().counts
	counts.plank, counts.nails, counts.wood = 2,4,2
	A.act("workshop","fit",1,bench,"guide")
	A.run(4)
	A.act("workshop","finish",1)
	A.report("notebook",{key="workshop/guide",on=true})
	A.report("notebook",{key="workshop/guide",pin=true,on=true})
	A.run(.5)
	same(bench:GetAttribute("Fittings"),1,"fitted in the shed")
	A.leave()
	A.faults("first visit")
	local B = visit({data=data,job="two"})
	calm(B)
	local restored = shed(B)
	local page = B.server("Save").pages[B.e.player]
	want(page.favorites["workshop/guide"] and page.pinned=="workshop/guide","a saved workshop recipe")
	same(restored:GetAttribute("Fittings"),1,"restored to the same bench")
	want(restored:FindFirstChild("SAW GUIDE")~=nil,"the guide is visible")
	same(B.me().counts.plank,0,"paid once")
	B.put(at.X,at.Z)
	B.act("workshop","make",2,restored,"guide")
	B.run(3.7)
	B.act("workshop","finish",2)
	B.run(.25)
	same(B.me().counts.plank,3,"using the saved guide")
	same(B.me().counts.wood,0,"nothing doubled")
	B.leave()
	B.faults("second visit")
elseif part == "friend" then
	-- somebody who's kept the farmhouse and the sheriff's
	local data = {}
	local A = visit({ data = data, name = "Friend", job = "one" })
	calm(A)
	keep(A, 1) keep(A, 6)
	local s = A.server("Openings").by[110]
	A.server("Openings").nailed(s, A.me().pos, 2)
	A.put(-14, -8)
	A.server("People").give(A.me(), "wrench", 1, 0.5) A.server("People").give(A.me(), "food", 3)
	A.act("put", "food", 2)
	A.act("drop")
	skip(A, 23) skip(A, 12)
	A.leave() A.faults("the friend, alone")
	local friend = A.page()
	want(friend.kept.harlan ~= nil and friend.kept.sheriff ~= nil, "two houses on the friend's page")
	local id = "p" .. A.e.player.UserId
	-- somebody else's county: new, still on its first evening, and they're in the farmhouse with a hammer on the floor
	local B = visit({ data = data, job = "two" })
	calm(B)
	local P, D, O = B.server("People"), B.server("Director"), B.server("Openings")
	B.put(-14, -8)
	P.give(B.me(), "hammer", 1, 0.9)
	B.act("drop")
	O.nailed(O.by[110], B.me().pos, 2)
	local h0 = D.hour
	B.e:join2("Friend")
	B.run(0.6)
	B.e:say2(B.rs:FindFirstChild("Report", true), "ready")
	B.run(1.5)
	local mate = P.all[B.e.mate]
	want(mate ~= nil, "the friend's in")
	same(D.day, 1, "it's still the first day here") want(math.abs(D.hour - h0) < 0.6, "and the same evening")
	same(D.houses[1].state, "sealed", "the farmhouse came with them") same(D.houses[6].state, "sealed", "and the sheriff's")
	same(O.count(O.by[110]), 2, "both their boards on the bedroom window")
	local floor = lying(B, 1)
	want(string.find(floor, "hammer x1") ~= nil and not string.find(floor, "wrench x1"), "the host's hammer stayed and the friend's wrench was recovered")
	local function recovered(page)
		local tools = page.chest.tools
		want(#tools == 1 and tools[1][2] == "wrench" and tools[1][3] == .5, "one half-worn wrench in the friend's chest")
	end
	recovered(B.server("Save").pages[B.e.mate])
	-- while they're both there: another house
	keep(B, 7)
	skip(B, 23) skip(B, 9)
	same(D.day, 2, "a night later")
	B.e:leave2() B.run(3)
	local after = B.page(B.e.game and string.sub(id, 2))
	want(after.kept.marsh ~= nil, "the friend takes the Marsh House home with them")
	same(after.day, friend.day + 1, "a day older") want(next(after.gone) ~= nil or next(friend.gone) == nil, "their own county's drawers are as they were")
	B.leave() B.faults("two of them")
	local host = B.page()
	want(host.kept.marsh ~= nil, "and it's the host's as well")
	want(host.kept.harlan == nil and host.kept.sheriff == nil, "but not the houses that only came with the friend")
	-- home again
	local C = visit({ data = data, name = "Friend", job = "three" })
	for _, k in { 1, 6, 7 } do same(C.server("Director").houses[k].state, "sealed", "the friend's own county, house " .. k) end
	same(C.server("Director").day, friend.day + 1, "their own day")
	recovered(C.server("Save").pages[C.e.player])
	same(C.server("Save").pages[C.e.player].chest.counts.food, 2, "their own chest")
	C.leave() C.faults("home")

elseif part == "pack" then
	-- what they had on them when they died, from one server to the next: once walking about, once lying there, once half taken
	local data = {}
	local function pack(X) return X.server("Packs").all[1] end
	local function count(X, name) return X.me().counts[name] or 0 end
	local A = visit({ data = data, job = "one" })
	calm(A) keep(A, 1)
	A.put(30, 210)
	local P = A.server("People")
	A.me().slots, A.me().hand = { { name = "axe", wear = 0.44 }, P.tool("gun12", 0.7, 3) }, 1
	for name, n in { nails = 21, plank = 3, rags = 2 } do A.me().counts[name] = n end
	A.server("Director").calm = false
	P.die(A.me(), V.new(0, 0, 0), "claw")
	A.run(8)
	want(pack(A) and pack(A).w ~= nil, "it's up, and it has it")
	A.leave() A.faults("one")
	local page = A.page()
	want(page.packs and #page.packs == 1 and page.packs[1].counts.nails == 21 and #page.packs[1].tools == 2, "written down with them")
	want(#A.server("Packs").all == 0, "and gone from there")
	-- the next day: it's lying where it had got to
	local B = visit({ data = data, job = "two", wait = 3 })
	calm(B)
	local x = pack(B)
	want(x and x.part and ((x.at - V.new(page.packs[1].at[1], 0, page.packs[1].at[3])) * V.new(1, 0, 1)).Magnitude < 0.2, "there it is")
	B.server("Save").soon() B.run(4)
	want(#B.page().packs == 1, "and still written down, with nobody having touched it")
	-- too far off to reach, and then not. No room for all of it
	B.act("loot", x.part)
	want(count(B, "nails") == 0, "not from over here")
	B.put(x.at.X + 2, x.at.Z)
	local limit = B.shared("Items").limit("nails", B.me().counts)
	B.me().counts.nails = limit - 6
	for i = 1, 4 do B.me().slots[i] = B.me().slots[i] or { name = "spade", wear = 1 } end
	B.act("loot", x.part)
	same(count(B, "nails"), limit, "as many as there was room for")
	same(count(B, "plank"), 3, "the planks")
	want(pack(B) ~= nil and pack(B).bag.counts.nails == 15, "the rest are in it")
	B.leave() B.faults("two")
	page = B.page()
	want(#page.packs == 1 and page.packs[1].counts.nails == 15 and page.packs[1].counts.plank == nil and #page.packs[1].tools == 2, "and that's what's written down")
	-- and the last of it
	local C = visit({ data = data, job = "three", wait = 3 })
	calm(C)
	x = pack(C)
	C.put(x.at.X + 2, x.at.Z)
	C.me().slots, C.me().counts.nails = {}, 0
	C.act("loot", x.part)
	want(pack(C) == nil, "that's all of it")
	same(count(C, "nails"), 15, "the nails")
	local axe, gun
	for _, t in C.me().slots do axe = axe or (t.name == "axe" and t) gun = gun or (t.name == "gun12" and t) end
	want(axe and gun, "the axe and the gun")
	if axe and gun then same(axe.wear, 0.44, "as worn as it was") same(gun.load, 3, "as loaded as it was") end
	C.leave() C.faults("three")
	want(#(C.page().packs or {}) == 0, "and nothing's written down now")
	-- a page with nonsense in it
	page = C.page()
	page.packs = { { at = { 1, 2 }, tools = 4 }, { at = { 20, 13, 300 }, tools = { { 10, "axe", 1 }, { 1, "nosuch", 1 } }, counts = { nosuch = 4, nails = -2 } }, "x" }
	data.County["p" .. C.e.player.UserId] = serde.encode("json", page)
	local D = visit({ data = data, job = "four", wait = 3 })
	want(D.me() ~= nil and #D.server("Packs").all == 0, "nothing comes of nonsense")
	D.leave() D.faults("four")
	-- a box left on the step isn't a pack: it's still there however often they come and go, and it doesn't push a pack out
	data.County["p" .. D.e.player.UserId] = nil
	local E = visit({ data = data, job = "five", wait = 3 })
	calm(E) keep(E, 1)
	E.server("Packs").box(E.e.player, { slots = { { name = "axe", wear = 1 } }, counts = { round38 = 9 } }, V.new(1.5, 13.6, 20))
	for i = 1, 3 do E.server("Packs").lost(E.e.player, { slots = {}, counts = { nails = i } }, V.new(10 + 4 * i, 0, 60)) end
	E.run(1)
	E.leave() E.faults("five")
	local F = visit({ data = data, job = "six", wait = 3 })
	calm(F)
	local boxes, packs, it = 0, 0, nil
	for _, q in F.server("Packs").all do if q.box then boxes += 1 it = q else packs += 1 end end
	same(boxes, 1, "the box is still on the step")
	want(packs >= 1, "and so are the packs", packs)
	want(it and it.part and it.part.Name == "Box" and it.bag.counts.round38 == 9, "with what was in it")
	if it then
		F.put(it.at.X, it.at.Z + 2)
		F.act("loot", it.part)
		same(count(F, "round38"), 9, "and it's theirs")
	end
	F.leave() F.faults("six")
elseif part == "belt" then
	-- nine tools about them, from one server to the next: worn; in the pack they dropped; and with the belt gone from the page
	local data = {}
	local WEAR = { back = "rucksack", belt = "toolbelt", strap = "sling" }
	local NINE = { "hammer", "crowbar", "hatchet", "bat", "wrench", "gun38", "spade", "machete", "axe" }
	local function slots(X) local out = {} for i = 1, 9 do local t = X.me().slots[i] out[i] = t and t.name or "-" end return table.concat(out, " ") end
	local all = table.concat(NINE, " ")
	local A = visit({ data = data, job = "one" })
	calm(A) keep(A, 1)
	A.put(30, 210)
	local P = A.server("People")
	for at, name in WEAR do A.me().outfit[at] = { name = name, wear = 0.7 } end
	A.me().slots = {}
	for i, name in NINE do A.me().slots[i] = P.tool(name, 0.5 + i / 20, if name == "gun38" then 4 else nil) end
	A.me().hand = 9
	P.sendOutfit(A.me()) P.sendBag(A.me())
	A.run(0.3)
	same(slots(A), all, "nine of them, to begin with")
	A.leave() A.faults("one")
	local B = visit({ data = data, job = "two", wait = 3 })
	calm(B)
	same(slots(B), all, "all nine, where they were")
	same(B.me().hand, 9, "and the axe in hand")
	same(B.me().slots[6].load, 4, "as loaded") same(B.me().slots[8].wear, 0.9, "and as worn")
	same(B.me().outfit.belt and B.me().outfit.belt.name, "toolbelt", "the belt's on")
	B.server("Director").calm = false
	B.put(30, 210)
	B.server("People").die(B.me(), V.new(0, 0, 0), "claw")
	B.run(8) B.leave() B.faults("two")
	local C = visit({ data = data, job = "three", wait = 3 })
	calm(C)
	local x = C.server("Packs").all[1]
	want(x ~= nil, "their pack's still there")
	C.put(x.at.X + 2, x.at.Z)
	C.me().slots = {}
	C.act("loot", x.part) C.run(0.3)
	if #C.server("Packs").all > 0 then C.act("loot", x.part) C.run(0.3) end
	local had = {}
	for _, t in C.me().slots do table.insert(had, t.name) end
	table.sort(had)
	local want9 = table.clone(NINE) table.sort(want9)
	same(table.concat(had, " "), table.concat(want9, " "), "and all nine out of it")
	want(#C.server("Packs").all == 0, "with nothing left in it")
	C.leave() C.faults("three")
	-- no belt on the page, nor anything else
	local page = C.page()
	page.outfit, page.spare = nil, nil
	data.County["p" .. C.e.player.UserId] = serde.encode("json", page)
	local D = visit({ data = data, job = "four", wait = 3 })
	calm(D)
	local n, floor = 0, 0
	D.lying = {}
	for i, _ in D.me().slots do n += 1 want(i <= 4, "nothing where nothing can be: " .. i) end
	for _, t in D.e.game:GetService("CollectionService"):GetTagged("Use") do
		if t:GetAttribute("Use") == "take" and (t:GetAttribute("Wear") or 1) < 1 and table.find(NINE, t:GetAttribute("Item") or "") and t:IsDescendantOf(D.e.workspace) and (t.Position - D.me().pos).Magnitude < 14 then floor += 1 table.insert(D.lying, t:GetAttribute("Item") .. " " .. t:GetAttribute("Wear")) end
	end
	print("   to hand:", slots(D)) print("   on the floor:", table.concat(D.lying, ", "))
	same(n, 4, "four of them to hand") same(floor, 5, "and the other five at their feet")
	D.leave() D.faults("four")
elseif part == "pair" then
	-- one in each hand, from one server to the next; and what's been put in the county since they were last in it
	local data = {}
	local Guns
	local A = visit({ data = data, job = "one" })
	calm(A)
	Guns = A.shared("Guns")
	local function late(X, id)
		local out = {}
		X.server("Home").lying(function(p, item) if p:GetAttribute("Late") and (not id or X.shared("Nav").cell(p.Position) // 100 == id) then table.insert(out, item .. "@" .. X.shared("Nav").cell(p.Position) // 100) end end)
		table.sort(out)
		return out
	end
	local new = late(A)
	print("   new things:", table.concat(new, ", "))
	same(#new, 5, "five of them")
	local homes = {}
	for _, x in new do homes[string.match(x, "^(%w+)@")] = tonumber(string.match(x, "@(%d+)$")) end
	keep(A, homes.gun38) -- (the only one of them that's in a house you can keep)
	A.put(30, 210)
	local P = A.server("People")
	A.me().slots = { P.tool("hammer", 1), P.tool("gun38", 0.8, Guns.load(4, 1, 0, 0)), P.tool("nailgun", 0.7, Guns.load(7, 0, 0, 0)), P.tool("pipe38", 0.5, Guns.load(1, 0, 0, 0)) }
	A.me().hand = 2
	P.sendBag(A.me())
	A.act("pair", 2, 3, "gun38", "nailgun")
	want(A.me().slots[2].mate ~= nil and A.me().slots[3] == nil, "a pair, in the one place")
	-- another two of them in the chest
	A.me().slots[3] = P.tool("nailgun", 0.6, Guns.load(3, 0, 0, 0)) A.me().slots[3].mate = P.tool("pipe38", 0.9, Guns.load(1, 0, 0, 0))
	P.sendBag(A.me())
	A.server("Save").pages[A.e.player].chest.tools = { P.row(0, A.me().slots[3]) }
	A.me().slots[3] = nil P.sendBag(A.me())
	A.leave() A.faults("one")
	-- as it'd be if it had been kept before any of them were there; and as a pair of them was kept when they'd a place each
	local page = A.page()
	do
		local c = page.chest.tools[1]
		want(c and c[2] == "nailgun" and c[6] and c[6][1] == "pipe38" and c[6][2] == 0.9, "two of them in the chest, as one thing")
		local at for i, x in page.bag.tools do if x[1] == 2 then at = i end end
		local m = page.bag.tools[at][6]
		want(m and m[1] == "nailgun", "and written down as one thing")
		page.bag.tools[at][6] = nil
		table.insert(page.bag.tools, { 3, m[1], m[2], m[3], m[4] })
		page.bag.pair = { 2, 3 }
	end
	local n = 0
	for _, h in page.kept do
		h.late = nil
		for i = #h.things, 1, -1 do local x = h.things[i][1] if x == "nailgun" or x == "flaregun" or x == "gun38" and math.abs(h.things[i][3] - 0.55) < 0.01 then table.remove(h.things, i) n += 1 end end
	end
	same(n, 1, "it was on the page")
	data.County["p" .. A.e.player.UserId] = serde.encode("json", page)
	local B = visit({ data = data, job = "two", wait = 3 })
	calm(B)
	local q = B.me()
	want(q.slots[2].mate and q.slots[2].name == "gun38" and q.slots[2].mate.name == "nailgun" and q.slots[3] == nil, "still a pair, the same way round, and now it's only the one place")
	same(q.hand, 2, "in their right hand") same(q.slots[2].load, Guns.load(4, 1, 0, 0), "as loaded") same(q.slots[2].mate.load, Guns.load(7, 0, 0, 0), "and the other") same(q.slots[2].mate.wear, 0.7, "and as worn")
	same(q.slots[4].name, "pipe38", "and the pipe pistol")
	same(table.concat(late(B), ","), table.concat(new, ","), "and the new things are in the houses they'd already kept")
	-- take one, and it's gone for good
	local got
	B.server("Home").lying(function(p, item) if item == "gun38" and p:GetAttribute("Late") then got = p end end)
	B.put(got.Position.X, got.Position.Z + 2)
	q.slots[1] = nil
	B.act("take", got) B.run(0.4)
	local has = 0 for _, t in q.slots do if t.name == "gun38" then has += 1 end end
	same(has, 2, "two revolvers, now")
	B.leave() B.faults("two")
	local C = visit({ data = data, job = "three", wait = 3 })
	calm(C)
	local again = 0
	C.server("Home").lying(function(p, item) if item == "gun38" and C.shared("Nav").cell(p.Position) // 100 == homes.gun38 then again += 1 end end)
	same(again, 0, "and there isn't another where it was")
	want(C.me().slots[2].mate and C.me().slots[2].mate.load == Guns.load(7, 0, 0, 0), "still a pair")
	-- a page with nonsense on it
	C.leave() C.faults("three")
	page = C.page()
	page.bag.pair = { 1, 9 }
	for _, x in page.bag.tools do if x[1] == 2 then x[6] = { "rifle", 1, 3 } end end
	data.County["p" .. C.e.player.UserId] = serde.encode("json", page)
	local D = visit({ data = data, job = "four", wait = 3 })
	want(D.me().slots[2] ~= nil and D.me().slots[2].mate == nil, "nonsense is no pair, and takes nothing with it")
	D.leave() D.faults("four")
elseif part == "long" then
	-- the lever rifle and the crossbow: what's in them, and what sort of arrow it was; and the one on the wall's there for
	-- somebody who'd kept the house before it was
	local data = {}
	local A = visit({ data = data, job = "one" })
	calm(A)
	local Guns, P = A.shared("Guns"), A.server("People")
	local function wall(X)
		local got, box, id = nil, nil, nil
		X.server("Home").lying(function(p, item)
			if item == "lever" then got, id = p, X.shared("Nav").cell(p.Position) // 100 end
		end)
		X.server("Home").lying(function(p, item) if item == "round38" and p:GetAttribute("Late") and X.shared("Nav").cell(p.Position) // 100 == id then box = p end end)
		return got, box, id
	end
	local gun, box, id = wall(A)
	want(gun and box, "it's on the wall, and what it takes on the table")
	keep(A, id)
	A.me().slots = { P.tool("lever", 0.8, Guns.load(5, 0, 0, 0)), P.tool("crossbow", 0.7, Guns.load(1, 0, 0, 1)), P.tool("crossbow", 0.5, Guns.load(1, 0, 0, 0)), P.tool("crossbow", 0.4, 0) }
	A.me().hand = 2
	P.sendBag(A.me())
	A.leave() A.faults("one")
	local page, n = A.page(), 0
	for _, h in page.kept do
		h.late = nil
		for i = #h.things, 1, -1 do local x = h.things[i][1] if x == "lever" then table.remove(h.things, i) n += 1 end end
	end
	same(n, 1, "it was on the page")
	data.County["p" .. A.e.player.UserId] = serde.encode("json", page)
	local B = visit({ data = data, job = "two", wait = 3 })
	calm(B)
	local q = B.me()
	same(q.slots[1].name .. q.slots[1].load, "lever" .. Guns.load(5, 0, 0, 0), "the rifle")
	same(q.slots[2].name .. q.slots[2].load, "crossbow" .. Guns.load(1, 0, 0, 1), "a blunt one on it")
	same(q.slots[3].name .. q.slots[3].load, "crossbow" .. Guns.load(1, 0, 0, 0), "a sharp one on it")
	same(q.slots[4].load, 0, "and nothing on it")
	gun = wall(B)
	want(gun, "it's come to a house they'd kept already")
	if gun then
		B.put(gun.Position.X, gun.Position.Z + 2)
		q.slots[4] = nil
		B.act("take", gun) B.run(0.4)
		want(q.slots[4] and q.slots[4].name == "lever", "off the wall")
	end
	B.leave() B.faults("two")
	local C = visit({ data = data, job = "three", wait = 3 })
	calm(C)
	want(not wall(C), "and taken once, it isn't put back")
	C.leave() C.faults("three")
elseif part == "early" then
	-- never played before, in a friend's county on the first evening, and off home without getting up off the floor
	local data = {}
	local A = visit({ data = data, job = "one" })
	calm(A)
	local P = A.server("People")
	local Report = A.rs:FindFirstChild("Report", true)
	local function come(what)
		A.e:join2("Friend") A.run(0.6) A.e:say2(Report, "ready") A.run(5) -- (nothing hurts for the first four)
		local m = P.all[A.e.mate]
		want(m ~= nil and m.alive and not m.down, "in, and on their feet: " .. what)
		return m, A.server("Save").state[A.e.mate]
	end
	local function has(m) for _, t in m.slots do if t.name == "axe" then return t.wear end end return nil end
	local m, how = come("first")
	same(how, "new", "never here before")
	P.give(m, "axe", 1, 0.6) P.give(m, "nails", 5) P.give(m, "workcoat", 1, 0.8)
	P.hurt(m, 1e4, m.pos, "claw") A.run(0.3)
	want(m.down and m.alive, "down, with somebody still standing")
	A.e:leave2() A.run(3)
	m, how = come("left while down")
	same(how, "back", "they've been here before")
	same(has(m), 0.6, "with their axe") same(m.counts.nails, 5, "and their nails")
	want(m.outfit.body ~= nil and m.outfit.body.name == "workcoat", "and their coat on")
	-- and dead: it's all in the one pack, and there's something put in their hand
	P.die(m, V.new(0, 0, 0), "claw") A.run(0.3)
	A.e:leave2() A.run(3)
	m, how = come("left while dead")
	same(how, "back", "and before that")
	want(next(m.slots) ~= nil and not has(m), "with somebody's old something")
	local x = A.server("Packs").all[1]
	want(x ~= nil and x.part ~= nil and x.bag.counts.nails == 5, "and their pack's lying where they fell")
	-- a plank up at a window, and no room in their pack for it when they go down: it's on the floor
	local O, Items = A.server("Openings"), A.shared("Items")
	local s = O.by[110]
	m.counts.plank = Items.limit("plank", m.counts)
	local function planks() local n = 0 A.server("Home").lying(function(_, item, count) if item == "plank" then n += count end end) return n end
	local n0 = planks()
	m.root.CFrame = CF.new(s.o.pos + V.new(0, 0, 3)) A.run(0.1)
	want(O.hold(s, m.pos, m.player) ~= nil, "holding one up")
	P.hurt(m, 1e4, m.pos, "claw") A.run(0.3)
	want(m.down, "down again")
	same(m.counts.plank, Items.limit("plank", m.counts), "their pack's still full") same(planks(), n0 + 1, "and the other one's at their feet")
	A.e:leave2() A.run(3) A.leave() A.faults("early")
elseif part == "path" then
	-- what somebody's learnt on a path (shared/Paths) comes back with them, and their weapons were theirs the whole time; and
	-- somebody who isn't a tester by then is off it, with nothing lost by it
	local data, may = {}, true
	local function allow(X) X.server("Command") X.server("Paths").may = function() return may end end
	local function tools(X) local out = {} for i, t in X.me().slots do table.insert(out, string.format("%d %s %.2f %s", i, t.name, t.wear, tostring(t.load))) end table.sort(out) return table.concat(out, ", ") end
	local A = visit({ data = data, job = "one" })
	allow(A)
	local W, People = A.server("Paths"), A.server("People")
	calm(A)
	A.me().slots = { { name = "axe", wear = 0.7 }, { name = "gun38", wear = 0.9, load = 4 } }
	A.me().hand = 1
	People.sendBag(A.me())
	want(W.turn(A.e.player, "sawyer", true), "on it")
	W.given(A.e.player, "point") W.given(A.e.player, "point") W.given(A.e.player, "point")
	W.learn(A.me(), 31)
	A.act("learn", "oil") A.act("learn", "burn")
	local known = W.of[A.e.player].known
	want(known.nodes.burn ~= nil and known.nodes.oil ~= nil, "two things learnt")
	local function told(k) local out = {} for id, n in k.nodes do table.insert(out, id .. n) end table.sort(out) return string.format("%s %s %d and %.0f: %s", k.id, tostring(k.on), k.extra, k.xp, table.concat(out, " ")) end
	local was, had = told(known), tools(A)
	same(A.me().hand, 0, "with nothing in hand")
	A.leave() A.faults("the first time")
	local B = visit({ data = data, job = "two", before = allow })
	local WB = B.server("Paths")
	want(WB.on(B.me()) ~= nil, "on it still")
	if WB.of[B.e.player] then same(told(WB.of[B.e.player].known), was, "with all they knew") end
	same(tools(B), had, "and all they carried") same(B.me().hand, 0, "and none of it in hand")
	B.leave() B.faults("the second time")
	may = false
	local C = visit({ data = data, job = "three", before = allow })
	local WC = C.server("Paths")
	want(WC.on(C.me()) == nil, "not a tester: not on it")
	C.act("path", "rip", V.zAxis, {}, nil, nil, 20, 0) C.act("learn", "teeth")
	same(WC.of[C.e.player] and WC.of[C.e.player].hot or 0, 0, "and nothing comes of asking")
	same(tools(C), had, "their tools are where they were")
	C.act("equip", 1) same(C.me().hand, 1, "and in their hands when they ask")
	C.leave() C.faults("the third time")
	may = true
	local D = visit({ data = data, job = "four", before = allow })
	local d = D.server("Paths").of[D.e.player]
	want(d ~= nil and d.known.nodes.burn ~= nil and d.known.nodes.oil ~= nil and d.known.extra == 3, "asked back: what they'd learnt is there")
	D.leave() D.faults("the fourth time")
elseif part == "odd" then
	-- left while dead
	local data = {}
	local A = visit({ data = data, job = "one" })
	calm(A) keep(A, 1)
	A.server("People").give(A.me(), "axe", 1, 1)
	A.server("People").die(A.me(), V.new(0, 0, 0), "claw")
	A.run(0.3) A.leave() A.faults("dead")
	local page = A.page()
	want(page.bag == nil and page.place == nil, "what they had is walking about without them")
	local B = visit({ data = data, job = "two" })
	calm(B)
	want((B.me().pos - B.server("World").knots[1].bed.Position).Magnitude < 12, "they wake in the farmhouse: " .. tostring(B.me().pos))
	same(B.me().slots[1] and B.me().slots[1].name, "spade", "with somebody's old spade")
	-- straight out and straight back in, on the same server, before it's finished writing them up
	B.server("People").give(B.me(), "sledge", 1, 0.8)
	B.e:leave() B.run(0.05)
	local old = B.e.player
	B.e:join2("Tester")
	B.run(0.4)
	B.e:say2(B.rs:FindFirstChild("Report", true), "ready")
	B.run(3)
	local m = B.server("People").all[B.e.mate]
	want(m ~= nil and old ~= B.e.mate, "back in on the same server")
	if m then
		local has = {}
		for _, t in m.slots do has[t.name] = true end
		want(has.sledge, "with the sledgehammer they'd only just picked up")
		B.server("People").give(m, "crowbar", 1, 1)
	end
	B.e:leave2() B.run(3) B.faults("straight back in")
	page = B.page("1")
	want(page.kept.harlan ~= nil, "the farmhouse is still on the page")
	local had = {}
	for _, t in page.bag.tools do had[t[2]] = true end
	want(had.crowbar and had.sledge, "and everything they had")
	-- two servers at once: the first one's still writing
	page.at, page.beat = "elsewhere", 1766000000 + 5
	data.County.p1 = serde.encode("json", page)
	local C = visit({ data = data, job = "three", wait = 0.5 })
	local t = C.e.now
	for _ = 1, 400 do if C.me() then break end C.run(0.1) end
	want(C.me() ~= nil, "in, in the end")
	print(string.format("   waited %.1f s for another server to finish with the page", C.e.now - t))
	C.leave()
	-- every house that can be kept has a chest in the room you'd wake in, and a lamp on
	local Nav = C.shared("Nav")
	for id, k in C.server("World").knots do
		C.server("Director").keep(id)
		want(k.chest ~= nil and Nav.cell(k.chest.Position) == Nav.cell(k.bed.Position), "no chest in the bedroom of house " .. id)
		local lit = 1e9
		for _, d in C.e.workspace:GetDescendants() do
			local at = if d:IsA("PointLight") and d.Parent:IsA("BasePart") then d.Parent.CFrame.Position else nil
			if at and k.chest and Nav.cell(at) == Nav.cell(k.bed.Position) then lit = math.min(lit, (at - k.chest.CFrame.Position).Magnitude) end
		end
		want(lit < 5, string.format("no lamp by the chest of house %d: %.0f away", id, lit))
	end
	-- the store isn't answering
	local D = visit({ data = data, job = "four", before = function(X) X.e.down = true end, wait = 14 })
	same(D.server("Save").state[D.e.player], "none", "no page to be had")
	want(D.me() ~= nil, "but they can still go in")
	D.e.down = false
	D.server("Director").calm = true
	D.server("Save").soon() D.run(5) D.leave()
	want(D.page("1").kept.harlan ~= nil, "and it's not written over with an empty one")
end
if string.find(part, "^cross") then
	-- from one server to another with everything they own, and back (Crossing). crossing: how it ought to go, alone and with
	-- somebody; crossed: every way it can be cut off on the way;
	-- crossup: a real trip, and what's whose when they're home; crossowed: seventh nights, and being away for one
	local function going(X, how) -- what comes of trying to send them anywhere: how says, try by try; and then that's how it stays
		local calls = {}
		X.e.teleport = function(list, o, data)
			table.insert(calls, { list = list, job = o.ServerInstanceId, id = o.ReservedServerId, any = o.ShouldReserveServer == true, data = data, at = X.e.now })
			local h = how[math.min(#calls, #how)]
			if h == "error" then error("772: it's full") elseif h == "refuse" then for _, q in list do X.e.signal(X.e.unwrap(X.e.game:GetService("TeleportService")), "TeleportInitFailed"):Fire(q, "GameEnded", "it's shut") end end
		end
		return calls
	end
	local function heard(X) -- what they've been told about it
		local out = {}
		for _, m in X.told do if m[1] == "crossing" then table.insert(out, m[2] .. (if type(m[3]) == "string" then " " .. m[3] else "")) end end
		return table.concat(out, ", ")
	end
	local function hark(X)
		local tell = X.shared("Net").Tell
		X.told = {}
		X.e.signal(X.e.unwrap(tell), "OnClientEvent"):Connect(function(...) table.insert(X.told, { ... }) end)
	end
	local function stuff(X) -- somebody with a house, a boat with things in it, and a pack
		calm(X) keep(X, 1)
		local People, Boat, Hull = X.server("People"), X.server("Boat"), X.shared("Hull")
		Boat.calm = true
		for name, n in { nails = 31, rags = 4, tins = 2 } do People.give(X.me(), name, n) end
		People.give(X.me(), "hatchet", 1, 0.6)
		local fit = {}
		for _, j in Hull.JOBS do fit[j.key] = j.n end
		Boat.restore({ fit = fit, name = "SECOND CHANCE", cracks = 2, hold = { { "s", "plank", 6 }, { "t", People.row(0, People.tool("axe", 0.7)) }, { "s", "cord", 9 } }, at = { 480, 528, 0.3 } })
		X.me().pos = Boat.cf.Position
		want(Boat.board(X.me(), 1), "in her")
		X.run(0.5)
	end
	local function count(X, page) return X.server("Crossing").tally(page) end
	local function line(t) local out = {} for k, n in t do table.insert(out, k .. " " .. n) end table.sort(out) return table.concat(out, ", ") end
	local function off(X, calls, secs) -- till they've been sent for
		local n = #calls
		for _ = 1, (secs or 20) * 20 do if #calls > n then return true end X.run(0.05) end
		return false
	end

	-- into the fog, wherever that is, in the boat. calls: what's come of it
	local function into(X, calls)
		local Boat, Hull = X.server("Boat"), X.shared("Hull")
		local way = if X.e.workspace:GetAttribute("County") == "ellery" then { 0, 1 } else { 0, 1 }
		if not X.me().aboard then X.me().pos = Boat.cf.Position want(Boat.board(X.me(), 1), "in her") end
		local x, z = Hull.OUT.x, Hull.OUT.z
		while Hull.fog(x, z) < Hull.LOST do x += way[1] z += way[2] end
		Boat.x, Boat.z, Boat.yaw, Boat.v = x, z + 3, math.pi, 0
		return off(X, calls, 20)
	end
	local function use(X, kind, near) -- something in the place that can be used that way
		for _, d in X.e.game:GetService("CollectionService"):GetTagged("Use") do
			if d:GetAttribute("Use") == kind and not d:GetAttribute("Searched") and (not near or ((d.Position - near) * V.new(1, 0, 1)).Magnitude < 12) then return d end
		end
	end
	local function till(X, day, hour) -- on to then
		local D, Day = X.server("Director"), X.shared("Day")
		local t = X.e.now + 1000 - X.e.workspace:GetAttribute("Began")
		D.skip(Day.when(day, hour) - t) X.run(1)
		same(D.day, day, "the day") same(D.hour, hour, "the hour", 0.2)
	end
	local function up(data, job, label, name) -- somebody turning up at Ellery
		local X = visit({ data = data, job = job, reserved = job, joined = label, name = name })
		for _ = 1, 400 do if X.me() then break end X.run(0.1) end
		X.server("Director").calm = true X.server("Boat").calm = true X.run(1)
		return X
	end

	if part == "crossup" then
		-- a real trip: up the river, a day there, and home
		local data = {}
		local A = visit({ data = data, job = "one" })
		stuff(A) hark(A)
		till(A, 3, 9)
		local drawer = use(A, "search") drawer:SetAttribute("Searched", true) A.server("Home").spent(drawer)
		local calls = going(A, { "go" })
		want(into(A, calls), "the fog's got them") A.run(0.4)
		local call = calls[1]
		want(call ~= nil and call.data.county == "ellery" and call.data.trip and not call.data.trip.test, "and it's taking them to Ellery, not trying it out")
		A.leave() A.faults("up the river")
		local had, home = count(A, A.page()), A.page()
		want(had.plank == 6 and had.axe == 1 and had.hatchet == 1, "it's all on the page: " .. line(had))

		local B = up(data, "two", call.data) hark(B)
		want(B.me() ~= nil, "there") same(B.me() and B.me().aboard, 1, "in the boat")
		local OUT = B.shared("Hull").OUT
		want(math.abs(B.server("Boat").x - OUT.x) < 12 and math.abs(B.server("Boat").z - OUT.z) < 20, "just out of the fog")
		same(line(count(B, B.server("Save").pages[B.e.player])), line(had), "with all of it")
		same(B.server("Director").day, 3, "the same day")
		-- ashore: through somebody's case, something picked up, and killed
		local Landing = B.server("Landing")
		B.server("Boat").x, B.server("Boat").z, B.server("Boat").yaw = -20.5, 7, 0 B.run(0.3)
		B.act("boat", "ashore", V.new(-28, 2.6, 7)) B.run(0.5)
		want(not B.me().aboard, "on the jetty")
		local case = use(B, "search", Landing.line[2])
		want(case ~= nil, "there's a case there") B.put(case.Position.X, case.Position.Z) B.act("search", case) B.run(0.3)
		want(case:GetAttribute("Searched"), "and they've been through it")
		for _, x in { { "gun38", 1 }, { "medkit", 1 } } do if B.shared("Items").all[x[1]] then B.server("People").give(B.me(), x[1], x[2]) end end
		local bag = {} for n, k in B.me().counts do if k > 0 then bag[n] = k end end
		B.server("People").die(B.me(), V.new(0, 0, 0), "fresh")
		for _ = 1, 400 do if B.me() and B.me().alive and B.me().aboard then break end B.run(0.1) end
		want(B.me().alive and B.me().aboard ~= nil, "they've come round in her")
		want((B.me().counts.nails or 0) == 0, "with nothing on them")
		local packs, where = {}, nil
		for _, x in B.server("Packs").all do where = x.at for n, k in x.bag.counts do packs[n] = (packs[n] or 0) + k end end
		want((packs.nails or 0) == (bag.nails or 0) and (packs.nails or 0) > 0, "it's where they fell: " .. line(packs)) want(where and (where - case.Position).Magnitude < 9, "that's where they fell")
		local spot = case.Position
		B.run(1)
		local back = going(B, { "go" })
		want(into(B, back), "and home") B.run(0.4)
		same(back[1].data.county, "coast", "to the Coast") same(back[1].job, "one", "the one they left")
		B.leave() B.faults("at Ellery")
		local page = B.page()
		same(line(page.gone), line(home.gone), "nothing's been done to the Coast behind their backs")
		want(page.lands.ellery and next(page.lands.ellery.gone) ~= nil, "what they had out of Ellery's down as Ellery's")
		same(page.kept.harlan ~= nil, true, "the farmhouse is still theirs")

		local D = visit({ data = data, job = "three", joined = back[1].data, wait = 0.1, before = hark })
		for _ = 1, 400 do if D.me() then break end D.run(0.1) end
		D.server("Director").calm = true D.run(8)
		same(D.e.workspace:GetAttribute("County"), "coast", "home") same(D.me().aboard, 1, "in her")
		OUT = D.shared("Hull").OUT
		want(math.abs(D.server("Boat").x - OUT.x) < 40 and math.abs(D.server("Boat").z - OUT.z) < 40, string.format("out of the fog at the Slip: %.0f, %.0f", D.server("Boat").x, D.server("Boat").z))
		same(#D.server("Boat").hold, 3, "and what was in the hold still is") same(D.server("Director").houses[1].state, "sealed", "the farmhouse is as they left it")
		local quay = nil
		for _, k in D.server("Packs").all do quay = k.at or k.pos or quay end
		packs = {} D.server("Packs").each(function(item, n) packs[item] = (packs[item] or 0) + n end)
		want((packs.nails or 0) == (bag.nails or 0), "and what they'd on them when they died has come down after them: " .. line(packs))
		local told = false for _, m in D.told do if m[1] == "brought" then told = true end end
		want(told, "and they're told where")
		D.leave() D.faults("home again")

		-- and again, straight away: what they've had they've had. Four days on, there's more
		for _, x in { { 3, true }, { 8, false } } do
			local again = serde.decode("json", data.County.p1)
			again.day = x[1] again.at = nil
			local G = up({ County = { p1 = serde.encode("json", again) } }, "four" .. x[1], call.data)
			case = nil
			for _, d in G.e.game:GetService("CollectionService"):GetTagged("Use") do if d:GetAttribute("Use") == "search" and (d.Position - spot).Magnitude < 0.5 then case = d end end
			same(case ~= nil and case:GetAttribute("Searched") == true, x[2], "the case on day " .. x[1] .. " has been emptied")
			-- and out of the game from there, without going home first
			G.leave() G.faults("back at Ellery on day " .. x[1])
			local W = visit({ data = G.e.data, job = "five" .. x[1] })
			same(W.e.workspace:GetAttribute("County"), "coast", "in again at the Coast") same(#W.server("Boat").hold, 3, "with the hold as it was")
			want(math.abs(W.server("Boat").x - 402) < 12 and math.abs(W.server("Boat").z - 352) < 20, string.format("she's at the Slip: %.0f, %.0f", W.server("Boat").x, W.server("Boat").z))
			want(W.me() ~= nil and W.me().pos.X > 300 and W.me().pos.Z > 200, "and so are they: " .. tostring(W.me() and W.me().pos))
			W.leave() W.faults("in again")
		end
	elseif part == "crossowed" then
		-- the seventh night: there's no going on one; and one that comes while they're up there waits for them
		local A = visit({ data = {}, job = "one" })
		stuff(A) hark(A)
		local Director, Crossing = A.server("Director"), A.server("Crossing")
		till(A, 7, 17.5)
		local calls = going(A, { "go" })
		want(not into(A, calls), "not on a seventh night") same(Crossing.why({ A.e.player }), "tonight", "that's why")
		want(A.server("Boat").why == "tonight" or A.server("Boat").why ~= nil, "and she's been told: " .. tostring(A.server("Boat").why))
		A.leave() local data = {} A = visit({ data = data, job = "one" }) stuff(A) hark(A) Director, Crossing = A.server("Director"), A.server("Crossing")
		till(A, 6, 9) calls = going(A, { "go" })
		want(Crossing.why({ A.e.player }) == nil, "the day before's another thing: " .. tostring(Crossing.why({ A.e.player })))
		want(into(A, calls), "off they go") A.run(0.4) A.leave() A.faults("off, on the sixth")
		local B = up(data, "two", calls[1].data)
		same(B.server("Director").day, 6, "the sixth")
		want(B.shared("Swell").number(7) == nil or not B.server("Director").restless, "nothing of the sort up here")
		-- a couple of days go by there, and not a sign of it
		local D2 = B.server("Director")
		for _ = 1, 40 do D2.skip(110) B.run(0.6) want(not D2.restless, "they're restless up there") if D2.day >= 8 and D2.hour > 9 then break end end
		print(string.format("   day %d, hour %.1f at Ellery", D2.day, D2.hour))
		if B.me() and not B.me().alive then B.run(20) end
		local back = going(B, { "go" })
		want(into(B, back), "and home") B.run(0.4) B.leave() B.faults("over the seventh")
		want(type(B.page().owed) == "table", "it's owed them")
		local C = visit({ data = data, job = "three", joined = back[1].data, wait = 0.1 })
		for _ = 1, 400 do if C.me() then break end C.run(0.1) end
		hark(C) C.run(10)
		local night = C.server("Director").day -- (it's the morning)
		same(C.e.workspace:GetAttribute("OwedOn"), night, "it's tonight") want(C.shared("Swell").number(night) ~= nil, "and it counts as one")
		local told = nil for _, m in C.told do if m[1] == "owed" then told = m[2] end end
		same(told, true, "and they've been told")
		-- and if they leave before it, and come back, it's still tonight
		C.leave() C.faults("home, and owed")
		local E = visit({ data = data, job = "four" }) E.run(1)
		same(E.e.workspace:GetAttribute("OwedOn"), night, "it's not been forgotten") want(E.shared("Swell").number(night) ~= nil, "still")
		E.leave() E.faults("home, and still owed")
	elseif part == "crossing" then
		local data = {}
		local A = visit({ data = data, job = "one" })
		stuff(A) hark(A)
		local C = A.server("Crossing")
		local calls = going(A, { "go" })
		same(A.e.workspace:GetAttribute("County"), "coast", "a public server's the Coast")
		want(string.find(C.test(A.e.player) or "", "fog"), "off they go")
		want(C.test(A.e.player) == "Somebody's on their way already", "and only the once")
		A.run(0.3) A.act("boat", "fetch", 1)
		same(#A.server("Boat").hold, 3, "nothing changes hands from then on")
		want(off(A, calls), "sent for") want(heard(A) == "off", "they've been told: " .. heard(A))
		local call = calls[1]
		want(call.id ~= "" and call.job == "" and #call.list == 1, "to somewhere new")
		same(call.data.county, "ellery", "which is the other county") same(call.data.trip.back.job, "one", "and they know the way back")
		A.run(0.4) A.leave() A.faults("leaving")
		local had = count(A, A.page())
		want(A.server("Boat").away and #A.server("Boat").hold == 0, "and there's nothing of her left behind")
		want(had.plank == 6 and had.nails == 31 and had.axe == 1 and had.hatchet == 1, "it's all on the page: " .. line(had))

		local B = visit({ data = data, job = "two", reserved = "two", joined = call.data, screen = true })
		hark(B) going(B, { "go" })
		for _ = 1, 400 do if B.me() then break end B.run(0.1) end
		want(B.me() ~= nil, "straight in") B.run(1.5)
		local back = going(B, { "go" })
		same(B.e.workspace:GetAttribute("County"), "ellery", "it knows what it is") same(B.server("Crossing").id, call.id, "and what it's called")
		same(B.me().aboard, 1, "in the boat") same(B.server("Boat").name, "SECOND CHANCE", "which is theirs") same(B.server("Boat").cracks, 2, "cracks and all")
		same(line(count(B, B.server("Save").pages[B.e.player])), line(had), "and it's all there")
		B.run(0.5)
		want(B.texts()["THE OTHER SIDE"] ~= nil, "it says so") 
		for t in B.texts() do if string.find(t, "different server") then print("   " .. t) want(string.find(t, "Everything"), "nothing's missing") end end
		want(off(B, back, 15), "and it sends them home") 
		same(back[1].job, "one", "to the one they came from") want(back[1].id == "", "and no other") same(back[1].data.county, "coast", "which is the Coast")
		B.leave() B.faults("the other side")

		-- it's shut, by now: somewhere else will do
		local D = visit({ data = data, job = "three", joined = back[1].data, screen = true })
		for _ = 1, 400 do if D.me() then break end D.run(0.1) end
		want(D.me() ~= nil, "straight in, and it's a public one") D.run(1)
		same(line(count(D, D.server("Save").pages[D.e.player])), line(had), "home with everything")
		want(D.texts()["IT WORKS"] ~= nil, "and it says so")
		for t in D.texts() do if string.find(t, "^Out: ") then print("   " .. string.gsub(t, "\n", " / ")) end end
		want(D.e.player.PlayerGui:FindFirstChild("InTheFog") == nil, "the fog's gone")
		D.client("Hud").shut() D.run(0.3) want(not D.client("Input").free, "and it's theirs again")
		D.leave() D.faults("home")

		-- two of them: whoever's county it is goes in first, even if they're last to get there; and back to the same server, which never shut
		local data2 = {}
		local E = visit({ data = data2, job = "four" })
		stuff(E)
		local pal = E.e:join2("Friend") E.run(0.5) E.e:say2(E.rs:FindFirstChild("Report", true), "ready") E.run(1)
		local P2 = E.server("People").all[pal]
		P2.pos = E.server("Boat").cf.Position want(E.server("Boat").board(P2), "somebody else is in her") E.server("People").give(P2, "rags", 11) E.run(0.3)
		calls = going(E, { "go" })
		E.server("Crossing").test(pal) want(off(E, calls), "sent for, both of them") call = calls[1]
		same(#call.list, 2, "together") same(call.data.trip.host, 1, "and it's still whose it was")
		E.e:leave2() E.run(0.3) E.leave()
		local hers = count(E, E.page(tostring(pal.UserId)))
		-- the friend gets there first. (here, the first in's always the one called Tester: so it's them that's the friend, this time)
		call.data.trip.host = pal.UserId
		local F = visit({ data = { County = { p1 = data2.County["p" .. pal.UserId], ["p" .. pal.UserId] = data2.County.p1 } }, job = "five", reserved = "five", wait = 3, joined = call.data, others = { Friend = call.data } })
		want(F.me() == nil, "first there, and waiting")
		local host = F.e:join2("Friend") F.run(0.5) F.e:say2(F.rs:FindFirstChild("Report", true), "ready") F.run(2.5)
		want(F.me() ~= nil and F.server("People").all[host] ~= nil, "both in") same(F.server("Home").owner(), host.UserId, "and it's the right one's county")
		same(line(count(F, F.server("Save").pages[F.e.player])), line(hers), "with what was theirs")
		F.e:leave2() F.run(0.3) F.leave() F.faults("the two of them")
		print("   she had " .. line(hers))
	else
		-- it won't let them go at all: nothing's lost, and it's as it was
		local data = {}
		local A = visit({ data = data, job = "one" })
		stuff(A) hark(A)
		local calls = going(A, { "error" })
		local C = A.server("Crossing")
		C.test(A.e.player) A.run(8)
		same(#calls, 3, "it's tried three ways") want(calls[3].any and calls[3].id == "" and not calls[2].any, "the last of them the old one") same(heard(A), "off, back no", "and then they're put back") same(A.me().aboard, 1, "where they were")
		want(next(C.going) == nil and not A.server("Boat").away, "and there's an end of it") A.act("boat", "fetch", 1) same(#A.server("Boat").hold, 2, "they can get at their things again")
		-- it says yes, and nothing comes of it; then it says no, and then yes
		calls = going(A, { "refuse", "go" }) A.told = {}
		C.test(A.e.player) want(off(A, calls), "off again") A.run(0.5) want(off(A, calls, 6), "turned away, and tried again")
		same(calls[2].id == calls[1].id, false, "somewhere else, since nobody got in there")
		-- ...and as they go, this server stops dead. There's nothing on the page but what was written before they went
		local held = data.County.p1
		local had = count(A, serde.decode("json", held))
		want(had.plank == 6 and had.nails == 31, "it was written down before they went: " .. line(had))
		same(serde.decode("json", held).at, "one", "with this server's name on it still")
		local B = visit({ data = { County = { p1 = held } }, job = "two", reserved = "two", joined = calls[2].data, wait = 1 })
		local t = B.e.now
		for _ = 1, 400 do if B.me() then break end B.run(0.1) end
		print(string.format("   waited %.1f s for a server that had died", B.e.now - t))
		want(B.me() ~= nil, "in, in the end") same(line(count(B, B.server("Save").pages[B.e.player])), line(had), "with everything")
		-- and then there's no way back: it's tried the old one twice, and somewhere new, and that's that. It's their county, wherever it is
		hark(B) local back = going(B, { "error" })
		for _ = 1, 400 do if #back >= 4 then break end B.run(0.1) end B.run(3)
		same(#back, 4, "four tries") want(back[4].any, "the last of them the old way") same(back[1].job, "one", "the one they left") want(back[3].id ~= "" and back[3].job == "", "and then a new one")
		want(string.find(heard(B), "back stay"), "and they're told: " .. heard(B)) want(B.me() and B.me().aboard == 1, "still in her")
		B.act("boat", "fetch", 1) B.leave() B.faults("no way back")
		same(line(count(B, B.page())), line(had), "and everything's still on the page")
		-- anybody who leaves while they're over there is back at the Slip next time, with the lot
		local D = visit({ data = { County = { p1 = B.e.data.County.p1 } }, job = "three" })
		same(D.e.workspace:GetAttribute("County"), "coast", "the Coast") same(line(count(D, D.server("Save").pages[D.e.player])), line(had), "and all of it")
		-- somebody starting a county of their own, from the title: by a name of ours, or the way it always was if that's no good
		for _, how in { { "go" }, { "error", "go" }, { "refuse", "go" } } do
			local T = visit({ data = {}, job = "one", lag = 1e6, title = true })
			local road = going(T, how)
			T.report("solo", { terms = { weather = 2 } }) T.run(3)
			if how[1] == "refuse" then T.report("solo", { terms = { weather = 2 } }) T.run(3) end
			same(#road, #how, "tries, when it goes " .. table.concat(how, ", "))
			local last = road[#road]
			if last then
				want(type(last.data.terms) == "string", "with what sort of county it's to be")
				if #how == 1 then want(last.id ~= "" and last.id == last.data.id and not last.any, "by name, and they know the name") else want(last.any and last.id == "" and last.data.id == nil, "the old way, and no name to it") end
			end
			T.leave() T.faults("a county of their own")
		end
		-- somebody who turns up with a label that says nothing sensible
		D.leave() D.faults("home the ordinary way")
		for _, rot in { { terms = "x", trip = { host = "me" } }, { terms = "many2", county = "atlantis", id = 7, trip = { host = 99, left = 0, who = {} } }, { trip = 4 } } do
			local G = visit({ data = { County = { p1 = held } }, job = "one", reserved = "six", joined = rot, wait = 21 })
			want(G.me() ~= nil, "in, whatever it says on the label") same(G.e.workspace:GetAttribute("County"), "coast", "and it's the Coast")
			G.faults("a bad label")
		end
	end
end
if part == "terms" then
	-- what sort of county it is: read, written, and doing what it says it does
	local A = visit({ data = {}, job = "one" })
	local Terms, Day = A.shared("Terms"), A.shared("Day")
	local Brain, People, Loot, D, Lobby, Home, Packs, S = A.server("Brain"), A.server("People"), A.server("Loot"), A.server("Director"), A.server("Lobby"), A.server("Home"), A.server("Packs"), A.server("Save")
	calm(A)
	for _, r in Terms.LIST do
		same(r.k[r.mid], 1, r.id .. ": in the middle it's as it was")
		same(#r.k, #r.words, r.id .. ": a word for each")
		for i = 2, #r.k do want(r.k[i] > r.k[i - 1], r.id .. " goes one way") end
	end
	same(Terms.write(Terms.now), Terms.write(Terms.MARROW), "somebody who's said nothing gets Marrow")
	for _, junk in { 5, "", "many99 quick0 zz4 hard", { many = 0 / 0, tough = "x", day = -4, death = 2.4 }, string.rep("many5 ", 400) } do
		local set = Terms.read(junk)
		for _, r in Terms.LIST do want(set[r.id] >= 1 and set[r.id] <= #r.words and set[r.id] % 1 == 0, "junk made whole: " .. r.id) end
	end
	want(Terms.read(nil).many == 3, "and nothing at all")
	for _, k in Terms.KINDS do
		want(Terms.same(Terms.read(Terms.write(k.set)), k.set), k.id .. ": there and back")
		same(Terms.kind(k.set).id, k.id, "known for what it is")
	end
	local owner = A.e.player.UserId
	same(Home.owner(), owner, "it's their county")
	local function ask(id, n)
		local set = table.clone(Terms.now)
		set[id] = n
		A.report("terms", Terms.write(set))
		A.run(0.4)
		same(Terms.now[id], n, id .. " settled")
	end
	-- the infected: one that's there already, and a new one
	local at = A.me().pos + V.new(40, 0, 0)
	for _, kind in { "fresh", "resident", "crusted" } do
		local old = Brain.spawn(kind, "a", at)
		if not old then continue end
		local was = table.clone(old.k)
		old.hp *= 0.5
		for id, x in { quick = { "run", { 0.6, 0.8, 1, 1.15, 1.35 } }, tough = { "hp", { 0.6, 0.8, 1, 1.3, 1.7 } }, keen = { "sight", { 0.55, 0.78, 1, 1.18, 1.4 } } } do
			for _, n in { 1, 5, 3 } do
				ask(id, n)
				same(old.k[x[1]] / was[x[1]], x[2][n], kind .. " there already, " .. id .. " " .. n, 0.001)
				local new = Brain.spawn(kind, "a", at)
				same(new.k[x[1]] / was[x[1]], x[2][n], kind .. " new, " .. id .. " " .. n, 0.001)
				Brain.remove(new)
				same(old.hp / old.k.hp, 0.5, "as hurt as it was", 0.001)
			end
		end
		for k, v in was do if type(v) == "number" then same(old.k[k], v, kind .. "." .. k .. " is back as it was", 0.0001) end end
		Brain.remove(old)
	end
	-- and nobody's asked for a worse dog
	ask("quick", 1) ask("tough", 1)
	local dog = Brain.spawn("dog", "a", at)
	same(dog.k.hp, 95, "a dog's a dog") same(dog.k.run, 18.5, "and as quick") Brain.remove(dog)
	ask("quick", 3) ask("tough", 3)
	-- what there is to find
	local function pickings()
		local n = 0
		for _, pool in { "kitchen", "tools", "locker", "house", "shelf" } do
			for seed = 1, 400 do
				local ok, got = pcall(Loot.roll, pool, seed)
				if ok then for _, f in got do n += f.count end end
			end
		end
		return n
	end
	local enough, found = pickings(), {}
	for n = 1, 4 do ask("find", n) found[n] = pickings() / enough end
	print(string.format("   to be found: %.2f, %.2f, %.2f, %.2f of what there was", table.unpack(found)))
	same(found[3], 1, "enough is what there was") want(found[1] < 0.62 and found[2] < 0.87 and found[2] > found[1] and found[4] > 1.4, "and less, and more")
	ask("find", 3)
	-- hunger
	local p = A.me()
	local function hunger(n)
		ask("need", n)
		p.food, p.water, p.cold = 0.8, 0.8, 0
		A.run(20)
		return 0.8 - p.food, 0.8 - p.water
	end
	local f3, w3 = hunger(3)
	want(f3 > 0 and w3 > 0, "they get hungry")
	for n, k in { [1] = 0, [2] = 0.5, [4] = 1.6 } do local f, w = hunger(n) same(f / f3, k, "food, need " .. n, 0.06) same(w / w3, k, "water, need " .. n, 0.06) end
	ask("need", 3)
	-- how hard they hit, how many there are
	A.server("Director").calm = false
	local h = {}
	for _, n in { 1, 3, 5 } do ask("hard", n) A.run(0.5) h[n] = Brain.harm end
	same(h[1] / h[3], 0.5, "softly") same(h[5] / h[3], 1.8, "like a door")
	ask("hard", 3)
	-- somebody else can look, and can't touch
	A.e:join2("Friend") A.run(0.5)
	local rep = A.rs:FindFirstChild("Report", true)
	A.e:say2(rep, "ready") A.run(1.5)
	A.e:say2(rep, "terms", "many5") A.run(0.4)
	same(Terms.now.many, 3, "a guest can't change it")
	same(S.pages[A.e.mate].terms, nil, "and it isn't written down as theirs")
	ask("many", 4) same(S.pages[A.e.player].terms, Terms.write(Terms.now), "but it is as the host's")
	calm(A)
	-- dying
	local function dies(n)
		ask("death", n)
		local q = A.me()
		q.slots, q.counts = {}, {}
		People.give(q, "hammer", 1, 0.5) People.give(q, "nails", 21)
		local packs = #Packs.all
		People.die(q, V.zero, "claw")
		A.run(1)
		return packs
	end
	local function back()
		for _ = 1, 400 do A.run(0.1) local q = A.me() if q and q.alive then break end end
		A.run(1)
		return A.me()
	end
	local had = dies(2)
	same(#Packs.all, had + 1, "dropped: there's a pack") want((back().counts.nails or 0) == 0, "and it isn't on them")
	had = dies(3)
	same(#Packs.all, had, "lost: there isn't one") want((back().counts.nails or 0) == 0, "and it isn't on them either")
	had = dies(1)
	same(#Packs.all, had, "kept: no pack")
	local q = back()
	same(q.counts.nails, 21, "and it's all still on them") local hammer = false for _, t in q.slots do hammer = hammer or t.name == "hammer" end want(hammer, "hammer and all")
	-- gone while they're on the floor
	dies(1)
	A.leave() A.faults("terms")
	local page = A.page()
	same(page.bag.counts.nails, 21, "left while they were dead, it's written down as theirs") same(#page.bag.tools, 1, "with the hammer")
	same(Terms.read(page.terms).death, 1, "and so's the sort of county")

	-- two of them sat down to it, before it's open
	local B = visit({ data = {}, job = "two", screen = true })
	local T2, L2, H2 = B.shared("Terms"), B.server("Lobby"), B.server("Home")
	want(B.till("PLAY"), "a menu")
	B.e:join2("Friend") B.run(0.5)
	local rep2 = B.rs:FindFirstChild("Report", true)
	B.e:say2(rep2, "page") B.run(1)
	B.e:say2(rep2, "room", true) B.run(0.3)
	B.press("PLAY") B.run(0.6) B.press("CO-OP") B.run(1)
	same(L2.room[1], B.e.mate, "the friend was first") same(#L2.room, 2, "and there are two of them")
	want(B.texts()["WAITING FOR FRIEND"] ~= nil and B.texts()["Friend is choosing."] ~= nil, "whose it is, and that they're waiting")
	want(B.texts()["Host"] ~= nil and B.texts()["Ready"] ~= nil, "who's who")
	B.report("terms", "many5") B.run(0.4)
	same(L2.wanted.many, 3, "it isn't theirs to say")
	B.e:say2(rep2, "terms", "many4 day1 learn1") B.run(0.6)
	same(L2.wanted.many, 4, "it's the friend's")
	want(B.texts()["Your own mix."] ~= nil and B.texts()["More"] ~= nil and B.texts()["15 minutes"] ~= nil, "and they see it change")
	B.press("WAITING FOR FRIEND") B.run(1)
	want(not B.me() and B.texts()["GO IN"] == nil, "there's no going in without them")
	B.client("Settings").bright = 0.1
	same(H2.owner(), nil, "nobody's county yet")
	B.e:say2(rep2, "ready") B.run(1)
	same(B.server("Director").began ~= 0, true, "the friend's opened it")
	same(H2.owner(), B.e.mate.UserId, "and it's theirs") same(T2.now.many, 4, "as they had it")
	same(B.shared("Day").CYCLE, 900, "fifteen minutes to a day", 0.01)
	want(B.texts()["JOIN"] ~= nil, "and now it's to join") B.press("JOIN")
	want(B.till("GO IN", 3), "by way of the three doors") B.press("GO IN")
	for _ = 1, 60 do B.run(0.1) if B.me() then break end end
	want(B.me() ~= nil, "they're both in") B.run(1)
	B.client("Hud").settings(true) B.run(0.5)
	want(B.texts()["DIFFICULTY"] ~= nil, "it's in the settings") B.press("DIFFICULTY") B.run(0.5)
	want(B.texts()["Friend's county"] ~= nil, "to look at")
	B.client("Hud").shut() B.run(0.5)
	B.leave() B.faults("the lobby")

	-- over the road to their own server, with what they'd settled
	local data = {}
	local C = visit({ data = data, job = "three" }) calm(C)
	C.server("People").give(C.me(), "nails", 7) C.report("chosen", { bright = 0.2 }) C.run(0.5) C.leave()
	local E = visit({ data = data, job = "four", screen = true, reserved = "solo", joined = { terms = "many2 day3 death3", over = true } })
	for _ = 1, 300 do E.run(0.1) if E.me() then break end end
	want(E.me() ~= nil, "straight in, with nothing to press")
	same(E.shared("Terms").now.many, 2, "as they'd settled it") same(E.shared("Day").CYCLE, 2400, "forty minutes to a day", 0.01)
	want((E.me().counts.nails or 0) == 0, "and it's a new county, as they'd asked")
	-- and they can change their mind, with a thumb
	E.run(1) E.client("Hud").settings(true) E.run(0.4) E.press("DIFFICULTY") E.run(0.4)
	want(E.texts()["Difficulty"] ~= nil and E.texts()["Fewer"] ~= nil, "it's theirs, and as it is")
	local many = E.e.player.PlayerGui:FindFirstChild("many", true)
	local E_ = roblox.Enum
	local function thumb(dx, dy, on)
		local from = many.AbsolutePosition + many.AbsoluteSize * 0.3
		local io = { UserInputType = E_.UserInputType.Touch, KeyCode = 0, UserInputState = E_.UserInputState.Begin, Position = V.new(from.X, from.Y, 0) }
		E.e.cx = "client" E.e.signal(E.e.unwrap(many), "InputBegan"):Fire(io)
		for i = 1, 4 do io.Position = V.new(from.X + dx * i / 4, from.Y + dy * i / 4, 0) E.e:fire("UserInputService", "InputChanged", io) E.run(0.05) end
		local said = E.texts()
		io.UserInputState = E_.UserInputState.End E.e:fire("UserInputService", "InputEnded", io) E.run(0.05)
		return said
	end
	want(thumb(4, -160)["Too many"] == nil and E.texts()["Fewer"] ~= nil, "scrolling past it doesn't move it")
	want(thumb(many.AbsoluteSize.X * 0.72, 5)["Too many"] ~= nil, "dragging it does")
	same(E.shared("Terms").now.many, 2, "not until they've finished with it")
	E.client("Hud").shut() E.run(0.6)
	same(E.shared("Terms").now.many, 5, "and then it's settled") same(E.shared("Terms").now.day, 3, "with the rest as it was")
	same(E.server("Save").pages[E.e.player].terms, "many5 quick3 hard3 tough3 keen3 swell3 learn3 find3 need3 day3 death3", "and written down")
	E.leave() E.faults("their own server")
	local F = visit({ data = data, job = "five", screen = true, reserved = "solo", joined = { terms = "many4 day2", over = false } })
	for _ = 1, 300 do F.run(0.1) if F.me() then break end end
	want(F.me() ~= nil, "and again") same(F.server("Save").state[F.e.player], "back", "to the same one") same(F.shared("Terms").now.many, 4, "with what they'd changed on the way")
	F.leave() F.faults("their own server, again")

	-- a page that's broken mustn't be the end of it
	local G = visit({ data = {}, job = "six", screen = true })
	want(G.till("PLAY"), "a menu, to begin with")
	G.press("PLAY") G.run(0.6)
	G.client("Dials").new = function() error("on purpose") end
	G.press("CO-OP")
	for _ = 1, 60 do G.run(0.1) if G.me() then break end end
	want(G.me() ~= nil, "half a page, and they're let in regardless")
	want(not G.client("Title").up and G.e.player.PlayerGui.Over:FindFirstChild("Title") == nil and G.e.player.PlayerGui.Hud.Enabled, "with nothing left in front of them")
	G.leave()
end
print(string.format("%s: %d right, %d wrong, %.0f s", part, good, bad, os.clock() - t0))
