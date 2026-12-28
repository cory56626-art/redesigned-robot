-- One shed, two people with a hammer, one set of fixings.
return function(P)
	local e,V = P.e,P.V
	local People,Brain = P.server("People"),P.server("Brain")
	local Hud,Input,I = P.client("Hud"),P.client("Input"),P.client("Interact")
	local settings = P.client("Settings")
	local shared = e.game:GetService("ReplicatedStorage").Shared
	local Net = e:require(shared.Net,"server")
	local F = e:require(shared.Fittings,"server")
	local world = e.game:GetService("Workspace")
	local Workshop = P.server("Workshop")
	local me = People.all[e.player]
	local sheet = e.player.PlayerGui.Hud.Page
	P.server("Director").calm = true
	for _,w in Brain.all do Brain.remove(w) end
	Brain.still = true
	me.bornAt = 1e9
	local shed, other
	local benches = {}
	for _,b in e.game:GetService("CollectionService"):GetTagged("Use") do
		if b:GetAttribute("Use")=="bench" then
			table.insert(benches,b)
			if (b.Position-V.new(49,16,-17)).Magnitude < 12 then shed=b else other=b end
		end
	end
	assert(shed and other and #benches==9 and not next(Workshop.describe()))
	local Models = e:require(shared.BenchModels,"server")
	for _,b in benches do
		local front = b.Position + b.CFrame.LookVector*2.6 + V.new(0,1.7,0)
		assert(Brain.clear(front,b.Position,b),"bench out of reach at "..tostring(b.Position))
		for _,f in F.all do
			local seat = Models.seat(b,f)
			local localAt = b.CFrame:PointToObjectSpace(seat.Position)
			assert(math.abs(localAt.X)<b.Size.X/2 and math.abs(localAt.Z)<b.Size.Z/2)
			assert(math.abs(localAt.Y+b.Size.Y/2)<.001)
		end
	end
	local spot = shed.Position + shed.CFrame.LookVector*2.6
	me.counts.plank,me.counts.wood,me.counts.nails = 2,6,8
	me.counts.metal,me.counts.stone,me.counts.wire = 6,4,0
	People.sendBag(me)
	P.put(spot.X,spot.Z)
	P.face(shed.Position-V.new(0,.3,0))
	P.run(.6)
	local function press(label)
		assert(P.press(label),"no button "..label)
		P.run(.16)
	end
	local function open()
		assert(I.choice and I.choice.key=="bench","lost the bench")
		if Input.device=="touch" then
			local b,finger=e.player.PlayerGui.Touch.context,P.finger(2)
			local at=b.AbsolutePosition+b.AbsoluteSize*.5
			P.down(finger,at.X,at.Y) P.run(.08) P.up(finger)
		elseif Input.device=="pad" then
			local enum=require("@lune/roblox").Enum
			local x={UserInputType=enum.UserInputType.Gamepad1,KeyCode=enum.KeyCode.ButtonX,Position=V.zero,Delta=V.zero}
			e:fire("UserInputService","InputBegan",x,false) P.run(.08)
			e:fire("UserInputService","InputEnded",x,false)
		else
			P.tap("E")
		end
		P.run(.25)
		assert(Hud.menu)
		if Input.device=="keys" then P.tap("U") else press("UPGRADES") end
		assert(sheet.Bench:FindFirstChildOfClass("ViewportFrame"))
	end
	local function fits()
		local boxes = {}
		for _,b in sheet.Bench:GetChildren() do
			if not b:IsA("TextButton") or not b.Visible then continue end
			local a=b.AbsolutePosition
			local z=a+b.AbsoluteSize
			assert(a.X>=-1 and a.Y>=-1 and z.X<=e.view.X+1 and z.Y<=e.view.Y+1,b.Text.." off screen")
			for _,box in boxes do
				assert(z.X<=box.a.X+1 or a.X>=box.z.X-1 or z.Y<=box.a.Y+1 or a.Y>=box.z.Y-1,b.Text.." overlap")
			end
			table.insert(boxes,{a=a,z=z})
		end
	end
	for _,mode in {"keys","touch","pad"} do
		Input.device=mode
		open()
		for _,view in {{948,1048},{667,375},{844,390},{474,524},{1048,948},{1920,1080}} do
			e:resize(view[1],view[2])
			for _,cover in {true,false} do
				settings.coverScreen=cover
				P.run(.06)
				fits()
			end
		end
		press("TOOLS")
		assert(P.has("UPGRADES"))
		Hud.shut()
		P.run(.35)
	end
	P.say("bench and upgrades fit, all input modes")
	e:resize(948,1048)
	settings.coverScreen=true
	P.run(.3)
	open()
	press("FIT SAW GUIDE")
	P.run(.5)
	assert(I.active and me.counts.plank==2 and not shed:GetAttribute("Fittings"))
	assert(world:FindFirstChild("Bench tools",true),"missing hammer")
	me.hurtAt = e.now
	P.run(.5)
	assert(not world:FindFirstChild("Bench tools",true) and not world:FindFirstChild("SAW GUIDE",true),"leftover tools")
	assert(not I.active and me.counts.plank==2 and me.counts.nails==8,"interruption charged")
	open()
	press("FIT SAW GUIDE")
	P.run(4.5)
	assert(shed:GetAttribute("Fittings")==1 and me.counts.plank==0 and me.counts.nails==4)
	assert(not other:GetAttribute("Fittings"))
	open()
	fits()
	P.tap("One")
	P.tap("M")
	assert(P.has("MAKE  ×6"))
	P.tap("Return")
	P.run(7.8)
	assert(me.counts.wood==2 and me.counts.plank==6,"wrong sawing yield")
	open()
	press("MAKE  ×3")
	assert(Hud.menu and not I.active and me.counts.wood==2,"too full")
	me.counts.wovenpack=1
	People.sendBag(me)
	P.run(.3)
	press("MAKE  ×3")
	P.run(4)
	assert(me.counts.plank==9 and me.counts.wood==0)
	P.say("interruption, MAX, full pockets and woven pack")
	local friend=e:join2("Lin")
	e:say2(Net.Report,"ready")
	P.run(.65)
	local q=People.all[friend]
	q.root.CFrame=me.root.CFrame
	q.pos,q.eye=me.pos,me.eye
	q.counts.metal,q.counts.stone=3,4
	open()
	press("NAIL HEADER")
	press("FIT NAIL HEADER")
	e:say2(Net.Act,"workshop","fit",12,shed,"header")
	P.run(4.5)
	assert(me.counts.metal+q.counts.metal==9)
	e:say2(Net.Act,"workshop","finish",12)
	P.run(1)
	assert(shed:GetAttribute("Fittings")==3 and me.counts.metal+q.counts.metal==7)
	assert(me.counts.stone+q.counts.stone==4,"two players paid")
	local left=q.counts.metal
	e:say2(Net.Act,"workshop","make",13,shed,"header")
	e:say2(Net.Act,"workshop","finish",13)
	P.run(.6)
	assert(q.counts.metal==left,"early payment")
	P.run(3)
	e:say2(Net.Act,"workshop","finish",13)
	P.run(.3)
	assert(q.counts.metal==left-1 and q.counts.nails==12,"crew production")
	open()
	press("DRAWPLATE")
	press("FIT DRAWPLATE")
	P.run(5.5)
	assert(shed:GetAttribute("Fittings")==7 and me.counts.plank==8 and me.counts.nails==0)
	open()
	press("MAKE  ×2")
	P.run(4.55)
	assert(me.counts.wire==2 and not world:FindFirstChild("Bench tools",true))
	-- Cannot use an unmodified bench, or fit one from the other side of the county.
	local metal=me.counts.metal
	Workshop.act(me,"make",90,other,"plate")
	Workshop.act(me,"finish",90)
	Workshop.act(me,"fit",91,other,"plate")
	Workshop.act(me,"finish",91)
	P.run(5.5)
	assert(me.counts.metal==metal and me.counts.wire==2 and not other:GetAttribute("Fittings"))
	for _,f in F.all do
		if f.id=="tray" then continue end
		local model=shed:FindFirstChild(f.name)
		assert(model)
		for _,piece in model:GetChildren() do
			assert(piece.Anchored and not piece.CanCollide and not piece.CanQuery and not piece.CanTouch)
		end
	end
	local key,mask=next(Workshop.describe())
	assert(mask==7 and not next(Workshop.describe(),key))
	P.say("one installation, shared use, all fittings, no repeat charges")
end
