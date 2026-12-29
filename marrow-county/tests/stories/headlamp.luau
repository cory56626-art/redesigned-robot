-- a lamp on your hat: strapped on and off, what it does to the light, and whoever sees it.
-- PART=pack|keep|light|swim|ladder|seen|friend|look, TOUCH=1, PAD=1
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local env, K = require("@lune/process").env, require("@lune/roblox").Enum
	local rs = e.game:GetService("ReplicatedStorage")
	local Body, Hands, Gun, Input, Worn, Watch = P.client("Body"), P.client("Hands"), P.client("Gun"), P.client("Input"), P.client("Worn"), P.client("Watch")
	local People, Director, Brain, Home, Save, Packs = P.server("People"), P.server("Director"), P.server("Brain"), P.server("Home"), P.server("Save"), P.server("Packs")
	local Net, Outfit, Guns, Items = e:require(rs.Shared.Net, "server"), e:require(rs.Shared.Outfit, "server"), e:require(rs.Shared.Guns, "server"), e:require(rs.Shared.Items, "server")
	local me = People.all[e.player]
	Director.calm = true
	local bad, good = 0, 0
	local function want(ok, ...) if ok then good += 1 else bad += 1 P.say("WRONG:", ...) end return ok end
	local function clearAll() for _, w in table.clone(Brain.all) do Brain.remove(w) end end
	clearAll()
	local part = env.PART or "light"
	local HATS = { "woolhat", "hardhat", "hockeyhelmet" }
	local function act(...) e:say(Net.Act, ...) P.run(0.2) end
	local function near(name)
		local n = 0
		Home.lying(function(x, item, count) if item == name and (x.Position - me.pos).Magnitude < 6 then n += count end end)
		return n
	end
	local function empty() for k in me.counts do me.counts[k] = 0 end table.clear(me.spare) table.clear(me.outfit) People.sendOutfit(me) P.run(0.1) end
	-- every lamp there is, wherever it is
	local function lamps(p)
		local n = p.counts.headlamp or 0
		for _, w in p.outfit do if Outfit.all[w.name].lamp then n += 1 end end
		for _, w in p.spare do if Outfit.all[w.name].lamp then n += 1 end end
		return n
	end
	local function tool(name)
		local t = People.tool(name, 1, nil)
		local g = Guns.all[name]
		if g then t.load, t.rev = Guns.load(if g.works == "single" then 1 else g.holds, 0, 0, 1), 0 end
		return t
	end
	local function carry(slots, hand) me.slots, me.hand = slots, hand or 1 People.sendBag(me) P.run(1) end
	local function hat(name) me.outfit.head = if name then { name = name, wear = 1 } else nil People.sendOutfit(me) P.run(0.3) end
	local world = e.workspace.World
	local function beam() e.cx = "client" return world.Bodies.Lamp end
	local function night(t) Director.began = e.now + 1000 - (t or 700) e.workspace:SetAttribute("Began", Director.began) P.run(0.3) end
	-- how far the light's pointing from where you're looking, how far it is from your eyes, and what it's like
	local function shining()
		local b = beam()
		local on = b.Reflector.Enabled and b.Reflector.Brightness > 0.5
		return on, math.deg(math.acos(math.clamp(b.CFrame.LookVector:Dot(Body.cf.LookVector), -1, 1))), (Body.cf:PointToObjectSpace(b.CFrame.Position) * V.new(1, 1, 0)).Magnitude, b.Reflector.Range, b.Reflector.Angle
	end

	if part == "keep" then
		-- nobody looking: on, off, worn as it was, and never one more lamp than there was
		P.put(20, 300) P.run(0.6)
		for _, h in HATS do
			empty()
			me.counts.headlamp = 1
			me.outfit.head = { name = h, wear = 0.63 }
			People.sendOutfit(me)
			local sum = Outfit.sum(me.outfit)
			act("lamp", "head", me.bagRevision - 1)
			want(me.outfit.head.name == h, h, "an old bag is an old bag")
			act("lamp", "head", me.bagRevision)
			want(me.outfit.head.name == h .. "lamp" and me.outfit.head.wear == 0.63 and me.counts.headlamp == 0, h, "strapped on")
			want(me.model:GetAttribute("Worn") and string.find(me.model:GetAttribute("Worn"), h .. "lamp", 1, true), h, "and everybody can see", me.model:GetAttribute("Worn"))
			want(Worn.lamp == true, h, "and you've been told")
			local now = Outfit.sum(me.outfit)
			for k, n in sum do if type(n) == "number" then want(math.abs(n - now[k]) < 1e-6, h, "isn't the hat it was", k, n, now[k]) end end
			act("patch", "head")
			act("lamp", "head", me.bagRevision)
			want(me.outfit.head.name == h and me.counts.headlamp == 1 and Worn.lamp == false, h, "and off again")
			-- in your pack
			act("doff", "head")
			want(#me.spare == 1, h, "folded up")
			act("lamp", 1, me.bagRevision)
			want(me.spare[1].name == h .. "lamp" and math.abs(me.spare[1].wear - 0.63) < 0.01 and lamps(me) == 1, h, "strapped on in the pack")
			act("lamp", 1, me.bagRevision)
			want(me.spare[1].name == h and lamps(me) == 1, h, "and off it")
		end
		-- none to strap on, and nothing to strap it to
		empty() hat("hardhat")
		act("lamp", "head", me.bagRevision) want(me.outfit.head.name == "hardhat", "there wasn't one")
		me.outfit.body = { name = "workcoat", wear = 1 } me.counts.headlamp = 1 table.insert(me.spare, { name = "chaps", wear = 1 }) People.sendOutfit(me)
		for _, at in { "body", 1, 9, "nonsense", -1, 0 / 0, {}, false } do act("lamp", at, me.bagRevision) end
		want(lamps(me) == 1 and me.counts.headlamp == 1, "a coat's not a hat")
		-- no room for it
		empty() hat("hockeyhelmetlamp")
		local i = 0
		for _, k in { "nails", "plank", "food", "water", "tape", "wire", "stone", "wood", "stick", "cord" } do People.give(me, k, 1) end
		want(Items.used(me.counts) == 10, "full")
		act("lamp", "head", me.bagRevision)
		want(me.outfit.head.name == "hockeyhelmet" and (me.counts.headlamp or 0) == 0 and near("headlamp") == 1, "at your feet", near("headlamp"))
		-- picked up again, with room for it
		me.counts.cord = 0 People.sendBag(me)
		local thing Home.lying(function(x, item) if item == "headlamp" then thing = x end end)
		act("take", thing) want(me.counts.headlamp == 1 and near("headlamp") == 0, "and up again")
		act("lamp", "head", me.bagRevision) want(me.outfit.head.name == "hockeyhelmetlamp", "and on")
		-- dropped and had back
		act("doff", "head", true) want(near("hockeyhelmetlamp") == 1 and lamps(me) == 0, "the whole thing on the floor")
		Home.lying(function(x, item) if item == "hockeyhelmetlamp" then thing = x end end)
		act("take", thing) want(me.outfit.head and me.outfit.head.name == "hockeyhelmetlamp", "and on your head")
		-- written down, and read back
		me.counts.headlamp = 1 table.insert(me.spare, { name = "woolhatlamp", wear = 0.4 }) People.sendBag(me)
		local page = Save.pages[e.player]
		Save.fill(e.player, page, false)
		local on, again = Outfit.kept(page.outfit), Outfit.unfold(page.spare)
		want(on.head.name == "hockeyhelmetlamp" and again[1].name == "woolhatlamp" and math.abs(again[1].wear - 0.4) < 0.01, "in the book")
		want(Outfit.read(Outfit.write(me.outfit)).head == "hockeyhelmetlamp", "and on the back of it", Outfit.write(me.outfit))
		-- made, at a bench
		empty()
		for _, k in { "metal", "wire", "cloth" } do me.counts[k] = 1 end
		People.sendBag(me)
		local Forage = P.server("Forage")
		e.cx = "server"
		want(not Forage.hand(me, "headlamp") and me.counts.wire == 1, "not without a bench")
		local bench
		for _, x in world:GetDescendants() do if x:GetAttribute("Use") == "bench" then bench = bench or x end end
		local b = bench.CFrame.Position P.put(b.X, b.Z, b.Y - 1) P.run(1.5) clearAll()
		e.cx = "server"
		want(Forage.hand(me, "headlamp") and me.counts.headlamp == 1 and me.counts.metal + me.counts.wire + me.counts.cloth == 0, "made at a bench", me.counts.headlamp)
		P.put(20, 300) P.run(0.6)
		-- where there are any
		local Loot, n = P.server("Loot"), { locker = 0, tools = 0 }
		for pool in n do for seed = 1, 4000 do for _, f in Loot.roll(pool, seed) do if f.name == "headlamp" then n[pool] += 1 end end end end
		P.say("one in", 4000 // math.max(1, n.locker), "lockers and one in", 4000 // math.max(1, n.tools), "tool chests")
		want(n.locker > 20 and n.tools > 20, "there aren't any to be had")
		-- the cannery's
		local seen = false
		for _, x in world:GetDescendants() do if x:GetAttribute("Item") == "hardhatlamp" then seen = true break end end
		want(seen, "there's one in the cannery")
		-- lost, and had back
		empty() hat("hardhatlamp") me.counts.headlamp = 1 table.insert(me.spare, { name = "woolhatlamp", wear = 0.4 }) People.sendBag(me)
		me.bornAt, me.graced, me.hp = -100, 0, 1
		e.cx = "server" People.hurt(me, 400, me.pos + V.new(3, 0, 0), "claw") P.run(9)
		me = People.all[e.player]
		want(lamps(me) == 0 and Worn.lamp == false, "all gone")
		local x = Packs.all[1]
		P.put(x.w.pos.X, x.w.pos.Z + 9) Brain.pin(x.w) P.run(1)
		e.cx = "server" Brain.struck(x.w, "head", 9999, V.new(0, 0, -5), 30, e.player) P.run(1.5)
		local bag for _, y in Packs.all do bag = bag or y.part end
		act("loot", bag)
		want(lamps(me) == 3, "and all three back", lamps(me))
	end

	if part == "pack" then
		-- tapped, and dragged
		P.client("Settings").coverScreen = e.view.X < 600
		local touch = env.TOUCH ~= nil
		if touch then Input.device = "touch" end
		P.put(4, 300) P.run(0.5)
		local function find(name) for _, d in e.wrap(e.player.PlayerGui.Hud.Page):FindFirstChild("Pack"):GetDescendants() do if d.Name == name then return d end end end
		local function middle(o) return o.AbsolutePosition.X + o.AbsoluteSize.X / 2, o.AbsolutePosition.Y + o.AbsoluteSize.Y / 2 end
		local function on(o, event, io) local was = e.cx e.cx = "client" e.signal(e.unwrap(o), event):Fire(io) e.cx = was end
		local function poke(name) on(find(name), "Activated") P.run(0.25) end
		local function drag(from, to, shot)
			local o = find(from)
			local a, b = middle(o) local x, y = middle(find(to))
			local io = { UserInputType = K.UserInputType.Touch, KeyCode = 0, Position = V.new(a, b, 0), Delta = V.zero }
			on(o, "InputBegan", io)
			for k = 1, 6 do io.Position = V.new(a + (x - a) * k / 6, b + (y - b) * k / 6, 0) e:fire("UserInputService", "InputChanged", io, false) P.run(0.03) if k == 5 and shot then P.shot(shot) end end
			e:fire("UserInputService", "InputEnded", io, false) on(o, "Activated") P.run(0.4)
		end
		-- which place in the pack it's in
		local function where(label)
			for k = 1, 14 do
				poke("Pocket" .. k)
				local h = find("Choices")
				if h then for _, d in h:GetDescendants() do if d:IsA("TextLabel") and d.Text == label then poke("Pocket" .. k) return "Pocket" .. k end end end
				poke("Pocket" .. k)
			end
		end
		for n, h in HATS do
			empty()
			me.counts.headlamp, me.counts.nails = 1, 12
			hat(h)
			me.spare = { { name = HATS[n % 3 + 1], wear = 0.5 } }
			carry({ tool("hammer") })
			Watch.press() P.run(0.6) on(P.has("PACK") or P.has("I   PACK"), "Activated") P.run(0.6)
			poke("Gear_head") P.shot("asked about the " .. h)
			want(P.has("STRAP LAMP ON"), h, "asked")
			P.press("STRAP LAMP ON") P.run(0.5) P.shot("on the " .. h)
			want(me.outfit.head.name == h .. "lamp", h, "on it")
			poke("Gear_head") P.shot("asked again")
			want(P.has("TAKE LAMP OFF") and not P.has("STRAP LAMP ON"), h, "and off")
			P.press("TAKE LAMP OFF") P.run(0.5)
			want(me.outfit.head.name == h and me.counts.headlamp == 1, h, "off it")
			local lamp = want(where("HEADLAMP"), "there's no lamp to see")
			if lamp then
				poke(lamp) P.shot("asked about the lamp")
				want(P.has("STRAP TO YOUR " .. Items.all[h].label) and P.has("STRAP TO " .. Items.all[HATS[n % 3 + 1]].label), h, "either of them")
				poke(lamp)
				drag(lamp, "Gear_head", "dragging")
				want(me.outfit.head.name == h .. "lamp" and me.counts.headlamp == 0, h, "dragged on to yourself")
				me.counts.headlamp = 1 People.sendBag(me) P.run(0.3)
				lamp = where("HEADLAMP")
				drag(lamp, "Gear_head")
				want(me.outfit.head.name == h .. "lamp" and me.counts.headlamp == 1, h, "one's enough")
				local label = Items.all[HATS[n % 3 + 1]].label
				drag(where("HEADLAMP"), where(label))
				want(me.spare[1].name == HATS[n % 3 + 1] .. "lamp" and me.counts.headlamp == 0, h, "dragged on to the one in the pack", me.spare[1].name)
				P.shot("two of them")
			end
			on(find("Shut") or P.has("CLOSE") or P.has("✕") or find("Close"), "Activated") P.run(0.3)
			if P.client("Hud").menu then P.client("Hud").shut("Pack") P.run(0.3) end
		end
	end

	if part == "light" then
		-- with whatever's in your hands. The torch is one hand and out in front; the lamp's neither
		P.put(4, 300) P.face(V.new(4, Body.cf.Position.Y, 280)) night()
		local function measure(note, on, own)
			local lit, off, from, reach, wide = shining()
			local torch = false
			for _, x in world.Bodies:GetChildren() do if x.Name == "torch" and x.Transparency < 0.5 then torch = true end end
			P.say(string.format("%-22s %s %4.1f° off, %.2f to the side of your eyes, reaches %d, %d wide%s", note, if lit then "lit" else "dark", off, from, reach, wide, if torch then ", torch out" else ""))
			want(lit == on, note, if on then "it's dark" else "it's lit")
			want(me.light == on, note, "and that's not what the server thinks", me.light)
			if on and own then want(off < 4 and from < 0.7 and reach == 45 and not torch, note, "not from your hat") elseif on then want(reach == 60 and wide == 54, note, "that's not the flashlight any more") end
		end
		local pairs_ = tool("gun38") pairs_.mate = tool("gun38")
		local HOLD = {
			{ "nothing", {} }, { "a hatchet", { tool("hatchet") } }, { "an axe", { tool("axe") } }, { "a sledge", { tool("sledge") } }, { "a boathook", { tool("boathook") } },
			{ "a bow", { tool("bow") } }, { "a revolver", { tool("gun38") } }, { "a rifle", { tool("rifle") } }, { "a shotgun", { tool("gun12") } }, { "a crossbow", { tool("crossbow") } }, { "two revolvers", { pairs_ } },
		}
		me.counts.arrows, me.counts.round38 = 8, 12
		for _, worn in { "hardhat", "hardhatlamp" } do
			local lamp = worn == "hardhatlamp"
			hat(worn)
			for _, h in HOLD do
				carry(h[2])
				if Hands.light then P.tap("F") P.run(0.3) end
				P.tap("F") P.run(0.5)
				local both = h[1] == "two revolvers"
				measure(h[1] .. (if lamp then ", lamp" else ""), lamp or not both, lamp)
				if h[1] == "a revolver" or h[1] == "a rifle" then
					Body.pitch = -0.6 P.run(0.4) measure(h[1] .. " looking down", true, lamp) Body.pitch = 0 P.run(0.3)
				end
				if h[1] == "a revolver" then
					-- the sights up: both hands on it, if one of them isn't holding a light
					e.cx = "client" Gun.raise() P.run(0.8)
					local apart = (Hands.wrist("L").Position - Hands.wrist("R").Position).Magnitude
					P.say(string.format("sights up, hands %.2f apart", apart))
					want((apart < 0.6) == lamp, "the other hand", apart)
					e.cx = "client" Gun.lower() P.run(0.4)
				end
				if Hands.light then P.tap("F") P.run(0.3) end
				local lit = shining()
				want(not lit, h[1], "it won't go out")
			end
		end
		-- up against a wall: it isn't on the other side of it
		carry({}) P.put(-9, 10.4, 9) P.run(0.4) P.face(V.new(-9, Body.cf.Position.Y, 0)) if not Hands.light then P.tap("F") end
		e:key("W", true) P.run(2.5) e:key("W", false) P.run(0.3)
		local at = beam().CFrame.Position
		local wall = Body.cast(Body.cf.Position, Body.cf.LookVector * 6)
		P.say("a wall", wall and wall.Distance, "the light begins", (at - Body.cf.Position).Magnitude)
		want(wall and wall.Distance < 2.5, "no wall") want(Body.cast(Body.cf.Position, at - Body.cf.Position) == nil, "it's through the wall")
		P.tap("F") P.put(4, 300) P.face(V.new(4, Body.cf.Position.Y, 280)) P.run(0.4)
		-- lit, and the hat comes off: it's the flashlight again; and on, and it's put away
		carry({}) P.tap("F") P.run(0.3) measure("lamp", true, true)
		hat("hardhat") P.run(0.4) measure("hat without", true, false)
		hat("hardhatlamp") P.run(0.4) measure("and with", true, true)
		-- a flare: the lamp stays on
		me.counts.flare = 2 People.sendBag(me) P.run(0.3)
		e.cx = "client" P.client("Flares").strike() P.run(1.2)
		want(Hands.flare ~= nil, "no flare") measure("holding a flare", true, true)
		-- something on the head
		Hands.flare = nil
		me.bornAt, me.graced = -100, 0
		local least, most, back = 9, 0, nil
		e.cx = "server" Net.Tell:FireClient(e.player, "hurt", 5, me.pos + V.new(2, 0, 0), "claw", 3, "hardhatlamp", "head")
		local t0 = P.clock
		while P.clock - t0 < 1.6 do P.run(1 / 30) local b = beam().Reflector.Brightness least, most = math.min(least, b), math.max(most, b) if P.clock - t0 > 1.2 then back = b end end
		P.say(string.format("hit on the head: from %.2f down to %.2f, and back to %.2f", most, least, back))
		want(least < most * 0.1 and back > 1.5, "it doesn't mind")
		-- no flashlight at all
		me.torch = false People.sendBag(me) P.run(0.4) measure("no flashlight", true, true)
	end

	if part == "swim" then
		local Sea = e:require(rs.Shared.Sea, "server")
		local at = 0
		for t = 0, 2400, 5 do if math.abs(Sea.level(t) - 2) < 0.12 then at = t break end end
		night(at)
		for _, worn in { "hardhat", "woolhatlamp" } do
			hat(worn)
			P.put(500, 356, P.sea() - 1.7) Body.yaw, Body.pitch = math.pi / 2, -0.1 P.run(1.2)
			P.say("sea at", P.sea(), "feet at", Body.feet.Y, "in", Body.water)
			want(Body.swimming, "not swimming")
			Hands.light = true P.run(0.5)
			local lit, off, from = shining()
			P.say(worn, "swimming:", if lit then "lit" else "dark", off, from)
			want(lit == (worn == "woolhatlamp"), worn, "in the water")
			want(me.light == lit, "and the server knows it")
			P.shot("swimming in a " .. worn)
			e:key("W", true) P.run(2) lit = shining() want(lit == (worn == "woolhatlamp"), worn, "going along") e:key("W", false)
			Hands.light = false P.run(0.3)
		end
	end

	if part == "ladder" then
		local Interact = P.client("Interact")
		local Sea = e:require(rs.Shared.Sea, "server")
		local at = 0
		for t = 0, 2400, 5 do if math.abs(Sea.level(t) + 2) < 0.12 then at = t break end end
		night(at)
		hat("hardhatlamp")
		P.put(467, 298.6) Body.yaw, Body.pitch = math.pi, -0.9 P.run(1.2)
		Hands.light = true
		P.run(0.3) local lit = shining() want(lit, "at the top")
		e:key("E", true) P.run(0.1) e:key("E", false) P.run(1.6)
		Body.pitch = -0.2 P.run(0.3)
		want(Body.ladder ~= nil, "not on it", Interact.choice and Interact.choice.label)
		local _, off, from
		lit, off, from = shining() want(lit and off < 4 and from < 0.7, "on the ladder", lit, off, from) P.shot("on the ladder")
		e:key("S", true) P.run(1) lit = shining() want(lit, "going down") e:key("S", false)
	end

	if part == "seen" then
		-- how much of you there is to see, stood still in a field at night
		P.put(20, 300) night() P.run(1)
		local got = {}
		for _, x in { { "nothing", "hardhat", false }, { "flashlight", "hardhat", true }, { "headlamp", "hardhatlamp", true }, { "lamp off", "hardhatlamp", false } } do
			hat(x[2]) Hands.light = x[3] P.run(1.2)
			got[x[1]] = me.visible
			P.say(string.format("%-10s %.3f to see", x[1], me.visible))
		end
		P.say("dark", People.dark)
		want(People.dark > 0.9, "it isn't night")
		want(math.abs(got.nothing - got["lamp off"]) < 0.01, "it's only a hat till it's lit")
		want(got.flashlight > got.nothing + 0.2 and got.headlamp > got.flashlight + 0.05, "sooner")
	end

	if part == "friend" then
		local Others = P.client("Others")
		local tape
		local mate = e:join2("Friend")
		e.toMate = function(name, _, what) if name == "Crew" and typeof(what) == "buffer" and tape then table.insert(tape, { t = P.clock, what = what, root = e.player.Character.HumanoidRootPart.CFrame }) end end
		e:say2(Net.Report, "ready") P.run(0.6)
		local theirs = People.all[mate]
		theirs.bornAt, me.bornAt = P.clock + 999, P.clock + 999
		P.put(4, 300) night(tonumber(env.HOUR)) P.run(0.5)
		local first
		for n, x in { { "hardhat", "gun38", nil }, { "hardhatlamp", "gun38", "gun38" }, { "hockeyhelmetlamp", "axe", nil }, { "woolhatlamp", nil, nil } } do
			-- you do it, and that's what they do
			local function set(p)
				p.outfit.head = { name = x[1], wear = 1 } People.sendOutfit(p)
				local t = if x[2] then tool(x[2]) else nil
				if t and x[3] then t.mate = tool(x[3]) end
				p.slots, p.hand = { t }, 1 People.sendBag(p)
			end
			set(me)
			P.put(4, 300) P.face(V.new(4, Body.cf.Position.Y + 1.5, 280)) P.run(1)
			Hands.light = true P.run(0.3)
			tape = {} local t0 = P.clock P.run(0.7)
			local rec = tape tape = nil
			set(theirs) P.run(0.2)
			hat(nil) Hands.light = false carry({})
			local base = rec[1].root
			P.put(base.Position.X + 3.2, base.Position.Z - 7) P.run(0.2)
			local i, t1 = 1, P.clock
			while P.clock - t1 < 0.7 do
				while rec[i] and rec[i].t - t0 <= P.clock - t1 do e:say2(Net.Crew, rec[i].what) theirs.root.CFrame = rec[i].root i += 1 end
				P.face(base.Position + V.new(0, 1.8, 0)) P.run(1 / 30)
			end
			local m = Others.all[mate]
			local head = m.w.pose.Head
			local up, along = m.lamp.Position - head.Position, m.lamp.CFrame.LookVector
			local lit = false
			for _, l in m.lamp:GetChildren() do if l.ClassName == "SpotLight" and l.Enabled then lit = true end end
			P.say(string.format("a friend in a %s: %s, the light's %.2f above and %.2f from their head, pointing %.2f up, %.2f ahead", x[1], if lit then "lit" else "dark", up.Y, up.Magnitude, along.Y, -along.Z))
			want(lit, x[1], "no light")
			if n > 1 then want(up.Magnitude < 1 and up.Y > 0.2 and -along.Z > 0.95 and along.Y > 0.02, x[1], "it isn't from their head") else first = up.Magnitude want(up.Magnitude > 1, "that's meant to be in their hand") end
			P.shot("friend in a " .. x[1])
		end
	end

	if part == "look" then
		-- the flashlight, and the lamp, from the same place
		for _, at in { { 4, 300, V.new(4, 11, 270), "a field" }, { -27, 85, V.new(-40, 9, 60), "the woods" }, { -9, 10.4, V.new(-9, 18, 0), "the house", 9 } } do
			P.put(at[1], at[2], at[5]) P.run(0.4) P.face(at[3] * V.new(1, 0, 1) + V.new(0, Body.cf.Position.Y, 0)) night() P.run(0.4)
			for _, x in { { "hardhat", "the flashlight" }, { "hardhatlamp", "the headlamp" } } do
				hat(x[1]) carry({ tool("hatchet") }) Hands.light = true P.run(0.6)
				P.shot(at[4] .. ", " .. x[2])
				if x[1] == "hardhatlamp" then
					local t = tool("gun38") t.mate = tool("gun38") carry({ t }) P.shot(at[4] .. ", a gun in each hand")
				end
				Hands.light = false P.run(0.2)
			end
		end
	end
	P.say(good, "right,", bad, "wrong")
	P.say(if bad == 0 then "headlamp ALL RIGHT" else "headlamp " .. bad .. " WRONG")
end
