return function(P)
	local e=P.e
	local People,Brain=P.server("People"),P.server("Brain")
	P.server("Director").calm=true
	for _,w in Brain.all do Brain.remove(w) end
	local me=People.all[e.player]
	local B,H,S=P.client("Notebook"),P.client("Hud"),P.client("Settings")
	local I=P.client("Interact")
	local page=e.player.PlayerGui.Hud.Page
	me.counts.fibre,me.counts.cord=3,0
	People.sendBag(me)
	P.run(.25)
	local heard={}
	local ear=P.client("Ear")
	local play=ear.play
	ear.play=function(n,...)
		heard[n]=(heard[n] or 0)+1
		return play(n,...)
	end
	for i=1,20 do
		S.motion=if i%2==0 then 0 else 1
		B.toggle()
		local b=assert(P.has("TIMBER"))
		local size,pos=b.AbsoluteSize,b.AbsolutePosition
		assert(P.press("TIMBER") and page.Craft.Recipes.Visible)
		assert(P.press("PLANT CORD"))
		assert(P.press("WHEEL") and page.Craft.Wheel.Visible)
		assert(b.AbsoluteSize==size and b.AbsolutePosition==pos)
		H.shut()
		P.run(1/30)
		assert(not page:FindFirstChild("Craft"))
	end
	assert(heard.Paper>=20 and heard.Click>=60)
	S.motion=1
	B.toggle()
	assert(P.press("TIMBER") and P.press("PLANT CORD"))
	for _,b in page.Craft.Recipes:GetChildren() do
		if b:IsA("TextButton") and b.Text:match("^MAKE ") then assert(P.press(b.Text)) break end
	end
	assert(I.active and not H.menu)
	P.run(2.7)
	assert(me.counts.cord==1 and heard.Stamp)
	B.toggle()
	assert(page.Craft.Recipes.Visible)
	local net=e:require(e.game:GetService("ReplicatedStorage").Shared.Net,"server")
	net.Tell:FireClient(e.player,"hurt",1,me.pos,"claw")
	P.run(.1)
	assert(not H.menu and not page:FindFirstChild("Craft"))
	P.run(.3)
	assert(not page:FindFirstChild("Impression",true))
	P.say("menu_life ALL RIGHT")
end
