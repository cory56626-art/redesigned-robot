-- What isn't fastened down: chairs that go over when you come through at a run, and don't when you walk; lanterns that swing with their
-- light; glass in shards and boards in splinters. PART=look: pictures
local process = require("@lune/process")
return function(P)
	local e, V, CF = P.e, P.V, require("@lune/roblox").CFrame
	local Body, Loose, Fx, Street, Quality, Hands = P.client("Body"), P.client("Loose"), P.client("Fx"), P.client("Street"), P.client("Quality"), P.client("Hands")
	local People, Director, Noise = P.server("People"), P.server("Director"), P.server("Noise")
	local Surfaces = e:require(e.game:GetService("ReplicatedStorage").Shared.Surfaces, "client")
	Director.calm = true
	local function mine(f, ...) -- as if this screen had done it
		local was = e.cx
		e.cx = "client"
		local r = f(...)
		e.cx = was
		return r
	end
	local me = People.all[e.player]
	local kinds, n = {}, 0
	for _, q in Loose.all do
		n += 1
		kinds[q.from.Name] = (kinds[q.from.Name] or 0) + 1
		assert(not q.from:HasTag("Use"), q.from.Name .. " has a use")
	end
	local list = {}
	for k, c in kinds do table.insert(list, k .. " " .. c) end
	P.say(n, "loose:", table.concat(list, ", "))
	assert(n > 30, "hardly anything's loose")

	local function off() for _, k in { "W", "LeftShift" } do e:key(k, false) end end
	-- somewhere to come at it from, with nothing in the way
	local function clear(q, far)
		for i = 0, 15 do
			local a = i * math.pi / 8
			local way = V.new(math.cos(a), 0, math.sin(a))
			local from = q.at + way * far
			local ok = true
			for _, up in { 0.6, 2 } do
				local hit = Body.cast(from + V.new(0, up, 0), -way * (far - q.r - 0.4))
				if hit then ok = false end
			end
			local Nav = e:require(e.game:GetService("ReplicatedStorage").Shared.Nav, "server")
			if ok and Nav.cell(V.new(from.X, 14, from.Z)) > 0 and Nav.cell(V.new(from.X, 14, from.Z)) == Nav.cell(V.new(q.at.X, 14, q.at.Z)) then return from end
		end
		return nil
	end
	local function go(q, from, run, secs)
		me.hp, me.bleed = 100, 0
		off()
		P.put(from.X, from.Z) P.run(0.3)
		P.face(V.new(q.at.X, Body.cf.Position.Y, q.at.Z))
		P.run(0.3)
		e:key("W", true)
		if run then e:key("LeftShift", true) end
		for _ = 1, secs * 20 do
			P.run(0.05)
			if q.mine then break end
		end
		off()
	end
	local chairs = {}
	for _, q in Loose.all do
		if string.find(q.from.Name, "chair") and q.block and q.at.Y > 12 and #chairs < 40 then
			local from = clear(q, 7)
			if from then table.insert(chairs, { q = q, from = from }) end
		end
	end
	P.say(#chairs, "chairs with room to run at them")
	assert(#chairs >= 3, "there's nowhere to try it")
	if process.env.PART == "look" then
		local c = chairs[1]
		P.put(c.from.X, c.from.Z) P.face(c.q.at) P.run(0.5) P.shot("a chair", 60)
		local at = Body.cf * CF.new(0, 0, -5)
		mine(Fx.pane, at, V.new(3, 4, 0.1), V.new(0, 0, 0)) P.run(0.12) P.shot("a pane going", 60) P.run(1.5) P.face(c.q.at - V.new(0, 1, 0)) P.shot("and on the floor", 60)
		mine(Fx.fall, nil, V.new(5, 0.9, 0.23), at, V.zero, true) P.shot("a board, broken", 60)
		P.client("Sky").pose = 21.5
		for _, x in e.game:GetService("CollectionService"):GetTagged("Sways") do
			if x.Name == "lantern" or x.Name == "stoplight" then
				local at, out = x.CFrame.Position, x.CFrame.LookVector * -1
				local s = V.new(out.Z, 0, -out.X)
				P.put(at.X + out.X * 5 + s.X * 7, at.Z + out.Z * 5 + s.Z * 7) P.run(0.3)
				P.face(at - V.new(0, 1.5, 0)) P.run(0.3)
				P.shot(x.Name, 100)
			end
		end
		return
	end

	-- at a walk it stays where it is; at a run it goes over, and is heard
	local heard = {}
	local emit = Noise.emit
	Noise.emit = function(at, level, carry, who, kind) heard[kind] = math.max(heard[kind] or 0, level) return emit(at, level, carry, who, kind) end
	local one = chairs[1]
	go(one.q, one.from, false, 2)
	assert(one.q.mine == nil, "it went over, and you only walked into it")
	heard = {}
	go(one.q, one.from, true, 2)
	local q = one.q
	P.say("ran at", q.from.Name, "speed", Body.speed)
	assert(q.mine, "you ran at a chair and it stood there")
	assert(q.from.Transparency == 1 and not q.block.CanCollide, "there's still one standing")
	assert(not q.mine.Anchored and q.mine.CanCollide and not q.mine.CanQuery, "it isn't falling")
	assert(q.mine.AssemblyLinearVelocity.Magnitude > 2 and q.mine.AssemblyAngularVelocity.Magnitude > 0.5, "it isn't going anywhere")
	assert(not q.mine:HasTag("Use") and q.mine.Name == "Knocked", "it's still furniture")
	P.run(0.3)
	assert((heard.item or 0) >= 50 and heard.item <= 60, "nobody'd hear that: " .. tostring(heard.item))
	P.run(8)
	assert(q.mine.Anchored and not q.moving, "it never lay still")

	-- shoved, and struck
	local two, three = chairs[2], chairs[3]
	me.hp = 100
	P.put(two.from.X, two.from.Z) P.run(0.2)
	local d = (two.from - two.q.at).Unit
	P.put(two.q.at.X + d.X * (two.q.r + 2), two.q.at.Z + d.Z * (two.q.r + 2)) P.run(0.2)
	P.face(two.q.at) P.run(0.2)
	mine(Hands.shove) P.run(0.5)
	assert(two.q.mine, "you shoved a chair and it stood there")
	P.put(three.from.X, three.from.Z) P.run(0.6)
	mine(Fx.impact, three.q.at + V.new(three.q.r, 0.6, 0), V.new(1, 0, 0), Surfaces.all.wood, 1) P.run(0.1)
	assert(three.q.mine and three.q.mine.AssemblyLinearVelocity.X < -1, "you hit a chair and it stood there")

	-- what's got a lamp on it stays put, and so does what's out of the way
	local lamp = nil
	for _, x in Loose.all do
		if x.from.Name == "stool" and (x.at - e.workspace.World.Dress:FindFirstChild("oillamp").CFrame.Position).Magnitude < 4 then lamp = x end
	end
	assert(lamp, "where's the stool with the lamp on it?")
	P.put(lamp.at.X, lamp.at.Z + 6) P.run(0.6)
	mine(Fx.impact, lamp.at + V.new(0, 0.3, lamp.r), V.new(0, 0, 1), Surfaces.all.wood, 1) P.run(0.1)
	assert(lamp.mine == nil and lamp.from.Transparency == 0, "the lamp's left standing on nothing")

	-- never too many at once
	Quality.index = 1 P.run(8)
	local many = 0
	for _, x in Loose.all do
		if x.moving then many += 1 end
	end
	assert(many == 0, many .. " still going")
	Quality.index = 5

	-- put back
	mine(Loose.wear, false) P.run(0.2)
	for _, x in Loose.all do
		assert(x.mine == nil and x.from.Transparency == 0 and (x.block == nil or x.block.CanCollide), x.from.Name .. " wasn't put back")
	end
	go(one.q, one.from, true, 1.5)
	assert(one.q.mine == nil, "it's off, and a chair went over")
	mine(Loose.wear, true)

	-- lanterns: the flame stays in the glass, and it hangs from where it hangs
	local CS = e.game:GetService("CollectionService")
	local lit, dead = {}, 0
	for _, x in CS:GetTagged("Sways") do
		if x.Name == "lantern" then
			local flame = nil
			for _, y in CS:GetTagged("Sways") do
				if y.Name == "Flame" and (y.CFrame.Position - x.CFrame.Position).Magnitude < 2 then flame = y end
			end
			if flame then table.insert(lit, { lantern = x, flame = flame }) else dead += 1 end
		end
	end
	P.say(#lit, "lanterns lit,", dead, "not")
	assert(#lit == 3 and dead == 2, "somebody's been at the lanterns")
	for _, l in lit do
		local at = l.lantern.CFrame.Position
		P.put(at.X + 3, at.Z + 3) P.run(0.4)
		local hook = l.lantern:GetAttribute("Hinge")
		local home, gap = l.lantern.CFrame * hook, l.lantern.CFrame:PointToObjectSpace(l.flame.CFrame.Position)
		mine(Street.knock, l.lantern.CFrame.Position, 1)
		local most = 0
		for _ = 1, 40 do
			P.run(0.04)
			most = math.max(most, (l.lantern.CFrame.Position - at).Magnitude)
			assert((l.lantern.CFrame * hook - home).Magnitude < 0.01, "it's come off its hook")
			assert((l.lantern.CFrame:PointToObjectSpace(l.flame.CFrame.Position) - gap).Magnitude < 0.02, "the flame's not in it")
		end
		P.say("a lantern at", at, "swings", most)
		assert(most > 0.15, "it doesn't swing")
		assert(Body.cast(at, V.new(0, -12, 0)), "there's no ground under it")
		local wall = l.lantern.CFrame:VectorToWorldSpace(V.new(0, 0, -1))
		local hit = Body.cast(at + V.new(0, 0.8, 0), wall * 3.4)
		assert(hit, "it isn't fixed to anything")
	end

	-- glass, and boards
	mine(Fx.pane, Body.cf * CF.new(0, 0, -6), V.new(3, 4, 0.1), V.new(0, 0, 0)) P.run(0.1)
	local shards = 0
	for _, x in e.workspace.Fx:GetChildren() do
		if x.ClassName == "WedgePart" and x.CFrame.Position.Y > -100 then
			shards += 1
			assert(x.Size.X < 0.06, "that's not a shard")
		end
	end
	assert(shards > 10, shards .. " shards")
	local old = {} -- (somebody may have been at the windows already)
	for _, x in e.workspace.Fx:GetChildren() do old[x] = true end
	mine(Fx.fall, nil, V.new(5, 0.9, 0.23), Body.cf * CF.new(0, 0, -4), V.zero, true)
	local halves = 0
	for _, x in e.workspace.Fx:GetChildren() do
		if not old[x] and x.Name == "Loose" and x:FindFirstChild("Splinter") then
			halves += 1
			for _, s in x:GetChildren() do
				if s.Name == "Splinter" then
					local c = x.CFrame:PointToObjectSpace(s.CFrame.Position)
					assert(math.abs(math.abs(c.X) - x.Size.X / 2 - s.Size.Z / 2) < 0.02, "a splinter's nowhere near the break")
					assert(math.abs(c.Y) < x.Size.Y / 2 and math.abs(s.Size.X) <= x.Size.Z, "it's bigger than the board")
					local tip = x.CFrame:VectorToObjectSpace(s.CFrame.LookVector)
					assert(tip.X * c.X > 0, "it's the wrong way round")
				end
			end
		end
	end
	assert(halves == 2, halves .. " halves")
	P.say("ALL RIGHT")
end
