-- how well a thing's made, and what's bolted on to it: the sums, the bench, and that it's still so wherever it's been.
-- PART=rules|bench|keep|hands|guns|friend|screens|light, TOUCH=1, ONLY=name
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local env = require("@lune/process").env
	local rs = e.game:GetService("ReplicatedStorage")
	local function shared(name) return e:require(rs.Shared[name], "server") end
	local Grades, Items, Guns, Craft, Scrap, Outfit, Net, Skills = shared("Grades"), shared("Items"), shared("Guns"), shared("Craft"), shared("Scrap"), shared("Outfit"), shared("Net"), shared("Skills")
	local Body, Hands, Gun, Interact, Bench, Hud, Worn = P.client("Body"), P.client("Hands"), P.client("Gun"), P.client("Interact"), P.client("Bench"), P.client("Hud"), P.client("Worn")
	local People, Brain, Director, Home, Save, World = P.server("People"), P.server("Brain"), P.server("Director"), P.server("Home"), P.server("Save"), P.server("World")
	local CS = e.game:GetService("CollectionService")
	local part = env.PART or "rules"
	local bad, good = 0, 0
	local function want(ok, ...) if ok then good += 1 else bad += 1 P.say("WRONG:", ...) end return ok end
	local me = People.all[e.player]
	Director.calm = true
	e.cx = "server"
	for _, w in table.clone(Brain.all) do Brain.remove(w) end
	Brain.still = true
	local function bag(slots, counts)
		e.cx = "server"
		me.slots, me.hand = slots, 1
		for k in me.counts do me.counts[k] = 0 end
		for k, n in counts or {} do me.counts[k] = n end
		People.sendBag(me)
		P.run(0.8)
	end
	local function full(name, grade)
		-- everything that'll go on it, whether or not there's room
		local s = tostring(grade or 4)
		for _, x in Grades.goes(name) do s ..= x.letter end
		return s
	end
	local TOOLS = {}
	for name, item in Items.all do if item.kind == "tool" and name ~= "fists" then table.insert(TOOLS, name) end end
	table.sort(TOOLS)
	local plenty = setmetatable({}, { __index = function() return 50 end })

	if part == "rules" then
		local cannot = {}
		for _, name in TOOLS do
			local item = Items.all[name]
			if not Grades.can(name) then
				table.insert(cannot, name)
				want(Grades.sane(name, "4wbe") == nil and Grades.item(name, "4wbe") == item and #Grades.jobs({ name = name, wear = 1 }, plenty, 10, true) == 0, name, "can't be made any better")
				continue
			end
			want(Grades.item(name, nil) == item and Grades.item(name, "2") == item, name, "is what it always was")
			want(#Grades.goes(name) >= 2, name, "has hardly anything that goes on it")
			for g = 1, 4 do
				local x = Grades.item(name, tostring(g))
				want(g == 2 or x ~= item and x.kit == tostring(g), name, g)
				for _, k in { "blunt", "blade", "effort", "break_", "mass" } do want(x[k] == nil or x[k] == x[k] and x[k] >= 0 and x[k] < 1e5, name, g, k, x[k]) end
				if g > 1 then
					local was = Grades.item(name, tostring(g - 1))
					want(x.blunt + x.blade >= was.blunt + was.blade and (x.break_ or 1) >= (was.break_ or 1), name, "isn't better for being better")
					if x.gun then want(x.gun.damage > was.gun.damage and x.gun.life > was.gun.life and x.gun.spread <= was.gun.spread, name, "shoots no better") end
				end
				if x.gun then want(x.gun == Grades.gun(name, tostring(g)) and x.gun.name == name, name, "there's two of it") end
			end
			-- every part, by itself, does something, and goes and comes off again
			for _, p in Grades.goes(name) do
				local kit = Grades.with(name, nil, p.id)
				local x, same = Grades.item(name, kit), true
				want(kit == "2" .. p.letter and Grades.has(kit, p.id), name, p.id, kit)
				for k, v in x do if k ~= "kit" and k ~= "gun" and k ~= "hurt" and v ~= item[k] then same = false end end
				if x.gun then for k, v in x.gun do if k ~= "kit" and v ~= item.gun[k] then same = false end end end
				want(not same or p.id == "quiet", name, p.label, "does nothing at all")
			end
			want(Grades.sane(name, full(name)) == full(name) and Grades.sane(name, "4zzz" .. string.sub(full(name), 2) .. string.sub(full(name), 2)) == full(name), name, "takes what it's told", full(name))
			-- up from rough to as good as it gets, a job at a time, with all of it on and off
			local t, n = { name = name, wear = 0.8, kit = "1" }, 0
			for g = 1, 3 do
				local jobs = Grades.jobs(t, plenty, 10, true)
				want(#jobs <= 5, name, #jobs, "jobs is more than there's room for")
				want(jobs[1].id == "grade" and jobs[1].ok, name, "can't go up from", g)
				for i = 2, #jobs do want(jobs[i].ok == (g > 1 or false) and jobs[i].says, name, g, jobs[i].id, jobs[i].why) end
				want(not Grades.jobs(t, {}, 10, true)[1].ok, name, "for nothing")
				if g >= 2 then want(not Grades.jobs(t, plenty, Grades.RANK[g + 1] - 1, true)[1].ok, name, "before you know how") end
				if g == 3 then want(not Grades.jobs(t, plenty, 10, false)[1].ok, name, "with no tray") end
				for _, c in jobs[1].cost do want(Items.all[c.name] ~= nil, c.name) end
				t.kit = Grades.sane(name, jobs[1].kit)
				want(Grades.read(t.kit) == g + 1, name, g, t.kit)
			end
			want(Grades.jobs(t, plenty, 10, true)[1].id ~= "grade", name, "goes past the top")
			while n < 9 do
				local j
				for _, x in Grades.jobs(t, plenty, 10, true) do if x.ok and not x.off then j = x break end end
				if not j then break end
				n += 1
				t.kit = Grades.sane(name, j.kit)
			end
			local most = math.min(3, #Grades.goes(name) - (if name == "gun38" then 1 else 0))
			want(n == most and Grades.used(t.kit) == most, name, "took", n, "parts:", t.kit)
			for _, x in Grades.jobs(t, plenty, 10, true) do if x.off then t.kit = Grades.sane(name, x.kit) break end end
			want(Grades.used(t.kit) == most - 1, name, "wouldn't let go of one:", t.kit)
			-- and it's worth no more in bits than went into it
			local bits = Scrap.of(name, 0, "4" .. string.sub(full(name), 2))
			if bits then
				local plain, got, paid = {}, {}, {}
				for _, b in Scrap.of(name, 0) do plain[b.name] = b.count end
				for _, b in bits do got[b.name] = (got[b.name] or 0) + b.count - (plain[b.name] or 0) end
				for _, p in Grades.goes(name) do for _, c in p.cost do paid[c.name] = (paid[c.name] or 0) + c.count end end
				local tt = { name = name, wear = 1, kit = "2" }
				for g = 2, 3 do local j = Grades.jobs(tt, plenty, 10, true)[1] for _, c in j.cost do paid[c.name] = (paid[c.name] or 0) + c.count end tt.kit = j.kit end
				paid.stick = (paid.stick or 0) + 2 * (paid.plank or 0)
				for k, c in got do want(c <= (paid[k] or 0) + (if k == Scrap.of(name, 0)[1].name then 2 else 0), name, "gives", c, k, "more, and it took", paid[k] or 0) end
			end
		end
		P.say("nothing to be done for:", table.concat(cannot, ", "))
		-- what's lying about the county
		local n = { 0, 0, 0, 0 }
		for _, x in CS:GetTagged("Use") do
			local name = x:GetAttribute("Item")
			if x:GetAttribute("Use") == "take" and name and Grades.can(name) then
				local g = Grades.read(x:GetAttribute("Kit"))
				n[g] += 1
				if g > 2 then P.say("  ", Grades.label(name, x:GetAttribute("Kit")), string.format("at %.0f, %.0f, %.0f", x.Position.X, x.Position.Y, x.Position.Z)) end
				if x.Position.Magnitude < 170 then want(g == 2, name, "at the farm is", g) end
			end
		end
		P.say("lying about: rough", n[1], "sound", n[2], "fine", n[3], "company", n[4])
		want(n[1] > 0 and n[2] > n[1] and n[3] > 0, "there's hardly any difference between them")
		local m = { 0, 0, 0, 0 }
		for i = 1, 4000 do m[Grades.read(Grades.found("axe", i / 4001))] += 1 end
		P.say("of 4000 found:", table.concat(m, " "))

	elseif part == "bench" then
		local shed
		for _, x in CS:GetTagged("Use") do if x:GetAttribute("Use") == "bench" and (x.Position - V.new(49, 16, -17)).Magnitude < 12 then shed = x end end
		local spot = shed.Position + shed.CFrame.LookVector * 2.6
		P.put(spot.X, spot.Z) P.face(shed.Position - V.new(0, .3, 0)) P.run(0.6)
		local function close() e.cx = "client" Hud.shut("Bench") e.cx = "server" P.run(0.2) end
		local function open()
			if e.player.PlayerGui:FindFirstChild("Bench", true) and Hud.menu then return end
			e.cx = "client" Interact.bench(shed) e.cx = "server"
			P.run(0.4)
		end
		local function rows()
			local out = {}
			for i = 1, 5 do
				local b = e.player.PlayerGui:FindFirstChild("Job" .. i, true)
				if b and b.Visible then
					local s = {}
					for _, t in b:GetChildren() do if t.ClassName == "TextLabel" and t.Visible and t.Text ~= "" then table.insert(s, t.Text) end end
					out[i] = { b = b, said = table.concat(s, " | ") }
				end
			end
			return out
		end
		-- nothing you can press is over anything else you can press
		local function clear(what)
			local all = {}
			for _, d in e.player.PlayerGui:FindFirstChild("Bench", true):GetDescendants() do
				if d:IsA("TextButton") and d.Visible and d.Active ~= false and d.AbsoluteSize.X > 4 then table.insert(all, d) end
			end
			for i, a in all do
				for k = i + 1, #all do
					local b = all[k]
					if a:IsDescendantOf(b) or b:IsDescendantOf(a) then continue end
					local p, q, r, s = a.AbsolutePosition, a.AbsoluteSize, b.AbsolutePosition, b.AbsoluteSize
					want(not (p.X + q.X > r.X + 0.5 and r.X + s.X > p.X + 0.5 and p.Y + q.Y > r.Y + 0.5 and r.Y + s.Y > p.Y + 0.5), what, a.Name, a.Text, "is over", b.Name, b.Text)
				end
			end
			return #all
		end
		local function better() if not Bench.better then P.press("BETTER") P.run(0.2) end end
		local function pick(what)
			open() better()
			for _, r in rows() do
				if string.find(r.said, what, 1, true) then
					P.touch(r.b)
					local t = 0
					repeat P.run(0.25) t += 0.25 until t > 20 or (not Interact.active and t > 0.7)
					P.run(0.4)
					return r.said
				end
			end
			return nil
		end
		me.known.xp.hands = 0
		bag({ People.tool("axe", 0.7, nil, "1") }, { metal = 12, wire = 9, cloth = 12, cord = 9, nails = 30, tape = 4 })
		P.run(0.4)
		want(Hands.item.kit == "1" and Hands.item.blade < Items.all.axe.blade, "a rough one's in your hand")
		open() better()
		for _, r in rows() do P.say("  ", r.said) end
		P.say(clear("better"), "buttons") P.shot("a rough axe", 50)
		want(pick("MAKE IT SOUND") and me.slots[1].kit == nil and me.counts.metal == 11, "made sound:", me.slots[1].kit, me.counts.metal)
		want(Hands.item == e:require(rs.Shared.Items, "client").all.axe, "and that's what you're holding")
		want(math.abs(me.slots[1].wear - 0.7) < 0.01, "and it's as worn as it was", me.slots[1].wear)
		want(pick("STEEL EDGE") and me.slots[1].kit == "2e", "an edge on it:", me.slots[1].kit)
		want(Hands.item.kit == "2e", "and in your hand", Hands.item.kit)
		open() better()
		for _, r in rows() do P.say("  ", r.said) end
		local was = me.slots[1].kit
		want(pick("WRAPPED GRIP") and me.slots[1].kit == was, "no room for another", me.slots[1].kit)
		me.known.xp.hands = Skills.need(3)
		P.client("Learned").set(Skills.keep(me.known)) close()
		want(pick("MAKE IT FINE") and me.slots[1].kit == "3e", "fine:", me.slots[1].kit)
		want(pick("WRAPPED GRIP") and me.slots[1].kit == "3ew", "and a grip:", me.slots[1].kit)
		P.shot("a fine axe", 50)
		want(pick("MAKE IT COMPANY") and me.slots[1].kit == "3ew", "not at a bench with nothing on it")
		shed:SetAttribute("Fittings", 8)
		me.known.xp.hands = Skills.need(6)
		P.client("Learned").set(Skills.keep(me.known)) close()
		want(pick("MAKE IT COMPANY") and me.slots[1].kit == "4ew", "company grade:", me.slots[1].kit)
		want(pick("TAPED LAMP") and me.slots[1].kit == "4ewt", "and a lamp:", me.slots[1].kit)
		P.shot("a company axe", 50)
		open() better() P.shot("the list for it", 50)
		local metal = me.counts.metal
		want(pick("TAKE OFF STEEL EDGE") and me.slots[1].kit == "4wt" and me.counts.metal == metal + 1, "and off with the edge:", me.slots[1].kit)
		-- mending it, and making something else of it
		open()
		P.press("MAKE & MEND") P.run(0.3)
		clear("mending") P.shot("mending", 50)
		P.server("Bench").work(me, 1, "mend", 2)
		want(me.slots[1].wear > 0.8 and me.slots[1].kit == "4wt", "mended, and no worse for it", me.slots[1].wear, me.slots[1].kit)
		close()
		P.run(1.2)
		bag({ People.tool("haft", 1, nil, "3bw") }, { weight = 1, wire = 2 })
		P.server("Bench").work(me, 1, "weight", 3)
		want(me.slots[1].name == "haft_weight" and me.slots[1].kit == "3w" and me.counts.metal == 1, "a fine handle makes a fine thing, and the band comes back:", me.slots[1].name, me.slots[1].kit, me.counts.metal)
		P.run(1.2)
		P.server("Bench").work(me, 1, "collar", 1, shed)
		want(me.slots[1].kit == "3kw", "a collar on it:", me.slots[1].kit)
		P.server("Bench").off(me, Items.all.haft_weight, V.xAxis)
		want(me.slots[1].name == "haft" and me.slots[1].kit == "3w", "the head comes off a good handle", me.slots[1].kit)
		P.run(1.2)
		bag({ People.tool("gun38", 0.7, Guns.load(3, 0, 0, 1), "2w") }, { emptytin = 2, wire = 1 })
		P.server("Bench").work(me, 1, "suppress", 1)
		want(Grades.has(me.slots[1].kit, "quiet") and Grades.has(me.slots[1].kit, "wrap") and Grades.used(me.slots[1].kit) == 1 and me.slots[1].suppressed, "a suppressor takes up no room", me.slots[1].kit)
		-- the first thing you make, out of your hands
		me.known.xp.hands = 0
		for _, x in { { 0, false, "1" }, { 0, true, nil }, { Skills.need(1), false, nil } } do
			want(Grades.first("stoneaxe", Skills.rank(x[1]), x[2]) == x[3], "the first one you make", x[1], x[2])
		end
		P.put(20, 300) P.run(0.6)
		bag({}, { stick = 1, stone = 2, fibre = 2 })
		P.server("Forage").hand(me, "stoneaxe") P.run(0.6)
		want(me.slots[1] and me.slots[1].name == "stoneaxe" and me.slots[1].kit == "1", "rough, in a field:", me.slots[1] and me.slots[1].kit)
		want(Hands.item.kit == "1", "and that's what's in your hand", Hands.item.kit)
		P.shot("the first axe", 50)

	elseif part == "keep" then
		-- down and up, into the chest and out, on paper and back, in a pack and out of it
		if Director.houses[1].state == "knot" then Director.strike(1, 500, World.houses[1].Position) Director.houses[1].state = "open" Director.seal(1) end
		local k = World.knots[1].chest.Position
		P.put(k.X - 1, k.Z - 5.5) P.run(0.6)
		local n = 0
		for _, name in TOOLS do
			if not Grades.can(name) then continue end
			for _, kit in { full(name, 4), full(name, 1), "3", "2" .. Grades.goes(name)[1].letter } do
				n += 1
				local item = Items.all[name]
				local t = People.tool(name, 0.5, if item.gun then Guns.load(1, 0, 0, 0) elseif item.made then 3 elseif name == "backedbow" then 12 else nil, kit)
				want(t.kit == kit, name, kit, t.kit)
				local row = People.row(1, t)
				for i = 1, #row do want(row[i] ~= nil, name, kit, "has a gap in it at", i) end
				want(#row >= 5, name, kit, "is a short row", #row)
				local u = People.unrow(row)
				want(u.name == name and u.kit == kit and u.load == t.load and math.abs(u.wear - 0.5) < 0.011, name, kit, "on paper", u.kit, u.load)
				me.slots, me.hand = { t }, 1
				Home.put(me, 1, 1)
				local chest = Save.pages[e.player].chest
				want(#chest.tools == 1 and me.slots[1] == nil, name, "into the chest")
				Home.fetch(me, 1, 1)
				want(me.slots[1] and me.slots[1].kit == kit and me.slots[1].load == t.load, name, kit, "out of the chest", me.slots[1] and me.slots[1].kit)
				local p = Home.lay(name, me.pos + V.new(2, 0, 0), 1, 0.5, t.load, kit, e.player)
				-- (and what's on it is on it, and not in the air beside it)
				for _, x in p:GetChildren() do
					if x.Name == "Bolted" or x.Name == "Lens" then
						local off = p.CFrame:PointToObjectSpace(x.Position)
						local most = p.Size / 2 + V.new(0.35, 0.35, 0.35)
						want(math.abs(off.X) < most.X and math.abs(off.Y) < most.Y and math.abs(off.Z) < most.Z, name, kit, "has a bit hanging in the air", off)
					end
				end
				want(p:GetAttribute("Kit") == kit, name, kit, "on the floor")
				if n % 9 == 0 then
					-- (the house, as it's written down)
					local page = Save.pages[e.player]
					Home.fill(e.player, page)
				end
				me.slots = {}
				want(People.give(me, name, 1, p:GetAttribute("Wear"), p:GetAttribute("Load"), p:GetAttribute("Kit")) == 1 and me.slots[1].kit == kit, name, kit, "up again")
				p:Destroy()
			end
		end
		P.say(n, "of them, there and back")
		-- nobody's said how many it's got in it
		for _, name in TOOLS do
			for _, kit in { false, "3" } do
				local row = People.row(1, People.tool(name, 0.5, nil, kit or nil))
				local most = 0
				for i in row do most = math.max(most, i) end
				want(most == #row, name, kit, "has a gap in it", #row, "of", most)
			end
		end
		-- from before there was any of this
		local old = People.unrow({ 1, "gun38", 0.75, 4, true })
		want(old.kit == "2q" and old.suppressed, "an old suppressor", old.kit)
		old = People.unrow({ 2, "gun12", 0.75, 4, false })
		want(old.kit == nil and not old.suppressed, "an old gun", old.kit)
		old = People.unrow({ 2, "axe", 0.75 })
		want(old.kit == nil and old.name == "axe", "an old axe", old.kit)
		local pair = People.unrow({ 1, "gun38", 0.75, 4, true, { "pipe38", 0.5, 1, false } })
		want(pair.mate and pair.mate.kit == nil and pair.kit == "2q", "an old pair")
		pair.mate = People.tool("gun38", 0.5, 2, "4wd")
		pair = People.unrow(People.row(1, pair))
		want(pair.mate.kit == "4wd" and pair.kit == "2q", "a new pair")
		-- everybody else knows it as well
		bag({ People.tool("axe", 1, nil, "4ewt"), nil, nil, nil })
		want(me.model:GetAttribute("Kit") == "4ewt", "they can see what you've got")
		P.client("Watch")
		e:say(Net.Act, "drop") P.run(0.6)
		local found
		Home.lying(function(x, name) if name == "axe" and x:GetAttribute("Kit") == "4ewt" then found = x end end)
		want(found ~= nil, "dropped as it was")
		if found then
			P.face(found.Position) P.run(0.5)
			P.say("it says", Interact.choice and Interact.choice.label)
			P.shot("on the floor", 40)
			e:say(Net.Act, "take", found) P.run(0.6)
			want(me.slots[1] and me.slots[1].kit == "4ewt", "and back in your hand")
		end

	elseif part == "hands" or part == "guns" then
		-- out in the open, in daylight, where you can see it
		P.put(20, 300) P.run(0.5)
		Body.yaw, Body.pitch = 0.5, -0.1
		for _, name in TOOLS do
			local item = Items.all[name]
			if env.ONLY and not string.find("," .. env.ONLY .. ",", "," .. name .. ",", 1, true) then continue end
			if not Grades.can(name) or (item.gun ~= nil) ~= (part == "guns") or item.made and not env.ONLY then continue end
			bag({ People.tool(name, 1, if item.gun then Guns.load(item.gun.holds, 0, 0, 0) elseif item.made then 3 else nil, full(name, 4)) }, { arrows = 5, shell12 = 9, round762 = 9, round38 = 9, nails = 20 })
			P.run(0.6)
			want(Hands.kit == full(name, 4), name, Hands.kit)
			P.shot(name .. " " .. full(name, 4), 40)
			if env.NEAR then
				-- held up and looked at, from the side
				local from = e.camera.CFrame
				local at = (from * CF.new(0.5, -0.3, -2)).Position
				local eye = at + from.RightVector * -1.6 + V.new(0, 0.5, 0) + from.LookVector * 0.3
				P.shots:take(CF.lookAt(eye, at), 60, name, 40, P.sea())
			end
		end

	elseif part == "hits" then
		-- the same swing at the same one of them, over and over: how many it takes, and how far it sends it
		P.put(20, 300) P.run(0.4)
		local function blows(name, kit)
			bag({ People.tool(name, 1, nil, kit) })
			local w = Brain.spawn("fresh", "fresh_denim", me.pos + V.new(0, 0, -4), V.zAxis)
			w.state = "chase"
			local item = People.held(me)
			local n, far = 0, Items.push(item)
			local began = w.hp
			while not w.dead and n < 60 do
				n += 1
				me.hitDue = 0
				w.pos = me.pos + V.new(0, 0, -4)
				w.state = "chase"
				e:say(Net.Act, "hit", w.id, "chest", 1, V.new(0, 0, -1)) P.run(0.05)
				if n == 1 then began = (began - w.hp) end
			end
			local wear = if me.slots[1] then 1 - me.slots[1].wear else 1
			Brain.remove(w)
			return n, began, wear / n, far
		end
		for _, name in { "crowbar", "bat", "axe", "machete", "sledge", "hammer", "stoneaxe", "haft_weight" } do
			local was
			for _, kit in { "1", "2", "3", "4", full(name, 4) } do
				local n, hurt, wear, far = blows(name, kit)
				P.say(string.format("%-12s %-5s %2d blows, %.1f a blow, %.2f%% worn each, sends %.1f", name, kit, n, hurt, wear * 100, far))
				want(hurt > 0 and n < 60, name, kit, "never landed")
				if was then want(hurt > was[1] - 0.01 and wear <= was[2] + 1e-4 and n <= was[3], name, kit, "is no better for it", hurt, was[1], wear, was[2]) end
				was = { hurt, wear, n }
			end
		end

	elseif part == "show" then
		-- all of them in a row in the sun, front and back
		P.put(20, 300) P.run(0.4)
		local at = V.new(20, 260, 300)
		local i = 0
		for _, name in TOOLS do
			local item = Items.all[name]
			if not Grades.can(name) or item.made and not (name == "haft_weight" or name == "pipe_spikes" or name == "bat_saw") then continue end
			i += 1
			e.cx = "server"
			local p = Home.lay(name, at, 1, 1, if item.made then 3 else 1, full(name, 4))
			local tall = math.max(p.Size.X, p.Size.Y, p.Size.Z)
			local here = CF.new(at + V.new(i * 6, 0, 0))
			local was = p.CFrame
			for _, side in { 0, 1 } do
				p.CFrame = here * (if item.gun then CF.Angles(0, math.pi / 2 + side * math.pi, 0) else CF.Angles(0, side * math.pi + 0.6, 0) * CF.Angles(0, 0, 0))
				for _, d in p:GetDescendants() do
					if d:IsA("BasePart") then d.CFrame = p.CFrame * was:ToObjectSpace(d.CFrame) end
				end
				was = p.CFrame
				P.shots:take(CF.lookAt(here.Position + V.new(0, 0.25, tall * 0.85 + 0.3), here.Position), 62, name .. " " .. full(name, 4), 60, P.sea())
			end
		end

	elseif part == "friend" then
		P.put(20, 300) P.run(0.4)
		local mate = e:join2("Friend")
		e.cx = "server"
		e:say2(Net.Report, "ready") P.run(1)
		local him = People.all[mate]
		mate.Character.HumanoidRootPart.CFrame = CF.new(me.pos + V.new(0, 3, -6)) * CF.Angles(0, math.pi, 0)
		P.run(0.5)
		P.face(him.pos + V.new(0, 3.4, 0)) P.run(0.3)
		for _, x in { { "axe", "4ewt" }, { "sledge", "4bwt" }, { "gun12", "4dtpo" }, { "gun38", "4wdq" }, { "bat", "1bwl" }, { "haft_saw", "3kw" } } do
			local item = Items.all[x[1]]
			him.slots, him.hand = { People.tool(x[1], 1, if item.gun then Guns.load(2, 0, 0, 0) else 3, x[2]) }, 1
			him.slots[Outfit.BACK] = nil
			People.sendBag(him) P.run(0.7)
			P.shot("a friend with " .. x[1] .. " " .. x[2], 40)
		end

	elseif part == "screens" then
		me.outfit.back, me.outfit.belt = { name = "rucksack", wear = 1 }, { name = "toolbelt", wear = 1 }
		People.sendOutfit(me)
		bag({ People.tool("axe", 0.9, nil, "4ewt"), People.tool("bat", 0.4, nil, "1"), People.tool("gun12", 0.8, 4, "3dp"), People.tool("hammer", 1, nil, nil), People.tool("gun38", 0.66, 5, "3wq") }, { metal = 6, wire = 3, cloth = 5, cord = 4, nails = 20, tape = 2, plank = 3 })
		P.put(20, 300) P.run(0.6)
		Hud.showBag(9) P.run(0.3)
		P.shot("the row of them", 40)
		P.client("Watch").press() P.run(0.5)
		local b = P.has("PACK") or P.has("I   PACK")
		if want(b and b.Visible, "the button on the watch") then P.touch(b) end
		P.run(0.4)
		P.shot("the pack", 40)
		local d = P.thing("axe", "Contents") or P.thing("axe")
		if want(d, "the axe in your pack") then P.touch(d) P.run(0.3) P.shot("what it is", 40) end
	elseif part == "light" then
		-- in the dark, with both hands full
		Director.began = e.now + 1000 - 700
		e.workspace:SetAttribute("Began", Director.began)
		P.put(20, 300) P.run(0.5)
		Body.yaw, Body.pitch = 0.5, -0.08
		for _, x in { { "axe", nil }, { "axe", "2t" }, { "gun12", nil }, { "gun12", "2t" } } do
			bag({ People.tool(x[1], 1, if x[1] == "gun12" then 4 else nil, x[2]) })
			Hands.light = true
			P.run(1)
			P.shot(x[1] .. " " .. (x[2] or "bare"), 90)
			want(Body.light, "there's a light", x[1], x[2])
		end
	end
	P.say(good, "right")
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " wrong")
end
