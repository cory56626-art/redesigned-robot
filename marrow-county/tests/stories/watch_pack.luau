return function(P)
	local e,V=P.e,P.V
	local People,Home,Brain=P.server("People"),P.server("Home"),P.server("Brain")
	local me=People.all[e.player]
	local Hud,Watch,Input=P.client("Hud"),P.client("Watch"),P.client("Input")
	P.client("Settings").coverScreen=e.view.Y==1048
	P.server("Director").calm=true
	for _,w in Brain.all do Brain.remove(w) end
	local net=e:require(e.game:GetService("ReplicatedStorage").Shared.Net,"server")
	local mate=e:join2("Friend")
	e:say2(net.Report,"ready")
	P.run(.7)
	local q=People.all[mate]
	local g=People.tool("gun38",.61,4)
	me.slots,me.hand={g},1
	me.counts.stone=11
	People.sendBag(me)
	P.run(.4)
	local function open()
		Watch.press()
		P.run(.2)
		assert(Watch.up)
		if Input.device=="touch" then assert(P.press("PACK")) else P.tap("I") end
		P.run(.2)
		assert(Hud.menu)
		local p=e.wrap(e.player.PlayerGui.Hud.Page.Pack)
		local pos,sz=p.AbsolutePosition,p.AbsoluteSize
		P.say("pack",pos,sz)
		assert(pos.X>=0 and pos.Y>=0 and pos.X+sz.X<e.view.X+1 and pos.Y+sz.Y<e.view.Y+1)
	end
	open()
	assert(P.press("STONE   ×11"))
	local rev=me.bagRevision
	P.press("DROP HALF")
	P.press("DROP HALF")
	e:say(net.Act,"discard","stone",5,rev)
	P.run(.3)
	assert(me.counts.stone==6,"one half only")
	local function pile(name)
		local found
		Home.lying(function(p,id)
			if name==id and (p.Position-me.pos).Magnitude<2 then assert(not found) found=p end
		end)
		return assert(found,name)
	end
	local rock=pile("stone")
	assert(rock:GetAttribute("Count")==5)
	q.root.CFrame=me.root.CFrame
	q.counts.stone=14
	P.run(.1)
	e:say2(net.Act,"take",rock)
	P.run(.2)
	assert(q.counts.stone==16 and rock:GetAttribute("Count")==3)
	assert(P.press("1   "..e:require(e.game:GetService("ReplicatedStorage").Shared.Items,"server").all.gun38.label))
	P.press("DROP 1")
	P.run(.3)
	local gun=pile("gun38")
	assert(not me.slots[1] and math.abs(gun:GetAttribute("Wear")-.61)<.001 and gun:GetAttribute("Load")==g.load)
	e:say(net.Act,"take",gun)
	P.run(.2)
	assert(me.slots[1].load==g.load)
	assert(P.press("STONE   ×6"))
	P.press("DROP ALL")
	P.run(.2)
	assert(me.counts.stone==0)
	net.Tell:FireClient(e.player,"hurt",3,me.pos+V.zAxis,"claw")
	P.run(.3)
	assert(not Hud.menu)
	P.say("watch_pack ALL RIGHT")
end
