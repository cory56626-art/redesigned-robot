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

-- (inside and coast are how far you are into either, 0 to 1. Ambience knows, and says)
-- rain, cloud and wet: how hard it's raining, how far down the sky's come, how wet everything is, all 0 to 1. flash: lightning,
-- just now. wind: which way it's blowing, and how much harder than it usually does
local Sky = { hour = 17, day = 1, dark = 0, hum = 0.12, inside = 0, coast = 0, rain = 0, cloud = 0, wet = 0, flash = 0, wind = Vector3.zero, shut = 0, doze = 0, used = 0, lift = 0 } -- lift: how much brighter somebody trying the game out wants it (Command); shut: how much of it's behind something that's over your eyes; doze: and how much behind your own eyelids; used: how used to the dark they've got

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
	clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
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
local shine, blow = 0, -1

function Sky.step(dt: number)
	clock += dt
	local t = workspace:GetServerTimeNow() - ((workspace:GetAttribute("Began") or workspace:GetServerTimeNow()) :: number)
	local was = Sky.flash
	Sky.flash = Weather.lit(t)
	if Sky.flash > 0 or was > 0 then
		due = 0
	end
	local hour, day = Day.at(t)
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
		Lighting.Brightness = mix(a.sun, b.sun, k) * (1 - 0.42 * low) + 1.9 * flash
		Lighting.OutdoorAmbient = a.out:Lerp(b.out, k):Lerp(Color3.new(), 0.2 * low * (1 - Sky.dark)):Lerp(LIT, 0.72 * flash)
		Lighting.Ambient = a.amb:Lerp(b.amb, k)
		-- wet, it all has a sheen on it
		if math.abs(Sky.wet - shine) > 0.03 then
			shine = Sky.wet
			Lighting.EnvironmentSpecularScale = 0.5 + 0.5 * shine
		end
		-- eyes get used to a dark room
		Lighting.ExposureCompensation = mix(a.exp, b.exp, k) + Settings.bright * 1.1 + 0.28 * Sky.inside * (1 - 0.5 * Sky.dark) + 0.6 * Sky.used * Sky.dark + Sky.lift
		if air then
			-- (rain takes the colour out of the distance, and then the distance)
			air.Color = cold(a.air:Lerp(b.air, k), Sky.coast):Lerp(c(0.36, 0.4, 0.45), 0.4 * low * (1 - Sky.dark)):Lerp(WHITE, 0.34 * flash)
			air.Decay = cold(a.decay:Lerp(b.decay, k), Sky.coast):Lerp(LIT, 0.4 * flash)
			-- the mist breathes
			air.Density = (mix(a.density, b.density, k) + 0.018 * Hash.wander(clock * 0.03, 71)) * (1 - 0.13 * Sky.coast * (1 - Sky.rain)) + 0.035 * Sky.rain
			air.Haze, air.Glare = mix(a.haze, b.haze, k) + 1.1 * Sky.rain, mix(a.glare, b.glare, k) * (1 - low)
		end
		if clouds then
			clouds.Color = cold(a.cloud:Lerp(b.cloud, k), Sky.coast):Lerp(Color3.new(), 0.3 * low):Lerp(WHITE, 0.8 * flash)
		end
		sat = mix(a.sat, b.sat, k) - 0.05 * Sky.coast - 0.06 * low * (1 - Sky.dark)
		if grade then
			grade.TintColor = cold(a.tint:Lerp(b.tint, k), 0.3 * Sky.coast)
		end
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
		grade.Contrast = 0.08 + 0.1 * low + pulse + 0.12 * shut
		grade.Brightness = bright - 0.11 * shut
	end
	local soft = 7 * Sky.doze + 16 * math.max(0, Body.daze - 0.15) + 9 * math.max(0, Body.pain - 0.55) + 14 * Body.dying
	blur.Enabled = soft > 0.4
	if blur.Enabled then
		blur.Size = soft
	end
end

return Sky
