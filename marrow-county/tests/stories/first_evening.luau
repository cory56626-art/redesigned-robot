-- The player can plan with an empty pack, including jobs at a bench.
local roblox = require("@lune/roblox")
return function(P)
	local e=P.e
	local rs=e.game:GetService("ReplicatedStorage")
	local recipes=e:require(rs.Shared.Recipes,"client")
	local People,Brain,Save=P.server("People"),P.server("Brain"),P.server("Save")
	local me=People.all[e.player]
	P.server("Director").calm=true
	for _,w in Brain.all do Brain.remove(w) end
	local book,hud,settings=P.client("Notebook"),P.client("Hud"),P.client("Settings")
	local I=P.client("Interact")
	me.slots,me.hand={},1
	for k in me.counts do me.counts[k]=0 end
	local function sync()
		People.sendBag(me)
		P.run(.18)
	end
	local function panel() return e.player.PlayerGui.Hud.Page.Craft end
	local function tap(button)
		local old=e.cx
		e.cx="client"
		e.signal(e.unwrap(button),"Activated"):Fire()
		e.cx=old
	end
	local function press(label)
		local p=panel()
		local layer=if p.Wheel.Visible then p.Wheel else p.Recipes
		for _,b in layer:GetChildren() do
			if b:IsA("TextButton") and b.Visible and b.Text==label then tap(b) return end
		end
		error("no visible button "..label)
	end
	local function layout(layer)
		local buttons={}
		for _,b in layer:GetChildren() do
			if (b:IsA("TextButton") or b:IsA("TextBox")) and b.Visible then
				local x,y=b.AbsolutePosition,b.AbsoluteSize
				assert(x.X>=-1 and x.Y>=-1 and x.X+y.X<=e.view.X+1 and x.Y+y.Y<=e.view.Y+1,b.Text.." off screen")
				for _,a in buttons do
					local z,s=a.AbsolutePosition,a.AbsoluteSize
					assert(x.X+y.X<=z.X+1 or z.X+s.X<=x.X+1 or x.Y+y.Y<=z.Y+1 or z.Y+s.Y<=x.Y+1,b.Text.." overlaps "..a.Text)
				end
				table.insert(buttons,b)
			end
		end
	end
	sync()
	for _,entry in recipes.all do
		local card=recipes.card(entry,I.bag)
		assert(card.job and recipes.by[entry.key]==entry and #card.needs<=3,entry.key)
	end
	P.say("indexed",#recipes.all)
	for _,cover in {false,true} do
		settings.coverScreen=cover
		book.toggle()
		P.run(.1)
		layout(panel().Wheel)
		P.run(.6)
		P.shot("the wheel")
		for _,name in recipes.sections do
			press(name)
			layout(panel().Recipes)
			if name=="BOAT" then P.run(.1) P.shot("what's to be made for her") end
			press("WHEEL")
		end
		hud.shut()
	end
	if P.client("Input").device=="touch" then assert(P.press("CRAFT")) else P.tap("B") end
	P.run(.12)
	press("HUNTING")
	press("BOW")
	press("FAVORITE")
	press("PIN")
	hud.shut()
	me.counts.stick,me.counts.cord,me.counts.fibre=3,1,2
	sync()
	local chip=e.player.PlayerGui.Hud.Page.CraftPin
	assert(chip.Visible~=hud.tipVisible() and chip.Text:find("NEED 1 FIBRE"),chip.Text)
	local page=Save.pages[e.player]
	assert(page.pinned=="bow" and page.favorites.bow)
	tap(chip)
	press("WHEEL")
	press("FAVORITES")
	press("HANDS · BOW")
	assert(P.has("MISSING MATERIALS"))
	me.counts.fibre=4
	sync()
	local function make()
		for _,b in panel().Recipes:GetChildren() do
			if b:IsA("TextButton") and b.Visible and b.Text:match("^MAKE ") then
				tap(b)
				P.run(.3)
				assert(I.active and I.active.key=="hand","work started")
				P.run(I.active.hold+.15)
				return
			end
		end
		error("no job")
	end
	make()
	assert(me.slots[1].name=="bow" and me.counts.fibre==1 and me.counts.cord==0)
	book.toggle()
	press("WHEEL")
	press("MAKE NOW")
	press("ARROWS  ×3")
	make()
	assert(me.counts.arrows==3 and me.counts.fibre==0)
	book.toggle()
	press("WHEEL")
	press("ALL")
	local box=panel().Recipes:FindFirstChildOfClass("TextBox")
	e.wrap(box).Text="backed"
	P.run(.12)
	press("BENCH · BACKED BOW")
	assert(not I.active and not me.slots[2],"bench stays separate")
	press("WHEEL")
	press("SHELTER")
	press("TIN WARNING LINE")
	press("WHEEL")
	hud.shut()

	-- Hold Y and enter the first category with the controller's selected button.
	local function pad(event)
		e:fire("UserInputService",event,{UserInputType=roblox.Enum.UserInputType.Gamepad1,
			KeyCode=roblox.Enum.KeyCode.ButtonY,Position=P.V.zero,Delta=P.V.zero},false)
	end
	pad("InputBegan")
	P.run(.56)
	pad("InputEnded")
	P.run(.1)
	local gui=e.game:GetService("GuiService")
	assert(gui.SelectedObject and gui.SelectedObject.Text=="HUNTING","controller focus")
	tap(gui.SelectedObject)
	press("STONE SPEAR")
	press("PIN")
	hud.shut()
	local bag=me.counts
	bag.stick,bag.stone,bag.fibre=3,4,6
	sync()
	assert(page.pinned=="stonespear")
	tap(chip)
	make()
	assert(me.slots[2].name=="stonespear" and bag.fibre==3 and bag.stone==2)
	book.toggle()
	press("WHEEL")
	press("TOOLS")
	press("STONE MALLET")
	make()
	assert(me.slots[3].name=="mallet" and bag.stone+bag.fibre+bag.stick==0)
	local items=e:require(rs.Shared.Items,"server").all
	assert(items.mallet.nails>0 and items.mallet.nails<items.hammer.nails)
	me.slots[4]=People.tool("hammer",.5)
	bag.stick,bag.stone,bag.cord=2,2,1
	sync()
	assert(recipes.card(recipes.by.stonespear,I.bag).why=="FREE A TOOL SLOT")
	assert(not P.server("Forage").hand(me,"stonespear") and bag.stone==2)
	bag.tripline,bag.emptytin,bag.pebbles=1,2,3
	P.server("Home").fill(e.player,page)
	assert(page.bag.counts.tripline==1 and page.bag.counts.emptytin==2 and page.bag.counts.pebbles==3)
	local saved={}
	for _,v in page.bag.tools do saved[v[1]]=v[2] end
	assert(saved[2]=="stonespear" and saved[3]=="mallet" and page.pinned=="stonespear" and page.favorites.bow)
	book.toggle()
	press("WHEEL")
	press("SHELTER")
	local net=e:require(rs.Shared.Net,"server")
	net.Tell:FireClient(e.player,"hurt",1,me.pos,"claw")
	P.run(.1)
	assert(not hud.menu and not chip.Visible,"put the notebook away in a fight")
	P.say("first_evening ALL RIGHT")
end
