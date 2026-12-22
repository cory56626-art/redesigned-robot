--!strict
-- The emergency band. A calm voice out of a cheap speaker: speech made by the engine, squeezed through a small cone,
-- with static either side. If the speech can't be made, the words still appear.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Acoustics = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Acoustics"))
local Diagnostics = require(script.Parent.Diagnostics)
local Ear = require(script.Parent.Ear)
local Hud = require(script.Parent.Hud)

local Radio = { talking = false }

local VOICE, SPEED, PITCH = "4", 0.9, -1.5

type Set = { spot: Attachment, low: AudioFilter, wall: AudioFilter, fade: AudioFader, at: Vector3, input: Instance }
local set: Set? = nil

local function wire(a: Instance, b: Instance)
	local w = Instance.new("Wire")
	w.SourceInstance, w.TargetInstance = a, b
	w.Parent = b
end

local function speaker(at: Vector3): Set
	local have = set
	if have then
		have.at = at
		have.spot.WorldPosition = at
		return have
	end
	local spot = Instance.new("Attachment")
	spot.Name = "Radio"
	spot.Parent = workspace.Terrain
	spot.WorldPosition = at
	local high = Instance.new("AudioFilter")
	high.FilterType = Enum.AudioFilterType.Highpass24dB
	high.Frequency = 420
	high.Parent = spot
	local low = Instance.new("AudioFilter")
	low.FilterType = Enum.AudioFilterType.Lowpass24dB
	low.Frequency = 2900
	low.Parent = spot
	local bite = Instance.new("AudioDistortion")
	bite.Level = 0.42
	bite.Parent = spot
	local wall = Instance.new("AudioFilter")
	wall.FilterType = Enum.AudioFilterType.Lowpass12dB
	wall.Frequency = 20000
	wall.Parent = spot
	local fade = Instance.new("AudioFader")
	fade.Volume = 1
	fade.Parent = spot
	local e = Instance.new("AudioEmitter")
	e:SetDistanceAttenuation({ [0] = 1, [9] = 1, [24] = 0.55, [60] = 0.22, [120] = 0.06, [220] = 0 })
	e.Parent = spot
	wire(high, bite)
	wire(bite, low)
	wire(low, wall)
	wire(wall, fade)
	wire(fade, e)
	local s: Set = { spot = spot, low = low, wall = wall, fade = fade, at = at, input = high }
	set = s
	return s
end

function Radio.play(at: Vector3, lines: { string })
	if Radio.talking then
		return
	end
	Radio.talking = true
	task.spawn(function()
		local s = speaker(at)
		Ear.play("RadioStatic", at, { vol = 1 })
		task.wait(0.9)
		for i, line in lines do
			local tts = Instance.new("AudioTextToSpeech")
			tts.Text = line
			tts.VoiceId = VOICE
			tts.Speed, tts.Pitch, tts.Volume = SPEED, PITCH, 2
			tts.Parent = s.spot
			wire(tts, s.input)
			local ok, why = pcall(function()
				return tts:LoadAsync()
			end)
			local spoken = ok and tts.IsLoaded
			local secs = if spoken and tts.TimeLength > 0.2 then tts.TimeLength / math.max(tts.PlaybackSpeed, 0.1) else 1.2 + #line * 0.062
			if spoken then
				tts:Play()
			elseif i == 1 then
				Diagnostics.note("radio", "no speech: " .. tostring(why))
			end
			-- only if you're near enough to make it out
			local far = (Ear.pos - at).Magnitude
			if far < 90 then
				Hud.say(line, secs + 0.5)
			end
			if math.random() < 0.6 then
				Ear.play("RadioStatic", at, { vol = 0.35, delay = secs * math.random() })
			end
			task.wait(secs + 0.55)
			tts:Destroy()
		end
		Ear.play("RadioStatic", at, { vol = 0.8 })
		Radio.talking = false
	end)
end

local due = 0
function Radio.step(dt: number)
	local s = set
	due -= dt
	if s and Radio.talking and due <= 0 then
		due = 0.2
		local path = Acoustics.path(s.at, Ear.pos)
		s.wall.Frequency = math.clamp(20000 * 2 ^ (-path.loss / 4.6), 260, 20000)
		s.fade.Volume = 10 ^ (-path.loss * 0.6 / 20)
	end
end

return Radio
