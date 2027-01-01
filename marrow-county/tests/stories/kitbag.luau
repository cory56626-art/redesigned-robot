-- The pack, as whoever's carrying it sees it: slots, clothes on and off, dragging, drinking, and what's the matter with you.
return function(P)
	local e, V = P.e, P.V
	local People, Home, Brain = P.server("People"), P.server("Home"), P.server("Brain")
	local me = People.all[e.player]
	local Hud, Watch, Input, Body, Interact = P.client("Hud"), P.client("Watch"), P.client("Input"), P.client("Body"), P.client("Interact")
	local rs = e.game:GetService("ReplicatedStorage")
	local net = e:require(rs.Shared.Net, "server")
	P.client("Settings").coverScreen = e.view.X < 600
	P.server("Director").calm = true
	Brain.still = true
	for _, w in Brain.all do Brain.remove(w) end
	local bad, good = 0, 0
	local function want(ok, what) if ok then good += 1 else bad += 1 P.say("WRONG", what) end end
	local touch = process and process.env.KEYS == nil
	if touch then Input.device = "touch" end
	local function sheet() return e.wrap(e.player.PlayerGui.Hud.Page):FindFirstChild("Pack") end
	local function find(name)
		local p = sheet()
		if not p then return nil end
		for _, d in p:GetDescendants() do if d.Name == name then return d end end
		return nil
	end
	local function hit(o)
		local was = e.cx
		e.cx = "client"
		e.signal(e.unwrap(o), "Activated"):Fire()
		e.cx = was
		P.run(0.15)
	end
	local function open()
		Watch.press()
		P.run(0.5)
		if touch then Input.device = "touch" end
		P.run(0.05)
		local b = P.has("PACK") or P.has("I   PACK")
		want(b and b.Visible, "the button's on the watch")
		P.shot("the watch", 130)
		hit(b)
		P.run(0.2)
		want(Hud.menu and sheet() ~= nil, "it opens")
	end
	-- drag from the middle of one thing to a place on the screen
	local roblox = require("@lune/roblox")
	local function middle(o) local a, z = o.AbsolutePosition, o.AbsoluteSize return a.X + z.X / 2, a.Y + z.Y / 2 end
	local function drag(o, x, y, shot)
		local a, b = middle(o)
		local io = { UserInputType = roblox.Enum.UserInputType.Touch, KeyCode = 0, Position = V.new(a, b, 0), Delta = V.zero }
		local was = e.cx
		e.cx = "client"
		e.signal(e.unwrap(o), "InputBegan"):Fire(io)
		e.cx = was
		for k = 1, 6 do
			io.Position = V.new(a + (x - a) * k / 6, b + (y - b) * k / 6, 0)
			e:fire("UserInputService", "InputChanged", io, false)
			P.run(0.03)
			if shot and k == 4 then P.shot(shot, 130) end
		end
		e:fire("UserInputService", "InputEnded", io, false)
		was, e.cx = e.cx, "client"
		e.signal(e.unwrap(o), "Activated"):Fire()
		e.cx = was
		P.run(0.25)
	end
	local function onto(o, name, shot) local x, y = middle(find(name)) drag(o, x, y, shot) end

	-- ten things and what's in your hands
	table.clear(me.counts)
	me.slots = { People.tool("axe", 0.82), People.tool("gun38", 0.6, 4), nil, People.tool("torch", 1) }
	me.hand = 1
	for k, n in { stone = 11, cloth = 6, rags = 2, water = 2, cooked = 1, nails = 24, vinegar = 1 } do me.counts[k] = n end
	me.spare = { { name = "workcoat", wear = 0.7 }, { name = "hockeyhelmet", wear = 0.25 } }
	People.sendBag(me)
	People.sendOutfit(me)
	P.run(0.3)
	open()
	P.shot("nothing on", 130)
	want(P.has("CRAFT") ~= nil, "there's a way to the crafting")
	local function shut(k) local c = find("Pocket" .. k) return c.BackgroundTransparency > 0.5 end
	want(not shut(10) and shut(11) and shut(25), "ten to start with, and the rest gray")

	-- touch the coat, and put it on
	local coat = find("Pocket8")
	hit(coat)
	P.shot("the coat", 130)
	want(P.has("EQUIP") ~= nil and P.has("DROP") ~= nil, "asked about the coat")
	P.press("EQUIP")
	P.run(0.3)
	want(me.outfit.body and me.outfit.body.name == "workcoat" and #me.spare == 1, "it's on")
	want(not shut(13) and shut(14), "and it's got three pockets")
	-- drag the helmet on to yourself
	onto(find("Pocket8"), "Figure_body", "dragging it")
	want(me.outfit.head and me.outfit.head.name == "hockeyhelmet" and #me.spare == 0, "dragged on")
	want(#me.spare == 0 and P.has("EQUIP") == nil, "and nothing's asked")
	P.shot("dressed", 130)
	-- and off again
	onto(find("Gear_head"), "Pocket12")
	want(not me.outfit.head and #me.spare == 1, "dragged off")
	-- swap two tools over
	onto(find("Tool1"), "Tool3")
	want(me.slots[3] and me.slots[3].name == "axe" and not me.slots[1] and me.hand == 3, "the axe has moved, and it's still in your hand")
	-- what's wrong with you, and what's to be done about it
	me.hp, me.bleed, me.gash, me.ankle, me.hurts = 48, 0.5, "arms", 0.5, { arms = 30, legs = 12 }
	me.cut = "arms"
	People.sendBody(me, true)
	P.run(0.4)
	P.shot("hurt", 130)
	local t = find("Trouble1")
	want(t.Visible, "it says so")
	hit(t)
	want(not Hud.menu and Interact.active ~= nil, "and you're seeing to it")
	P.run(2.6)
	want(me.counts.rags == 1 and me.bleed < 0.1, "a bandage")
	-- the Set, held back with vinegar
	me.set, me.raw, me.bleed = 0.4, nil, 0
	People.sendBody(me, true)
	P.run(0.3)
	open()
	for k = 1, 13 do
		local c = find("Pocket" .. k)
		hit(c)
		if P.has("HOLD IT BACK") then break end
		hit(c)
	end
	P.shot("vinegar", 130)
	want(P.press("HOLD IT BACK"), "vinegar offers it")
	P.run(2)
	want(me.stayed > 0 and (me.counts.vinegar or 0) == 0, "it's held")
	-- drop half of the stone, and all the nails over the side
	open()
	for k = 1, 13 do
		local c = find("Pocket" .. k)
		hit(c)
		local h = find("Choices")
		local named = false
		for _, d in h and h:GetDescendants() or {} do if d:IsA("TextLabel") and string.find(d.Text, "STONE", 1, true) then named = true end end
		if named then break end
		hit(c)
	end
	P.shot("stone", 130)
	want(P.press("HALF"), "half of it")
	P.run(0.3)
	want(me.counts.stone == 6, "six left")
	-- taken apart, but not by a slip of the thumb
	local axe = find("Tool3")
	hit(axe)
	want(P.has("TAKE APART") ~= nil, "the axe'd come apart")
	P.shot("the axe", 130)
	P.press("TAKE APART") P.run(0.2)
	P.shot("what you'd get", 130)
	want(P.has("KEEP IT") ~= nil and me.slots[3] ~= nil, "asked first")
	P.press("KEEP IT") P.run(0.2)
	want(me.slots[3] ~= nil and me.slots[3].name == "axe", "and kept")
	hit(find("Tool2")) P.press("TAKE APART") P.run(0.2)
	P.shot("a revolver, nowhere near a bench", 130)
	P.press("TAKE IT APART") P.run(0.3)
	want(me.slots[2] ~= nil, "a revolver wants a bench")
	P.press("KEEP IT") P.run(0.2)
	local wood = me.counts.wood or 0
	P.run(0.8)
	hit(find("Tool3")) P.press("TAKE APART") P.run(0.2) P.press("TAKE IT APART") P.run(0.4)
	want(me.slots[3] == nil and (me.counts.wood or 0) == wood + 1 and (me.counts.metal or 0) >= 1, "an axe is a bit of wood and a bit of iron")
	P.shot("an axe, apart", 130)
	me.slots[3] = People.tool("axe", 0.82)
	me.counts.wood, me.counts.metal = wood, 0
	People.sendBag(me)
	P.run(0.3)

	-- a rucksack
	table.insert(me.spare, { name = "rucksack", wear = 0.9 })
	People.sendBag(me)
	P.run(0.3)
	hit(find("Gear_back"))
	P.shot("the back", 130)
	want(P.press("RUCKSACK"), "from the empty place")
	P.run(0.3)
	want(me.outfit.back ~= nil and not shut(23) and shut(24), "ten more")
	me.outfit.legs, me.outfit.feet, me.outfit.arms, me.outfit.head = { name = "chaps", wear = 0.8 }, { name = "toecaps", wear = 0.5 }, { name = "bracers", wear = 1 }, { name = "hardhat", wear = 0.1 }
	for _, k in { "wood", "metal", "arrows", "cord", "fibre", "stick", "moss", "round38", "flare", "tape", "medbox", "plank", "food" } do me.counts[k] = 3 end
	me.counts.quiver = 1
	People.sendOutfit(me)
	P.run(0.3)
	P.shot("everything", 130)
	hit(find("Gear_head"))
	P.shot("the hat", 130)
	hit(find("TabCRAFT"))
	P.run(0.3)
	P.shot("craft", 130)
	local book = e.wrap(e.player.PlayerGui.Hud.Page):FindFirstChild("Craft")
	want(book ~= nil and P.has("CLOTHING") ~= nil, "the notebook's the next page")
	hit(P.has("CLOTHING"))
	P.shot("clothing", 130)
	hit(book:FindFirstChild("TabPACK"))
	want(sheet() ~= nil, "and back")
	net.Tell:FireClient(e.player, "hurt", 3, me.pos + V.zAxis, "claw")
	P.run(0.3)
	want(not Hud.menu, "a claw shuts it")
	P.say(string.format("kitbag: %d right, %d wrong", good, bad))
	if bad == 0 then P.say("kitbag ALL RIGHT") end
end
