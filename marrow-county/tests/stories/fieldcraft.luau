-- Exercise the menu, timed actions and actual tool impacts in a running county.
return function(P)
	local e,V=P.e,P.V
	local Brain,People,Forage=P.server("Brain"),P.server("People"),P.server("Forage")
	local Body,Hands,Hud,Input=P.client("Body"),P.client("Hands"),P.client("Hud"),P.client("Input")
	local Interact=P.client("Interact")
	local me=People.all[e.player]
	P.server("Director").calm=true
	for _,w in Brain.all do Brain.remove(w) end
	me.slots,me.hand={},1
	for k in me.counts do me.counts[k]=0 end
	People.sendBag(me)
	P.run(.6)
	local function open()
		if Input.device=="touch" then assert(P.press("CRAFT")) else P.tap("B") end
		P.run(.12)
		local page=e.player.PlayerGui.Hud.Page:FindFirstChild("Craft")
		assert(page and Hud.menu,"open fieldcraft")
		local p,s=page.AbsolutePosition,page.AbsoluteSize
		P.say("page",p,s)
		assert(p.X>=-1 and p.Y>=-1 and p.X+s.X<=e.view.X+1 and p.Y+s.Y<=e.view.Y+1,"fits screen")
		if page.Recipes.Visible then assert(P.press("WHEEL")) end
		return page
	end
	local world=P.server("Build").world
	local counts={}
	for _,p in world:GetDescendants() do
		local k = p:GetAttribute("Resource") or (p:GetAttribute("Use")=="gather" and p:GetAttribute("Item"))
		if k then counts[k]=(counts[k] or 0)+1 end
	end
	P.say("nodes",counts)
	assert(counts.wood>100 and counts.stone>40 and counts.fibre>60 and counts.stick>40)
	open()
	assert(P.press("HUNTING") and P.has("MISSING MATERIALS") and P.has("BOW"),"empty bag still shows bow")
	for _,tab in {"TIMBER","TOOLS","HUNTING"} do assert(P.press("WHEEL") and P.press(tab)) end
	Hud.shut()
	local function make(tab,name)
		local page=open()
		assert(P.press(tab) and P.press(name),name)
		local go
		for _,b in page:GetDescendants() do
			if b:IsA("TextButton") and b.Text:match("^MAKE ") then go=b end
		end
		assert(go and P.press(go.Text),"make "..name)
		P.run(.36)
		assert(Interact.active and Hands.reaching("field") and Hands.benched,"both hands on "..name)
		local time=Interact.active.hold
		P.run(time+.1)
		assert(not Hands.reaching("field") and not Hands.benched,"clear "..name)
	end
	-- Pick up the first axe from the landscape, using actual world spawns.
	local home=Body.feet
	for _,name in {"stick","stone","fibre"} do
		local nearest,dist=nil,math.huge
		for _,p in world:GetDescendants() do
			if p:GetAttribute("Use")=="gather" and p:GetAttribute("Item")==name then
				local d=(p.Position-home).Magnitude
				if d<dist then nearest,dist=p,d end
			end
		end
		local pt=nearest.Position
		P.put(pt.X,pt.Z-2.5)
		P.face(pt)
		P.run(.4)
		P.say(name,nearest.Name,dist)
		assert(Interact.choice and Interact.choice.key=="gather","gather wild "..name)
		P.tap("E",1.7)
		P.run(.2)
		assert(me.counts[name]>=2,"collected "..name)
	end
	P.put(home.X,home.Z,home.Y+2.95)
	P.face(home+V.new(0,4,-4))
	P.run(.4)
	make("TOOLS","STONE AXE")
	-- Supply the remaining recipes with enough raw materials.
	me.counts.stone,me.counts.fibre,me.counts.stick=2,10,4
	People.sendBag(me)
	P.run(.3)
	assert(me.slots[me.hand].name=="stoneaxe")
	local function hit(pos,kind)
		local Build=P.server("Build")
		local target=Build.part(Build.folders.Trunks,V.new(2,8,2),require("@lune/roblox").CFrame.new(pos),require("@lune/roblox").Enum.Material.Wood,require("@lune/roblox").Color3.new(),{surface=kind})
		target:SetAttribute("Resource",kind)
		P.face(pos)
		P.run(.5)
		local at,verb=Interact.resource()
		P.say("aim",kind,verb,at)
		assert(at and verb)
		local before=me.counts[kind]
		P.click(1,.95)
		P.run(.85)
		P.say("swing",kind,me.counts[kind],me.slots[me.hand].wear)
		assert(me.counts[kind]>before and me.slots[me.hand].wear<1,"real swing earns "..kind)
		assert(not Forage.strike(me,target,at+V.new(0,12,0),1),"reject distant hit")
		target:Destroy()
	end
	local pos=Body.feet+V.new(0,4,-3.8)
	hit(pos,"wood")
	hit(pos,"wood")
	assert(me.counts.wood>=3)
	make("TOOLS","STONE PICKAXE")
	hit(pos,"stone")
	make("TIMBER","PLANK  ×2")
	assert(me.counts.plank==2)
	make("HUNTING","BOW")
	assert(me.slots[me.hand].name=="bow" and me.counts.fibre==1 and me.counts.cord==0)
	make("HUNTING","ARROWS  ×3")
	assert(me.counts.arrows==3 and me.counts.fibre==0)
	P.client("Settings").coverScreen=true
	me.counts.wood,me.counts.fibre,me.counts.knife=5,6,1
	People.sendBag(me)
	P.run(.4)
	make("TIMBER","PLANT CORD")
	make("TIMBER","STICK  ×3")
	make("HUNTING","SPEAR")
	assert(me.slots[me.hand].name=="pole_knife" and me.counts.cord==0 and me.counts.fibre==3)
	open()
	assert(P.press("TOOLS") and P.press("AXE HANDLE") and (P.has("FREE A TOOL SLOT") or P.has("SHOW TOOLS TO FREE A SLOT")))
	Hud.shut()
	me.slots[1]=nil
	People.sendBag(me)
	P.run(.4)
	make("TOOLS","AXE HANDLE")
	assert(me.counts.wood==0 and me.slots[me.hand].name=="haft")
	P.say("fieldcraft ALL RIGHT")
end
