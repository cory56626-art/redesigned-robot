-- Count usable starting supplies, then perform and interrupt both two-hand jobs.
return function(P)
	local e,V=P.e,P.V
	local Brain,People=P.server("Brain"),P.server("People")
	local Body,Hands,Interact=P.client("Body"),P.client("Hands"),P.client("Interact")
	local me=People.all[e.player]
	P.server("Director").calm=true
	for _,w in Brain.all do Brain.remove(w) end
	local world=P.server("Build").world
	local closest={}
	for _,p in world:GetDescendants() do
		local k=p:GetAttribute("Resource") or (p:GetAttribute("Use")=="gather" and p:GetAttribute("Item"))
		if k then
			if p:GetAttribute("Resource") then k="node_"..k end
			closest[k]=math.min(closest[k] or 1e4,(p.Position-me.pos).Magnitude)
		end
	end
	P.say("nearest",closest)
	local function source(kind,name)
		local p=P.server("Build").prop(name,require("@lune/roblox").CFrame.new(Body.feet+V.new(0,.12,-3.3)),1,world.Items)
		p:SetAttribute("Use",kind)
		p:SetAttribute("Item","fibre")
		p:SetAttribute("Count",2)
		p:SetAttribute("Cuts",2)
		p.CanQuery=kind=="butcher"
		e.game:GetService("CollectionService"):AddTag(p,"Use")
		P.face(p.Position)
		P.run(.45)
		return p
	end
	local function perform(kind,part)
		local function start()
			P.face(part.Position)
			P.run(.3)
			assert(Interact.choice and Interact.choice.key==kind,"aim at "..kind)
			e:key("E",true)
			P.run(.38)
			assert(Hands.reaching("field") and Hands.benched,"hands committed")
		end
		start()
		e:key("E",false)
		P.run(.35)
		assert(not Hands.benched and not Hands.reaching("field") and part.Parent and not part:GetAttribute("Searched"),"interrupted")
		start()
		local left,right=Hands.wrist("L"),Hands.wrist("R")
		local secs=Interact.active.hold
		P.run(.32)
		local dl=(left.Position-Hands.wrist("L").Position).Magnitude
		local dr=(right.Position-Hands.wrist("R").Position).Magnitude
		P.say(kind,secs,dl,dr)
		assert(dl>.01 and dr>.01,"both hands move during work")
		P.run(secs)
		e:key("E",false)
		P.run(.3)
		assert(not Hands.benched and not Hands.reaching("field"),"released")
	end
	perform("gather",source("gather","fern"))
	assert(me.counts.fibre==2,"stripped a fern")
	me.counts.knife=1
	People.sendBag(me)
	perform("butcher",source("butcher","meat_raw"))
	assert(me.counts.meat==2,"took the cuts")
	P.say("harvest ALL RIGHT")
end
