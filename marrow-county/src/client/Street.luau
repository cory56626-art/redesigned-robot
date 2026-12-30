--!strict
-- What still goes on in Tallow and the Slip with nobody there: lamps that come up when the Hum does, the light over the
-- crossing, the picture at the Orpheum, and whatever the wind or the swell has got hold of. Every noise it makes is made by
-- something you could walk up to.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Hash = require(Shared:WaitForChild("Hash"))
local Ambience = require(script.Parent.Ambience)
local Ear = require(script.Parent.Ear)
local Sky = require(script.Parent.Sky)
local Tide = require(script.Parent.Tide)
local WetRoad = require(script.Parent.WetRoad)

local Street = {}

type Lamp = { bulb: BasePart, light: Light, full: number, tone: Color3, seed: number, level: number, out: number, again: number }
type Sway = { part: BasePart, home: CFrame, hinge: CFrame, back: CFrame, axis: Vector3, much: number, song: string, flap: boolean, seed: number, next: number, hit: number, hard: number, was: number, smooth: boolean, bump: number, bumped: number }
type Picture = { screen: BasePart, light: Light, full: number, sheet: Frame, marks: { Frame }, splice: number, again: number }

local lamps: { [Instance]: Lamp } = {}
local blinks: { [Instance]: { part: BasePart, light: Light, full: number } } = {}
local swaying: { [Instance]: Sway } = {}
local pictures: { [Instance]: Picture } = {}
local reels: { [Instance]: { part: BasePart, loop: Ear.Loop? } } = {}
local songs: { [Instance]: { at: Vector3, name: string, every: number, when: string, vol: number, sea: number, pitch: number, next: number } } = {}

local clock, tick, count = 0, 0, 0
local lit = false
local buzzing: { lamp: Lamp, loop: Ear.Loop }? = nil

local function full(l: Instance): number
	return (l:GetAttribute("Full") or 1) :: number
end

-- everything with this tag, now and later
local function each(tag: string, add: (Instance) -> (), list: { [Instance]: any })
	for _, x in CollectionService:GetTagged(tag) do
		add(x)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(x: Instance)
		list[x] = nil
	end)
end

local function picture(x: Instance)
	local light = x:FindFirstChildWhichIsA("Light")
	if not light then
		return
	end
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Back
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 12
	g.LightInfluence = 0
	g.MaxDistance = 130
	local sheet = Instance.new("Frame")
	sheet.Size = UDim2.fromScale(1, 1)
	sheet.BorderSizePixel = 0
	sheet.BackgroundColor3 = Color3.fromRGB(190, 198, 206)
	sheet.Parent = g
	-- the frame it stuck on, burnt through from the middle
	local marks: { Frame } = {}
	for i = 1, 6 do
		local m = Instance.new("Frame")
		m.BorderSizePixel = 0
		m.BackgroundColor3 = if i <= 3 then Color3.fromRGB(60, 58, 56) else Color3.fromRGB(236, 236, 230)
		m.BackgroundTransparency = if i <= 3 then 0.35 else 0.2
		m.Size = if i % 3 == 0 then UDim2.fromOffset(4, 4) else UDim2.new(0, 1, 1, 0)
		m.Parent = sheet
		table.insert(marks, m)
	end
	g.Adornee = x :: BasePart
	g.Parent = x
	pictures[x] = { screen = x :: BasePart, light = light, full = full(light), sheet = sheet, marks = marks, splice = 0, again = 6 }
end

function Street.start()
	each("Lamp", function(x: Instance)
		local l = x:FindFirstChildWhichIsA("Light")
		if l and x:IsA("BasePart") then
			count += 1
			lamps[x] = { bulb = x, light = l, full = full(l), tone = l.Color, seed = count * 3.7, level = -1, out = 0, again = 2 + count }
		end
	end, lamps)
	each("Blink", function(x: Instance)
		local l = x:FindFirstChildWhichIsA("Light")
		if l and x:IsA("BasePart") then
			blinks[x] = { part = x, light = l, full = full(l) }
		end
	end, blinks)
	each("Picture", picture, pictures)
	each("Reel", function(x: Instance)
		if x:IsA("BasePart") then
			reels[x] = { part = x, loop = nil }
		end
	end, reels)
	each("Song", function(x: Instance)
		if x:IsA("Attachment") then
			count += 1
			songs[x] = {
				at = x.WorldPosition, name = (x:GetAttribute("Song") or "") :: string, every = (x:GetAttribute("Every") or 10) :: number, when = (x:GetAttribute("When") or "") :: string,
				vol = (x:GetAttribute("Vol") or 1) :: number, sea = (x:GetAttribute("Sea") or -99) :: number, pitch = 0.9 + 0.24 * Hash.at(count, 6), next = 1 + math.random() * 6, -- (each has a note of its own, and keeps to it)
			}
		end
	end, songs)
	each("Sways", function(x: Instance)
		local hinge, axis = x:GetAttribute("Hinge"), x:GetAttribute("Axis")
		if x:IsA("BasePart") and typeof(hinge) == "Vector3" and typeof(axis) == "Vector3" then
			count += 1
			swaying[x] = {
				part = x, home = x.CFrame, hinge = CFrame.new(hinge), back = CFrame.new(-hinge), axis = axis, much = (x:GetAttribute("Much") or 0.2) :: number,
				song = (x:GetAttribute("Song") or "") :: string, flap = x:GetAttribute("Way") == "flap", seed = (x:GetAttribute("Seed") or count * 5.3) :: number, next = 1 + math.random() * 5, hit = -99, hard = 1, was = 0, smooth = x:GetAttribute("Smooth") == true, bump = 0, bumped = -99,
			}
		end
	end, swaying)
end

-- Sodium lamps: they come up as the Hum does, and drop out when they feel like it
local function light(dt: number)
	local power = math.clamp((Sky.dark - 0.2) * 1.7, 0, 1) * math.clamp(0.42 + 0.75 * Ambience.thick, 0, 1.25)
	local nearest: Lamp?, best = nil, 32
	for _, l in lamps do
		local want = power
		if power > 0.02 then
			if clock > l.again then
				-- some hardly ever; some can't make up their minds
				local bad = Hash.at(l.seed, 1)
				l.out = clock + (if math.random() < 0.7 then 0.05 + math.random() * 0.12 else 0.4 + math.random() * 1.6 * bad)
				l.again = l.out + (if math.random() < 0.5 * bad then 0.1 + math.random() * 0.4 else 3 + math.random() * 22 * (1.2 - bad))
			end
			want = if clock < l.out then 0.12 * power else power * (0.93 + 0.07 * Hash.wander(clock * 1.3, l.seed))
		end
		if math.abs(want - l.level) > 0.015 or (want == 0 and l.level ~= 0) then
			-- they go out at once and come back slowly
			l.level = if want < l.level or l.level < 0 then want else math.min(want, l.level + dt * 2.6)
			l.light.Enabled = l.level > 0.02
			l.light.Brightness = l.full * l.level
			l.bulb.Color = Color3.fromRGB(46, 38, 30):Lerp(l.tone, math.clamp(l.level * 1.1, 0, 1))
		end
		if l.level > 0.1 then
			local d = (l.bulb.Position - Ear.pos).Magnitude
			if d < best then
				nearest, best = l, d
			end
		end
	end
	if buzzing and buzzing.lamp ~= nearest then
		buzzing.loop:stop(0.5)
		buzzing = nil
	end
	if nearest then
		local vol = 0.2 + 0.8 * nearest.level
		if buzzing then
			buzzing.loop:set(if clock < nearest.out then 0.12 else vol, 0.985 + 0.02 * nearest.level)
		else
			buzzing = { lamp = nearest, loop = Ear.loop("LampBuzz", nearest.bulb, { vol = vol, fade = 0.5 }) }
		end
	end
end

local function blink()
	local on = clock % 1.24 < 0.62
	if on == lit then
		return
	end
	lit = on
	for _, b in blinks do
		b.part.Color = if on then Color3.fromRGB(255, 176, 58) else Color3.fromRGB(58, 42, 22)
		b.light.Enabled = on
		if (b.part.Position - Ear.pos).Magnitude < 46 then
			-- the relay, up in the box
			Ear.play("Switch", b.part, { vol = if on then 0.8 else 0.55, pitch = if on then 0.8 else 0.7, near = 6, far = 48, prio = 1, plain = true })
		end
	end
end

-- The picture. It breathes more than it flickers: nobody should be made ill by it
local function show()
	for _, p in pictures do
		if (p.screen.Position - Ear.pos).Magnitude < 110 then
			if clock > p.again then
				p.splice = clock + 0.16
				p.again = clock + 5 + math.random() * 11
			end
			local much = if clock < p.splice then 0.45 else 0.93 + 0.07 * Hash.wander(clock * 2.6, 17)
			p.light.Brightness = p.full * much
			p.sheet.BackgroundColor3 = Color3.fromRGB(190 * much, 198 * much, 206 * much)
			for i, m in p.marks do
				m.Visible = math.random() < (if i % 3 == 0 then 0.5 else 0.72)
				m.Position = if i % 3 == 0 then UDim2.fromScale(math.random(), math.random()) else UDim2.fromScale(math.clamp(Hash.at(i, 4) + 0.03 * Hash.wander(clock * 1.7, i * 9), 0, 1), 0)
			end
		end
	end
	for _, r in reels do
		local d = (r.part.Position - Ear.pos).Magnitude
		if d < 112 and not r.loop then
			r.loop = Ear.loop("Reel", r.part, { vol = 1, fade = 0.8 })
		elseif d > 126 and r.loop then
			(r.loop :: Ear.Loop):stop(0.8)
			r.loop = nil
		end
	end
end

-- smooth: only what has to look it, for the frames in between: a lantern takes its shadows with it
local function sway(smooth: boolean)
	local gust = Ambience.gust
	for _, s in swaying do
		if smooth and not s.smooth then
			continue
		end
		local d = (s.part.Position - Ear.pos).Magnitude
		if d < 200 then
			local a: number
			if s.flap then
				if clock > s.next then
					s.next = clock + (3 + math.random() * 12) / math.max(gust, 0.3) ^ 2
					s.hit, s.hard = clock, 0.5 + math.random() * 0.5
					Ear.play(s.song, s.part, { vol = 0.75 * s.hard * gust, plain = true })
				end
				local t = clock - s.hit
				a = s.much * (0.1 + 0.06 * Hash.wander(clock * 0.8, s.seed) + (if t < 1.6 then s.hard * math.exp(-2.4 * t) * math.abs(math.sin(t * 10.5)) else 0))
			else
				a = s.much * gust * gust * (0.66 * math.sin(clock * 2.15 + s.seed) + 0.34 * Hash.wander(clock * 0.7, s.seed))
				if clock > s.next and s.song ~= "" then
					s.next = clock + (2.4 + math.random() * 6) / math.max(gust, 0.3) ^ 2
					Ear.play(s.song, s.part, { vol = 0.7 * gust, plain = true })
				end
			end
			local since = clock - s.bumped
			if since < 6 then
				a += s.bump * math.exp(-0.75 * since) * math.sin(since * 3.6)
			end
			if math.abs(a - s.was) > 0.002 then
				s.was = a
				s.part.CFrame = s.home * s.hinge * CFrame.fromAxisAngle(s.axis, a) * s.back
			end
		end
	end
end

local function sing()
	local gust = Ambience.gust
	for _, s in songs do
		if clock > s.next then
			local d = (s.at - Ear.pos).Magnitude
			if d > 130 then
				s.next = clock + 1
			elseif s.when == "swell" then
				if Tide.surf > 0.45 and Tide.level > s.sea then
					s.next = clock + s.every * (0.5 + math.random())
					Ear.play(s.name, s.at, { vol = s.vol * (0.4 + 0.6 * Tide.surf), pitch = s.pitch, delay = math.random() * 1.2 })
				end
			else
				local k = if s.when == "wind" then math.max(gust, 0.3) ^ 2 else 1
				s.next = clock + s.every * (0.5 + math.random()) / k
				Ear.play(s.name, s.at, { vol = s.vol * (if s.when == "wind" then gust else 1), pitch = s.pitch })
			end
		end
	end
end

-- Something's been hit just there, and if it's hanging it'll swing
function Street.knock(at: Vector3, power: number)
	for _, s in swaying do
		if (s.part.Position - at).Magnitude < s.part.Size.Magnitude / 2 + 1 then
			s.bump, s.bumped = math.min(0.7, 0.25 + 0.3 * power), clock
		end
	end
end

function Street.step(dt: number)
	clock += dt
	tick += dt
	if tick < 0.045 then
		sway(true)
		return
	end
	local passed = tick
	tick = 0
	WetRoad.step(workspace.CurrentCamera.CFrame, Sky.wet * Sky.dark * (1 - Sky.inside))
	-- none of it reaches the valley
	if Ear.pos.X < 210 then
		if buzzing then
			buzzing.loop:stop(0.3)
			buzzing = nil
		end
		-- (you can leave in the middle of the picture, by dying)
		for _, r in reels do
			if r.loop then
				(r.loop :: Ear.Loop):stop(0.3)
				r.loop = nil
			end
		end
		return
	end
	light(passed)
	blink()
	show()
	sway(false)
	sing()
end

return Street
