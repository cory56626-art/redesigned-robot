-- All supported screen shapes use the same hit boxes on touch, keys and pad.
return function(P)
	local e=P.e
	local People,Brain=P.server("People"),P.server("Brain")
	P.server("Director").calm=true
	for _,w in Brain.all do Brain.remove(w) end
	local me=People.all[e.player]
	local I,H,B=P.client("Interact"),P.client("Hud"),P.client("Notebook")
	local input,settings=P.client("Input"),P.client("Settings")
	local R=e:require(e.game:GetService("ReplicatedStorage").Shared.Recipes,"client")
	local page=e.player.PlayerGui.Hud.Page
	me.slots,me.hand={},1
	for k in me.counts do me.counts[k]=0 end
	me.counts.fibre=9
	People.sendBag(me)
	P.run(.3)
	local function list(group,bench,query)
		return R.list(group,bench,query or "",I.bag,{})
	end
	assert(#list("REPAIRS",true)==0)
	assert(#list("ALL",true)==27 and #list("ALL",false)==35+4,`{#list("ALL",true)} at the bench and {#list("ALL",false)} by hand`) -- (and the boat's)
	assert(list("ALL",false,"BOW")[1].key=="bow")
	assert(#list("ALL",false,"KNIFE")>=2 and #list("ALL",false,"NIFE")==0)
	assert(R.by["hammer/mend"])
	for _, id in {"guide","header","plate"} do assert(R.by["workshop/"..id]) end
	assert(list("ALL",true,"DRAWPLATE")[1].key=="workshop/plate")
	local test={tools={{name="hammer",wear=1}},counts={stick=2,fibre=3}}
	assert(#R.list("REPAIRS",true,"",test,{})==0)
	test.tools[1].wear=.4
	assert(#R.list("REPAIRS",true,"",test,{})==1)
	assert(not R.card(R.by.splint,test).why,"a splint twists its cord")
	assert(R.card(R.by["pole/knife"],test).binding)
	assert(R.maximum(R.by.cord,I.bag)==3)
	local function press(text)
		local panel=page.Craft
		local layer=if panel.Wheel.Visible then panel.Wheel else panel.Recipes
		for _,b in layer:GetChildren() do
			if b:IsA("TextButton") and b.Visible and b.Text==text then
				e.cx="client"
				e.signal(e.unwrap(b),"Activated"):Fire()
				return
			end
		end
		error("no "..text)
	end
	local function bounds(b)
		local p,s=b.AbsolutePosition,b.AbsoluteSize
		assert(p.X>=-1 and p.Y>=-1 and p.X+s.X<=e.view.X+1 and p.Y+s.Y<=e.view.Y+1,b.Name.." off screen")
		return {p.X,p.Y,p.X+s.X,p.Y+s.Y}
	end
	local function layout(layer)
		local all={}
		for _,b in layer:GetChildren() do
			if (b:IsA("TextButton") or b:IsA("TextBox")) and b.Visible then
				local box=bounds(b)
				for _,old in all do
					assert(box[3]<=old[1]+1 or old[3]<=box[1]+1 or box[4]<=old[2]+1 or old[4]<=box[2]+1,b.Text.." overlap")
				end
				table.insert(all,box)
			end
		end
	end
	for _,s in {{948,1048},{1048,948},{474,524},{667,375},{844,390},{1920,1080}} do
		e:resize(s[1],s[2])
		for _,cover in {false,true} do
			settings.coverScreen=cover
			P.run(.05)
			for _,device in {"touch","keys","pad"} do
				input.device=device
				B.toggle()
				layout(page.Craft.Wheel)
				for _,group in R.sections do
					press(group)
					layout(page.Craft.Recipes)
					if group~="REPAIRS" then
						press("BENCH")
						layout(page.Craft.Recipes)
					end
					press("WHEEL")
				end
				press("ALL")
				e.wrap(page.Craft.Recipes:FindFirstChildOfClass("TextBox")).Text="knife"
				layout(page.Craft.Recipes)
				if P.has("UNPIN") then press("UNPIN") end
				press("PIN")
				press("WHEEL")
				H.shut()
				B.step(0)
				bounds(page.CraftPin)
			end
		end
	end
	P.say("36 layouts")
	B.toggle()
	press("TIMBER")
	press("PLANT CORD")
	press("1 / MAX")
	for _,b in page.Craft.Recipes:GetChildren() do
		if b:IsA("TextButton") and b.Text:match("^MAKE ") then press(b.Text) break end
	end
	P.run(2.6)
	assert(me.counts.cord==1 and I.active,"second cord started")
	P.client("Input").move=require("@lune/roblox").Vector2.new(1,0)
	I.step(.1)
	P.client("Input").move=require("@lune/roblox").Vector2.zero
	P.run(3)
	assert(me.counts.cord==1 and me.counts.fibre==6,"paid for finished work only")
	B.toggle()
	assert(page.Craft.Recipes.Visible)
	press("1 / MAX")
	for _,b in page.Craft.Recipes:GetChildren() do
		if b:IsA("TextButton") and b.Text:match("^MAKE ") then press(b.Text) break end
	end
	P.run(5)
	assert(me.counts.cord==3 and me.counts.fibre==0)
	P.say("field_index ALL RIGHT")
end
