-- A field-only economy. Move between outdoor finds, advance the county
-- clock in small steps overnight, then share the ring in the rain.
return function(P)
	local V,e=P.V,P.e
	local rb=require("@lune/roblox")
	local People,F,B=P.server("People"),P.server("Forage"),P.server("Brain")
	local Fires,K,D=P.server("Campfires"),P.server("Kitchen"),P.server("Director")
	local Noise=P.server("Noise")
	local shared=e.game:GetService("ReplicatedStorage").Shared
	local Land,Day=e:require(shared.Land,"server"),e:require(shared.Day,"server")
	local me=People.all[e.player]
	local Recipes=e:require(shared.Recipes,"server")
	local stocked={counts={stone=8,wood=6,wovenpack=1},tools={}}
	assert(Recipes.maximum(Recipes.by.campfire,stocked)==1,"a pack cannot hold a second fire")
	D.calm=true
	for _,w in B.all do B.remove(w) end
	me.slots,me.hand={},1
	local bag=me.counts
	for k in bag do bag[k]=0 end
	local function collect(kind,n)
		for _,p in P.server("Build").world:GetDescendants() do
			if bag[kind]>=n then break end
			if p:GetAttribute("Use")=="gather" and p:GetAttribute("Item")==kind and not p:GetAttribute("Searched") then
				me.pos=p.Position
				F.gather(me,p)
			end
		end
		assert(bag[kind]>=n,kind)
	end
	local function make(id)
		e.now+=2
		assert(F.hand(me,id),id)
	end
	collect("stone",10)
	collect("stick",5)
	collect("fibre",9)
	make("stoneaxe")
	local L=P.server("Logging")
	local _,t=next(L.trees)
	me.pos=t.root-t.way*4
	for _=1,t.cuts-1 do assert(L.chop(me,t.trunk,1)) end
	bag.wood=math.max(bag.wood or 0,8)
	make("bow")
	make("arrows")
	collect("fibre",6)
	make("pickaxe")
	make("mallet")
	assert(#me.slots==4 and bag.arrows==3)
	me.hand=3
	local rock
	assert(People.held(me).name=="pickaxe")
	for p in P.server("Mine").seams do if p.Position.X<0 then rock=p break end end
	me.pos=rock.Position+V.zAxis*4
	me.eye=me.pos+V.yAxis*4
	for _=1,3 do
		F.step(.5)
		assert(F.strike(me,rock,rock.Position+V.yAxis*1.6+V.zAxis*1.6,1))
	end
	P.say("ore",bag.ore)
	local carcass=e.wrap(rb.Instance.new("Part"))
	carcass.CFrame=rb.CFrame.new(me.pos+V.xAxis*2)
	carcass:SetAttribute("Use","butcher")
	carcass:SetAttribute("Cuts",2)
	carcass.Parent=e.workspace
	assert(P.server("Goats").butcher(me,carcass))
	local function stand(x,z)
		me.pos=V.new(x,Land.height(x,z),z)
		me.root.CFrame=rb.CFrame.new(me.pos+V.yAxis*2.95)
		me.eye=me.pos+V.yAxis*5.3
	end
	e.now+=2
	me.cell=100
	local wood,stone=bag.wood,bag.stone
	assert(not F.hand(me,"campfire") and bag.wood==wood and bag.stone==stone)
	me.cell=0
	stand(452,-15.6)
	assert(not F.hand(me,"campfire") and bag.wood==wood)
	for x=-50,0,5 do
		stand(x,274)
		if F.hand(me,"campfire") then break end
	end
	local r=assert(Fires.owned[e.player],"place on open ground")
	local pit=r.pit
	P.say("open fire",pit.Position,r.left)
	assert(r.left==240 and bag.wood==wood-3 and bag.stone==stone-4)
	e.now+=2
	assert(not F.hand(me,"campfire"))
	K.burner(me,pit,true)
	K.step(5)
	assert(K.cook(me,pit) and bag.cooked==1)
	K.burner(me,pit,true,"metal")
	K.step(6.1)
	assert(K.cook(me,pit) and bag.metal==1)
	make("nails")
	assert(bag.nails==8)
	local footing=P.server("Footing")
	for _,radius in {.7,.9,1.1} do
		local beside=pit.Position+V.xAxis*1.4
		assert((footing.clear(beside,-V.xAxis,0,radius)-beside).Magnitude>.1)
	end
	me.cold=.6
	People.dark,Noise.drops=0,0
	local sham=B.spawn("fresh","fresh_denim",pit.Position+V.xAxis*9,-V.xAxis)
	Fires.step(2)
	assert(not sham.light and r.left==238 and me.cold<.6)
	People.dark=1
	Fires.step(2)
	assert(sham.light==r.light,"night sight")
	B.remove(sham)
	-- The fire can go cold during the night. No visit to a house.
	local elapsed=Day.untilHour(e.now+1000-D.began,7)
	while elapsed>.01 do
		local dt=math.min(elapsed,5)
		D.skip(dt)
		People.step(dt)
		Fires.step(dt)
		assert(me.alive and me.cell==0)
		elapsed-=dt
	end
	assert(r.left==0 and D.hour>=6.99)
	local friend=e:join2("Friend")
	e:say2(e:require(shared.Net,"server").Report,"ready")
	P.run(.6)
	local q=People.all[friend]
	q.root.CFrame=me.root.CFrame
	q.pos,q.eye=me.pos,me.eye
	q.counts.wood=8
	for _=1,7 do Fires.tend(q,pit,"feed") end
	assert(r.left==360 and q.counts.wood==2)
	Noise.drops=1
	Fires.step(60)
	assert(r.left==240)
	Fires.tend(q,pit,"out")
	assert(r.left==0)
	Fires.tend(q,pit,"feed")
	assert(r.left==60)
	local hud,I=P.client("Hud"),P.client("Interact")
	local input,settings=P.client("Input"),P.client("Settings")
	for _,view in {{948,1048},{667,375},{844,390}} do
		e:resize(view[1],view[2])
		settings.coverScreen=view[2]==1048
		P.run(.2)
		for _,device in {"keys","touch","pad"} do
			input.device=device
			I.fire(pit)
			P.run(P.dt)
			local panel=e.wrap(e.player.PlayerGui.Hud.Page.Hearth)
			local at,size=panel.AbsolutePosition,panel.AbsoluteSize
			assert(at.X>=0 and at.Y>=0 and at.X+size.X<=view[1]+1 and at.Y+size.Y<=view[2]+1)
			hud.shut("Hearth")
		end
	end
	input.device="touch"
	I.fire(pit)
	P.run(P.dt)
	assert(P.press("PUT OUT"))
	P.run(.2)
	assert(not hud.menu and r.left==0)
	Fires.tend(q,pit,"feed")
	assert(r.left==60)
	bag.meat=1
	bag.ore,bag.wood=6,2
	People.sendBag(me)
	P.run(.3)
	P.face(pit.Position)
	P.run(.4)
	P.say("near",I.choice and I.choice.key,I.heat()==pit)
	assert(I.heat()==pit)
	I.fire(pit)
	P.run(P.dt)
	assert(P.press("ROAST MEAT\n1 RAW MEAT"))
	P.run(5.6)
	P.say("cooked",bag.cooked,bag.meat)
	assert(bag.cooked==2)
	local notebook=P.client("Notebook")
	notebook.toggle()
	assert(P.press("TOOLS"))
	local craft=e.player.PlayerGui.Hud.Page.Craft
	e.wrap(craft.Recipes:FindFirstChildOfClass("TextBox")).Text="scrap"
	P.run(.2)
	assert(P.press("1 / MAX"))
	for _,b in craft.Recipes:GetChildren() do
		if b:IsA("TextButton") and b.Text:match("^MAKE ") then P.press(b.Text) break end
	end
	P.run(13.4)
	P.say("metal",bag.metal,bag.ore,bag.wood)
	assert(bag.metal==2 and bag.ore==0 and bag.wood==0)
	local before=bag.wood
	Fires.leave(e.player)
	assert(not pit.Parent and not Fires.owned[e.player] and bag.wood==before)
	P.say("work_land ALL RIGHT")
end
