-- Goat butchering, gas-stove cooking, propane depletion, and cooked/raw meat eating in People.mend
local roblox = require("@lune/roblox")
return function(P)
	local e, V = P.e, P.V
	local Goats, Kitchen, People, Brain, Director, Noise = P.server("Goats"), P.server("Kitchen"), P.server("People"), P.server("Brain"), P.server("Director"), P.server("Noise")
	local Items = e:require(e.game:GetService("ReplicatedStorage").Shared.Items, "server")
	local me = People.all[e.player]
	Director.calm = true
	me.bornAt = 1e9
	for _, w in Brain.all do Brain.remove(w) end

	local right, wrong = 0, 0
	local function want(ok, what, more)
		if ok then right += 1 else wrong += 1 end
		P.say(if ok then "right:" else "WRONG:", what, more or "")
	end

	-- 1. Items exist with expected stacks
	want(Items.all.meat ~= nil and Items.all.meat.stack == 6, "meat item defined")
	want(Items.all.cooked ~= nil and Items.all.cooked.stack == 6, "cooked item defined")

	-- 2. Butcher a clean goat carcass
	e.cx = "server"
	local clean = e.wrap(roblox.Instance.new("Part"))
	clean.Name = "Carcass"
	clean.Anchored = true
	clean.CanQuery = true
	clean.Size = V.new(2.6, 1.5, 2.6)
	clean.CFrame = roblox.CFrame.new(me.pos.X + 2, me.pos.Y + 0.8, me.pos.Z)
	clean:SetAttribute("Use", "butcher")
	clean:SetAttribute("Cuts", 2)
	clean:SetAttribute("Tainted", false)
	clean.Parent = e.workspace
	me.counts.meat = 0
	local okClean = Goats.butcher(me, clean)
	want(okClean, "clean goat carcass butchered")
	want(me.counts.meat == 2, "got 2 raw meat from clean carcass", tostring(me.counts.meat))

	-- 3. Tainted (bitten) goat carcass yields no meat
	local tainted = e.wrap(roblox.Instance.new("Part"))
	tainted.Name = "Carcass"
	tainted.Anchored = true
	tainted.CanQuery = true
	tainted.Size = V.new(2.6, 1.5, 2.6)
	tainted.CFrame = roblox.CFrame.new(me.pos.X + 2, me.pos.Y + 0.8, me.pos.Z)
	tainted:SetAttribute("Use", "butcher")
	tainted:SetAttribute("Cuts", 3)
	tainted:SetAttribute("Tainted", true)
	tainted.Parent = e.workspace
	local okTainted = Goats.butcher(me, tainted)
	want(not okTainted and me.counts.meat == 2, "tainted goat yields no meat", tostring(me.counts.meat))

	-- 4. Cooking on a stove with no gas fails cleanly
	local dryStove = e.wrap(roblox.Instance.new("Part"))
	dryStove.Name = "stove"
	dryStove.Anchored = true
	dryStove.CanQuery = true
	dryStove.Size = V.new(3, 3, 3)
	dryStove.CFrame = roblox.CFrame.new(me.pos.X + 3, me.pos.Y + 1.5, me.pos.Z)
	dryStove:SetAttribute("Use", "stove")
	dryStove:SetAttribute("Gas", 0)
	dryStove.Parent = e.workspace
	me.counts.cooked = 0
	want(not Kitchen.cook(me, dryStove), "cooking with no gas refused")
	want(me.counts.meat == 2 and me.counts.cooked == 0, "no gas stove consumes nothing")

	-- 5. Cooking on a gassy stove consumes 1 gas + 1 meat, emits noise, yields 1 cooked
	local gasStove = e.wrap(roblox.Instance.new("Part"))
	gasStove.Name = "stove"
	gasStove.Anchored = true
	gasStove.CanQuery = true
	gasStove.Size = V.new(3, 3, 3)
	gasStove.CFrame = roblox.CFrame.new(me.pos.X + 3, me.pos.Y + 1.5, me.pos.Z)
	gasStove:SetAttribute("Use", "stove")
	gasStove:SetAttribute("Gas", 2)
	gasStove.Parent = e.workspace
	local heard = 0
	local oldEmit = Noise.emit
	Noise.emit = function(pos, level, loss, who, kind)
		if kind == "item" and level >= 45 then heard += 1 end
		return oldEmit(pos, level, loss, who, kind)
	end
	Kitchen.burner(me, gasStove, true)
	want(not Kitchen.cook(me, gasStove), "lighting a stove is not enough to cook meat")
	Kitchen.step(5)
	local okCook = Kitchen.cook(me, gasStove)
	Noise.emit = oldEmit
	want(okCook, "cooking on gassy stove succeeded")
	want(me.counts.meat == 1, "raw meat decremented to 1", tostring(me.counts.meat))
	want(me.counts.cooked == 1, "cooked meat incremented to 1", tostring(me.counts.cooked))
	want(gasStove:GetAttribute("Gas") == 1, "stove gas decremented to 1", tostring(gasStove:GetAttribute("Gas")))
	want(heard >= 1, "burner and cooking emit audible noise", tostring(heard))

	-- 6. Eating cooked meat heals hp and restores food via People.mend
	me.hp, me.food, me.water, me.bleed, me.cold = 50, 0.35, 0.9, 0, 0.3
	me.counts.food, me.counts.medbox = 0, 0
	local ate = People.mend(me)
	want(ate == "cooked", "People.mend chose cooked meat", ate)
	want(me.hp == 78, "cooked meat healed +28 hp", tostring(me.hp))
	want(math.abs(me.food - 0.90) < 0.01, "cooked meat restored +0.55 food", tostring(me.food))
	want(math.abs(me.cold - 0.18) < 0.01, "cooked meat warmed player", tostring(me.cold))

	-- 7. Raw meat only eaten when starving (< 0.30) and no cooked/tinned food
	me.hp, me.food, me.water = 95, 0.60, 0.9
	me.counts.cooked, me.counts.food, me.counts.meat = 0, 0, 1
	want(People.mend(me) == "", "raw meat not eaten when not starving")
	me.food = 0.20
	local ateRaw = People.mend(me)
	want(ateRaw == "meat", "raw meat eaten when starving", ateRaw)
	want(me.counts.meat == 0 and me.food > 0.35, "raw meat consumed for small food gain", tostring(me.food))

	dryStove:Destroy()
	gasStove:Destroy()
	P.say("cook:", right, "right,", wrong, "wrong")
	if wrong > 0 then error("cook failed: " .. wrong .. " wrong") end
end
