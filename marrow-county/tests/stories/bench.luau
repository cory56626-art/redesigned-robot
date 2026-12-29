-- making things, mending them, and what happens when they come apart. PART=make, bow, off, looks, panel. TOUCH=1: with thumbs
return function(P)
	local e, V = P.e, P.V
	local process = require("@lune/process")
	local THUMB = process.env.TOUCH ~= nil
	local PART = process.env.PART or "make"
	local Body, Hands, Interact, Bench, Hud, Herd = P.client("Body"), P.client("Hands"), P.client("Interact"), P.client("Bench"), P.client("Hud"), P.client("Herd")
	local People, Brain, Director, Home = P.server("People"), P.server("Brain"), P.server("Director"), P.server("Home")
	local Craft = e:require(e.game:GetService("ReplicatedStorage").Shared.Craft, "server")
	local Items = e:require(e.game:GetService("ReplicatedStorage").Shared.Items, "server")
	local me = People.all[e.player]
	Director.calm = true
	me.bornAt = 1e9
	local right, wrong = 0, 0
	local function want(ok, what, more)
		if ok then right += 1 else wrong += 1 end
		P.say(if ok then "right:" else "WRONG:", what, if more == nil then "" else tostring(more))
	end
	for _, name in { "hint", "note" } do
		local was = Hud[name]
		Hud[name] = function(line, ...) P.say("   " .. name .. ":", line) return was(line, ...) end
	end
	local function clean() for _, w in Brain.all do Brain.remove(w) end P.run(0.2) end
	local function bag(slots, counts)
		me.slots, me.hand = slots, 1
		for k in me.counts do me.counts[k] = 0 end
		for k, n in counts or {} do me.counts[k] = n end
		People.sendBag(me)
		P.run(0.7)
	end
	local kits = {}
	for _, x in e.game:GetService("CollectionService"):GetTagged("Use") do
		if x:GetAttribute("Use") == "bench" then table.insert(kits, x) end
	end
	local shed
	for _, x in kits do if (x.Position - V.new(49, 16, -17)).Magnitude < 12 then shed = x end end
	-- every button in the panel, by what it says
	local function buttons()
		local out = {}
		local g = e.player.PlayerGui:FindFirstChild("Bench", true)
		if not g then return out end
		for _, b in g:GetDescendants() do
			if b.ClassName == "TextButton" and b.Visible then
				local s = b.Text
				for _, t in b:GetChildren() do if t.ClassName == "TextLabel" and t.Text ~= "" then s ..= (if s == "" then "" else " | ") .. t.Text end end
				out[s] = b
			end
		end
		return out
	end
	local function push(part)
		for s, b in buttons() do
			if string.find("[" .. s, part, 1, true) then
				local was = e.cx
				e.cx = "client"
				e.signal(e.unwrap(b), "Activated"):Fire()
				e.cx = was
				P.run(0.1)
				return true
			end
		end
		local l = {} for s in buttons() do table.insert(l, s) end
		P.say("WRONG: no button for " .. part .. " among: " .. table.concat(l, " / "))
		wrong += 1
		return false
	end
	local function go()
		local to = shed.Position - shed.CFrame.LookVector * -2.6
		P.put(to.X, to.Z) P.face(shed.Position + V.new(0, -0.3, 0)) P.run(0.6)
	end
	clean()
	P.say(#kits, "benches")
	want(#kits == 9, "nine of them", #kits)
	want(shed ~= nil, "one in the shed")
	if PART == "make" or PART == "panel" then
		bag({ { name = "pipe", wear = 0.5 }, nil, { name = "hammer", wear = 0.4 } }, { weight = 1, saw = 1, wire = 1, tape = 2, rags = 2, nails = 20, plank = 2 })
		go()
		want(Interact.choice and Interact.choice.verb == "WORK", "the bench says so", Interact.choice and Interact.choice.verb)
		P.shot("at the bench", 130)
		if THUMB then
			local f = e.player.PlayerGui.Touch.context
			local R = P.finger(2)
			P.down(R, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2) P.run(0.08) P.up(R) P.run(0.3)
		else
			P.tap("E") P.run(0.3)
		end
		want(Hud.menu, "it opens")
		for s in buttons() do P.say("   [" .. s .. "]") end
		P.shot("what you could do", 130)
		if PART == "panel" then
			for _, x in { { name = "haft", wear = 1 }, { name = "gun38", wear = 0.4, load = 0, seed = 1, rev = 0 }, { name = "pole_knife", wear = 0.2, load = 1 } } do
				bag({ x }, { knife = 2, tape = 1, nails = 3, rags = 1 })
				P.say(x.name) for s in buttons() do P.say("   [" .. s .. "]") end
				P.shot(x.name, 130)
			end
		else
			push("SASH HAMMER")
			want(not Hud.menu, "and gets out of the way")
			want(Interact.active ~= nil, "you're at it")
			P.run(0.8) P.shot("started", 130) P.run(1.2) P.shot("half way", 130) P.run(1.1) P.shot("nearly", 130) P.run(1.6)
			want(me.slots[1] and me.slots[1].name == "pipe_weight" and me.slots[1].wear == 1 and me.slots[1].load == 3, "a sash hammer, wired on", me.slots[1] and me.slots[1].name)
			want(me.counts.weight == 0 and me.counts.wire == 0, "and what it took is gone")
			want(Hands.name == "pipe_weight", "in your hand", Hands.name)
			P.run(0.6) P.shot("made", 130)
			-- walking off stops it, and costs nothing
			P.tap("E") P.run(0.3) push("[HAMMER") push("MEND THE")
			P.run(0.6) e:key("S", true) P.run(0.8) e:key("S", false) P.run(0.3)
			want(Interact.active == nil and me.counts.nails == 20 and me.slots[3].wear == 0.4, "walk off and it's as it was", me.slots[3].wear)
			go()
		end
	elseif PART == "pipe" then
		-- out of nothing much, twice; and wired up again when it's on its way out
		bag({ nil, nil, { name = "hammer", wear = 0.4 } }, { metal = 2, plank = 2, wire = 3, round38 = 6 })
		me.hand = 3 People.sendBag(me) P.run(0.4)
		go()
		local at
		for k = 1, 2 do
			P.tap("E") P.run(0.3)
			for s in buttons() do P.say("   [" .. s .. "]") end
			push("[EMPTY")
			P.run(0.2) P.shot("nothing in it", 130)
			want(push("A PIPE PISTOL"), "it can be made")
			P.run(3) P.shot("making it", 130) P.run(4)
			local n = 0 for i, s in me.slots do if s.name == "pipe38" and s.wear == 1 then n += 1 at = i end end
			want(n == k, "a pipe pistol", n)
		end
		want(me.counts.metal == 0 and me.counts.plank == 0 and me.counts.wire == 1, "and what it took is gone")
		me.hand = at me.slots[at].wear = 0.2 People.sendBag(me) P.run(0.8)
		P.tap("E") P.run(0.3) P.shot("worn", 130)
		want(push("WIRE IT UP AGAIN"), "it can be wired up") P.run(5)
		want(me.slots[at].wear == 1 and me.counts.wire == 0, "good as it ever was", me.slots[at].wear)
		local other for i, s in me.slots do if s.name == "pipe38" and i ~= at then other = i end end
		People.match(me, at, other) People.sendBag(me) P.run(0.6)
		P.tap("E") P.run(0.3) P.shot("a pair of them on the bench", 130)
		want(me.slots[at].mate ~= nil and P.has("PIPE PISTOL ×2"), "and there's your pair")
	elseif PART == "cross" then
		-- a crossbow, out of what's lying about; and what the list looks like with everything on it
		bag({ nil, nil, { name = "hammer", wear = 0.4 } }, { metal = 4, plank = 3, wire = 4, arrows = 5 })
		me.hand = 3 People.sendBag(me) P.run(0.4)
		go()
		P.tap("E") P.run(0.3)
		push("[EMPTY") P.run(0.2)
		for s in buttons() do P.say("   [" .. s .. "]") end
		P.shot("nothing in it", 130)
		want(push("A CROSSBOW"), "it can be made")
		P.run(3) P.shot("making it", 130) P.run(8)
		local at for i, s in me.slots do if s.name == "crossbow" and s.wear == 1 then at = i end end
		want(at and me.counts.metal == 1 and me.counts.plank == 1 and me.counts.wire == 2, "a crossbow, and what it took is gone", me.counts.metal, me.counts.plank, me.counts.wire)
		if at then
			me.hand = at me.slots[at].wear = 0.2 People.sendBag(me) P.run(0.8)
			P.tap("E") P.run(0.3) P.shot("worn", 130)
			want(push("WIRE IT UP AGAIN"), "it can be wired up") P.run(5)
			want(me.slots[at].wear == 1 and me.counts.wire == 1, "good as it ever was", me.slots[at].wear)
			P.run(3) P.shot("in your hands", 130)
		end
	elseif PART == "bow" then
		bag({People.tool("bow",.72)}, {cord=1,plank=1,arrows=4})
		go()
		P.tap("E") P.run(.3)
		want(Hud.menu and push("BACK THE BOW"), "upgrade available for the field bow")
		P.run(6)
		want(me.slots[1].name=="backedbow" and Hands.name=="backedbow" and me.slots[1].wear==1,"backed and equipped")
		want(me.counts.plank==0 and me.counts.cord==0 and me.counts.arrows==4,"spent only the plank and binding")
		local jobs=Craft.jobs(me.slots[1],me.counts,4)
		local available={}
		for _,j in jobs do available[j.id]=true end
		want(available.restring and available.sling and available.quiver and not available.back,"upgrade cannot be applied twice")
	elseif PART == "off" then
		go()
		Body.yaw += math.pi P.put(47, -9) P.run(0.3)
		for _, x in { { "pipe_weight", 0.004, 3 }, { "haft_saw", 0.004, 1 }, { "bat_spikes", 0.004, 2 } } do
			clean()
			bag({ { name = x[1], wear = x[2], load = x[3] } }, {})
			local w = Brain.spawn("resident", "resident_logger", V.new(47, 13.6, -3), V.new(0, 0, -1), "stagger")
			w.burst, w.mood, w.prey, w.hp = 99, "hunt", e.player, 900
			P.put(47, -7.6) P.face(w.pos + V.new(0, 4.4, 0)) P.run(0.6)
			P.shot(x[1] .. " about to go", 130)
			local before = {}
			for _, i in e.workspace.World.Items:GetChildren() do before[i] = true end
			local had = me.slots[1].name
			for _ = 1, 4 do
				e:button(1, true) P.run(0.4) e:button(1, false)
				for _ = 1, 24 do
					P.run(1 / 30)
					if me.slots[1].name ~= had then break end
				end
				if me.slots[1].name ~= had then break end
			end
			P.run(0.15) P.shot("off it goes", 130)
			local made = Items.all[x[1]].made
			want(me.slots[1].name == made.handle, x[1] .. " comes apart, and you're left with the handle", me.slots[1].name)
			want(Hands.name == made.handle, "that's what's in your hand", Hands.name)
			P.run(1.2)
			local found
			for _, i in e.workspace.World.Items:GetChildren() do if not before[i] then found = i end end
			want(found and found:GetAttribute("Item") == (if made.head == "spikes" then "nails" else made.head), "and the rest of it's on the floor", found and tostring(found:GetAttribute("Item")) .. " " .. tostring(found.CFrame.Position))
			if found then P.face(found.CFrame.Position) P.run(0.3) P.shot("there it is", 130) end
		end
	elseif PART == "tape" then
		clean()
		P.put(20, 40) P.run(0.5)
		bag({ { name = "haft_weight", wear = 0.12, load = 1 }, { name = "bat", wear = 0.2 } }, { tape = 2 })
		P.face(V.new(20, 16, 60)) P.run(0.6)
		want(Interact.choice and Interact.choice.verb == "TAPE IT", "it says you could tape it", Interact.choice and Interact.choice.verb)
		P.shot("loose", 130)
		e:key("E", true) P.run(1) P.shot("taping it", 130) P.run(1.6) e:key("E", false) P.run(0.6)
		want(math.abs(me.slots[1].wear - 0.57) < 0.01 and me.slots[1].load == 2 and me.counts.tape == 1, "taped", me.slots[1].wear)
		P.shot("taped", 130)
		want(not (Interact.choice and Interact.choice.verb == "TAPE IT"), "and it stops asking")
		P.tap("Two") P.run(0.8)
		want(Interact.choice and Interact.choice.verb == "TAPE IT", "so does a cracked bat")
		-- on the ground, and up again
		P.tap("One") P.run(0.6) P.tap("G") P.run(0.6)
		local on
		for _, i in e.workspace.World.Items:GetChildren() do if i:GetAttribute("Item") == "haft_weight" then on = i end end
		want(on and #on:GetChildren() == 2 and on:GetAttribute("Load") == 2, "dropped, it's all still there", on and #on:GetChildren())
		if on then
			P.face(on.CFrame.Position) P.run(0.4) P.shot("on the ground", 130)
			P.tap("E") P.run(0.7)
			want(me.slots[1] and me.slots[1].name == "haft_weight" and me.slots[1].load == 2 and math.abs(me.slots[1].wear - 0.57) < 0.01, "and picked up again as it was")
		end
	elseif PART == "chest" then
		clean()
		local all = { nails = 30, plank = 4, rags = 4, tape = 2, medbox = 1, food = 2, water = 1, vinegar = 1, flare = 1, round38 = 12, shell12 = 5, round762 = 4, wire = 2, weight = 2, saw = 1, knife = 2 }
		bag({ { name = "haft_weight", wear = 0.6, load = 3 }, { name = "leg", wear = 0.6 } }, all)
		P.client("Chest").show({ tools = { { 1, "pole_knife", 0.3, 1 } }, counts = { wire = 1 }, tool = 6 } :: any)
		P.run(0.3) P.shot("everything in the chest", 130)
	elseif PART == "mate" then
		local Net = e:require(e.game:GetService("ReplicatedStorage").Shared.Net, "server")
		clean()
		P.put(18, 330) P.run(0.3)
		local mate = e:join2("Friend")
		e:say2(Net.Report, "ready")
		P.run(0.8)
		local friend = People.all[mate]
		friend.bornAt = 1e9
		for k, n in { "pipe_weight", "haft_saw", "pole_knife", "bat_spikes" } do
			P.put(18, 330) Body.yaw, Body.pitch = 0, -0.02
			bag({ { name = n, wear = if k == 2 then 0.1 else 0.9, load = k % 3 + 1 } }, {})
			friend.slots, friend.hand = { { name = n, wear = if k == 2 then 0.1 else 0.9, load = k % 3 + 1 } }, 1
			People.sendBag(friend)
			P.run(0.4)
			local clip = {}
			local root = e.player.Character.HumanoidRootPart.CFrame
			e.toMate = function(to, _, what) if to == "Crew" and typeof(what) == "buffer" then table.insert(clip, what) end end
			P.run(0.5)
			e.toMate = nil
			local at = root + V.new(0, 0, -7)
			local to = at.Position + V.new(3.2, 0.2, -4)
			P.put(to.X, to.Z) P.face(at.Position + V.new(0, 1, 0))
			for _, c in clip do friend.root.CFrame = at e:say2(Net.Crew, c) P.run(1 / 12) end
			P.shot("friend with " .. n, 60)
		end
	elseif PART == "tour" then
		-- each of them, where it stands, from where you'd stand at it
		for k, x in kits do
			local to = x.Position + x.CFrame.LookVector * 3.6
			clean()
			-- (stood on the floor it's on: a table's 3.2 high and a desk 2.6)
			P.put(to.X, to.Z, x.Position.Y + 0.3) P.face(x.Position + V.new(0, -0.6, 0)) P.run(0.7)
			local c = Interact.choice
			local r = e.player.Character.HumanoidRootPart.CFrame.Position
			P.say(k, tostring(x.Position), string.format("you're %.1f from where you were put", (V.new(r.X, 0, r.Z) - V.new(to.X, 0, to.Z)).Magnitude))
			want(c and c.verb == "WORK", "bench " .. k .. " can be worked at", c and c.verb .. " " .. c.label)
			P.shot("bench " .. k, 130)
			P.face(x.Position + V.new(0, -2.2, 0) + x.CFrame.RightVector * 3) P.run(0.3) P.shot("beside it", 130)
		end
	elseif PART == "looks" then
		clean()
		P.put(20, 40) P.face(V.new(20, 17, 60)) P.run(0.4)
		local list = {}
		for n, i in Items.all do if i.made then table.insert(list, n) end end
		table.sort(list)
		for k, n in list do
			bag({ { name = n, wear = if k % 3 == 0 then 0.1 else 0.9, load = (k - 1) % 3 + 1 } }, {})
			P.run(0.5) P.shot(n .. (if k % 3 == 0 then ", loose" else ""), 130)
			e:button(1, true) P.run(0.35) P.shot(n .. " back", 130) e:button(1, false) P.run(0.9)
		end
		want(#list == 15, "fifteen of them", #list)
	end
	P.say(string.format("%d right, %d wrong", right, wrong))
	P.say(if wrong == 0 then "ALL RIGHT" else wrong .. " WRONG")
end
