--!strict
-- Everything you hear. A fixed set of voices is shared out by importance; each one works out how its sound reaches
-- you (through a wall, round a doorway, straight across a field) and is dulled and placed to match.
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Acoustics = require(Shared:WaitForChild("Acoustics"))
local Bank = require(Shared:WaitForChild("SoundBank"))
local Land = require(Shared:WaitForChild("Land"))
local Quality = require(script.Parent.Quality)

type Where = Vector3 | BasePart | Attachment
export type Options = { vol: number?, pitch: number?, fade: number?, prio: number?, near: number?, far: number?, dry: boolean?, delay: number?, soft: number?, hush: boolean?, plain: boolean? } -- hush: no caption; plain: doesn't come back off the brick
export type Loop = { set: (self: Loop, vol: number?, pitch: number?, where: Vector3?) -> (), stop: (self: Loop, fade: number?) -> (), alive: boolean }

type Voice = {
	player: AudioPlayer, filter: AudioFilter, emitter: AudioEmitter?, spot: Attachment?,
	busy: boolean, loop: boolean, where: Where?, vol: number, near: number, far: number, prio: number, dry: boolean,
	loss: number, lossTo: number, length: number, via: Vector3?, check: number, ends: number, level: number, levelTo: number, fade: number, token: number, sentVol: number, sentFreq: number, started: boolean, startAt: number,
	huge: boolean, hold: number, -- one of the ones for anything enormous; and how long the loud of it lasts
}

local Ear = {
	-- the state of your hearing, 0..1 each; other systems set these
	dull = 0, -- a blow to the head, or going under
	ring = 0, -- ringing after something enormous
	inside = 0, -- how enclosed you are (measured)
	listening = 0, -- standing still with an ear to a wall, breath held
	marrow = 0, -- how much of a wall there might as well not be (TheSet)
	rain = 0,
	pos = Vector3.zero,
	heard = Instance.new("BindableEvent"), -- (caption, position, loudness) for the captions
	gain = {} :: { [number]: number }, -- library recordings come at all sorts of levels; Measure evens out the ones the bank doesn't know yet
	lead = {} :: { [number]: number }, -- and how much silence they start with
	-- the room you're in, answering: seconds it hangs for, how loud it comes back (dB), and how much of the top comes with it (hz)
	room = { ring = 0.5, wet = -80, top = 6000 },
}

local world: { Voice }, flat: { Voice }, huge: { Voice } = {}, {}, {}
-- Keep a few short menu voices separate. A busy street shouldn't steal
-- the button under your thumb, or add the room echo to a page turn.
local ui: { Voice } = {}
local menu: { [string]: boolean } = { Click = true, Stamp = true, Paper = true }
local crowd = 0
local HUGE = "Huge" -- the ear for those only hears what's in here, and the other one never does
local over, back = 0, 4 -- how far everything else has gone down under one of them, 0 to 1; and how quickly it comes up again
local worldAt, bodyAt, bedAt = 1, 1, 1
local buses: { [string]: AudioFader } = {}
local worldFilter: AudioFilter, bodyFilter: AudioFilter, hugeFilter: AudioFilter
local rooms: { AudioReverb } = {}
local ring, wet, top, roomIn = 0.5, -80, 6000, 0
local clock = 0
local token = 0
local ready = false

local function wire(a: Instance, b: Instance)
	local w = Instance.new("Wire")
	w.SourceInstance, w.TargetInstance = a, b
	w.Parent = b
end

local function make(isWorld: boolean, isHuge: boolean, isMenu: boolean): Voice
	local p = Instance.new("AudioPlayer")
	p.AutoPlay = false
	local f = Instance.new("AudioFilter")
	f.FilterType = Enum.AudioFilterType.Lowpass12dB
	f.Frequency = 20000
	f.Parent = p
	wire(p, f)
	local v: Voice = {
		player = p, filter = f, emitter = nil, spot = nil, busy = false, loop = false, where = nil, vol = 1, near = 4, far = 100, prio = 1, dry = false,
		loss = 0, lossTo = 0, length = 0, via = nil, check = 0, ends = 0, level = 1, levelTo = 1, fade = 0, token = 0, sentVol = -1, sentFreq = -1, started = false, startAt = 0,
		huge = isHuge, hold = 0,
	}
	if isWorld then
		local spot = Instance.new("Attachment")
		spot.Name = "Voice"
		local e = Instance.new("AudioEmitter")
		-- distance is worked out here, with walls, so the engine mustn't take it off a second time
		e:SetDistanceAttenuation({ [0] = 1, [4000] = 1 })
		if isHuge then
			e.AudioInteractionGroup = HUGE
		end
		e.Parent = spot
		wire(f, e)
		p.Parent = spot
		spot.Parent = workspace.Terrain
		v.emitter, v.spot = e, spot
	else
		p.Parent = SoundService
		wire(f, if isMenu then buses.ui else buses.body)
	end
	return v
end

-- Preload without blocking startup. A failed fetch must never silence a
-- warning. Existing voices finish their own clip when the bank changes.
local fallback = Bank.fallback
local function loadLodger()
	local probe = Instance.new("Sound")
	probe.SoundId = "rbxassetid://" .. Bank.sounds.LodgerIdle.layers[1].clips[1].id
	probe.Parent = SoundService
	pcall(function()
		game:GetService("ContentProvider"):PreloadAsync({probe}, function(_, status)
			if status == Enum.AssetFetchStatus.Success then fallback = {} end
		end)
	end)
	probe:Destroy()
end

function Ear.start()
	task.spawn(loadLodger)
	local cam = workspace.CurrentCamera
	local listener = Instance.new("AudioListener")
	listener.Parent = cam
	local out = Instance.new("AudioDeviceOutput")
	out.Player = game:GetService("Players").LocalPlayer
	out.Parent = SoundService
	local limiter = Instance.new("AudioLimiter")
	limiter.MaxLevel = -1
	limiter.Parent = SoundService
	wire(limiter, out)
	-- gentle glue, so a hammer blow ducks the wind for a moment the way it does in a real room
	local glue = Instance.new("AudioCompressor")
	glue.Threshold = -16
	glue.Ratio = 3
	glue.Attack = 0.006
	glue.Release = 0.22
	glue.MakeupGain = 3
	glue.Parent = SoundService
	wire(glue, limiter)
	for _, name in { "world", "body", "ui", "bed", "huge" } do
		local b = Instance.new("AudioFader")
		b.Name = name
		b.Parent = SoundService
		buses[name] = b
	end
	worldFilter = Instance.new("AudioFilter")
	worldFilter.FilterType = Enum.AudioFilterType.Lowpass12dB
	worldFilter.Frequency = 20000
	worldFilter.Parent = SoundService
	bodyFilter = Instance.new("AudioFilter")
	bodyFilter.FilterType = Enum.AudioFilterType.Lowpass12dB
	bodyFilter.Frequency = 20000
	bodyFilter.Parent = SoundService
	wire(listener, buses.world)
	wire(buses.bed, worldFilter)
	for _, x in { { bus = "world", to = worldFilter }, { bus = "body", to = bodyFilter } } do
		local r = Instance.new("AudioReverb")
		r.Bypass = true
		r.DryLevel, r.WetLevel, r.DecayTime = 0, -80, 0.5
		r.EarlyDelayTime, r.LateDelayTime = 0.012, 0.016
		r.Density, r.Diffusion, r.DecayRatio = 1, 0.8, 0.5
		r.Parent = SoundService
		wire(buses[x.bus], r)
		wire(r, x.to)
		table.insert(rooms, r)
	end
	wire(worldFilter, glue)
	wire(bodyFilter, glue)
	wire(buses.ui, limiter)
	-- Anything enormous has a way of its own to your ears. The glue's there to hold everything else together, and one of these
	-- isn't meant to be held
	local wide = Instance.new("AudioListener")
	wide.AudioInteractionGroup = HUGE
	wide.Parent = cam
	hugeFilter = Instance.new("AudioFilter")
	hugeFilter.FilterType = Enum.AudioFilterType.Lowpass12dB
	hugeFilter.Frequency = 20000
	hugeFilter.Parent = SoundService
	wire(wide, buses.huge)
	wire(buses.huge, hugeFilter)
	wire(hugeFilter, limiter)
	ready = true
end

local function place(v: Voice): Vector3
	local w = v.where
	if typeof(w) == "Vector3" then
		return w
	elseif typeof(w) == "Instance" then
		if w:IsA("Attachment") then
			return w.WorldPosition
		end
		return (w :: BasePart).Position
	end
	return Ear.pos
end

-- 1 at `near`, falling the way sound does, eased out to nothing at `far`
local function falloff(d: number, near: number, far: number): number
	if d <= near then
		return 1
	elseif d >= far then
		return 0
	end
	local t = (d - near) / (far - near)
	return (near / d) ^ 0.92 * (1 - t * t * t)
end

local function free(v: Voice)
	v.busy = false
	v.where = nil
	v.token = 0
	if v.player.IsPlaying then
		v.player:Stop()
	end
end

-- A voice for something this important, taking one from something less so if it must
local function claim(list: { Voice }, limit: number, isWorld: boolean, prio: number, score: number): Voice?
	local weakest: Voice?, low = nil, if list == huge or list == ui then math.huge else prio * 10 + score
	for _, v in list do
		if not v.busy then
			return v
		end
		if not v.loop then
			-- (with something enormous running about, it's whichever footfall there's least left of. Never the scream)
			local s = if list == ui then v.ends
				elseif v.huge then v.ends - clock + (if v.prio >= 10 then 99 else 0)
				else v.prio * 10 + math.max(v.sentVol, 0)
			if s < low then
				weakest, low = v, s
			end
		end
	end
	if #list < limit then
		local v = make(isWorld, list == huge, list == ui)
		table.insert(list, v)
		return v
	end
	if weakest then
		free(weakest)
	end
	return weakest
end

local function push(v: Voice)
	-- sends this frame's loudness and dullness to the engine, but only when they've really changed
	local gain, freq = v.vol * v.level, 20000
	if v.prio <= 3 then gain *= 1 - 0.23 * crowd end
	if v.emitter and not v.dry then
		local from = place(v)
		local offset = from - Ear.pos
		local d = offset.Magnitude
		local len = if v.via then v.length else d
		-- far things and things behind walls lose their top first. (The bottom of anything that size comes straight in through the wall)
		local loss = v.loss * (1 - Ear.marrow)
		gain *= falloff(len, v.near, v.far) * 10 ^ (-loss * (if v.huge then 0.4 else 0.72) / 20)
		freq = math.clamp(20000 * 2 ^ (-loss / (if v.huge then 9 else 4.6)) * 2 ^ (-len / 260), 240, 20000)
		local spot = v.spot :: Attachment
		if v.via then
			local dir = v.via - Ear.pos
			spot.WorldPosition = if dir.Magnitude > 1 then Ear.pos + dir.Unit * math.max(2, math.min(len, 60)) else from
		else
			spot.WorldPosition = from
		end
	end
	if math.abs(gain - v.sentVol) > 0.004 + v.sentVol * 0.02 or (gain == 0 and v.sentVol ~= 0) then
		v.player.Volume = math.clamp(gain, 0, 3)
		v.sentVol = gain
	end
	if math.abs(freq - v.sentFreq) > v.sentFreq * 0.04 then
		v.filter.Frequency = freq
		v.sentFreq = freq
	end
end

-- off: what it's lost already, when it's come back off something. Nothing more is taken from it on the way. hold: it's enormous,
-- and it's this long before there's room for anything else
local function begin(clip: Bank.Clip, where: Where?, vol: number, pitch: number, near: number, far: number, prio: number, loop: boolean, dry: boolean, delay: number, fade: number, off: number?, hold: number?, isMenu: boolean?): Voice?
	if not ready then
		return nil
	end
	local score = vol
	if where then
		local d = ((if typeof(where) == "Vector3" then where elseif where:IsA("Attachment") then where.WorldPosition else (where :: BasePart).Position) - Ear.pos).Magnitude
		if d > far * 1.05 and not loop then
			return nil
		end
		score = vol * falloff(d, near, far)
	end
	vol *= clip.g or Ear.gain[clip.id] or 1
	local isWorld = where ~= nil
	local isHuge = isWorld and hold ~= nil
	local list = if isHuge then huge elseif isMenu then ui elseif isWorld then world else flat
	local limit = if isHuge then (if Quality.index < 2 then 8 else 12) elseif isMenu then 3 elseif isWorld then Quality.level.voices else 14
	local v = claim(list, limit, isWorld, prio, score)
	if not v then
		return nil
	end
	token += 1
	v.token = token
	v.busy, v.loop, v.where, v.vol, v.near, v.far, v.prio, v.dry = true, loop, where, vol, near, far, prio, dry
	v.level, v.levelTo, v.fade = if fade > 0 then 0 else 1, 1, fade
	v.loss, v.lossTo, v.via, v.check, v.sentVol, v.sentFreq = 0, 0, nil, 0, -1, 1
	v.hold = (hold or 0) / pitch
	if off then
		v.loss, v.lossTo, v.check = off, off, math.huge
	elseif isWorld and not dry then
		local path = Acoustics.path(place(v), Ear.pos)
		v.loss, v.lossTo, v.length, v.via = path.loss, path.loss, path.length, path.via
		v.check = clock + 0.12 + math.random() * 0.1
	end
	local p = v.player
	local id = "rbxassetid://" .. clip.id
	if p.Asset ~= id then
		p.Asset = id
	end
	p.Looping = loop
	p.PlaybackSpeed = pitch
	local a, b = clip.a or Ear.lead[clip.id] or 0, clip.b
	if loop then
		p.LoopRegion = if b then NumberRange.new(a, b) else NumberRange.new(0, 60000)
	end
	p.PlaybackRegion = if b then NumberRange.new(a, b) else NumberRange.new(a, 60000)
	p.TimePosition = a
	v.ends = clock + delay + (if b then (b - a) / pitch + 0.1 else (clip.len or 6) / pitch + 0.4)
	v.startAt, v.started = clock + delay, false
	push(v)
	if delay <= 0 then
		v.started = true
		p:Play()
	end
	return v
end

-- Which street of Tallow somewhere is in: 1 Main Street, 2 Mill Street, 0 neither
local T = Land.TOWN
local function street(p: Vector3): number
	local u, v = p.X - T.X, p.Z - T.Z
	return if math.abs(v) < 15 and math.abs(u) < 134 then 1 elseif math.abs(u) < 14 and v > -80 and v < 106 then 2 else 0
end

-- Brick gives it back. In the streets a sound comes off the fronts across the way a beat late, duller, and from the
-- wrong side: where you hear something isn't always where it is. Your own feet do it too.
local function answer(clip: Bank.Clip, at: Vector3?, vol: number, pitch: number, near: number, far: number, delay: number)
	local me = Ear.pos
	local s = street(me)
	if s == 0 or Quality.index < 2 or (at and street(at) == 0) then
		return
	end
	local from = at or me
	local mid = if s == 1 then T.Z else T.X
	local it = if s == 1 then from.Z else from.X
	-- the fronts on the side it isn't on
	local wall = mid + (if it < mid then 15.4 else -15.4)
	local image = if s == 1 then Vector3.new(from.X, from.Y, 2 * wall - from.Z) else Vector3.new(2 * wall - from.X, from.Y, from.Z)
	local late = (image - me).Magnitude - (from - me).Magnitude
	if late > 14 then
		begin(clip, image, vol * (if at then 0.6 else 0.9), pitch * 0.985, near, far, 1, false, false, delay + 0.03 + late / 640, 0, 6)
	end
	if far >= 200 then
		-- and a loud one goes down the street and comes back up it
		local away = if s == 1 then Vector3.xAxis else Vector3.zAxis
		local way = if (from - me):Dot(away) > 0 then -1 else 1
		begin(clip, me + away * way * 90, vol * 0.5, pitch * 0.97, near * 3, far * 1.5, 1, false, false, delay + 0.2 + math.random() * 0.12, 0, 13)
	end
end

-- Only coalesce small local gestures. Never lose a second person's
-- footsteps or attack because the same sound just played beside you.
local spacing: { [string]: number } = {
	Cloth = 0.42, Pickup = 0.16, StepWater = 0.08, Paper = 0.12, TapePull = 0.4,
}
local recent: { [string]: number } = {}
local previous: { [Bank.Layer]: number } = {}
local function take(layer: Bank.Layer): Bank.Clip
	local n = #layer.clips
	local last = previous[layer]
	local i = math.random(if last and n > 1 then n - 1 else n)
	if last and n > 1 and i >= last then i += 1 end
	previous[layer] = i
	return layer.clips[i]
end

-- Plays a sound from the bank. `where` nil means it's you: heard from inside, not placed in the world.
function Ear.play(name: string, where: Where?, o: Options?)
	local s = fallback[name] or Bank.sounds[name]
	if not s then
		return
	end
	local opt: Options = o or {}
	local vol, pitch = opt.vol or 1, opt.pitch or 1
	local delay = opt.delay or 0
	local gap = spacing[name]
	if gap and not where then
		local at = clock + delay
		if recent[name] and math.abs(at - recent[name]) < gap then return end
		recent[name] = at
	end
	local isMenu = not where and opt.dry == true and menu[name] == true
	if where then
		local d = ((if typeof(where) == "Vector3" then where elseif where:IsA("Attachment") then where.WorldPosition else (where :: BasePart).Position) - Ear.pos).Magnitude
		if d > 90 then
			delay += d / 1143 -- light first, then sound
		end
		if s.caption and not opt.hush and d < (opt.far or s.far) then
			(Ear.heard :: BindableEvent):Fire(s.caption, where, vol)
		end
	end
	local near, far = opt.near or s.near, opt.far or s.far
	for i, l in s.layers do
		if not l.chance or math.random() < l.chance then
			local clip = take(l)
			local speed = pitch * (l.lo + math.random() * (l.hi - l.lo))
			begin(clip, where, vol * l.vol, speed, near, far, opt.prio or s.prio, false, opt.dry == true, delay + (l.delay or 0), opt.fade or 0, nil, s.huge, isMenu)
			if i == 1 and far >= 60 and not opt.plain and Ear.pos.X > 300 then
				answer(clip, if where then (if typeof(where) == "Vector3" then where elseif where:IsA("Attachment") then where.WorldPosition else (where :: BasePart).Position) else nil, vol * l.vol, speed, near, far, delay)
			end
		end
	end
end

local Handle = {}
Handle.__index = Handle

function Handle.set(self: any, vol: number?, pitch: number?, where: Vector3?)
	for _, x in self.voices do
		local v: Voice = x.v
		if v.token == x.token then
			if vol then
				v.levelTo = vol
				v.fade = math.max(v.fade, 0.25)
			end
			if pitch and math.abs(v.player.PlaybackSpeed - pitch * x.pitch) > 0.004 then
				v.player.PlaybackSpeed = pitch * x.pitch
			end
			if where then
				v.where = where
			end
		end
	end
end

function Handle.stop(self: any, fade: number?)
	self.alive = false
	for _, x in self.voices do
		local v: Voice = x.v
		if v.token == x.token then
			v.levelTo, v.fade = 0, fade or 0.4
			v.loop = false
			v.ends = clock + (fade or 0.4) + 0.05
		end
	end
end

-- Something that carries on until told otherwise
function Ear.loop(name: string, where: Where?, o: Options?): Loop
	local s = fallback[name] or Bank.sounds[name]
	local h = setmetatable({ voices = {}, alive = true }, Handle)
	if s then
		local opt: Options = o or {}
		for _, l in s.layers do
			local clip = take(l)
			local pitch = l.lo + math.random() * (l.hi - l.lo)
			local v = begin(clip, where, l.vol, pitch * (opt.pitch or 1), opt.near or s.near, opt.far or s.far, opt.prio or 9, true, opt.dry == true, 0, opt.fade or 0.6)
			if v then
				v.levelTo = opt.vol or 1
				table.insert(h.voices, { v = v, token = v.token, pitch = pitch })
			end
		end
	end
	h.alive = #h.voices > 0
	return h :: any
end

function Ear.step(dt: number, cf: CFrame)
	clock += dt
	Ear.pos = cf.Position
	local checks, foreground = 4, 0
	for _, list in { huge, world, flat, ui } do
		for _, v in list do
			if v.busy then
				if not v.started and clock >= v.startAt then
					v.started = true
					v.player:Play()
				end
				if v.level ~= v.levelTo then
					local step = if v.fade > 0 then dt / v.fade else 1
					v.level = if v.level < v.levelTo then math.min(v.levelTo, v.level + step) else math.max(v.levelTo, v.level - step)
				end
				if not v.loop and v.started and (clock > v.ends or (clock > v.startAt + 0.3 and not v.player.IsPlaying and v.player.IsReady)) then
					free(v)
				else
					if v.emitter and not v.dry and clock > v.check and checks > 0 then
						checks -= 1
						local path = Acoustics.path(place(v), Ear.pos)
						v.lossTo, v.length, v.via = path.loss, path.length, path.via
						v.check = clock + 0.15 + math.random() * 0.12
					end
					v.loss += (v.lossTo - v.loss) * math.min(1, dt * 9)
					push(v)
					-- Count only sounds already reaching the listener, after
					-- walls and distance. A single breath can't lower the wind.
					if v.started and not v.loop and not v.huge and list ~= ui and v.prio >= 5 then
						foreground += math.clamp(v.sentVol, 0, 1)
					end
				end
			end
		end
	end
	-- Make a little space for nearby voices and impacts. Let the beds
	-- recover gradually so they don't surge between shots.
	local busy = math.clamp((foreground - 1) / 2, 0, 1)
	crowd += (busy - crowd) * (1 - math.exp(-dt * (if busy > crowd then 12 else 1.7)))
	-- the room comes up round you as you walk in, and lets go as you leave
	roomIn -= dt
	if roomIn <= 0 then
		roomIn = 0.1
		local r = Ear.room
		wet += (r.wet - wet) * (if r.wet > wet then 0.4 else 0.22)
		ring += (r.ring - ring) * 0.35
		top += (r.top - top) * 0.35
		local heard = wet > -45 and Quality.index > 1
		for _, x in rooms do
			if x.Bypass == heard then
				x.Bypass = not heard
			end
			if heard and (math.abs(x.WetLevel - wet) > 0.4 or math.abs(x.DecayTime - ring) > 0.05 or math.abs(x.HighCutFrequency - top) > 200) then
				x.WetLevel, x.DecayTime, x.HighCutFrequency = wet, ring, top
			end
		end
	end
	-- the state of your own ears
	local muffle = math.clamp(Ear.dull, 0, 1)
	local want = 20000 * (1 - muffle) ^ 2 + 480
	worldFilter.Frequency += (math.min(want, 20000) - worldFilter.Frequency) * math.min(1, dt * 6)
	hugeFilter.Frequency = worldFilter.Frequency
	bodyFilter.Frequency += (math.min(want * 1.6, 20000) - bodyFilter.Frequency) * math.min(1, dt * 6)
	-- holding still and listening: the world comes up, your own body drops away
	worldAt += ((1 + Ear.listening * 0.9) * (1 - Ear.ring * 0.6) - worldAt) * math.min(1, dt * 5)
	bodyAt += ((1 - Ear.listening * 0.55) - bodyAt) * math.min(1, dt * 5)
	bedAt += ((1 - Ear.listening * 0.35) * (1 - Ear.ring * 0.7) - bedAt) * math.min(1, dt * 5)
	-- and while there's something enormous there's not much of anything else. After a footfall that's back before you've missed it;
	-- after a scream it's a good few seconds
	local under = 0
	for _, v in huge do
		if v.busy and v.started and v.sentVol > 0.02 then
			local late = clock - v.startAt - v.hold
			local much = math.min(1, v.sentVol * 1.2) * (if late > 0 then math.exp(-late * 6) else 1)
			if much > under then
				under = much
				if much > over then
					back = if v.hold > 1 then 0.8 else 4
				end
			end
		end
	end
	over += (under - over) * math.min(1, dt * (if under > over then 40 else back))
	buses.world.Volume = worldAt * (1 - 0.6 * over)
	buses.body.Volume = bodyAt * (1 - 0.35 * over)
	buses.bed.Volume = bedAt * (1 - 0.65 * over) * (1 - 0.38 * crowd)
end

-- Steady background beds (wind, rain, the Hum) go to their own bus and are mixed by hand
function Ear.bed(clip: Bank.Clip, vol: number): (AudioPlayer, AudioFilter)
	local p = Instance.new("AudioPlayer")
	p.Asset = "rbxassetid://" .. clip.id
	p.Looping = true
	if clip.b then
		p.PlaybackRegion = NumberRange.new(clip.a or 0, clip.b)
		p.LoopRegion = NumberRange.new(clip.a or 0, clip.b)
		p.TimePosition = clip.a or 0
	end
	p.Volume = vol
	local f = Instance.new("AudioFilter")
	f.FilterType = Enum.AudioFilterType.Lowpass12dB
	f.Frequency = 20000
	f.Parent = p
	p.Parent = SoundService
	wire(p, f)
	wire(f, buses.bed)
	p:Play()
	return p, f
end

function Ear.count(): number
	local n = 0
	for _, v in world do
		if v.busy then
			n += 1
		end
	end
	return n
end

return Ear
