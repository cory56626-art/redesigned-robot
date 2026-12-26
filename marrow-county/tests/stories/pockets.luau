return function(P)
	local e,V=P.e,P.V
	local People,Brain=P.server("People"),P.server("Brain")
	local me=People.all[e.player]
	local Hud,Settings=P.client("Hud"),P.client("Settings")
	P.server("Director").calm=true
	for _,w in Brain.all do Brain.remove(w) end
	me.hp,me.water,me.food=53,.2,.25
	me.counts.medbox,me.counts.water,me.counts.food=1,1,1
	me.slots,me.hand={People.tool("hammer",1),People.tool("hatchet",1)},1
	People.sendBody(me,true)
	People.sendBag(me)
	P.run(.8)
	local I=P.client("Interact")
	for _,verb in {"DRINK","EAT"} do
		P.say("choice",I.choice and I.choice.verb)
		assert(I.choice.verb==verb)
		P.tap("E",1.45)
		P.run(.35)
		P.say("supplies",me.counts.medbox,me.hp,me.counts.water,me.counts.food)
		assert(me.counts.medbox==1)
	end
	assert(me.counts.food==0 and me.counts.water==0)
	assert(People.mend(me,"water")=="" and me.counts.medbox==1)
	local b=e.wrap(e.player.PlayerGui.Hud):FindFirstChild("ToolChip2",true)
	local function press(seconds,cancel)
		local p=b.AbsolutePosition+b.AbsoluteSize*.5
		local finger=P.finger(7)
		finger.Position=V.new(p.X,p.Y,0)
		local was=e.cx
		e.cx="client"
		e.signal(e.unwrap(b),"InputBegan"):Fire(finger)
		P.run(seconds)
		if cancel then finger.Position=V.zero end
		e:fire("UserInputService","InputEnded",finger,true)
		e.cx=was
		P.run(.45)
	end
	press(.9,true)
	assert(me.slots[2] and me.hand==1,"slide outside cancels")
	press(.9,false)
	assert(not me.slots[2] and me.slots[1] and me.hand==1,"drop spare")
	Settings.coverScreen=true
	P.run(.3)
	P.client("Notebook").toggle()
	P.run(.3)
	local panel=e.wrap(e.player.PlayerGui.Hud.Page.Craft)
	P.say("craft",panel.AbsoluteSize)
	assert(panel.AbsoluteSize.X>e.view.X*.75)
	local net=e:require(e.game:GetService("ReplicatedStorage").Shared.Net,"server")
	net.Tell:FireClient(e.player,"hurt",3,me.pos+V.zAxis,"claw")
	P.run(.25)
	assert(not Hud.menu)
	P.say("pockets ALL RIGHT")
end
