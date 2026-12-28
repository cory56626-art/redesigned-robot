-- you go down with a full bag, and what gets up walks off with it. Put it down again and there's one pack, and one press.
-- PART=alone (TOUCH=1), full: no room for it, friend: somebody else has it, back: gone home, and back tomorrow
local process = require("@lune/process")
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local rs = e.game:GetService("ReplicatedStorage")
	local Body, Hands, Herd, Interact, Goal, Hud, Touch = P.client("Body"), P.client("Hands"), P.client("Herd"), P.client("Interact"), P.client("Goal"), P.client("Hud"), P.client("Touch")
	local People, Brain, Director, Packs, Save, Home = P.server("People"), P.server("Brain"), P.server("Director"), P.server("Packs"), P.server("Save"), P.server("Home")
	local Items, Net = e:require(rs.Shared.Items, "server"), e:require(rs.Shared.Net, "server")
	local part = process.env.PART or "alone"
	local bad = 0
	local function want(ok, ...) if not ok then bad += 1 P.say("WRONG:", ...) end end
	Director.calm = true
	for _, w in Brain.all do Brain.remove(w) end
	local me = People.all[e.player]
	local function fill(p)
		p.slots = { { name = "crowbar", wear = 0.61 }, People.tool("gun38", 0.8, 5), { name = "hatchet", wear = 0.33 } }
		p.hand = 1
		table.clear(p.counts)
		for name, n in { wovenpack = 1, plank = 5, nails = 24, rags = 4, food = 3, water = 3, round38 = 9, tape = 1 } do p.counts[name] = math.min(n, 99) end
		for name in p.counts do p.counts[name] = math.min(p.counts[name], Items.limit(name, p.counts)) end
		People.sendBag(p)
	end
	local function said(p)
		local t = {}
		for i = 1, 4 do if p.slots[i] then table.insert(t, i .. ":" .. p.slots[i].name .. string.format(" %.2f", p.slots[i].wear) .. (p.slots[i].load and "/" .. p.slots[i].load or "")) end end
		local c = {}
		for name, n in p.counts do if n > 0 then table.insert(c, name .. " " .. n) end end
		table.sort(c)
		return table.concat(t, ", ") .. "; " .. table.concat(c, ", ")
	end
	local function lying() for _, x in Packs.all do if x.part then return x.part end end end
	local thumb = P.finger(7)
	local function press()
		if process.env.TOUCH then
			local f = e.wrap(e.player.PlayerGui.Touch.context)
			P.down(thumb, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2) P.run(0.07) P.up(thumb)
		else P.tap("E", 0.06) end
		P.run(0.7)
	end
	local function die(p)
		p.bornAt, p.graced = -100, 0
		e.cx = "server"
		People.hurt(p, 400, p.pos + V.new(3, 0, 0), "claw")
		if p.down then p.left = 0.1 end
	end
	local function look(x) P.put(x.Position.X, x.Position.Z + 4) P.run(0.2) P.face(x.Position) P.run(0.3) end
	P.put(20, 300)
	P.run(1)
	fill(me)
	P.run(0.5)
	local had = said(me)
	P.say("had", had)
	die(me)
	P.run(9)
	me = People.all[e.player]
	want(me.alive, "never came round")
	local x = Packs.all[1]
	want(x and x.w and not x.part, "nobody's walking about with it")
	P.run(6)
	P.say("now has", said(me))
	P.say("chalked up:", Goal.head, "|", Goal.line)
	want(Goal.key == "mine", "it isn't on the list", Goal.key)
	P.shot("the list", 60)
	local first = said(me)
	-- off and find it
	local w = x.w
	P.put(w.pos.X, w.pos.Z + 9)
	Brain.pin(w)
	P.run(1.2)
	e.cx = "server"
	Brain.struck(w, "head", 9999, V.new(0, 0, -5), 30, e.player)
	P.run(1.5)
	local on = lying()
	want(on, "there's no pack")
	local others = 0
	for _, y in e.workspace.World.Items:GetChildren() do if y:HasTag("Use") and (e.wrap(y).Position - w.pos).Magnitude < 5 and y:GetAttribute("Use") ~= "loot" then others += 1 P.say("   there is", y.Name, y:GetAttribute("Item"), y:GetAttribute("Count")) end end
	want(others == 0, others, "other things lying round it")
	P.say("it went down; pack at", (on.Position - w.pos).Magnitude, "from it;", on:GetAttribute("Whose"), on:GetAttribute("Left"), "things in it")

	if part == "alone" then
		look(on)
		local c = Interact.choice
		P.say("offers", c and c.verb, c and c.label)
		want(c and c.verb == "TAKE IT ALL" and c.label == "YOUR PACK", "that's not what it says")
		P.shot("the pack", 60)
		press()
		P.shot("taken", 60)
		P.say("after one press:", said(me))
		want(not lying() and #Packs.all == 0, "it's still there")
		local all = true
		for name, n in { crowbar = 1, gun38 = 1, hatchet = 1 } do local f = false for i = 1, 4 do if me.slots[i] and me.slots[i].name == name then f = true end end all = all and f end
		want(all, "a tool's missing")
		want(me.counts.wovenpack == 1 and me.counts.nails >= 24 and me.counts.round38 >= 9, "and not all the rest of it")
		P.run(3)
		want(Goal.key ~= "mine", "still on the list")
		P.say("chalked up:", Goal.head)
	elseif part == "full" then
		-- hands full, pockets full
		me.slots = { { name = "bat", wear = 1 }, { name = "wrench", wear = 1 }, { name = "axe", wear = 1 }, { name = "hammer", wear = 1 } }
		me.hand = 2
		table.clear(me.counts)
		for name, item in Items.all do if item.stack and name ~= "wovenpack" then me.counts[name] = Items.limit(name, {}) end end
		me.counts.nails = Items.limit("nails", {}) - 3
		People.sendBag(me)
		P.run(0.5)
		look(on)
		press()
		P.say("with your pockets full:", said(me))
		P.say("left in it:", on.Parent and on:GetAttribute("Left"), "on top:", on:GetAttribute("Top"))
		want(on.Parent, "it's gone, and it wasn't empty")
		want(me.counts.wovenpack == 1, "that ought to have come first")
		-- eat and drink and use it all: only the tools are left
		for name in me.counts do if name ~= "wovenpack" then me.counts[name] = 0 end end
		People.sendBag(me)
		P.run(0.3)
		press()
		P.say("with your pockets empty:", said(me))
		look(on)
		P.say("offers", Interact.choice and Interact.choice.verb, Interact.choice and Interact.choice.label)
		want(Interact.choice and string.find(Interact.choice.verb, "SWAP"), "it ought to say swap")
		P.shot("swap", 60)
		local seen = {}
		for _ = 1, 4 do
			press()
			table.insert(seen, me.slots[2].name)
		end
		P.say("four presses, in your hand:", table.concat(seen, ", "))
		want(table.find(seen, "gun38") and table.find(seen, "crowbar") and table.find(seen, "hatchet") and seen[4] == "wrench", "it doesn't go round")
		-- put one down: there's room
		me.slots[4] = nil
		People.sendBag(me)
		P.run(0.4)
		look(on)
		P.say("offers", Interact.choice and Interact.choice.verb)
		want(Interact.choice and Interact.choice.verb == "TAKE IT ALL", "there's room now")
	elseif part == "friend" then
		local mate = e:join2("Friend")
		e:say2(Net.Report, "ready")
		P.run(1)
		local other = People.all[mate]
		other.root.CFrame = CF.new(on.Position + V.new(2, 2.9, 0))
		P.run(0.5)
		e:say2(Net.Act, "loot", on)
		P.run(0.6)
		P.say("a friend has:", said(other))
		want(not lying() and other.counts.nails >= 20, "they couldn't take it")
		P.run(2)
		want(Goal.key ~= "mine", "and it's still on your list")
		-- they go down too, and it's theirs now
		die(other)
		P.run(9)
		want(Packs.all[1] and Packs.all[1].who == mate.UserId, "and it's not theirs")
	elseif part == "back" then
		-- off home with it still lying there
		local page = Save.pages[e.player]
		want(page, "no page")
		local spot = Packs.all[1].at
		local t = Packs.all[1].bag
		e.cx = "server"
		Home.fill(e.player, page, false)
		want(#page.packs == 1 and #Packs.all == 1, "that's only writing it down")
		Home.fill(e.player, page, true)
		want(#page.packs == 1 and #Packs.all == 0 and not lying(), "it ought to have gone with you")
		P.say("written down:", #page.packs[1].tools, "tools at", table.concat(page.packs[1].at, ", "))
		-- through whatever the store does to it
		local serde = require("@lune/serde")
		page.packs = serde.decode("json", serde.encode("json", page.packs))
		Packs.arrive(e.player, page)
		P.run(1.5)
		local back = lying()
		want(back and ((back.Position - spot) * V.new(1, 0, 1)).Magnitude < 0.3, "it isn't where it was")
		P.run(8)
		want(Goal.key == "mine", "not on the list")
		look(back)
		press()
		P.say("and has", said(me))
		want(not lying() and me.counts.nails >= 24, "couldn't be had back")
		-- an old page, from before any of this
		page.packs = nil
		Packs.arrive(e.player, page)
		want(#Packs.all == 0, "something out of nothing")
		-- and one that's still up and walking when you go
		fill(me)
		P.put(20, 300)
		P.run(0.3)
		die(me)
		P.run(9)
		local walking = Packs.all[1]
		want(walking and walking.w, "nobody's walking")
		e.cx = "server"
		Home.fill(e.player, page, true)
		want(#page.packs == 1 and walking.w.carrying == nil, "it kept it")
		-- the county takes it away: it's not lost with it
		Packs.arrive(e.player, page)
		want(#Packs.all == 1 and Packs.all[1].part, "and it isn't there for you")
	end
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
