--!strict
-- The light. Late autumn, a lid of cloud, a short dusk. Night is properly dark but never so dark that a phone in a
-- bright room shows nothing: shapes stay, detail goes.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Day = require(Shared:WaitForChild("Day"))
local Hash = require(Shared:WaitForChild("Hash"))
local Weather = require(Shared:WaitForChild("Weather"))
local Body = require(script.Parent.Body)
local Settings = require(script.Parent.Settings)
local Quality = require(script.Parent.Quality)
local WindowLight = require(script.Parent.WindowLight)
local SashLight = require(script.Parent.SashLight)

-- (inside and coast are how far you are into either, 0 to 1. Ambience knows, and says)
-- rain, cloud and wet: how hard it's raining, how far down the sky's come, how wet everything is, all 0 to 1. flash: lightning,
-- just now. wind: which way it's blowing, and how much harder than it usually does
local Sky = { pose = nil :: number?, hour = 17, day = 1, dark = 0, hum = 0.12, inside = 0, coast = 0, rain = 0, cloud = 0, wet = 0, flash = 0, wind = Vector3.zero, shut = 0, doze = 0, used = 0, lift = 0, swell = 0, still = 0, fog = 0 } -- pose: it's this time whatever the clock says (Overlook); lift: how much brighter somebody trying the game out wants it (Command); shut: how much of it's behind something that's over your eyes; doze: and how much behind your own eyelids; used: how used to the dark they've got

type Key = { h: number, sun: number, out: Color3, amb: Color3, air: Color3, decay: Color3, density: number, haze: number, exp: number, sat: number, tint: Color3, cloud: Color3, glare: number }

local function c(r: number, g: number, b: number): Color3
	return Color3.new(r, g, b)
end

-- hours run 5 .. 29 so that a night is one piece
local KEYS: { Key } = {
	{ h = 5, sun = 0.35, out = c(0.085, 0.1, 0.135), amb = c(0.02, 0.024, 0.032), air = c(0.14, 0.17, 0.21), decay = c(0.07, 0.09, 0.12), density = 0.44, haze = 2.2, exp = 0.34, sat = -0.36, tint = c(0.9, 0.96, 1), cloud = c(0.2, 0.23, 0.28), glare = 0 },
	{ h = 6.4, sun = 0.9, out = c(0.23, 0.24, 0.27), amb = c(0.04, 0.044, 0.05), air = c(0.5, 0.52, 0.55), decay = c(0.36, 0.34, 0.36), density = 0.47, haze = 2.9, exp = 0.16, sat = -0.3, tint = c(0.96, 0.98, 1), cloud = c(0.5, 0.52, 0.56), glare = 0 },
	{ h = 9, sun = 1.9, out = c(0.3, 0.32, 0.34), amb = c(0.055, 0.06, 0.065), air = c(0.58, 0.62, 0.65), decay = c(0.38, 0.41, 0.43), density = 0.39, haze = 2.2, exp = 0.05, sat = -0.24, tint = c(0.98, 1, 1), cloud = c(0.66, 0.68, 0.7), glare = 0 },
	{ h = 15.5, sun = 1.9, out = c(0.3, 0.31, 0.33), amb = c(0.055, 0.058, 0.062), air = c(0.57, 0.6, 0.62), decay = c(0.4, 0.4, 0.4), density = 0.39, haze = 2.2, exp = 0.05, sat = -0.22, tint = c(1, 0.995, 0.98), cloud = c(0.64, 0.65, 0.66), glare = 0 },
	{ h = 17.1, sun = 1.35, out = c(0.25, 0.24, 0.24), amb = c(0.045, 0.045, 0.048), air = c(0.53, 0.5, 0.47), decay = c(0.44, 0.36, 0.3), density = 0.42, haze = 2.5, exp = 0.12, sat = -0.2, tint = c(1, 0.97, 0.93), cloud = c(0.56, 0.52, 0.5), glare = 0.1 },
	{ h = 18.1, sun = 0.6, out = c(0.16, 0.165, 0.19), amb = c(0.032, 0.034, 0.04), air = c(0.32, 0.32, 0.36), decay = c(0.24, 0.2, 0.22), density = 0.45, haze = 2.6, exp = 0.24, sat = -0.28, tint = c(0.95, 0.96, 1), cloud = c(0.34, 0.33, 0.37), glare = 0 },
	{ h = 19.2, sun = 0.4, out = c(0.085, 0.1, 0.135), amb = c(0.02, 0.024, 0.032), air = c(0.13, 0.16, 0.2), decay = c(0.06, 0.08, 0.11), density = 0.46, haze = 2.2, exp = 0.36, sat = -0.38, tint = c(0.89, 0.95, 1), cloud = c(0.18, 0.21, 0.26), glare = 0 },
	{ h = 29, sun = 0.35, out = c(0.085, 0.1, 0.135), amb = c(0.02, 0.024, 0.032), air = c(0.14, 0.17, 0.21), decay = c(0.07, 0.09, 0.12), density = 0.44, haze = 2.2, exp = 0.34, sat = -0.36, tint = c(0.9, 0.96, 1), cloud = c(0.2, 0.23, 0.28), glare = 0 },
}

local air: Atmosphere, grade: ColorCorrectionEffect, blur: BlurEffect, clouds: Clouds?
local bloom: BloomEffect?, rays: SunRaysEffect
local contrast = 0.08
local clock, due = 0, 0
local sat, bright = 0, 0
local flames: { [Instance]: { light: PointLight, full: number, seed: number } } = {}
local flick = 0

function Sky.start()
	air = Lighting:WaitForChild("Air", 5) :: Atmosphere
	grade = Lighting:WaitForChild("Grade", 5) :: ColorCorrectionEffect
	blur = Instance.new("BlurEffect")
	blur.Size = 0
	blur.Enabled = false
	blur.Parent = Lighting
	bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	rays = Instance.new("SunRaysEffect")
	rays.Name, rays.Intensity, rays.Spread, rays.Enabled = "Low sun", 0, 0.68, false
	rays.Parent = Lighting
	clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Parent = workspace.Terrain
	local function lit(x: Instance)
		local l = x:FindFirstChildOfClass("PointLight")
		if l then
			flames[x] = { light = l, full = (l:GetAttribute("Full") or 1) :: number, seed = #CollectionService:GetTagged("Flame") * 3.7 + l.Range }
		end
	end
	for _, x in CollectionService:GetTagged("Flame") do
		lit(x)
	end
	CollectionService:GetInstanceAddedSignal("Flame"):Connect(lit)
	CollectionService:GetInstanceRemovedSignal("Flame"):Connect(function(x)
		flames[x] = nil
	end)
end

local function mix(a: number, b: number, k: number): number
	return a + (b - a) * k
end

-- Down by the water there's further to see, and less colour in any of it
local function cold(x: Color3, by: number): Color3
	return Color3.new(x.R * (1 - 0.1 * by), x.G * (1 - 0.01 * by), math.min(1, x.B * (1 + 0.05 * by)))
end

local LIT, WHITE = c(0.5, 0.54, 0.66), c(0.86, 0.9, 1)
local blow = -1

-- A strip of clear sky under the cloud bank. Keep the last direct light warm
-- but let the shade go blue first. The short first evening starts in this light.
local function band(h: number, peak: number, width: number): number
	local k = math.max(0, 1 - math.abs(h - peak) / width)
	return k * k * (3 - 2 * k)
end

local function daylight(a: Key, b: Key, k: number, h: number)
	local low, dark = Sky.cloud, Sky.dark
	local clear = 1 - low
	local day = 1 - dark
	local gold = (band(h, 6.7, 1.5) * 0.78 + band(h, 17.25, 1.45)) * clear
	local blue = (band(h, 5.85, 0.95) + band(h, 18.6, 1.05)) * clear
	local outside = 1 - Sky.inside
	local detail = Quality.index
	local sun = day * clear * outside * (1 - Sky.shut)
	local warmth = gold * (1 - 0.55 * Sky.coast)
	-- Copper on the sunward faces, a cool edge on the shaded sides. Leave
	-- the colour of a torch or a fire alone once the sun is gone.
	Lighting.ColorShift_Top = c(0.24, 0.095, 0.018):Lerp(Color3.new(), 1 - warmth * day)
	Lighting.ColorShift_Bottom = c(0.009, 0.031, 0.064):Lerp(Color3.new(), 1 - (gold + blue) * day)
	local shade = a.out:Lerp(b.out, k):Lerp(c(0.285, 0.328, 0.409), 0.62 * gold)
	shade = shade:Lerp(c(0.115, 0.165, 0.245), 0.38 * blue)
	Lighting.OutdoorAmbient = shade:Lerp(Color3.new(), 0.2 * low * day):Lerp(LIT, 0.72 * Sky.flash)
	Lighting.Brightness = mix(a.sun, b.sun, k) * (1 - 0.42 * low + 0.19 * clear * day + 0.14 * gold) + 1.9 * Sky.flash
	Lighting.ShadowSoftness = 0.26 + 0.37 * low + 0.11 * dark
	Lighting.EnvironmentDiffuseScale = 0.56 + 0.14 * low + 0.04 * dark + 0.11 * gold * day
	Lighting.EnvironmentSpecularScale = 0.62 + 0.28 * Sky.wet + 0.07 * gold
	-- The sun shafts are the engine's occluded ones. No screen overlay at
	-- night, behind a roof, in a storm or when frames are expensive.
	rays.Intensity = (0.013 + 0.046 * gold) * sun * clear
	rays.Enabled = detail >= 3 and rays.Intensity > 0.004
	if bloom then
		bloom.Intensity = (0.19 + 0.1 * dark + 0.04 * Sky.wet) * (1 - 0.65 * Sky.flash)
		bloom.Threshold = 1.63 - 0.29 * dark
		bloom.Size = if detail >= 3 then 24 else 16
	end
	if clouds then
		clouds.Cover = 0.43 + 0.5 * low
		clouds.Density = 0.39 + 0.45 * low
		clouds.Color = cold(a.cloud:Lerp(b.cloud, k), Sky.coast):Lerp(c(0.96, 0.69, 0.46), 0.38 * warmth)
			:Lerp(Color3.new(), 0.3 * low):Lerp(WHITE, 0.8 * Sky.flash)
	end
	if air then
		-- Warm light catches the low mist. At the coast it falls off to pewter.
		air.Color = cold(a.air:Lerp(b.air, k), Sky.coast):Lerp(c(0.86, 0.61, 0.39), 0.26 * warmth)
			:Lerp(c(0.28, 0.36, 0.51), 0.4 * blue):Lerp(c(0.36, 0.4, 0.45), 0.4 * low * day):Lerp(WHITE, 0.34 * Sky.flash)
		air.Decay = cold(a.decay:Lerp(b.decay, k), Sky.coast):Lerp(c(0.57, 0.32, 0.205), 0.52 * warmth):Lerp(LIT, 0.4 * Sky.flash)
		air.Density = (mix(a.density, b.density, k) + 0.018 * Hash.wander(clock * 0.03, 71) - 0.04 * clear * day)
			* (1 - 0.13 * Sky.coast * (1 - Sky.rain)) + 0.035 * Sky.rain
		air.Haze = mix(a.haze, b.haze, k) - 0.38 * clear * day + 0.54 * gold + 1.1 * Sky.rain
		air.Glare = (mix(a.glare, b.glare, k) + 0.16 * gold) * sun
		if Sky.fog > 0.002 then
			-- (out past the buoy it's all there is)
			local f = Sky.fog
			air.Density += (0.84 - air.Density) * f ^ 0.7
			air.Haze += (10 - air.Haze) * f
			air.Glare *= 1 - f
			air.Color = air.Color:Lerp(c(0.72, 0.74, 0.74):Lerp(c(0.1, 0.12, 0.15), dark), f)
			air.Decay = air.Decay:Lerp(c(0.6, 0.63, 0.65):Lerp(c(0.05, 0.06, 0.09), dark), f)
		end
	end
	-- Ease contrast inside. Preserve night silhouettes and the injury grade.
	contrast = 0.08 + 0.027 * sun - 0.021 * Sky.inside * day - 0.032 * gold * day
	sat = mix(a.sat, b.sat, k) + 0.035 * gold - 0.05 * Sky.coast - 0.06 * low * day
	if grade then grade.TintColor = cold(a.tint:Lerp(b.tint, k), 0.3 * Sky.coast) end
	-- The seventh night: it lights the cloud from underneath, and everything's a shape against that
	local s = Sky.swell * dark
	if s > 0.01 then
		s *= 0.94 + 0.06 * Hash.wander(clock * 0.35, 19)
		Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(c(0.25, 0.135, 0.098), 0.8 * s)
		if clouds then
			clouds.Color = clouds.Color:Lerp(c(0.62, 0.23, 0.12), 0.86 * s)
			clouds.Cover += (0.8 - clouds.Cover) * s
		end
		if air then
			air.Color = air.Color:Lerp(c(0.46, 0.19, 0.115), 0.84 * s)
			air.Decay = air.Decay:Lerp(c(0.34, 0.105, 0.055), 0.84 * s)
			air.Haze += 0.7 * s
		end
		sat += 0.2 * s
		if grade then grade.TintColor = grade.TintColor:Lerp(c(1, 0.93, 0.89), 0.7 * s) end
	end
end

function Sky.step(dt: number)
	clock += dt
	local t = workspace:GetServerTimeNow() - ((workspace:GetAttribute("Began") or workspace:GetServerTimeNow()) :: number)
	local was = Sky.flash
	Sky.flash = Weather.lit(t)
	if Sky.flash > 0 or was > 0 then
		due = 0
	end
	local hour, day = Day.at(t)
	hour = Sky.pose or hour
	Sky.hour, Sky.day, Sky.dark, Sky.hum = hour, day, Day.dark(hour), Day.hum(hour)
	due -= dt
	if due <= 0 then
		due = 0.1
		local h = if hour < 5 then hour + 24 else hour
		local a, b = KEYS[1], KEYS[#KEYS]
		for i = 1, #KEYS - 1 do
			if h >= KEYS[i].h and h <= KEYS[i + 1].h then
				a, b = KEYS[i], KEYS[i + 1]
				break
			end
		end
		local k = math.clamp((h - a.h) / math.max(b.h - a.h, 0.01), 0, 1)
		Sky.rain, Sky.cloud, Sky.wet = Weather.rain(t), Weather.cloud(t), Weather.wet(t)
		local low, flash = Sky.cloud, Sky.flash
		-- it gets up ahead of the rain, and comes and goes with it
		local gale = low * (0.55 + 0.45 * Hash.wander(clock * 0.13, 47)) + 0.35 * Sky.rain
		Sky.wind = Vector3.new(0.894, 0, 0.447) * gale
		if math.abs(gale - blow) > 0.08 then
			blow = gale
			workspace.GlobalWind = Vector3.new(6, 0, 3) * (1 + 2.6 * gale)
		end
		Lighting.ClockTime = hour
		Lighting.Ambient = a.amb:Lerp(b.amb, k)
		daylight(a, b, k, hour)
		WindowLight.step(clock, Body.cf, Sky.wet, Sky.dark, Quality.index)
		SashLight.step(Body.cf.Position, 1 - Sky.cloud, Quality.index, Settings.motion > 0)
		-- eyes get used to a dark room
		Lighting.ExposureCompensation = mix(a.exp, b.exp, k) + Settings.bright * 1.1 + 0.28 * Sky.inside * (1 - 0.5 * Sky.dark) + 0.6 * Sky.used * Sky.dark + Sky.lift
	end
	-- an oil flame never sits still
	flick -= dt
	if flick <= 0 then
		flick = 0.05
		for _, f in flames do
			f.light.Brightness = f.full * (0.92 + 0.08 * Hash.wander(clock * 4, f.seed) - 0.22 * math.max(0, Hash.wander(clock * 0.9, f.seed + 5) - 0.6))
		end
	end
	-- how you are changes how you see
	local low = math.clamp((38 - Body.hp) / 38, 0, 1)
	local pulse = low * 0.05 * math.max(0, math.sin(clock * 6))
	-- (the last thing a dry mouth does is take the colour out of everything)
	local wantSat = sat - 0.3 * math.clamp(1 - Body.water_ * 4.5, 0, 1) - 0.55 * low - 0.25 * Body.leaning - 0.35 * Body.daze - 0.7 * Body.dying
	bright += ((-0.05 * low - 0.02 * Body.leaning + 0.12 * math.max(0, Body.pain - 0.4)) - bright) * math.min(1, dt * 8)
	local shut = Sky.shut
	wantSat -= 0.35 * shut
	if grade then
		grade.Saturation = math.clamp(wantSat, -1, 1)
		grade.Contrast = contrast + 0.1 * low + pulse + 0.12 * shut
		grade.Brightness = bright - 0.11 * shut
	end
	local soft = 7 * Sky.doze + 16 * math.max(0, Body.daze - 0.15) + 9 * math.max(0, Body.pain - 0.55) + 14 * Body.dying
	blur.Enabled = soft > 0.4
	if blur.Enabled then
		blur.Size = soft
	end
end

return Sky
