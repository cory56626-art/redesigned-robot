return function(P)
	local e,V=P.e,P.V
	local People,Brain,Forage,Dogs=P.server("People"),P.server("Brain"),P.server("Forage"),P.server("Dogs")
	local me=People.all[e.player]
	P.client("Settings").coverScreen=e.view.Y==1048
	local bag=me.counts
	P.server("Director").calm=true
	for _,w in Brain.all do Brain.remove(w) end
	local n,log,patch=0,false,nil
	for _,p in e.wrap(e.workspace.World.Items):GetChildren() do
		if p.Name=="moss" then
			n+=1
			if (p.Position-P.server("World").log.Position).Magnitude<15 then log=true end
			patch=p
		end
	end
	P.say("moss patches",n,log)
	assert(n>2 and log)
	local before=me.pos
	me.pos=patch.Position
	assert(Forage.gather(me,patch) and bag.moss==3 and patch.Transparency==1)
	me.pos=before
	Forage.step(239)
	assert(patch.Transparency==1)
	Forage.step(6)
	assert(patch.Transparency==0)
	bag.fibre,bag.stick,bag.cord=5,2,1
	People.sendBag(me)
	P.run(.4)
	P.client("Notebook").toggle()
	assert(P.press("MEDICINE"))
	for _,label in {"PLANT BANDAGE","SPLINT","MOSS POULTICE"} do assert(P.press(label)) end
	P.client("Hud").shut()
	for _,id in {"plantbandage","splint","poultice"} do
		assert(Forage.hand(me,id) and bag[id]==1,id)
		P.run(1.3)
	end
	assert(bag.fibre+bag.stick+bag.cord+bag.moss==0)
	-- The name on the little button and the supply the server actually takes
	-- must agree, even when a second remedy is in reach.
	local function use(verb,control)
		People.sendBody(me,true)
		People.sendBag(me)
		P.run(.55)
		local shown=P.client("Touch").context
		assert(shown==verb,verb.." showed "..tostring(shown))
		if control=="finger" and require("@lune/process").env.TOUCH then
			local at=e.wrap(e.player.PlayerGui.Touch.context)
			local f=P.finger(7)
			local mid=at.AbsolutePosition+at.AbsoluteSize*.5
			P.down(f,mid.X,mid.Y)
			P.run(2.1)
			P.up(f)
		elseif control=="pad" then
			local R=require("@lune/roblox")
			local key={UserInputType=R.Enum.UserInputType.Gamepad1,KeyCode=R.Enum.KeyCode.ButtonR3,Position=V.zero,Delta=V.zero}
			e:fire("UserInputService","InputBegan",key,false)
			P.run(.1)
			e:fire("UserInputService","InputEnded",key,false)
			P.run(2)
		else
			P.tap("R")
			P.run(2.1)
		end
		P.run(.35)
	end
	me.bleed=.4
	bag.rags,bag.plantbandage=0,2
	use("PLANT BANDAGE","finger")
	assert(bag.plantbandage==1)
	me.bleed,me.ankle,bag.tape,bag.splint=0,.9,0,2
	use("SPLINT","pad")
	assert(bag.splint==1)
	me.ankle,me.hp,bag.medbox,bag.poultice=0,60,1,2
	use("FIRST AID TIN","key")
	assert(bag.poultice==2 and bag.medbox==0)
	me.hp=70
	use("MOSS POULTICE","key")
	assert(bag.poultice==1 and me.poultice)
	me.poultice=nil
	me.hp,me.bleed,me.ankle,me.arm=52,.9,.8,.6
	bag.rags,bag.tape,bag.medbox=1,1,1
	me.known.xp={} me.sk=e:require(e.game:GetService("ReplicatedStorage").Shared.Skills,"server").sum(nil) -- (all this practice has made them better at it)
	assert(People.mend(me)=="rags" and bag.plantbandage==1)
	me.bleed=.9
	assert(People.mend(me,"plantbandage")=="plantbandage" and me.bleed==.45 and me.hp==52)
	assert(People.mend(me,"splint")=="splint" and me.ankle==.4 and me.arm==.3)
	me.bleed,me.food,me.water=0,.19,1
	bag.poultice=3
	assert(People.mend(me,"poultice")=="poultice")
	assert(People.mend(me,"poultice")=="" and bag.poultice==2)
	for _=1,200 do People.step(.1) end
	assert(math.abs(me.hp-72)<.2,"20 health in 20 seconds")
	People.step(.5)
	People.mend(me,"poultice")
	me.bornAt,me.graced=-10,-10
	People.hurt(me,4,me.pos,"hit")
	local hp=me.hp
	People.step(.5)
	assert(not me.poultice and me.hp==hp,"hit cancels")
	local d=Dogs.spawn("cur","black",me.pos+V.new(3,0,0),false,e.player,321)
	Dogs.active[e.player],Dogs.kennel[e.player]=d,{}
	d.hp,d.w.hp=30,30
	bag.plantbandage=1
	assert(Dogs.heal(me,d.w.id) and d.hp==42)
	local Home,Save,Director=P.server("Home"),P.server("Save"),P.server("Director")
	assert(Director.keep(1))
	me.pos=P.server("World").knots[1].chest.Position
	local supplies={"moss","splint","plantbandage","poultice"}
	local page=Save.pages[e.player]
	for _,name in supplies do
		bag[name]=2
		Home.put(me,name,1)
		assert(bag[name]==1 and page.chest.counts[name]==1)
	end
	Home.fill(e.player,page)
	for _,name in supplies do
		assert(page.bag.counts[name]==1)
		Home.fetch(me,name,1)
		assert(bag[name]==2)
	end
	People.die(me,me.pos,"claw")
	P.run(6.2)
	local carrier
	for _,w in Brain.all do if w.carrying then carrier=w end end
	assert(carrier)
	Brain.struck(carrier,"chest",500,V.zero,1,e.player)
	local found={}
	P.server("Packs").each(function(item,amount) if amount==2 then found[item]=true end end) -- (all in the one pack now)
	for _,name in supplies do assert(found[name],"lost "..name) end
	P.say("medicine ALL RIGHT")
end
