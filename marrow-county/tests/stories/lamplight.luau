-- The farmhouse at a few hours of the day. The checks run on touch too.
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local director, brain = P.server("Director"), P.server("Brain")
	local quality, settings = P.client("Quality"), P.client("Settings")
	local lamp = P.client("Lamplight")
	local windows = P.client("Doors").list
	local light = e.game:GetService("Lighting")
	local world = e.workspace.World
	local function time(t)
		director.began = e.now + 1000 - t
		e.workspace:SetAttribute("Began", director.began)
		P.run(0.75)
	end
	local function patches()
		local n, dust = 0, 0
		for _, p in e.camera:GetChildren() do
			if p.Name == "Window spill" then
				assert(p.Anchored and not p.CanCollide and not p.CanTouch and not p.CanQuery)
				assert(p.Skylight.Brightness > 0 and p.Skylight.Range <= 17)
				n += 1
				if p["Sun dust"].Enabled then dust += 1 end
			end
		end
		return n, dust
	end
	director.calm = true
	for _, w in brain.all do brain.remove(w) end
	P.put(-9, 9, 10.4)
	quality.index = 4
	settings.motion = 1
	time(25)
	local n, dust = patches()
	P.say("farmhouse late light", n, dust)
	assert(n > 0 and n <= 2 and dust > 0)
	assert(light.ColorShift_Top.R > 0.15 and light.ColorShift_Bottom.B > 0.03)
	settings.motion = 0
	P.run(0.25)
	local _, still = patches()
	assert(still == 0)
	local boards = {}
	for _, w in windows do
		if w.house == 1 and w.kind == "window" then
			boards[w.model] = w.model:GetAttribute("Boards") or 0
			w.model:SetAttribute("Boards", 2)
		end
	end
	P.run(0.3)
	assert(patches() == 0, "light came through boards")
	for w, count in boards do w:SetAttribute("Boards", count) end
	quality.index = 2
	P.run(0.35)
	assert(patches() == 1)
	quality.index = 1
	P.run(0.3)
	assert(patches() == 0)
	quality.index = 4
	time(390)
	assert(patches() == 0 and light.ColorShift_Top.R < 0.001)

	-- Aim squarely at the wall between two front windows.
	e.cx = "client"
	local a, b = world.Bodies.Lamp, world.Bodies["Reflected light"]
	local function aim(from, at)
		local cf = CF.lookAt(from, at)
		for i = 1, 20 do lamp.step(cf, 1, 1/30) end
	end
	local air = V.new(0,100,0)
	aim(air, air + V.yAxis + V.xAxis)
	local far = a.Reflector.Brightness + a.Filament.Brightness
	assert(not b.Bounce.Enabled and a.Filament.Enabled and a.Filament.Angle < a.Reflector.Angle)
	aim(V.new(-11,18,12), V.new(-11,18,15))
	local near = a.Reflector.Brightness + a.Filament.Brightness
	P.say("torch far and near", far, near, "bounce", b.Bounce.Brightness)
	assert(near < far * 0.7 and b.Bounce.Enabled and b.Bounce.Brightness > 0)
	assert(b.CFrame.LookVector.Z < -0.8)
	aim(V.new(-14.6,18,12), V.new(-14.6,18,15))
	assert(not b.Bounce.Enabled, "glass should transmit")
	quality.index = 1
	aim(V.new(-11,18,12), V.new(-11,18,15))
	assert(a.Reflector.Enabled and not a.Filament.Enabled and not b.Bounce.Enabled)
	lamp.step(nil, 0, 1/30)
	for _, node in {a,b} do
		for _, l in node:GetChildren() do
			if l:IsA("Light") then assert(not l.Enabled and l.Brightness == 0) end
		end
	end
	-- Wind has a separate budget for small growth. No sliding roots.
	P.put(-27, 85)
	P.run(2.3)
	assert(patches() == 0)
	local roots = {}
	for _, p in world.Plants:GetChildren() do
		if p.Name=="tuft" or p.Name=="fern" or p.Name=="thicket" then
			if (p.CFrame.Position-e.camera.CFrame.Position).Magnitude < 40 then roots[p]=p.CFrame end
		end
	end
	quality.index = 4
	settings.motion = 1
	time(510)
	P.run(1.5)
	local count = 0
	for p, cf in roots do
		if p.CastShadow then
			local base = V.new(0,-p.Size.Y/2,0)
			assert((cf*base-p.CFrame*base).Magnitude < 0.005)
			if (cf.UpVector - p.CFrame.UpVector).Magnitude > 0.001 then count += 1 end
		end
	end
	P.say("moving understory", count)
	assert(count > 0 and count <= 18)
	quality.index = 1
	P.run(2.35)
	for p, cf in roots do
		assert(not p.CastShadow and (p.CFrame.UpVector-cf.UpVector).Magnitude < 0.001)
	end
	P.say("lamplight ALL RIGHT")
end
