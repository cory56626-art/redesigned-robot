-- Hold the touch button past both old timeouts. Test the solved skeleton,
-- the string and the real input/release path all the way to server damage.
return function(P)
	local e,V=P.e,P.V
	local Body,Hands,Bow,Herd=P.client("Body"),P.client("Hands"),P.client("Bow"),P.client("Herd")
	local Settings,Aim,Hud=P.client("Settings"),P.client("Aim"),P.client("Hud")
	local Brain,People=P.server("Brain"),P.server("People")
	local me=People.all[e.player]
	local touch=require("@lune/process").env.TOUCH
	Settings.coverScreen=require("@lune/process").env.COVER~=nil
	local flight=e:require(e.game:GetService("ReplicatedStorage").Shared.ArrowFlight,"client")
	for _,d in {V.new(0,0,-30),V.new(9,17,-108),V.new(-10,-25,-190)} do
		local vel=flight.launch(flight.aim(d,1),1)
		local at=flight.advance(vel,d.Z/vel.Z)
		assert((at-d).Magnitude<.002,"ballistic drop correction")
	end
	P.server("Director").calm=true
	me.bornAt=1e9
	for _,w in Brain.all do Brain.remove(w) end
	P.put(18,330)
	me.slots,me.hand={People.tool("bow",.72),People.tool("hammer",1)},1
	me.counts.arrows=5
	People.sendBag(me)
	P.run(1.2)
	local finger=P.finger(4)
	local function press(on)
		if not touch then e:button(1,on) return end
		local b=e.wrap(e.player.PlayerGui.Touch.use)
		local pos=b.AbsolutePosition+b.AbsoluteSize*.5
		if on then P.down(finger,pos.X,pos.Y) else P.up(finger) end
	end
	local cross=e.wrap(e.player.PlayerGui.Edges):FindFirstChild("Crosshair",true)
	P.say("equipped",Bow.active,Hands.name,cross and cross.Visible,cross and cross.AbsolutePosition,e.view)
	assert(cross and cross.Visible and (cross.AbsolutePosition-e.view*.5).Magnitude<1)
	local gap=cross:GetChildren()[1].Position.X.Offset
	local highest=-10
	local function pose()
		local cf=Body.cf
		for _,side in {"L","R"} do
			for _,name in {"Hand","Index","Middle","Thumb","Pinky"} do
				local at=Hands.bone(name..side..(if name=="Hand" then "" else "3"))
				local rel=cf:PointToObjectSpace(at.Position)
				if rel.Magnitude>.01 then highest=math.max(highest,rel.Y/math.max(.01,-rel.Z)) end
			end
		end
	end
	press(true)
	P.run(1,pose)
	P.say("pull",Bow.draw,"wrists",Body.cf:PointToObjectSpace(Hands.wrist("L").Position),Body.cf:PointToObjectSpace(Hands.wrist("R").Position),highest)
	assert(Bow.drawing and Bow.draw==1 and cross:GetChildren()[1].Position.X.Offset>gap)
	Body.effort=1.15
	P.run(6.5,pose)
	local shaft=e.workspace:FindFirstChild("Nocked",true)
	P.say("hold",Bow.held,highest,shaft and Body.cf:PointToObjectSpace(shaft.CFrame.Position))
	assert(shaft and Bow.drawing and me.counts.arrows==5 and highest<-.075,"hands below aim and arrow still held")
	local w=Brain.spawn("resident","resident_farmer",me.pos+V.new(0,0,-15),V.zAxis,"still")
	local function track()
		local pt=Herd.part(w.id,"chest")
		if pt then P.face(pt+V.new(.29,0,0)) end
	end
	P.run(.72,track)
	local eye,way=Body.cf.Position,Body.cf.LookVector
	local hp=w.hp
	Settings.aimAssist=false
	assert(Aim.shot(eye,way,1,1)==way)
	Settings.aimAssist=true
	Settings.aimStrength=0
	assert(Aim.shot(eye,way,1,1)==way)
	Settings.aimStrength=.5
	local half=Aim.shot(eye,way,1,1)
	Settings.aimStrength=1
	local full=Aim.shot(eye,way,1,1)
	assert(not Body.cast(eye,way*14),"unobstructed shot")
	P.say("assist",way,half,full,Herd.part(w.id,"chest"))
	assert((half-way).Magnitude>.0001 and (half-way).Magnitude<(full-way).Magnitude)
	press(false)
	P.run(.6)
	P.say("released",w.hp,hp,me.counts.arrows)
	assert(not Bow.drawing and me.counts.arrows==4 and w.hp<hp,"one shot hit")
	assert(not e.workspace:FindFirstChild("Nocked",true))
	if not w.dead then Brain.remove(w) end
	press(true) P.run(.1) press(false) P.run(.4)
	assert(me.counts.arrows==4 and not Bow.drawing,"tap does not waste arrow")
	me.counts.cord,me.counts.plank=1,1
	P.server("Bench").work(me,1,"back",4)
	P.run(1)
	P.say("upgrade",Hands.name,me.slots[1].name)
	assert(Hands.name=="backedbow" and me.counts.cord==0 and me.counts.plank==0)
	press(true) P.run(.76)
	assert(Bow.draw==1 and Bow.drawing,"faster bench draw")
	Hud.settings(true)
	P.run(.15)
	assert(not Bow.drawing and not cross.Visible)
	press(false)
	local panel=e.wrap(e.player.PlayerGui.Hud.Page.Settings)
	local function toggle(label)
		local y
		for _,b in panel.List:GetChildren() do if b:IsA("TextLabel") and b.Text==label then y=b.Position.Y.Offset end end
		for _,b in panel.List:GetChildren() do
			if b:IsA("TextButton") and b.Position.Y.Offset==y-1 then
				e.signal(e.unwrap(b),"Activated"):Fire()
				return
			end
		end
		error(label)
	end
	toggle("Aim assist")
	toggle("Crosshair")
	local slide=panel.List.AssistStrength
	local key=require("@lune/roblox").Enum
	e.signal(e.unwrap(slide),"InputBegan"):Fire({UserInputType=key.UserInputType.Touch,Position=slide.AbsolutePosition+slide.AbsoluteSize*.35})
	P.say("settings",Settings.aimAssist,Settings.aimStrength,Settings.crosshair)
	Hud.shut()
	P.run(.35)
	local saved=P.server("Save").pages[e.player].chosen
	assert(not saved.aimAssist and not saved.crosshair and math.abs(saved.aimStrength-.35)<.01 and not cross.Visible)
	assert(me.counts.arrows==4,"menu cancels safely")
	Hud.settings(true)
	P.run(.2)
	panel=e.wrap(e.player.PlayerGui.Hud.Page.Settings)
	toggle("Aim assist")
	toggle("Crosshair")
	Hud.shut()
	P.run(.2)
	assert(cross.Visible and Settings.aimAssist and math.abs(Settings.aimStrength-.35)<.01)
	press(true) P.run(.85) press(false) P.run(.45)
	assert(me.counts.arrows==3 and me.slots[1].wear>.985,"upgraded bow fires and wears more slowly")
	P.say("draw ALL RIGHT")
end
