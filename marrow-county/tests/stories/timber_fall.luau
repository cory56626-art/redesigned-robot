-- The harness has one viewport. Run a second copy of the client body
-- renderer too, and give it only the events broadcast to the whole crew.
return function(P)
	local e=P.e
	local B,L=P.server("Brain"),P.server("Logging")
	local me=P.server("People").all[e.player]
	local rs=e.game:GetService("ReplicatedStorage")
	local server=e:require(rs.Shared.Net,"server")
	P.server("Director").calm=true
	for _,w in B.all do B.remove(w) end
	e:join2("Friend")
	e:say2(server.Report,"ready")
	P.run(.6)
	-- any old pine, with room to walk up to it
	local tree
	for _,t in L.trees do if t.cuts==8 and t.root.Y>4 and (not tree or t.key<tree.key) then tree=t end end
	local at=tree.root-P.V.xAxis*4
	P.put(at.X,at.Z)
	P.face(tree.root+P.V.xAxis*7+P.V.yAxis*3)
	local first=P.client("Herd")
	local client=e:require(rs.Shared.Net,"client")
	local listen,receive=client.listen,nil
	e.cx="client"
	local second=e.run(rs.Client.Herd)
	client.listen=function(f) receive=f end
	second.start()
	client.listen=listen
	local tell=server.Tell
	local inbox={}
	server.Tell={
		FireClient=function(_,...) tell:FireClient(...) end,
		FireAllClients=function(_,what,...)
			tell:FireAllClients(what,...)
			if what=="spawn" or what=="struck" then table.insert(inbox,table.pack(what,...)) end
		end,
	}
	local impacts=0
	local function deliver(id)
		e.cx="client"
		for _,msg in inbox do
			if msg[2]~=id then continue end
			if msg[1]=="struck" then
				impacts+=1
				assert(msg[3]=="chest" and msg[4]==tree.way*12 and msg[5]==1.2 and msg[6]=="dead" and msg[7]==false)
			end
			receive(table.unpack(msg,1,msg.n))
		end
		table.clear(inbox)
	end
	for i=1,tree.cuts do assert(L.chop(me,tree.trunk,1)) end
	P.say("fell",tree.way)
	assert(tree.way.X>.2,"away from the cutter")
	P.run(1.35)
	local zombie=B.spawn("fresh","fresh_denim",tree.root+tree.way*7,tree.way,"still")
	P.run(.1)
	deliver(zombie.id)
	local a,b=first.all[zombie.id],second.all[zombie.id]
	assert(a and b and a~=b and not a.down and not b.down)
	P.run(.55)
	deliver(zombie.id)
	server.Tell=tell
	assert(zombie.dead,"missed the tree")
	assert(a.dead and a.down and a.w.pts,"standing on cutter's screen")
	assert(b.dead and b.down and b.w.pts,"standing on friend's screen")
	assert(impacts==1,"one impact for both screens")
	P.say("timber_fall ALL RIGHT")
end
