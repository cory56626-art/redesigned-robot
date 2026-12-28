-- A working ranged weapon without a lucky roll. Then make the choice
-- between a restored find and a mechanism, counting every live round.
return function(P)
	local e,V=P.e,P.V
	local shared=e.game:GetService("ReplicatedStorage").Shared
	local People,Brain,Director=P.server("People"),P.server("Brain"),P.server("Director")
	local Home,Fire,Archery=P.server("Home"),P.server("Gunfire"),P.server("Archery")
	local Guns=e:require(shared.Guns,"server")
	local F=e:require(shared.Fittings,"server")
	local Hud,I,Hands=P.client("Hud"),P.client("Interact"),P.client("Hands")
	local me=People.all[e.player]
	local bag=me.counts
	Director.calm,Brain.still,me.bornAt=true,true,1e9
	for _,w in Brain.all do Brain.remove(w) end
	local shed
	for _,b in e.game:GetService("CollectionService"):GetTagged("Use") do
		if b:GetAttribute("Use")=="bench" and (b.Position-V.new(49,16,-17)).Magnitude<12 then shed=b end
	end
	local Finds=P.server("Finds")
	local marks=Finds.describe().placed
	local slots=0
	for _,name in marks do assert(Guns.all[name]) slots+=1 end
	assert(slots==3,"every authored weapon on the map")
	for _,base in Guns.factory do
		assert(Finds.condition(base,.19,false)==base)
		assert(Finds.condition(base,.20,false)=="worn_"..base)
		assert(Finds.condition(base,.60,false)=="parts_"..base)
		assert(Finds.condition(base,.4,true)==base)
	end
	local clothes,mechanism={},nil
	Home.lying(function(p,name)
		if p:GetAttribute("Clothes") then table.insert(clothes,p) end
		if name=="mechanism" then assert(not mechanism) mechanism=p end
	end)
	assert(mechanism and #clothes>=2,"clothing and one guaranteed mechanism")
	local function take(p)
		P.put(p.Position.X,p.Position.Z,p.Position.Y+1)
		e:say(e:require(shared.Net,"server").Act,"take",p)
		P.run(.35)
		assert(not p.Parent,"reachable supply")
	end
	local bandages=bag.rags
	take(mechanism)
	take(clothes[1])
	take(clothes[2])
	assert(bag.mechanism==1 and bag.cloth==4 and bag.rags==bandages)
	local spot=shed.Position+shed.CFrame.LookVector*2.6
	P.client("Settings").coverScreen=e.view.Y==1048
	local function fits(panel)
		local frame=e.wrap(panel)
		local at,size=frame.AbsolutePosition,frame.AbsoluteSize
		assert(at.X>=-1 and at.Y>=-1 and at.X+size.X<=e.view.X+1 and at.Y+size.Y<=e.view.Y+1,"off-screen panel")
	end
	local function bench()
		P.put(spot.X,spot.Z)
		P.face(shed.Position-V.new(0,.3,0))
		P.run(.6)
		assert(I.choice and I.choice.key=="bench","lost bench")
		P.tap("E") P.run(.3)
		assert(Hud.menu)
	end
	local function press(s)
		local page=e.player.PlayerGui.Hud.Page.Bench
		fits(page)
		for _,b in page:GetChildren() do
			if not b:IsA("TextButton") or not b.Visible then continue end
			local label=b.Text
			for _,t in b:GetChildren() do if t:IsA("TextLabel") then label..=" "..t.Text end end
			if not label:find(s,1,true) then continue end
			local old=e.cx
			e.cx="client"
			e.signal(e.unwrap(b),"Activated"):Fire()
			e.cx=old
			P.run(.2)
			return
		end
		error("missing button "..s)
	end
	local function sync()
		People.sendBag(me)
		P.run(.6)
	end
	me.slots,me.hand={},1
	bag.cord,bag.wood,bag.stick,bag.fibre=6,1,3,1
	local forage=P.server("Forage")
	assert(forage.hand(me,"bow"))
	P.run(1.4)
	assert(forage.hand(me,"arrows"))
	P.run(1.4)
	assert(forage.hand(me,"blunts") and bag.blunts==3 and bag.arrows==0)
	P.say("hand bow and three hunting arrows")
	bag.arrows=1
	sync()
	local pack,watch=P.client("Pack"),P.client("Watch")
	watch.press()
	P.run(.3)
	pack.toggle()
	P.run(.2)
	assert(P.touch(P.thing("blunts","Pack")))
	assert(P.press("USE THESE"))
	assert(P.client("Quiver").pick(bag)=="blunts")
	Hud.shut("Pack")
	P.run(.4)
	bag.plank,bag.metal=4,6
	sync()
	bench() press("BACK THE BOW") P.run(5.5)
	assert(me.slots[1].name=="backedbow")
	bench() press("SEW") P.run(4.5)
	assert(bag.quiver==1 and bag.cloth==2 and me.slots[1].name=="backedbow")
	bench() press("FIT SLING") P.run(4.5)
	local bow=me.slots[1]
	assert(Hands.slung and bow.load==31 and bag.cloth==1)
	bow.load=2
	sync()
	P.put(18,330)
	P.face(V.new(15,0,325)) P.run(.5)
	Archery.shoot(me,me.eye,V.new(0,-.9,-.3),1,nil,nil,nil,"blunts")
	P.run(.6)
	assert(bag.blunts==2 and bow.load==1 and not Hands.slung)
	local found=false
	Home.lying(function(_,item) if item=="blunts" then found=true end end)
	assert(found,"recover the blunt as a blunt")
	bench() press("MEND SLING") P.run(4.5)
	assert(Hands.slung and bow.load==31 and bag.cloth==0 and bow.wear<1)
	P.say("mend the sling without repairing the bow")
	bag.wire,bag.shell12=2,3
	sync()
	bench() press("UPGRADES") press("REPAIR TRAY") press("FIT REPAIR TRAY") P.run(5.6)
	assert(F.has(shed,F.by.tray) and bag.wire==1 and bag.plank==2)
	local tray=shed:FindFirstChild(F.by.tray.name)
	assert(tray)
	for _,piece in tray:GetChildren() do
		assert(piece.Anchored and not piece.CanCollide and not piece.CanQuery and not piece.CanTouch)
	end
	bench() press("UPGRADES") press("BUILD HEDGER")
	P.run(1)
	for i=2,4 do me.slots[i]=People.tool("bat",1) end
	sync()
	P.run(7.1)
	assert(bag.mechanism==1 and me.slots[2].name=="bat","last slot filled")
	me.slots[2]=nil
	sync()
	bench() press("UPGRADES") press("BUILD HEDGER") P.run(8.7)
	local gun=me.slots[2]
	assert(gun.name=="hedger" and gun.load==0 and gun.wear==.8 and bag.mechanism==0 and me.hand==2)
	-- Exercise an ordinary firing cycle deterministically. The gun rules
	-- story covers duds and stuck shells separately.
	gun.seed=1
	while Guns.pull(Guns.all.hedger,gun.wear,gun.seed,1,1)~="fire" do gun.seed+=1 end
	sync()
	P.put(18,330) P.run(.4)
	pack.inspect(2)
	assert(e.player.PlayerGui.Hud.Page.Pack.Inspection)
	fits(e.player.PlayerGui.Hud.Page.Pack)
	Hud.shut("Pack")
	P.run(.25)
	P.tap("R") P.run(3.6)
	assert(Guns.read(gun.load)==1 and bag.shell12==2,"one shell loaded")
	Fire.feed(me)
	assert(bag.shell12==2)
	P.click(1,.09) P.run(.6)
	assert(Guns.read(gun.load)==0 and gun.wear<.8,"a single shot")
	P.run(5.3) -- (and it sees to itself)
	assert(Guns.read(gun.load)==1 and bag.shell12==1,"reload")
	P.say("Hedger built, fired and reloaded")
	bag.metal,bag.wire,bag.rags,bag.round762=3,1,1,4
	me.slots[2]=People.tool("worn_rifle",.19,2)
	sync()
	assert(P.client("Gun").word()=="INSPECT")
	P.click(1,.07) P.run(.3)
	assert(e.player.PlayerGui.Hud.Page.Pack.Inspection)
	fits(e.player.PlayerGui.Hud.Page.Pack)
	Hud.shut("Pack")
	P.run(.3)
	Fire.shoot(me,V.zAxis,{},{},{})
	Fire.feed(me)
	assert(me.slots[2].load==2 and bag.round762==4,"damaged finds cannot fire or load")
	-- Old instant requests and a switched tool cannot take payment.
	P.server("Bench").work(me,2,"restore",1)
	assert(me.slots[2].name=="worn_rifle" and bag.metal==3)
	bench() press("RESTORE") P.run(.6)
	local old=me.slots[2]
	me.slots[2]=People.tool("bat",1)
	sync()
	P.run(7)
	assert(me.slots[2].name=="bat" and bag.metal==3 and bag.wire==1)
	me.slots[2]=old
	sync()
	bench() press("RESTORE") P.run(7.6)
	local rifle=me.slots[2]
	assert(rifle.name=="rifle" and rifle.wear==.65 and rifle.load==2 and bag.metal==1 and bag.wire==0)
	bench() press("STRIP AND CLEAN") P.run(5.6)
	assert(rifle.wear==.95 and rifle.load==2 and bag.rags==0)
	me.slots[2]=People.tool("parts_rifle",.08,2)
	sync()
	pack.inspect(2)
	assert(e.player.PlayerGui.Hud.Page.Pack.Inspection)
	fits(e.player.PlayerGui.Hud.Page.Pack)
	Hud.shut("Pack")
	bench() press("SALVAGE") P.run(4.6)
	assert(not me.slots[2] and bag.mechanism==1 and bag.round762==6,"exact salvage and ammo")
	P.say("wall_rifle ALL RIGHT")
end
