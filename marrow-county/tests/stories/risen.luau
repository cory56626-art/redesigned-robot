-- a friend goes down with a crowbar in their hand and nobody gets them up, and what gets up instead still has it
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local Body, Herd = P.client("Body"), P.client("Herd")
	local People, Brain, Director = P.server("People"), P.server("Brain"), P.server("Director")
	local Net = e:require(e.game:GetService("ReplicatedStorage").Shared.Net, "server")
	Director.calm = true
	for _, w in Brain.all do Brain.remove(w) end
	P.put(12, 176)
	local mate = e:join2("Friend")
	e:say2(Net.Report, "ready")
	P.run(0.5)
	local other = People.all[mate]
	local function floor(x, z) return V.new(x, P.Land.height(x, z), z) end
	local at = floor(11, 166)
	other.root.CFrame = CF.new(at + V.new(0, 2.95, 0)) * CF.Angles(0, math.pi, 0)
	People.give(other, "crowbar", 1, 1)
	P.face(at + V.new(0, 2.5, 0))
	P.run(1)
	P.shot("alive", 70)
	other.bornAt = -100
	e.cx = "server"
	People.hurt(other, 200, at + V.new(4, 0, -3), "claw")
	P.run(0.35)
	P.shot("falling", 70)
	P.say("down:", other.down, "with", other.left, "s to go")
	other.left = 0.4 -- and time runs out
	P.run(1.5)
	P.say("gone:", not other.alive)
	P.face(at + V.new(0, 0.6, 0))
	P.run(0.1)
	P.shot("down", 70)
	P.run(5.2)
	P.shot("still down", 70)
	local w
	for _, x in Brain.all do w = x end
	P.say("what's there", w and w.look, w and w.state, "holding", w and w.held)
	P.put(11.5, 171.5)
	P.face(at + V.new(0, 1.8, 0))
	while w.state == "down" do P.run(1 / 30) end
	for i = 1, 12 do P.shot(string.format("rising %.2f s", (i - 1) * 0.15), 40) P.run(0.15) end
	P.face(at + V.new(0, 3, 0))
	for i = 1, 5 do
		P.run(0.3)
		local o = Herd.all[w.id]
		if o then P.face(o.pos + V.new(0, 3.5, 0)) end
		P.run(0.05)
		P.shot("coming " .. i, 70)
	end
	-- and put down again, it lets go of what it had
	local items = #e.workspace.World.Items:GetChildren()
	e.cx = "server"
	Brain.struck(w, "head", 999, V.new(0, 0, -20), 30, e.player)
	Net.Tell:FireAllClients("struck", w.id, "head", V.new(0, 0, -20), 1, "dead", false, e.player)
	P.run(1.5)
	local o = Herd.all[w.id]
	P.say("dead", w.dead, "still in its hand", o and o.tool ~= nil, "things lying about", items, "->", #e.workspace.World.Items:GetChildren())
	P.shot("dead again", 70)
end
