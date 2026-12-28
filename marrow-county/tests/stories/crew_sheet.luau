-- A fourth handset, an empty kennel, a death and a disconnect, with the sheet up.
return function(P)
	local e,V=P.e,P.V
	local People,Brain,Dogs=P.server("People"),P.server("Brain"),P.server("Dogs")
	local Hud=P.client("Hud")
	local net=e:require(e.game:GetService("ReplicatedStorage").Shared.Net,"server")
	P.client("Settings").coverScreen=e.view.Y==1048
	P.server("Director").calm=true
	for _,w in Brain.all do Brain.remove(w) end
	Brain.still=true
	local sent,last,rows=0,-10,nil
	e:require(e.game:GetService("ReplicatedStorage").Shared.Net,"client").listen(function(what,r)
		if what=="roster" then
			assert(e.now-last>=.98,"too fast")
			sent,last,rows=sent+1,e.now,r
		end
	end)
	local R=require("@lune/roblox")
	local function pad(code)
		local key={UserInputType=R.Enum.UserInputType.Gamepad1,KeyCode=code,Position=V.zero,Delta=V.zero}
		e:fire("UserInputService","InputBegan",key,false)
		P.run(.1)
		e:fire("UserInputService","InputEnded",key,false)
		P.run(.1)
	end
	pad(R.Enum.KeyCode.ButtonSelect)
	pad(R.Enum.KeyCode.ButtonX)
	P.run(.1)
	local function crew() return e.player.PlayerGui.Hud.Page:FindFirstChild("TabCREW",true) end
	assert(Hud.menu and not crew().Visible)
	local ids={e.player}
	for _,name in {"Harlan","Cooper","SixteenLettersLong"} do
		local f=e:join2(name)
		e:say2(net.Report,"ready")
		P.run(.3)
		table.insert(ids,f)
	end
	P.run(.5)
	assert(#People.list==4)
	for i,player in ids do
		local p=People.all[player]
		p.hp=100
		Dogs.arrive(player,{dogs={
			{uid="a",name="Bracken",breed="mastiff",coat="black",seed=100+i,active=true},
			{uid="b",name="Clover",breed="hound",seed=200+i},
			{uid="c",name="Juniper",breed="cur",seed=300+i},
		}})
	end
	P.run(1.2)
	assert(#rows==4 and P.touch(crew()))
	P.run(.1)
	local list=e.wrap(e.player.PlayerGui.Hud.Page.Pack.CrewList)
	assert(list.Visible)
	for i=1,4 do
		local c=list:FindFirstChild("Member"..i)
		assert(c.Visible and c.AbsolutePosition.Y+c.AbsoluteSize.Y <= e.view.Y)
		assert(rows[i].dog=="Bracken" and rows[i].home=="Clover  ·  Juniper")
	end
	P.say("four rows",list.AbsolutePosition,list.AbsoluteSize)
	local old=sent
	P.run(1.1)
	assert(sent==old,"no unchanged broadcast")
	local p=People.all[ids[2]]
	p.bleed,p.hp=.65,53
	local q=People.all[ids[3]]
	q.down,q.left=true,11
	local r=People.all[ids[4]]
	r.alive,r.hp=false,0
	Dogs.active[ids[2]].order="stay"
	Dogs.leave(ids[3])
	P.run(1.1)
	assert(rows[2].status=="BLEEDING" and rows[2].order=="stay" and rows[2].hp<=53)
	assert(rows[3].status=="DOWN" and rows[3].dog=="" and rows[4].status=="DEAD")
	for i=4,2,-1 do
		e.mate=ids[i]
		e:leave2()
		P.run(1.2)
		assert(#rows==(if i==2 then 0 else i-1))
	end
	assert(not crew().Visible and not list.Visible)
	pad(R.Enum.KeyCode.ButtonB)
	assert(not Hud.menu)
	P.say("crew_sheet ALL RIGHT")
end
