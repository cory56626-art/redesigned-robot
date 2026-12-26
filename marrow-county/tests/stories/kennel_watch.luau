return function(P)
	local e, V = P.e, P.V
	local Dogs, Brain, Director, People = P.server("Dogs"), P.server("Brain"), P.server("Director"), P.server("People")
	local me = People.all[e.player]
	Director.calm = true
	for _,w in Brain.all do Brain.remove(w) end
	Dogs.arrive(e.player,{dogs={
		{uid="one",name="Duke",breed="mastiff",coat="black",seed=101,active=true},
		{uid="two",name="Lark",breed="hound",coat="tan",seed=203},
	}})
	local bark = 0
	local Ear = P.client("Ear")
	local play = Ear.play
	Ear.play = function(what,...)
		if what=="DogAlert" then bark+=1 end
		return play(what,...)
	end
	local function post() return e.workspace:FindFirstChild("KennelDog") end
	P.put(1.5,6)
	P.run(.8)
	assert(not post(),"house has not been kept")
	assert(Director.keep(1))
	P.run(.8)
	local lark = post()
	assert(lark and not lark.CanQuery and not lark.CanCollide,"kennel placed")
	local Nav = e:require(e.game:GetService("ReplicatedStorage").Shared.Nav,"server")
	assert(Nav.cell(lark.CFrame.Position)//100==1)
	P.say("on watch",lark.CFrame.Position)
	local w = Brain.spawn("fresh","fresh_denim",V.new(1.5,13,21),V.zAxis,"still")
	w.k = table.clone(w.k)
	w.k.sight = 0
	P.run(.8)
	assert(bark == 0,"ignore sleepers")
	Brain.become(w,"wander","idle")
	P.run(1.6)
	assert(bark == 1,"one warning")
	assert(Dogs.change(me,Dogs.active[e.player].w.id,false))
	P.run(1.3)
	assert(Dogs.active[e.player].uid=="two" and not lark.Parent and post(),"rotate watch on swap")
	assert(Dogs.change(me,Dogs.active[e.player].w.id,true))
	P.run(.9)
	assert(not post() and Dogs.active[e.player].uid=="one","no duplicates after release")
	assert(bark==1,"no barking loop")
	Dogs.leave(e.player)
	Dogs.arrive(e.player,{dogs={{uid="three",breed="cur"},{uid="four",breed="hound"}}})
	local checked = 0
	local original = me.cell
	local net = e:require(e.game:GetService("ReplicatedStorage").Shared.Net,"server")
	local message = net.Tell
	local last = 0
	net.Tell = {FireAllClients = function(_,... ) message:FireAllClients(...) end, FireClient = function(_,player,what,at,...)
		if what == "kennel" and at then last=Nav.cell(at.Position)//100 return end
		return message:FireClient(player,what,at,...)
	end}
	for id in Director.houses do
		if id ~= 1 and Director.keep(id) then
			local bed = People.beds[id]
			me.cell = Nav.cell(bed.Position)
			assert(me.cell // 100 == id,"bed in house "..id)
			Dogs.step(.55)
			assert(last == id,"no kennel space at "..id)
			checked += 1
		end
	end
	P.say("rooms", checked)
	net.Tell = message
	me.cell = original
	P.say("watch ALL RIGHT")
end
