-- Late light at the creek, a storm at the farmhouse and the wet walk past
-- the lamps in Tallow. No need to wait for the next bout of weather.
local R = require("@lune/roblox")
return function(P)
	local e, V, CF = P.e, P.V, R.CFrame
	local light, tags = e.game:GetService("Lighting"), e.game:GetService("CollectionService")
	local Day = e:require(e.game:GetService("ReplicatedStorage").Shared.Day, "server")
	local director, brain = P.server("Director"), P.server("Brain")
	local sky, quality = P.client("Sky"), P.client("Quality")
	local settings = P.client("Settings")
	local water = e.terrain
	director.calm = true
	for _, w in brain.all do brain.remove(w) end
	local function at(t)
		director.began = e.now + 1000 - t
		e.workspace:SetAttribute("Began", director.began)
		P.run(0.52)
	end
	local function pieces(name)
		local result = {}
		for _, p in e.camera:GetChildren() do
			if p.Name == name then
				assert(p.Anchored and not p.CanTouch and not p.CanCollide and not p.CanQuery and not p.CastShadow)
				table.insert(result, p)
			end
		end
		return result
	end
	local function record(s)
		P.say(string.format("%s: %.2f direct, %.2f shadow, %.2f sky, %.2f haze, %.2f reflection, %.2f wave",
			s, light.Brightness, light.ShadowSoftness, water.Clouds.Cover, light.Air.Haze, water.WaterReflectance, water.WaterWaveSize))
	end

	quality.index = 4
	P.put(60, 250)
	at(Day.when(2, 12))
	local noon, clear, inland = light.Brightness, light.ShadowSoftness, water.WaterReflectance
	local beams = light["Low sun"]
	local noonRay = beams.Intensity
	record("creek")
	assert(beams.Enabled and noon > 2 and water.WaterTransparency > 0.6)
	at(30)
	record("late light")
	assert(beams.Enabled and beams.Intensity > noonRay and light.Air.Glare > 0)
	settings.bright = 0.55
	P.run(0.22)
	assert(light.ExposureCompensation > 0.59)
	settings.bright = 0
	at(385)
	record("night")
	assert(not beams.Enabled and light.Brightness < 0.5 and light.OutdoorAmbient.B > 0.11)
	at(510)
	record("storm")
	assert(sky.wet > 0.5 and light.ShadowSoftness > clear + 0.15 and water.Clouds.Cover > 0.65)
	assert(water.WaterReflectance < inland and water.WaterWaveSize > 0.06)

	P.put(-14.6, 11.2, 10.4)
	P.run(0.65) -- let the camera settle after crossing the map
	local closest, distance = nil, 10
	for _, p in tags:GetTagged("Pane") do
		local d = (p.Position - e.camera.CFrame.Position).Magnitude
		if d < distance then closest, distance = p, d end
	end
	assert(closest)
	P.face(closest.Position)
	P.run(0.9)
	local lenses = pieces("Bead")
	P.say("lenses", #lenses, "distance", distance, "quality", quality.index)
	assert(#lenses > 0 and #lenses <= 14 and lenses[1].Material == R.Enum.Material.Glass)
	assert(closest.Material == R.Enum.Material.SmoothPlastic and closest:FindFirstChildOfClass("Texture"))
	local windows = P.client("WindowLight")
	local function angle(x,z)
		local cf = CF.lookAt(closest.CFrame * V.new(x, 0, z), closest.Position)
		windows.step(99, cf, 1, 0, 4)
		return closest.Reflectance
	end
	e.cx = "client"
	local straight, across = angle(0,4), angle(4,0.4)
	P.say("pane straight / grazing", straight, across)
	assert(across > straight + 0.1)
	quality.index = 1
	P.run(0.25)
	assert(#pieces("Bead") == 0)
	quality.index = 4
	P.run(0.25)
	assert(#pieces("Bead") > 0)
	local broken = closest.CFrame
	closest:Destroy()
	P.run(0.25)
	for _,p in pieces("Bead") do
		assert(math.abs(broken:PointToObjectSpace(p.CFrame.Position).Z) > 0.1, "drop left on broken pane")
	end
	P.put(437, -3)
	P.face(V.new(437, 21, -29.8))
	P.run(2.5)
	at(523)
	local glints = pieces("Lamp reflection")
	P.say("reflections", #glints, "camera", e.camera.CFrame.Position, "street", sky.wet, sky.inside)
	assert(#glints > 0 and #glints <= 3)
	for _, p in glints do
		assert(not p.SurfaceGui.AlwaysOnTop and p.CFrame.UpVector.Y > 0.98)
	end
	quality.index = 1
	P.run(0.2)
	assert(#pieces("Lamp reflection") == 0)
	quality.index = 4
	at(30)
	assert(#pieces("Lamp reflection") == 0 and #pieces("Bead") == 0)
	P.put(478, 292)
	at(Day.when(2, 12))
	record("coast")
	assert(water.WaterReflectance > inland + 0.08 and water.WaterWaveSize > 0.2)
	assert(water.WaterTransparency < 0.5 and water.WaterColor.B > water.WaterColor.R)
	P.say("afterglow ALL RIGHT")
end
