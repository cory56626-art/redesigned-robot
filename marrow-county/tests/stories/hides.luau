-- What people and animals are made of, for the light to catch on: everybody has it on from the start, a dog keeps it through a
-- change of coat, and it all comes off and goes back on when it's asked to. PART=line: pictures of them, one after another
local process = require("@lune/process")
return function(P)
	local e, V = P.e, P.V
	local Body, Herd, Hides = P.client("Body"), P.client("Herd"), P.client("Hides")
	local People, Brain, Director = P.server("People"), P.server("Brain"), P.server("Director")
	local rs = e.game:GetService("ReplicatedStorage")
	Director.calm = true
	local me = People.all[e.player]
	local line = {
		{ "fresh", "fresh_waitress" }, { "fresh", "fresh_fisher" }, { "resident", "resident_teacher" }, { "crusted", "crusted_miller" }, { "wrack", "wrack_oilskin" },
	}
	local function meet(kind, look, gap)
		for _, w in Brain.all do Brain.remove(w) end
		me.hp, me.bleed = 100, 0
		P.put(-12, 36)
		P.face(V.new(-12, Body.cf.Position.Y - 0.5, 56))
		P.run(0.2)
		local w = Brain.spawn(kind, look, Body.feet + V.new(0, 0, gap or 6), V.new(0, 0, -1), "wander")
		P.run(0.35)
		return w
	end
	if process.env.PART == "line" then
		for _, one in line do
			meet(one[1], one[2])
			P.shot(one[2], 60)
		end
		return
	end
	-- the one it's got on: the right one for its picture, or none at all
	local function on(p)
		local s = p:FindFirstChildOfClass("SurfaceAppearance")
		if s then
			assert(s.Name == string.match(p.TextureID, "%d+"), p.Name .. " has somebody else's on")
			assert(s.ColorMap == p.TextureID, p.Name .. " would look like somebody else in it")
		end
		return s ~= nil
	end
	local function count()
		local with, without = 0, {}
		for _, from in { rs.Kit.People, rs.Beasts, rs.Folk } do
			for _, p in from:GetChildren() do
				if p:IsA("MeshPart") then
					if on(p) then with += 1 else table.insert(without, p.Name) end
				end
			end
		end
		return with, without
	end
	local with, without = count()
	assert(#without == 0, "nothing for " .. table.concat(without, ", "))
	assert(with > 50, "only " .. with)
	local bodies = e.workspace.World.Bodies
	local arms = bodies:FindFirstChild("arms", true)
	assert(arms and on(arms), "your own arms haven't")
	-- one of them, and a dog in every coat it comes in
	local w = meet("fresh", "fresh_waitress")
	local o = Herd.all[w.id]
	assert(o and on(o.mesh), "she hasn't")
	for _, look in { "dog_hound_tan", "dog_shepherd_black", "dog_cur_white", "dog_mastiff_grey" } do
		local d = meet("dog", look, 9)
		local h = Herd.all[d.id]
		assert(h and on(h.mesh), look .. " hasn't")
		assert(#h.mesh:GetChildren() > 0)
	end
	local last = nil
	for _, h in Herd.all do last = h end
	Hides.wear(false, true)
	local n = count()
	assert(n == 0, n .. " still have it on")
	assert(not on(last.mesh) and not on(bodies:FindFirstChild("arms", true)), "it's still on somebody")
	Hides.wear(true, true)
	assert(count() == with and on(last.mesh) and on(bodies:FindFirstChild("arms", true)), "it didn't all go back on")
	-- a phone that can't keep up goes without, but not if you've just asked for it
	local Quality = P.client("Quality")
	Quality.changed:Fire(1)
	P.run(0.2)
	assert(Hides.new and count() == with, "taken off behind your back")
	P.say("ALL RIGHT", with, "of them")
end
