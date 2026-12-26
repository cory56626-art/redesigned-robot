return function(P)
	local e,V=P.e,P.V
	local People,Brain,Build=P.server("People"),P.server("Brain"),P.server("Build")
	local me=People.all[e.player]
	P.server("Director").calm=true
	for _,w in Brain.all do Brain.remove(w) end
	local limit=Brain.most
	Brain.most=1
	local sleeper=Brain.spawn("resident","resident_farmer",me.pos+V.new(0,0,-40),V.zAxis,"still")
	local goat=Brain.spawn("goat","goat_ash",me.pos+V.xAxis*4,V.zAxis,"wander")
	local dog=Brain.spawn("dog","dog_cur",me.pos+V.xAxis*7,V.zAxis,"wander")
	Brain.hear(sleeper,"hit",me.pos,95,e.player)
	assert(sleeper.state~="still","animals did not block waking")
	Brain.most=limit
	for _,w in {goat,dog,sleeper} do Brain.remove(w) end
	local r=require("@lune/roblox")
	local Body=P.client("Body")
	local at=Body.feet+V.new(0,4,-3.8)
	local target=Build.part(Build.folders.Trunks,V.new(2,8,2),r.CFrame.new(at),r.Enum.Material.Wood,r.Color3.new(),{surface="wood"})
	target:SetAttribute("Resource","wood")
	local function blades()
		local n=0
		for _,x in Build.world.Items:GetChildren() do if x:GetAttribute("Item")=="saw" then n+=1 end end
		return n
	end
	for _,handle in {"haft","pipe"} do
		local before=blades()
		me.hand,me.slots=1,{People.tool(handle.."_saw",.001,4)}
		People.sendBag(me)
		P.face(at)
		P.run(1)
		P.click(1,.95)
		P.run(1.6)
		P.say(handle,me.slots[1] and me.slots[1].name,blades()-before)
		assert(me.slots[1] and me.slots[1].name==handle and blades()==before+1)
	end
	P.say("salvage ALL RIGHT")
end
