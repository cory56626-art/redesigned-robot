-- Forest foraging, plant cordage, Craft.TIES index 4 (cord), hand/bench bow crafting, silent arrow shots, and recovery
local roblox = require("@lune/roblox")
return function(P)
	local e, V = P.e, P.V
	local Forage, Archery, Bench, Brain, People, Director, Noise = P.server("Forage"), P.server("Archery"), P.server("Bench"), P.server("Brain"), P.server("People"), P.server("Director"), P.server("Noise")
	local shared = e.game:GetService("ReplicatedStorage").Shared
	local Craft, Items = e:require(shared.Craft, "server"), e:require(shared.Items, "server")
	local me = People.all[e.player]
	Director.calm = true
	me.bornAt = 1e9
	for _, w in Brain.all do Brain.remove(w) end

	local right, wrong = 0, 0
	local function want(ok, what, more)
		if ok then right += 1 else wrong += 1 end
		P.say(if ok then "right:" else "WRONG:", what, more or "")
	end

	-- 1. Cord tie appended as index 4 (existing indices 1..3 preserved!)
	want(Craft.TIES[1].name == "rags" and Craft.TIES[2].name == "tape" and Craft.TIES[3].name == "wire", "existing tie indices 1-3 preserved")
	want(Craft.TIES[4] ~= nil and Craft.TIES[4].name == "cord", "cord appended as tie index 4")
	want(Craft.best({ cord = 1 }) == 4, "Craft.best selects cord when only cord held")
	want(Craft.best({ cord = 1, wire = 1 }) == 3, "Craft.best prefers stronger wire over cord")
	want(Craft.best({ rags = 1, cord = 1 }) == 4, "Craft.best prefers cord over rags")

	-- 2. Forage stick & plant fibre nodes
	e.cx = "server"
	local stickNode = e.wrap(roblox.Instance.new("Part"))
	stickNode.Name = "stick"
	stickNode.Anchored = true
	stickNode.CanQuery = true
	stickNode.Size = V.new(2.3, 0.2, 0.5)
	stickNode.CFrame = roblox.CFrame.new(me.pos.X + 2, me.pos.Y + 0.1, me.pos.Z)
	stickNode:SetAttribute("Use", "gather")
	stickNode:SetAttribute("Item", "stick")
	stickNode:SetAttribute("Count", 3)
	stickNode.Parent = e.workspace

	local fibreNode = e.wrap(roblox.Instance.new("Part"))
	fibreNode.Name = "fibre"
	fibreNode.Anchored = true
	fibreNode.CanQuery = true
	fibreNode.Size = V.new(1.2, 0.2, 0.5)
	fibreNode.CFrame = roblox.CFrame.new(me.pos.X + 2, me.pos.Y + 0.1, me.pos.Z + 1)
	fibreNode:SetAttribute("Use", "gather")
	fibreNode:SetAttribute("Item", "fibre")
	fibreNode:SetAttribute("Count", 7)
	fibreNode.Parent = e.workspace

	me.counts.stick, me.counts.fibre, me.counts.cord, me.counts.arrows = 0, 0, 0, 0
	for i = 1, 4 do me.slots[i] = nil end
	want(Forage.gather(me, stickNode) and me.counts.stick == 3, "gathered 3 sticks", tostring(me.counts.stick))
	want(not Forage.gather(me, stickNode), "searched stick node cannot be double-gathered")
	want(Forage.gather(me, fibreNode) and me.counts.fibre == 7, "gathered 7 plant fibre", tostring(me.counts.fibre))

	want(Craft.plan("bow",me.counts).cost[2].count == 6, "fresh fibre can supply both cords")
	-- 3. Hand-craft cord (x2) -> hand-craft bow -> hand-craft arrows
	want(Forage.hand(me, "cord") and me.counts.cord == 1 and me.counts.fibre == 4, "twisted first cord by hand")
	P.run(1.3)
	want(Forage.hand(me, "cord") and me.counts.cord == 2 and me.counts.fibre == 1, "twisted second cord by hand")
	P.run(1.3)
	want(Forage.hand(me, "bow"), "hand-crafted rough field bow")
	local bowTool = me.slots[me.hand]
	want(bowTool ~= nil and bowTool.name == "bow" and math.abs(bowTool.wear - 0.72) < 0.01, "field bow equipped at 0.72 wear", bowTool and tostring(bowTool.wear))
	P.run(1.3)
	want(Forage.hand(me, "arrows") and me.counts.arrows == 3, "fletched 3 arrows from stick + fibre", tostring(me.counts.arrows))

	-- 4. Workbench restringing with cord restores bow to 1.0 wear
	P.run(1.2)
	me.counts.cord = 1
	Bench.work(me, me.hand, "restring", 4)
	want(me.slots[me.hand].wear == 1, "bench restring restored bow to 1.0 wear", tostring(me.slots[me.hand].wear))

	-- 5. Silent arrow shot damages target via Brain.struck and consumes 1 arrow
	local target = Brain.spawn("fresh", "a", me.pos + V.new(0, 0, -18), V.new(0, 0, 1))
	local maxNoise = 0
	local oldEmit = Noise.emit
	Noise.emit = function(pos, level, loss, who, kind)
		if level > maxNoise then maxNoise = level end
		return oldEmit(pos, level, loss, who, kind)
	end
	local hpBefore = target.hp
	local hit, _fate = Archery.shoot(me, me.eye, (target.pos + V.new(0, 3.4, 0) - me.eye).Unit, 0.9, target.id, "chest", target.pos + V.new(0, 3.2, 0))
	Noise.emit = oldEmit
	want(hit, "arrow hit infected target")
	want(target.hp < hpBefore, "arrow dealt damage to target", tostring(hpBefore) .. " -> " .. tostring(target.hp))
	want(me.counts.arrows == 2, "arrow count decremented to 2", tostring(me.counts.arrows))
	want(me.slots[me.hand].wear < 1, "bow wear decreased after shot", tostring(me.slots[me.hand].wear))
	want(maxNoise <= 50, "arrow release and hit stay quiet (<= 50 vs gunshots 250+)", tostring(maxNoise))

	local mixed = Craft.plan("bow",{cord=1})
	want(mixed.cost[2].count==3 and mixed.cost[3].count==1,"use existing cord before twisting fibre")
	Brain.remove(target)
	me.counts.arrows = 16
	local herd = P.client("Herd")
	for index, case in {{"fresh","fresh_denim",2},{"resident","resident_farmer",3},{"crusted","crusted_miller",4},{"goat","goat_ash",2}} do
		local w = Brain.spawn(case[1],case[2],me.pos + V.new(index*4-10,0,-13),V.zAxis,"still")
		for _ = 1, case[3] do
			P.run(.6)
			local at = w.pos + V.new(0, if w.kind == "goat" then 2 else 3.2, 0)
			assert(not w.dead and Archery.shoot(me,me.eye,(at-me.eye).Unit,1,w.id,"chest",at), w.kind)
		end
		P.run(1)
		local body = herd.all[w.id]
		want(w.dead and body and body.dead and body.down, case[1].." falls on the client after "..case[3].." arrows", tostring(w.hp))
	end
	stickNode:Destroy()
	fibreNode:Destroy()
	P.say("bow:", right, "right,", wrong, "wrong")
	if wrong > 0 then error("bow failed: " .. wrong .. " wrong") end
end
