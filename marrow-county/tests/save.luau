-- Leaving, and coming back. Each visit is a whole server of its own; what's in the store goes from one to the next.
-- PART=solo (a day's worth of things done, then back twice), friend (somebody who's kept a house walks into another
-- county), pack (what you had on you when you died), workshop (workbench fittings), equipment (finds and attachments), odd (left dead, left down, straight back in, two servers at once, a store that's down). TITLE=1 runs the screen too.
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
	local e = Engine.open(process.env.PLACE or "build/x.rbxl", { reserved = o.reserved, quiet = process.env.LOUD == nil, name = o.name, job = o.job, data = o.data, lag = o.lag or 0.3, uis = { TouchEnabled = true, KeyboardEnabled = false, MouseEnabled = false } })
	e.identity = CF.new()
	local sss, rs = e.game:GetService("ServerScriptService").Server, e.game:GetService("ReplicatedStorage")
	local X = { e = e, rs = rs }
	function X.server(n) return e:require(sss[n], "server") end
	function X.client(n) return e:require(rs.Client[n], "client") end
	function X.shared(n) return e:require(rs.Shared[n], "server") end
	local Land = X.shared("Land")
	e.land, e.landMaterial = Land.height, Land.material
	function X.run(secs) for _ = 1, math.max(1, math.floor(secs * 20 + 0.5)) do e:frame(1 / 20) end e.cx = "server" end
	X.server("Build").terrain = function() end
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
		for _, d in e.player.PlayerGui:GetDescendants() do
			if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" then out[d.Text] = d end
		end
		return out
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
		for _ = 1, 400 do A.run(0.1) if A.texts()["CO-OP"] then A.press("CO-OP") end if A.texts()["GO IN"] then break end end
		want(A.texts()["GO IN"] ~= nil, "somebody new gets the way in with the three doors")
		want(A.texts()["GO BACK IN"] == nil, "and isn't welcomed back")
		A.press("GO IN")
		A.run(2)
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
		for _=1,400 do lobby.run(.1) if lobby.texts()["SOLO"] then break end end
		want(lobby.texts()["SOLO"] and not lobby.me(),"returning player chooses before spawning")
		lobby.leave()
		local after = lobby.page()
		same(after.at,"","released for reservation")
		same(after.bag.counts.plank,page.bag.counts.plank,"unchanged inventory on transfer")
		same(#after.chest.tools,#page.chest.tools,"unchanged chest on transfer")
	end
	local B = visit({ data = data, screen = process.env.TITLE ~= nil, job = "two", reserved="solo" })
	if process.env.TITLE then
		for _ = 1, 400 do B.run(0.1) if B.texts()["GO BACK IN"] then break end end
		local t = B.texts()
		want(t["DAY 2"] ~= nil and t["THE FARMHOUSE"] ~= nil, "welcomed back with the day and the house")
		for k in t do print("   on the title:", k) end
		B.press("GO BACK IN")
		B.run(2)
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
		for _ = 1, 400 do C.run(0.1) if C.texts()["CO-OP"] then C.press("CO-OP") end if C.texts()["GO BACK IN"] then break end end
		C.run(0.3)
		C.press("START OVER FROM THE FIRST EVENING") C.run(0.3)
		want(C.texts()["TAP AGAIN TO LOSE ALL OF THIS"] ~= nil, "it asks twice")
		C.press("TAP AGAIN TO LOSE ALL OF THIS")
		for _ = 1, 200 do C.run(0.1) if C.texts()["CO-OP"] then C.press("CO-OP") end if C.texts()["GO IN"] then break end end
		C.press("GO IN") C.run(2)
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
print(string.format("%s: %d right, %d wrong, %.0f s", part, good, bad, os.clock() - t0))
