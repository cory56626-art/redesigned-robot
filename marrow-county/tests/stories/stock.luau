-- What's in your chest goes as far as your pockets do, in the house it's in: the bench, the pack, the fire, boards and mending all
-- take what's on you first and the rest from there. Not from anybody else's, and not from down the road.
local process = require("@lune/process")
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local rs = e.game:GetService("ReplicatedStorage")
	local Hud, Interact, Input = P.client("Hud"), P.client("Interact"), P.client("Input")
	local People, Director, World, Brain, Save = P.server("People"), P.server("Director"), P.server("World"), P.server("Brain"), P.server("Save")
	local Home, Wardrobe, Workshop = P.server("Home"), P.server("Wardrobe"), P.server("Workshop")
	local Items = e:require(rs.Shared.Items, "server")
	local mineItems = e:require(rs.Shared.Items, "client")
	local Net = e:require(rs.Shared.Net, "client")
	local bad, good = 0, 0
	local function want(ok, what) if ok then good += 1 else bad += 1 P.say("WRONG:", what) end end
	local me = People.all[e.player]
	Director.calm = true
	e.cx = "server"
	for _, w in Brain.all do Brain.remove(w) end
	if Director.houses[1].state == "knot" then
		Director.strike(1, 500, World.houses[1].Position)
		Director.houses[1].state = "open"
		Director.seal(1)
	end
	local k = World.knots[1]
	local chest = Save.pages[e.player].chest
	local function fire(...)
		local was = e.cx
		e.cx = "client"
		Net.Act:FireServer(...)
		e.cx = was
		P.run(0.15)
	end
	local function near()
		P.put(k.chest.Position.X - 1, k.chest.Position.Z - 5.5)
		P.run(1)
	end
	local function empty()
		table.clear(chest.counts)
		for name in me.counts do me.counts[name] = 0 end
		e.cx = "server"
		People.sendBag(me)
		P.run(0.6)
	end
	near()
	empty()
	want(Items.chests[me.counts] ~= nil, "the chest counts while you're by it")
	-- pockets first, and then the lid
	me.counts.cloth, chest.counts.cloth = 1, 3
	want(Items.have(me.counts, "cloth") == 4, "all four of them")
	want(Items.spend(me.counts, "cloth", 3) ~= false and me.counts.cloth == 0 and chest.counts.cloth == 1, string.format("one out of the pocket and two out of the chest: %d and %s", me.counts.cloth, tostring(chest.counts.cloth)))
	Items.spend(me.counts, "cloth", 1)
	want(chest.counts.cloth == nil, "and nothing's left behind as nothing")
	-- what the screen knows
	chest.counts.nails, chest.counts.plank = 20, 6
	P.run(0.8)
	local mine = mineItems.chests[Interact.bag.counts]
	want(mine and mine.nails == 20 and mine.plank == 6, "your own screen's been told")
	e.cx = "server"
	People.give(me, "food", 1)
	P.run(0.2)
	mine = mineItems.chests[Interact.bag.counts]
	want(mine and mine.nails == 20, "and hasn't forgotten it with the next thing you pick up")

	-- something made on your knee, out of the chest and a bit out of your pocket
	empty()
	me.counts.fibre, chest.counts.fibre = 1, 5
	e.cx = "server"
	People.sendBag(me)
	P.run(1.4)
	fire("hand", "cord")
	want(me.counts.cord == 1 and me.counts.fibre == 0 and chest.counts.fibre == 3, string.format("a cord: %d, %d fibre on you and %s in there", me.counts.cord, me.counts.fibre, tostring(chest.counts.fibre)))
	P.run(1.4)
	fire("hand", "cord")
	want(me.counts.cord == 2 and chest.counts.fibre == nil, "and another, and that's the last of it")
	P.run(1.4)
	fire("hand", "cord")
	want(me.counts.cord == 2, "and nothing out of nothing")

	-- out at the gate it's only what's on you
	P.put(k.chest.Position.X + 90, k.chest.Position.Z + 60)
	P.run(1)
	want(Items.chests[me.counts] == nil and mineItems.chests[Interact.bag.counts] == nil, "too far off for that")
	want(Items.have(me.counts, "cloth") == 0, "so there's none")
	near()

	-- a coat mended out of it
	empty()
	local Outfit = e:require(rs.Shared.Outfit, "server")
	me.spare = { { name = "woolhat", wear = 0.3 } }
	local need = Outfit.all.woolhat.mend
	want(not need.bench, "a hat's something you can mend anywhere")
	chest.counts[need.name] = need.count
	e.cx = "server"
	People.sendBag(me)
	P.run(1.4)
	fire("patch", 1)
	want(me.spare[1].wear > 0.6 and chest.counts[need.name] == nil, string.format("a hat mended with what was in there: %.2f", me.spare[1].wear))

	-- and a board up
	empty()
	me.spare = {}
	e.cx = "server"
	me.slots = { People.tool("hammer", 1) }
	me.hand = 1
	chest.counts.plank, chest.counts.nails = 3, 12
	People.sendBag(me)
	P.run(1)
	want(Items.have(me.counts, "plank") == 3 and me.counts.plank == 0, "three planks, and none on you")
	want(Interact.bag.counts.plank == 0 or Interact.bag.counts.plank == nil, "nor does your pack say there are")
	local Openings = P.server("Openings")
	local s, best = nil, 1e9
	for id, x in Openings.by do
		local d = (x.o.pos - k.chest.Position).Magnitude
		if id // 100 == 1 and d < best and #x.boards == 0 then s, best = x, d end
	end
	local out = s.o.pos + s.o.normal * 4
	if (out - k.chest.Position).Magnitude > (s.o.pos - s.o.normal * 4 - k.chest.Position).Magnitude then out = s.o.pos - s.o.normal * 4 end
	P.put(out.X, out.Z) P.face(s.o.pos) P.run(0.8)
	local c = Interact.choice
	P.say("at the window:", if c then c.verb .. " " .. c.label else "nothing", Interact.use)
	local id
	for i, x in Openings.by do if x == s then id = i end end
	fire("board", id)
	want(chest.counts.plank == 2, "a plank out of the chest and up: " .. tostring(chest.counts.plank))
	for _ = 1, 12 do fire("blow", id, next(s.boards), 1) end
	want((chest.counts.nails or 0) < 12, "and nails to hold it: " .. tostring(chest.counts.nails))

	-- the pack, and the bench, with a chest to draw on
	near()
	chest.counts.cloth, chest.counts.cord, chest.counts.wire, chest.counts.metal, chest.counts.wood, chest.counts.stick, chest.counts.stone = 8, 6, 3, 6, 9, 7, 8
	P.run(0.8)
	P.client("Watch").press() P.run(0.5)
	e.cx = "client"
	P.client("Notebook").toggle()
	e.cx = "server"
	P.run(0.6)
	P.shot("what you can make", 60)
	want(P.press("TIMBER"), "the timber page") P.run(0.4)
	P.shot("timber", 60)
	for _, name in { "SPLIT WOOD", "PLANKS", "CORD", "PLANKS  ×2" } do if P.has(name) then P.press(name) break end end
	P.run(0.4)
	P.shot("what it takes", 60)
	P.press("BACK") P.run(0.5) P.press("BACK") P.run(0.5)
	local bench
	for _, x in e.game:GetService("CollectionService"):GetTagged("Use") do
		if x:GetAttribute("Use") == "bench" and (x.Position - k.chest.Position).Magnitude < 38 then bench = x end
	end
	if bench then
		local way = bench.CFrame.LookVector
		P.put(bench.Position.X + way.X * 3.4, bench.Position.Z + way.Z * 3.4) P.face(bench.Position) P.run(0.8)
		if not (Interact.choice and Interact.choice.key == "bench") then
			P.put(bench.Position.X - way.X * 3.4, bench.Position.Z - way.Z * 3.4) P.face(bench.Position) P.run(0.8)
		end
		want(Interact.choice and Interact.choice.key == "bench", "the bench")
		want(Items.chests[me.counts] ~= nil, "the chest counts at the bench")
		P.tap("E") P.run(1)
		P.shot("the bench", 60)
	else
		P.say("no bench in the house")
	end

	-- written down, it's still a chest and nothing else
	local page = Save.pages[e.player]
	want(page.chest == chest and chest.counts.wood == 9, "it's the same chest")
	P.say(good, "right")
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " wrong")
end
