-- Off the edge of something, over something, and down a steep bank: where everybody's feet are when there's nothing under them
--   PART=fall   I run off a ledge nine studs up; then a friend does exactly what I did
--   PART=over   the same, but over a wall
--   PART=water  the same again, but wading out till there's no bottom, and swimming back in
--   PART=bank   every kind of body there is, running down hills
local roblox = require("@lune/roblox")
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local process = require("@lune/process")
	local part = process.env.PART or "fall"
	P.dt = 1 / 60
	local function check(ok, what) P.say((if ok then "right: " else "WRONG: ") .. what) end

	if part == "bank" then
		local storage = e.game:GetService("ReplicatedStorage")
		local Walker = e:require(storage.Shared.Walker, "client")
		local Rig = e:require(storage.Shared.Rig, "client")
		for _, k in { { "fresh", "fresh_denim" }, { "resident", "resident_farmer" }, { "crusted", "crusted_miller" }, { "doorman", "doorman" }, { "person", "survivor_a" } } do
			for _, steep in { 20, 42 } do
				local slope = math.tan(math.rad(steep))
				local function ground(p) return V.new(p.X, p.Z * slope, p.Z), V.new(0, 1, -slope).Unit end
				local n, off, far = 0, 0, 0
				for seed = 1, 3 do
					local pos, vel, toward = V.zero, V.zero, V.new(0, 0, -1)
					local rig = Rig.read(storage.Kit.People[k[2]]:Clone())
					local w = Walker.new(rig, k[1], seed * 977, pos, toward, ground)
					for f = 1, 240 do
						vel = vel:Lerp(toward * 14 * math.cos(math.rad(steep)), 0.1)
						pos += vel / 60
						pos = V.new(pos.X, pos.Z * slope, pos.Z)
						Walker.step(w, 1 / 60, { pos = pos, vel = vel, face = toward, mood = if k[1] == "person" then "person" else "hunt", since = 2, jaw = 0 }, true)
						if f > 40 then
							local least = math.huge
							for _, b in { "FootL", "FootR" } do
								local at = rig.world[rig.index[b]].Position
								least = math.min(least, at.Y - 0.35 - at.Z * slope)
							end
							n += 1
							if least > 0.8 then off += 1 end
							far = math.max(far, least)
						end
					end
				end
				check(off < n * 0.2 and far < 2.8, string.format("%s, running down a hill of %d degrees: neither foot was near the ground in %d frames of %d (%.1f up at the most)", k[1], steep, off, n, far))
			end
		end
		return
	end

	local Body, Others = P.client("Body"), P.client("Others")
	local People, Brain = P.server("People"), P.server("Brain")
	local Net = e:require(e.game:GetService("ReplicatedStorage").Shared.Net, "server")
	P.server("Director").calm = true
	local function clear() for _, w in table.clone(Brain.all) do Brain.remove(w) end end
	P.run(1.5, clear)
	local Tide = P.client("Tide")
	local water = part == "water"
	if water then
		local Sea = e:require(e.game:GetService("ReplicatedStorage").Shared.Sea, "server")
		local when = 0
		while math.abs(Sea.level(when) - 2.4) > 0.12 do when += 5 end
		e.workspace:SetAttribute("Began", e.now + 1000 - when)
		P.run(0.2)
		local z = 230
		while P.Land.inland(340, z) > 5 do z += 1 end
		P.put(340, z)
		Body.yaw, Body.pitch = math.pi, -0.12
		P.run(6, clear) -- the shore's shape gets worked out, a bit at a time
		e:key("W", true)
		for _ = 1, 80 do
			if Body.water < 3 then P.run(0.25, clear) end
		end
	else
		P.put(20, 344)
		-- a bare floor with one thing on it
		for _, d in e.workspace.World:GetDescendants() do
			if d:IsA("BasePart") and math.abs(d.CFrame.X - 20) < 18 and math.abs(d.CFrame.Z - 334) < 14 then
				d.Transparency, d.CanQuery, d.CFrame = 1, false, CF.new(0, -300, 0)
			end
		end
		local base, Z = 0, 335
		for x = 4, 36, 2 do for z = 330, 340, 2 do base = math.max(base, P.Land.height(x, z)) end end
		local function block(size, pos)
			e.cx = "server"
			local p = e.wrap(roblox.Instance.new("Part"))
			p.Anchored, p.CanCollide, p.CanQuery, p.Size, p.CFrame = true, true, true, size, roblox.CFrame.new(pos.X, pos.Y, pos.Z)
			p.Parent = e.workspace
		end
		block(V.new(44, 1, 7), V.new(20, base - 0.5, Z))
		if part == "fall" then
			block(V.new(10, 9, 6), V.new(11, base + 4.5, Z))
			P.put(9, Z, base + 9.1)
		else
			block(V.new(1, 3.4, 6), V.new(16.5, base + 1.7, Z))
			P.put(14, Z, base + 0.1)
		end
		Body.yaw, Body.pitch = -math.pi / 2, -0.3
	end
	P.run(if water then 0 else 1)
	local mate = e:join2("Friend")
	local tape, last = {}, nil
	e.toMate = function(name, _, what) if name == "Crew" and typeof(what) == "buffer" then last = what end end
	e:say2(Net.Report, "ready")
	P.run(0.6, clear)
	local me, other = People.all[e.player], People.all[mate]
	local before, quick = nil, 0 -- how fast my own eyes went up as my feet found the bottom
	local function mine()
		clear()
		me.hp, me.cold = 100, 0
		if part == "fall" then
			e:key("W", true)
		elseif part == "over" then
			e:key("Space", #tape > 18 and #tape < 24)
		end
		local up = e.workspace.CurrentCamera.CFrame.Y
		if before and water and Body.water > 3 then quick = math.max(quick, (up - before) * 60) end
		before = up
		table.insert(tape, { root = e.player.Character.HumanoidRootPart.CFrame, what = last, swims = Body.swimming })
		last = nil
	end
	if water then
		local function till(what, secs) for _ = 1, secs * 10 do if not what() then P.run(0.1, mine) end end end
		till(function() return Body.swimming end, 12)
		P.run(1.5, mine)
		P.run(0.7, function()
			Body.yaw = math.max(0, Body.yaw - math.pi / 40)
			mine()
		end)
		till(function() return not Body.swimming end, 12)
		P.run(1.5, mine)
	else
		P.run(2, mine)
	end
	e:key("W", false)
	if water then
		local swam = 0
		for _, r in tape do if r.swims then swam += 1 end end
		check(swam > 60 and not tape[#tape].swims, string.format("I swam, and stood up again: %d frames of %d", swam, #tape))
		check(quick < 8, string.format("my own eyes went up at %.1f studs a second as my feet found the bottom", quick))
	else
		local got = (tape[#tape].root.Position - tape[1].root.Position).Magnitude
		check(#tape > 100 and got > 3, string.format("I got from one side to the other: %.0f studs, in %d frames", got, #tape))
	end

	-- and now them, while I watch from the side
	if water then P.put(353, tape[60].root.Position.Z) else P.put(18, 345.5) end
	Body.yaw, Body.pitch = if water then math.pi / 2 else 0, 0.02
	local i, far, n, jump = 1, 0, 0, 0
	local dry, leapt = 0, 0 -- how far out of the water they'd come by the end of it, and at the most
	local q = {}
	local function each()
		clear()
		me.hp, other.hp, me.cold, other.cold = 100, 100, 0, 0
		local r = tape[math.min(i, #tape)]
		if r.what then e:say2(Net.Crew, r.what) end
		other.root.CFrame = r.root
		local m = Others.all[mate]
		if not m or i < 2 then return end
		local ix, wd = m.w.rig.index, m.w.rig.world
		far = math.max(far, math.abs(math.min(wd[ix.FootL].Position.Y, wd[ix.FootR].Position.Y) - 0.35 - m.pos.Y))
		dry = wd[ix.Head].Position.Y - m.pos.Y
		leapt = math.max(leapt, dry)
		for _, b in { "HandL", "HandR", "FootL", "FootR", "Head", "Pelvis" } do
			local p = wd[ix[b]].Position
			local s = q[b] or {}
			q[b] = s
			if s.p then
				local d = math.min((p - s.p).Magnitude, (p - m.pos - s.rel).Magnitude)
				if s.hold and d < s.hold * 0.45 and s.before < s.hold * 0.45 then
					n += 1
					jump = math.max(jump, s.hold)
				end
				s.hold = nil
				if d > 0.35 then s.hold, s.before = d, s.d or 0 end
				s.d = d
			end
			s.p, s.rel = p, p - m.pos
		end
	end
	P.run(1.2, each)
	for f = 2, #tape do
		i = f
		P.run(1 / 60, each)
	end
	P.run(0.5, each)
	local what = if water then "in and out of the sea" elseif part == "fall" then "falling off a ledge" else "getting over a wall"
	if water then
		check(leapt < dry + 0.7, string.format("%s: a friend's head was %.1f over where they stood at the most, and %.1f once they were stood still", what, leapt, dry))
	else
		check(far < 1.4, string.format("%s: a friend's lowest foot was %.2f from where they really were at the most", what, far))
	end
	check(n == 0, string.format("%s: a bit of a friend was suddenly somewhere else %d times (%.2f the furthest)", what, n, jump))
end
