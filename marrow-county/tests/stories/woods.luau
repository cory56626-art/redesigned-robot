-- What grows. PART=switch: the plain trees and back; felling one that's as it is now; and what comes up round your feet, and
-- where it doesn't. Otherwise it's pictures: under the pines, along the road, the yard, and the woods at dusk
return function(P)
	local V, e = P.V, P.e
	local rs = e.game:GetService("ReplicatedStorage")
	local Trees, Under, Body, Quality = P.client("Trees"), P.client("Undergrowth"), P.client("Body"), P.client("Quality")
	P.server("Brain").still = true
	P.server("Director").calm = true
	local plants = e.workspace.World.Plants
	local names = {}
	for _, d in rs.Woods:GetChildren() do names[d.MeshId] = "new" end
	for _, d in rs.Woods:GetChildren() do names[rs.Kit.Props:FindFirstChild(d.Name).MeshId] = "plain" end
	local function count()
		local n = { new = 0, plain = 0 }
		for _, p in plants:GetChildren() do
			local is = names[p.MeshId]
			if is then
				n[is] += 1
				assert((p:FindFirstChildOfClass("SurfaceAppearance") ~= nil) == (is == "new"), p.Name .. ": the wrong skin on it")
			end
		end
		return n
	end
	if require("@lune/process").env.PART == "switch" then
		for _, d in rs.Woods:GetChildren() do
			local was = rs.Kit.Props:FindFirstChild(d.Name)
			assert((was.Size - d.Size).Magnitude < 0.03, d.Name .. " isn't the size it was: " .. tostring(was.Size - d.Size))
		end
		P.put(4, 150) P.run(1.5)
		local n = count()
		P.say("GROWN", n.new, n.plain, "UNDERFOOT", Under.shown)
		assert(n.new > 1000 and n.plain == 0, "they aren't all the new ones")
		assert(Under.shown > 5, "nothing underfoot")
		Trees.wear(false, true) P.run(2)
		n = count()
		assert(n.new == 0 and n.plain > 1000, "they didn't all go back: " .. n.new)
		assert(Under.shown == 0, "there's still something underfoot")
		Trees.wear(true, true) P.run(2)
		n = count()
		assert(n.plain == 0, "they didn't all come round again: " .. n.plain)
		assert(Under.shown > 5, "nothing underfoot the second time")
		-- walking about: it goes with you, and there's never much of it
		local most = 0
		for i = 1, 8 do
			P.put(4 + i * 6, 150 + i * 9) P.run(0.8)
			most = math.max(most, Under.shown)
			for _, p in e.workspace.Undergrowth:GetChildren() do
				local d = (p.CFrame.Position - Body.cf.Position) * V.new(1, 0, 1)
				assert(d.Magnitude < 40, "left behind: " .. d.Magnitude)
				assert(not p.CanQuery and not p.CanCollide, "it's in the way")
			end
		end
		P.say("MOST UNDERFOOT", most, "AT LEVEL", Quality.index)
		assert(most < 230, "too much of it: " .. most)
		-- indoors, and on the road
		P.put(0, 4) P.run(1.5)
		for _, p in e.workspace.Undergrowth:GetChildren() do
			local at = p.CFrame.Position
			local over = Body.cast(at + V.new(0, 0.4, 0), V.new(0, 30, 0))
			assert(not over, "something growing under a roof, at " .. tostring(at))
		end
		P.say("BY THE HOUSE", Under.shown)
		P.put(440, -20) P.run(1.5)
		P.say("ON MAIN STREET", Under.shown)
		-- a device that can't keep up; and one whose owner's said what they want
		Trees.wear(true) P.run(0.2)
		Quality.index = 1 Quality.changed:Fire(1) P.run(1.5)
		assert(count().plain == 0, "it was changed back behind somebody's back")
		assert(Under.shown == 0, "still growing on something that can't keep up")
		P.say("ALL RIGHT")
		return
	end
	for _, s in { { "under the pines", 30, 150, V.new(48, 6, 172) }, { "along the road", 8, 210, V.new(8, 7, 250) }, { "the yard", -20, 40, V.new(0, 5, 10) }, { "the wood's edge", -44, 60, V.new(-70, 8, 78) }, { "looking up", 40, 180, V.new(48, 40, 196) }, { "a young one, close to", 24, 128, V.new(34, 5, 138) } } do
		P.put(s[2], s[3])
		local eye = Body.cf.Position
		P.face(V.new(s[4].X, eye.Y - 3 + s[4].Y, s[4].Z))
		P.run(1.6)
		P.shot(s[1])
	end
end
