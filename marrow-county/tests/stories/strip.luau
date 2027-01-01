-- Everything comes apart: what you're carrying, on your knee; and a chair, with a hammer. What was on a table's on the floor after, and
-- the infected walk where it was. PART=look: pictures
local process = require("@lune/process")
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local rs = e.game:GetService("ReplicatedStorage")
	local Hud, Interact, Input, Body, Strip, Loose = P.client("Hud"), P.client("Interact"), P.client("Input"), P.client("Body"), P.client("Strip"), P.client("Loose")
	local People, Director, World, Brain = P.server("People"), P.server("Director"), P.server("World"), P.server("Brain")
	local Stripping, Footing, Nav = P.server("Stripping"), P.server("Footing"), e:require(rs.Shared.Nav, "server")
	local Scrap, Items, Craft, Fittings = e:require(rs.Shared.Scrap, "server"), e:require(rs.Shared.Items, "server"), e:require(rs.Shared.Craft, "server"), e:require(rs.Shared.Fittings, "server")
	local Net = e:require(rs.Shared.Net, "client")
	local touch = process.env.TOUCH ~= nil
	local bad, good = 0, 0
	local function want(ok, what) if ok then good += 1 else bad += 1 P.say("WRONG:", what) end end
	local me = People.all[e.player]
	Director.calm = true
	e.cx = "server"
	Brain.still = true
	for _, w in Brain.all do Brain.remove(w) end
	local hurt = People.hurt
	People.hurt = function(p, much, from, kind, ...) P.say("WRONG: hurt", much, kind) return hurt(p, much, from, kind, ...) end
	-- (what's lying about is always what you're offered first)
	for _, x in e.game:GetService("CollectionService"):GetTagged("Use") do
		if x:GetAttribute("Use") == "take" then x.Parent = nil end
	end
	local function fire(...)
		local was = e.cx
		e.cx = "client"
		Net.Act:FireServer(...)
		e.cx = was
		P.run(0.15)
	end
	local function with(tool, wear)
		e.cx = "server"
		for name in me.counts do me.counts[name] = 0 end
		me.spare = {}
		me.slots = { if tool then People.tool(tool, wear or 1) else nil }
		me.hand = 1
		me.hp, me.bleed = 100, 0
		People.sendBag(me)
		P.run(0.9)
	end

	-- Nothing's worth more in bits than it was whole --------------------------------------------------------------------------
	local WORTH = { wood = { "stick", 3 }, plank = { "stick", 3 }, cord = { "fibre", 3 }, splint = { "stick", 1 }, pole = { "stick", 2 }, haft = { "stick", 1 }, leg = { "stick", 1 } }
	local function into(list, times)
		local out = {}
		for _, b in list do
			local w = WORTH[b.name] or { b.name, 1 }
			out[w[1]] = (out[w[1]] or 0) + w[2] * b.count * times
		end
		return out
	end
	for name in Scrap.carried do want(Items.all[name] ~= nil, "no such thing as " .. name) end
	for _, list in { Scrap.carried, Scrap.standing } do
		for name, bits in list do
			for _, b in bits do want(Items.all[b.name] ~= nil and b.count > 0, name .. " comes to " .. b.name) end
		end
	end
	for name in Scrap.tools do want(Items.all[name] and Items.all[name].kind == "tool", name .. " isn't a tool") end
	local function fair(j)
		local bits = if #j.cost > 0 then Scrap.of(j.gives) else nil
		if not bits then return end
		local cost = into(j.cost, 1)
		for name, n in into(bits, j.count or 1) do
			want(n <= (cost[name] or 0) + 0.01, string.format("%s: %d %s out of it, and %d went in", j.gives, n, name, cost[name] or 0))
		end
	end
	for _, j in Craft.HAND do fair(j) end
	for _, f in Fittings.all do fair(f.make) end
	local without = {}
	for name, item in Items.all do
		if (item.kind == "tool" or item.kind == "wear") and not Scrap.of(name) then table.insert(without, name) end
	end
	table.sort(without)
	P.say("no taking apart:", table.concat(without, ", "))

	-- What there is -------------------------------------------------------------------------------------------------------------
	local n, kinds, total = 0, {}, {}
	for p, it in Stripping.pieces do
		n += 1
		kinds[p.Name] = (kinds[p.Name] or 0) + 1
		for _, b in Scrap.standing[p.Name] do total[b.name] = (total[b.name] or 0) + b.count end
		want(p:GetAttribute("Apart") == true, p.Name .. " doesn't say so")
		want(not (World.knots[it.house] and (p.Name == "bed" or p.Name == "cot" or p.Name == "bunks" or p.Name == "sofa")), "somebody's bed")
	end
	local list = {}
	for k, c in kinds do table.insert(list, k .. " " .. c) end
	table.sort(list)
	P.say(n, "pieces:", table.concat(list, ", "))
	list = {}
	for k, c in total do table.insert(list, k .. " " .. c) end
	table.sort(list)
	P.say("all of it together:", table.concat(list, ", "))
	want(n > 200, "there's hardly any of it")

	local sorted = {} -- (the same ones every time)
	for p in Stripping.pieces do
		table.insert(sorted, p)
		if p:GetAttribute("Use") == "search" then p:SetAttribute("Searched", true) end
	end
	table.sort(sorted, function(a, b) return if a.Position.X == b.Position.X then a.Position.Z < b.Position.Z else a.Position.X < b.Position.X end)
	for _, x in e.game:GetService("CollectionService"):GetTagged("Use") do
		if x:GetAttribute("Use") == "search" then x:SetAttribute("Searched", true) end
	end

	-- somewhere to stand, looking at it, with nothing in between
	local function stand(p)
		local r = math.max(p.Size.X, p.Size.Z) / 2
		for _, far in { r + 2.2, r + 3 } do
			for i = 0, 15 do
				local a = i * math.pi / 8
				local at = p.Position + V.new(math.cos(a) * far, 0, math.sin(a) * far)
				local y = p.Position.Y - p.Size.Y / 2 + 0.5
				if Nav.cell(V.new(at.X, y, at.Z)) > 0 and Nav.cell(V.new(at.X, y, at.Z)) == Nav.cell(V.new(p.Position.X, y, p.Position.Z)) then
					local eye = V.new(at.X, y + 4.2, at.Z)
					local hit = Body.cast(eye, (p.Position - eye) * 1.2)
					local low = Body.cast(V.new(at.X, y + 0.6, at.Z) , V.new(0.1, 0, 0))
					if hit and hit.Instance == p and not low then return at end
				end
			end
		end
		return nil
	end
	local function go(p)
		local at = stand(p)
		if not at then return false end
		P.put(at.X, at.Z, p.Position.Y - p.Size.Y / 2) P.run(0.4)
		P.face(p.Position) P.run(0.4)
		return math.abs(me.pos.Y - (p.Position.Y - p.Size.Y / 2)) < 2
	end
	local function first(name, ok)
		for _, p in sorted do
			local it = Stripping.pieces[p]
			if p.Name == name and p.Parent and not it.off and Nav.cell(p.Position) > 0 and (not ok or ok(p, it)) and go(p) and (me.slots[1] == nil or (Interact.choice and Interact.choice.key == "strip")) then return p, it end
		end
		return nil
	end
	local function hold(secs)
		if touch then
			Interact.busy(Interact.choice)
			e:key("E", true)
		else
			e:key("E", true)
		end
		P.run(secs)
		e:key("E", false)
		P.run(0.4)
	end

	-- How many of them there's really a way to get at: PART=reach
	if process.env.PART == "reach" then
		with("crowbar")
		local seen, offered, nowhere, got, which = 0, 0, 0, {}, tonumber(process.env.N or "0")
		local function why(p)
			local eye, look = Body.cf.Position, Body.cf.LookVector
			local on, _, at = Strip.aimed(eye, look)
			local hit = Body.cast(eye, look * 20)
			return string.format("(aimed at %s, %s %.1f off, middle %.1f off, near %s, alive %s, feet %.1f floor %.1f)", if on then on.Name else "nothing", if hit then hit.Instance.Name else "air", if hit then (hit.Position - eye).Magnitude else 0, (p.Position - eye).Magnitude, tostring(P.client("Herd").near), tostring(me.alive), me.pos.Y, p.Position.Y - p.Size.Y / 2)
		end
		for i, p in sorted do
			if i % 9 ~= which then continue end
			if not stand(p) then
				nowhere += 1
				table.insert(got, p.Name .. ": nowhere to stand")
			elseif go(p) then
				seen += 1
				local c = Interact.choice
				if c and c.key == "strip" and c.label == Scrap.words(Scrap.standing[p.Name]) then offered += 1 else table.insert(got, p.Name .. ": " .. (if c then c.key .. " " .. c.label else "nothing " .. why(p))) end
			end
		end
		P.say(offered, "offered, of", seen, "stood in front of;", nowhere, "with nowhere to stand")
		P.say(table.concat(got, "; "))
		return
	end

	-- A chair, with a hammer -----------------------------------------------------------------------------------------------------
	with("hammer")
	local chair, it = first("chair", function(p) return World.ways[p] ~= nil end)
	want(chair, "a chair to get at")
	local c = Interact.choice
	want(c and c.key == "strip" and c.verb == "TAKE APART", "it's offered: " .. (if c then c.key .. " " .. c.label else "nothing"))
	P.say("says", c and c.label, "takes", c and c.hold)
	P.shot("a chair, and a hammer", 60)
	local way = World.ways[chair]
	want(way and way.free, "it's in the way of them")
	local block = it.block
	local was = chair.CFrame
	e:key("E", true)
	P.run(0.9) P.shot("at it", 60)
	P.run(0.5) P.shot("still at it", 60)
	want(chair.Parent ~= nil, "it's gone already")
	e:key("E", false)
	P.run(0.5)
	want((chair.CFrame.Position - was.Position).Magnitude < 0.01, "left off, it's where it was")
	want(chair.Parent ~= nil and me.counts.stick == 0, "and nothing's come of it")
	hold((c and c.hold or 3) + 0.5)
	P.shot("what's left of it", 60)
	want(chair.Parent == nil and (not block or block.Parent == nil), "it's gone")
	want(me.counts.stick == 2 and me.counts.nails == 2, string.format("%d sticks and %d nails", me.counts.stick, me.counts.nails))
	want(not way.free, "nothing to walk round")
	want(me.slots[1].wear < 1 and me.slots[1].wear > 0.97, "and the hammer's hardly the worse for it: " .. me.slots[1].wear)
	want(not (Interact.choice and Interact.choice.key == "strip"), "and it's not still offered")
	for _, q in Loose.all do want(q.from ~= chair, "it can still be knocked over") end

	-- With nothing to do it with -----------------------------------------------------------------------------------------------
	with(nil)
	local other = first("chair2") or first("crate")
	c = Interact.choice
	want(other and not (c and c.key == "strip"), "not with your fingers")
	want(Strip.lack, "but it knows what you're looking at")
	fire("strip", other)
	want(other.Parent ~= nil, "nor by asking nicely")
	with("hammer")
	P.put(20, 344) P.run(0.5)
	fire("strip", other)
	want(other.Parent ~= nil, "nor from across the road")

	-- Drawers want going through first -------------------------------------------------------------------------------------------
	with("crowbar")
	local drawer = first("drawers", function(p) return p:GetAttribute("Use") == "search" end) or first("cabinet", function(p) return p:GetAttribute("Use") == "search" end)
	if drawer then
		drawer:SetAttribute("Searched", nil) P.run(0.3)
		c = Interact.choice
		want(c and c.key == "search", "look in it first: " .. (if c then c.key else "nothing"))
		fire("strip", drawer)
		want(drawer.Parent ~= nil, "it isn't firewood with things in it")
		drawer:SetAttribute("Searched", true) P.run(0.3)
		c = Interact.choice
		want(c and c.key == "strip", "and then it is: " .. (if c then c.key else "nothing"))
		P.shot("empty drawers", 60)
	else
		want(false, "no drawers to get at")
	end

	-- What's on a table comes down with it ----------------------------------------------------------------------------------------
	with("sledge")
	local onto, top = nil, nil
	for p, x in Stripping.pieces do
		if (string.find(p.Name, "table") or string.find(p.Name, "counter") or p.Name == "desk") and p.Parent and not onto and Nav.cell(p.Position) > 0 then
			for _, b in e.game.Workspace.World.Dress:GetChildren() do
				if b:IsA("BasePart") and b ~= p and b.Name ~= "Block" and b.Name ~= "Words" then
					local l = p.CFrame:PointToObjectSpace(b.Position)
					if math.abs(l.X) < p.Size.X / 2 and math.abs(l.Z) < p.Size.Z / 2 and l.Y > p.Size.Y / 2 and l.Y < p.Size.Y / 2 + 1.2 and stand(p) then onto, top = p, b end
				end
			end
		end
	end
	want(onto, "a table with something on it")
	if onto then
		local y, floor = top.Position.Y, onto.Position.Y - onto.Size.Y / 2
		local home = top.CFrame
		P.say("a", onto.Name, "with a", top.Name, "on it")
		go(onto) P.shot("a table", 60)
		if onto:GetAttribute("Use") == "search" then onto:SetAttribute("Searched", true) end
		P.run(0.3)
		e.cx = "server"
		Stripping.take(me, onto)
		P.run(0.4)
		P.shot("and what was on it", 60)
		want(onto.Parent == nil, "the table's gone")
		want(top.Position.Y < y - 0.5 and top.Position.Y > floor - 0.1, string.format("and the %s is on the floor: %.1f, from %.1f, and the floor's %.1f", top.Name, top.Position.Y, y, floor))

		-- written down, and read back; and another one some days on
		local saved = Stripping.describe()
		local many = 0
		for _ in saved do many += 1 end
		want(many == 2, many .. " written down")
		P.put(20, 344) P.run(0.5)
		e.cx = "server"
		for d = 1, 3 do Stripping.refill(Director.day + d) end
		want(onto.Parent == nil, "not for a few days")
		for d = 4, 40 do Stripping.refill(Director.day + d) end
		want(onto.Parent ~= nil and chair.Parent ~= nil and way.free ~= nil, "and then somebody's dragged another one in")
		want((top.CFrame.Position - home.Position).Magnitude < 0.05, "and it's back on top")
		want(next(Stripping.describe()) == nil, "none of them gone")
		Stripping.restore(saved)
		want(onto.Parent == nil and chair.Parent == nil and way.free == nil, "gone again, when you come back to it")
		Stripping.restore({ ["1,2,3"] = 4, x = "y" })
	end

	-- One that's been knocked over ----------------------------------------------------------------------------------------------
	with("axe")
	local q
	for _, x in Loose.all do
		if string.find(x.from.Name, "chair") and x.from:GetAttribute("Apart") and Nav.cell(x.from.Position) > 0 and not q and go(x.from) then q = x end
	end
	want(q, "a chair to knock over")
	if q then
		e.cx = "client"
		P.client("Fx").knock(q.from.Position, Body.cf.LookVector, 1)
		e.cx = "server"
		P.run(0.3)
		want(q.mine, "it's over")
		P.run(8)
		if q.mine then
			local fall = q.mine.Position
			P.face(fall) P.run(0.4)
			c = Interact.choice
			want(c and c.key == "strip", "and it's still a chair: " .. (if c then c.key else "nothing") .. string.format(" %.1f off", (fall - Body.cf.Position).Magnitude))
			P.shot("one that's over", 60)
			if c and c.key == "strip" then
				hold(c.hold + 0.5)
				want(q.from.Parent == nil and (not q.mine or q.mine.Parent == nil), "and now it's sticks")
			end
		end
	end

	-- On your knee -------------------------------------------------------------------------------------------------------------
	P.put(20, 344) P.run(0.5)
	with("gun38")
	want(me.alive, "you're dead")
	me.slots = { People.tool("spade", 0.4), People.tool("gun38", 0.6, 4), People.tool("pole_knife", 0.7, 2) }
	me.counts.rags, me.counts.plank = 3, 1
	me.spare = { { name = "woolhat", wear = 0.5 }, { name = "rucksack", wear = 0.9 } }
	People.sendBag(me) P.run(1)
	fire("apart", "rags", me.bagRevision - 1)
	want(me.counts.rags == 3, "not when it's out of date")
	fire("apart", "rags", me.bagRevision) P.run(1)
	want(me.counts.rags == 2 and me.counts.cloth == 1, "a bandage is a bit of cloth")
	fire("apart", "plank", me.bagRevision) P.run(1)
	want(me.counts.plank == 0 and me.counts.stick == 2, "a plank is two sticks")
	fire("apart", "plank", me.bagRevision) P.run(1)
	want(me.counts.plank == 0 and me.counts.stick == 2, "and no plank is none")
	fire("apart", 1, me.bagRevision) P.run(1)
	want(me.slots[1] == nil and me.counts.metal == 1 and me.counts.wood == 1, "a spade")
	fire("apart", 2, me.bagRevision) P.run(1)
	want(me.slots[2] ~= nil, "a revolver wants a bench")
	fire("apart", "spare2", me.bagRevision) P.run(1)
	want(#me.spare == 1 and me.counts.cloth == 4, "a rucksack: " .. me.counts.cloth)
	fire("apart", 3, me.bagRevision) P.run(1)
	want(me.slots[3] and me.slots[3].name == "pole" and me.counts.knife == 1, "a spear's a pole and a knife: " .. (if me.slots[3] then me.slots[3].name else "nothing"))
	local Workshop = P.server("Workshop")
	local near = Workshop.near
	Workshop.near = function() return true end
	fire("apart", 2, me.bagRevision) P.run(1)
	Workshop.near = near
	want(me.slots[2] == nil and me.counts.mechanism == 1 and me.counts.round38 == 4, "and then it's its works and what was in it: " .. me.counts.round38)
	for _, name in { "nothing", "chair", 9, -1, "spare7", {}, 1.5 } do fire("apart", name, me.bagRevision) end
	fire("strip", "chair") fire("strip", nil) fire("strip", e.game.Workspace)

	P.say(good, "right")
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " wrong")
end
