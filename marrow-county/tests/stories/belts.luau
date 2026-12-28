-- More to carry tools in: a belt, a rucksack, and a sling for your back. PART=pack (the screen and the row along the bottom),
-- bench, chest, die, friend
local process = require("@lune/process")
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local rs = e.game:GetService("ReplicatedStorage")
	local People, Home, Brain, Packs = P.server("People"), P.server("Home"), P.server("Brain"), P.server("Packs")
	local Outfit = e:require(rs.Shared.Outfit, "server")
	local Items = e:require(rs.Shared.Items, "server")
	local net = e:require(rs.Shared.Net, "server")
	local Hud, Watch, Input, Interact, Hands, Worn = P.client("Hud"), P.client("Watch"), P.client("Input"), P.client("Interact"), P.client("Hands"), P.client("Worn")
	local part = process.env.PART or "pack"
	P.client("Settings").coverScreen = e.view.X < 600
	P.server("Director").calm = true
	Brain.still = true
	for _, w in Brain.all do Brain.remove(w) end
	local bad, good = 0, 0
	local function want(ok, ...) if ok then good += 1 else bad += 1 P.say("WRONG", ...) end end
	local touch = process.env.KEYS == nil
	if touch then Input.device = "touch" end
	local me = People.all[e.player]
	local function hit(o)
		local was = e.cx
		e.cx = "client"
		e.signal(e.unwrap(o), "Activated"):Fire()
		e.cx = was
		P.run(0.15)
	end
	local function act(...) e:say(net.Act, ...) P.run(0.12) end
	local function names(p)
		local t = {}
		for i = 1, 9 do t[i] = if p.slots[i] then p.slots[i].name else "-" end
		return table.concat(t, " ")
	end
	local function put(outfit, tools)
		me = People.all[e.player]
		for k in me.outfit do me.outfit[k] = nil end
		for _, n in outfit do me.outfit[Outfit.all[n].place] = { name = n, wear = 0.9 } end
		me.slots, me.hand = {}, 1
		for i, n in tools do me.slots[i] = People.tool(n, 0.8, if Items.all[n].gun then 2 else nil) end
		People.sendOutfit(me)
		P.run(0.2)
	end
	local function floor(name)
		local n = 0
		for _, y in e.workspace.World.Items:GetChildren() do
			local at = e.wrap(y)
			if y:GetAttribute("Item") == name and (at.Position - me.pos).Magnitude < 9 then n += 1 end
		end
		return n
	end
	table.clear(me.counts)
	table.clear(me.spare)

	if part == "pack" then
		-- four, and no more
		put({}, { "hammer", "crowbar", "hatchet", "bat" })
		want(#Worn.places() == 4, "four to begin with")
		local n, out = People.give(me, "wrench", 1, 0.5)
		want(n == 1 and out and out.name == "hammer" and names(me) == "wrench crowbar hatchet bat - - - - -", "no room: it's a swap", names(me))
		act("shift", 1, 5, me.bagRevision)
		want(me.slots[1] and not me.slots[5], "and nowhere to put it by")
		local plain = Outfit.sum(me.outfit, 0, Outfit.extra(me.slots))
		want(plain.loud == 0 and plain.weight == 0, "four weigh nothing extra")
		-- a belt
		put({ "toolbelt" }, { "hammer", "crowbar", "hatchet", "bat" })
		want(#Worn.places() == 6, "six with a belt", #Worn.places())
		People.give(me, "wrench", 1, 0.5)
		want(names(me) == "hammer crowbar hatchet bat wrench - - - -", "on the belt", names(me))
		P.run(0.1)
		want(math.abs(Worn.sum.loud - 1) < 0.01 and math.abs(Worn.sum.weight - 0.22) < 0.01, "and it's heard, and felt", Worn.sum.loud, Worn.sum.weight)
		-- and a rucksack; and a sling
		put({ "toolbelt", "rucksack", "sling" }, { "hammer", "crowbar", "hatchet", "bat" })
		want(#Worn.places() == 9, "eight and one", #Worn.places())
		People.give(me, "axe", 1, 0.7)
		want(me.slots[9] and me.slots[9].name == "axe" and me.model:GetAttribute("Slung") == "axe", "an axe goes on your back", names(me))
		People.give(me, "wrench", 1, 0.5)
		want(me.slots[5] and me.slots[5].name == "wrench", "and a wrench doesn't")
		act("shift", 1, 9, me.bagRevision)
		want(me.slots[9].name == "axe" and me.slots[1].name == "hammer", "nor does a hammer")
		act("shift", 9, 6, me.bagRevision)
		want(me.slots[6] and me.slots[6].name == "axe" and me.model:GetAttribute("Slung") == nil, "off your back again")
		act("shift", 6, 9, me.bagRevision)
		People.give(me, "gun38", 1, 0.7, 5)
		People.give(me, "spade", 1, 0.7)
		People.give(me, "machete", 1, 0.7)
		want(names(me) == "hammer crowbar hatchet bat wrench gun38 spade machete axe", "all nine", names(me))
		-- each of them, one after another, and round again
		act("equip", 1)
		local seen = {}
		for _ = 1, 9 do
			e:fire("UserInputService", "InputChanged", { UserInputType = require("@lune/roblox").Enum.UserInputType.MouseWheel, KeyCode = 0, Position = V.new(0, 0, -1), Delta = V.zero }, false)
			P.run(0.2)
			table.insert(seen, me.hand)
		end
		want(table.concat(seen, " ") == "2 3 4 9 5 6 7 8 1", "out of order")
		P.say("one after another:", table.concat(seen, " "))
		for i = 1, 9 do
			act("equip", i)
			want(me.hand == i and Interact.bag.hand == i, "in your hand:", i)
		end
		act("equip", 1)
		P.run(0.6)
		want(Hud.page == 0, "the first four of them")
		P.shot("the row", 130)
		local flip = e.wrap(e.player.PlayerGui.Hud):FindFirstChild("ToolFlip", true)
		want(flip and flip.Visible, "there's a way to the rest")
		hit(flip)
		P.run(0.3)
		want(Hud.page == 1, "the next four")
		P.shot("the rest of them", 130)
		hit(flip)
		want(Hud.page == 0, "and round again")
		act("equip", 9)
		P.run(0.6)
		want(Hud.page == 1, "it goes with your hand", Hud.page)
		want(me.model:GetAttribute("Slung") == nil and me.model:GetAttribute("Held") == "axe", "what's in your hand isn't on your back")
		act("equip", 2)
		-- the screen
		Watch.press()
		P.run(0.5)
		if touch then Input.device = "touch" end
		P.run(0.05)
		hit(P.has("PACK") or P.has("I   PACK"))
		P.run(0.3)
		local function sheet() return e.wrap(e.player.PlayerGui.Hud.Page):FindFirstChild("Pack") end
		local function find(name) for _, d in sheet():GetDescendants() do if d.Name == name then return d end end end
		P.shot("nine", 130)
		hit(find("Tool3"))
		P.shot("a hatchet", 130)
		hit(find("Tool3"))
		hit(find("Tool9"))
		P.shot("on your back", 130)
		want(P.has("TO HAND") == nil, "there's no room to hand")
		hit(find("Tool9"))
		act("drop", 4, "bat")
		P.run(0.2)
		hit(find("Tool9"))
		want(P.press("TO HAND"), "there is now")
		P.run(0.2)
		want(me.slots[4] and me.slots[4].name == "axe" and not me.slots[9], "to hand", names(me))
		hit(find("Tool4"))
		want(P.press("ON YOUR BACK"), "and back")
		P.run(0.2)
		want(me.slots[9] and me.slots[9].name == "axe", "on your back", names(me))
		hit(find("Tool1"))
		want(P.has("PUT AWAY") == nil, "nowhere to put a hammer by")
		hit(find("Tool1"))
		-- take the belt off
		hit(find("Gear_belt"))
		P.shot("the belt", 130)
		want(P.press("TAKE OFF"), "off with it")
		P.run(0.4)
		local total = 0
		for i = 1, 9 do total += if me.slots[i] then 1 else 0 end
		P.say("without the belt:", names(me))
		want(not me.slots[7] and not me.slots[8] and me.slots[9], "two places fewer")
		local lost = {}
		for _, k in { "hammer", "crowbar", "hatchet", "wrench", "gun38", "spade", "machete", "axe" } do
			local have = false
			for i = 1, 9 do have = have or me.slots[i] ~= nil and me.slots[i].name == k end
			if not have and floor(k) == 0 then table.insert(lost, k) end
		end
		want(#lost == 0, "lost:", table.concat(lost, " "))
		P.shot("without the belt", 130)
		hit(find("Tool8"))
		P.shot("shut", 130)
		local asks = false
		for _, d in find("Choices") and find("Choices"):GetDescendants() or {} do if d:IsA("TextLabel") and string.find(d.Text, "NOTHING TO PUT", 1, true) then asks = true end end
		want(asks, "it says what would open it")
		hit(find("Tool8"))
		hit(find("Gear_belt"))
		P.shot("no belt", 130)
	elseif part == "bench" then
		put({ "toolbelt", "rucksack", "sling" }, { "hammer", "crowbar", "hatchet", "bat", "leg", "pipe", "knife", "spade", "axe" })
		for k, n in { tape = 3, wire = 2, nails = 20, weight = 1 } do me.counts[k] = n end
		me.hand = 6
		People.sendBag(me)
		P.run(0.2)
		local b = P.thing("bench") or nil
		for _, x in e.game:GetService("CollectionService"):GetTagged("Use") do if e.wrap(x):GetAttribute("Use") == "bench" then b = e.wrap(x) break end end
		want(b, "a bench")
		P.put(b.Position.X, b.Position.Z + 3) P.run(0.3)
		e.cx = "client"
		P.client("Bench").open(b)
		P.run(0.4)
		P.shot("the bench", 130)
		want(P.client("Bench").slot == 6, "it starts with what's in your hand")
		local on = e.wrap(e.player.PlayerGui.Hud.Page):FindFirstChild("WorkOn9", true)
		want(on, "and there's one for your back")
		hit(on)
		P.shot("the axe", 130)
	elseif part == "chest" then
		put({ "toolbelt", "rucksack", "sling" }, { "hammer", "crowbar", "hatchet", "bat", "leg", "pipe", "knife", "spade", "axe" })
		me.counts.nails, me.counts.wood = 12, 3
		People.sendBag(me)
		P.run(0.2)
		P.client("Chest").show({ tools = { { 1, "wrench", 0.5 } }, counts = { nails = 40 }, clothes = {} })
		P.run(0.3)
		P.shot("the chest", 130)
	elseif part == "die" then
		put({ "toolbelt", "rucksack", "sling" }, { "hammer", "crowbar", "hatchet", "bat", "leg", "pipe", "knife", "spade", "axe" })
		me.counts.nails = 12
		People.sendBag(me)
		P.put(20, 300)
		P.run(0.5)
		local had = names(me)
		me.bornAt, me.graced = -100, 0
		e.cx = "server"
		People.hurt(me, 400, me.pos + V.new(3, 0, 0), "claw")
		if me.down then me.left = 0.1 end
		P.run(15)
		me = People.all[e.player]
		want(me.alive and not next(me.outfit), "came round with nothing on")
		local x = Packs.all[1]
		want(x and x.w, "somebody's walking about with it")
		local w = x.w
		P.put(w.pos.X, w.pos.Z + 9)
		Brain.pin(w)
		P.run(1.2)
		e.cx = "server"
		Brain.struck(w, "head", 9999, V.new(0, 0, -5), 30, e.player)
		P.run(1.5)
		local on
		for _, y in Packs.all do on = on or y.part end
		want(on, "no pack")
		me.slots = {}
		People.sendBag(me)
		P.put(on.Position.X, on.Position.Z + 3)
		P.run(0.4)
		Packs.loot(me, on)
		P.run(0.4)
		P.say("had", had, "| has", names(me))
		want(names(me) == had, "every tool where it was")
		want(me.outfit.belt and me.outfit.strap and me.outfit.back, "and what they were in")
	elseif part == "friend" then
		local Body = P.client("Body")
		local mate = e:join2("Friend")
		local back = false
		e.toMate = function(name, ...)
			if name == "Crew" then
				local _, what = ...
				if typeof(what) == "buffer" then e:say2(net.Crew, what) end
			end
		end
		e:say2(net.Report, "ready")
		P.run(0.6)
		P.put(20, 300)
		local you = People.all[mate]
		local function run(secs)
			P.run(secs, function()
				if you.root.Parent then
					local flat = CF.new(e.player.Character.HumanoidRootPart.Position) * CF.Angles(0, Body.yaw, 0)
					local at = (flat * CF.new(V.new(0.2, 0, -5.4))).Position
					at = V.new(at.X, P.Land.height(at.X, at.Z) + 2.95, at.Z)
					you.root.CFrame = CF.new(at) * CF.Angles(0, Body.yaw + (if back then 0.5 else 2.7), 0)
				end
			end)
		end
		run(1)
		Body.pitch = -0.12
		for k, look in {
			{ {}, "axe" }, { { "workcoat" }, "rifle" }, { { "platevest", "hardhat" }, "bow" }, { { "rucksack" }, "pole_knife" }, { { "hidecoat", "rucksack" }, "gun12" }, { { "oilskin" }, "sledge" },
		} do
			for q in you.outfit do you.outfit[q] = nil end
			you.outfit.belt, you.outfit.strap = { name = "toolbelt", wear = 1 }, { name = "sling", wear = 1 }
			for _, n in look[1] do you.outfit[Outfit.all[n].place] = { name = n, wear = 1 } end
			you.slots = { People.tool("hatchet", 1), [9] = People.tool(look[2], 1) }
			you.hand = 1
			People.sendOutfit(you)
			back = false run(0.5) P.shot(k .. " in front")
			back = true run(0.6) P.shot(k .. " behind")
			want(you.model:GetAttribute("Slung") == look[2], "it's not on their back", look[2])
		end
	end
	P.say(string.format("belts %s: %d right, %d wrong", part, good, bad))
	if bad == 0 then P.say("ALL RIGHT") end
end
