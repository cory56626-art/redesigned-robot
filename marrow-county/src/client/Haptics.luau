--!strict
-- Vibration as a sense. Phones, and controllers with motors, both answer to HapticEffect.
-- Each shape is a list of {seconds, strength}; the device joins the dots.
local Diagnostics = require(script.Parent.Diagnostics)
local Settings = require(script.Parent.Settings)

local Haptics = {}

local SHAPES: { [string]: { { number } } } = {
	step = { { 0, 0.18 }, { 0.02, 0 } },
	stomp = { { 0, 0.4 }, { 0.03, 0.15 }, { 0.06, 0 } },
	land = { { 0, 0.9 }, { 0.05, 0.4 }, { 0.14, 0 } },
	tap = { { 0, 0.55 }, { 0.02, 0.1 }, { 0.035, 0 } }, -- a rod against the far side of a wall
	press = { { 0, 0.25 }, { 0.015, 0 } },
	hit = { { 0, 1 }, { 0.04, 0.6 }, { 0.12, 0.1 }, { 0.16, 0 } },
	clang = { { 0, 1 }, { 0.02, 0.2 }, { 0.05, 0.7 }, { 0.08, 0.15 }, { 0.12, 0.4 }, { 0.2, 0 } },
	nail = { { 0, 0.9 }, { 0.025, 0.15 }, { 0.05, 0 } },
	slam = { { 0, 1 }, { 0.08, 0.8 }, { 0.2, 0.25 }, { 0.3, 0 } }, -- something hitting a door you're holding
	hurt = { { 0, 1 }, { 0.1, 0.9 }, { 0.16, 0.2 }, { 0.24, 0.5 }, { 0.4, 0 } },
	heart = { { 0, 0.45 }, { 0.05, 0 }, { 0.14, 0 }, { 0.16, 0.3 }, { 0.22, 0 } },
	creak = { { 0, 0.12 }, { 0.05, 0.3 }, { 0.1, 0.1 }, { 0.16, 0.35 }, { 0.22, 0 } },
	shot = { { 0, 1 }, { 0.035, 1 }, { 0.07, 0.35 }, { 0.15, 0.12 }, { 0.22, 0 } },
	rack = { { 0, 0.55 }, { 0.025, 0.12 }, { 0.09, 0.1 }, { 0.1, 0.6 }, { 0.14, 0 } }, -- there, and back
	drag = { { 0, 0.3 }, { 0.1, 0.45 }, { 0.2, 0.25 }, { 0.3, 0.4 }, { 0.42, 0 } },
	knock = { { 0, 0.75 }, { 0.05, 0.2 }, { 0.11, 0 } },
	breath = { { 0, 0 }, { 0.25, 0.3 }, { 0.5, 0.12 }, { 0.8, 0 } }, -- somebody letting one go, on the far side of a wall
	thunder = { { 0, 0.85 }, { 0.12, 0.35 }, { 0.26, 0.6 }, { 0.55, 0.25 }, { 0.8, 0.32 }, { 1.4, 0 } },
}

local pool: { [string]: { HapticEffect } } = {}
local nextOne: { [string]: number } = {}
local last: { [string]: number } = {}
local works, timed = true, false
local home: Instance?

local function make(name: string, scale: number): HapticEffect
	local e = Instance.new("HapticEffect")
	e.Type = Enum.HapticEffectType.Custom
	local keys = {}
	for _, k in SHAPES[name] do
		table.insert(keys, FloatCurveKey.new(k[1] * 1000, math.clamp(k[2] * scale, 0, 1), Enum.KeyInterpolationMode.Linear)) -- it counts in milliseconds
	end
	e:SetWaveformKeys(keys)
	e.Parent = home
	return e
end

function Haptics.start()
	local f = Instance.new("Folder")
	f.Name = "Haptics"
	f.Parent = workspace
	home = f
end

-- strength picks one of four ready-made versions, because changing a waveform while it plays is slow
function Haptics.play(name: string, strength: number?, gap: number?)
	if not Settings.haptics or not works or not SHAPES[name] then
		return
	end
	local now = os.clock()
	if now - (last[name] or 0) < (gap or 0.03) then
		return
	end
	last[name] = now
	local grade = math.clamp(math.ceil((strength or 1) * 4), 1, 4)
	local key = name .. grade
	local ok, err = pcall(function()
		local list = pool[key]
		if not list then
			list = { make(name, grade / 4), make(name, grade / 4) }
			pool[key] = list
		end
		local i = (nextOne[key] or 0) % #list + 1
		nextOne[key] = i
		if not timed and name ~= "press" and name ~= "step" then
			-- the first one worth the name: how long did it really go on for? Only a device with a motor in it can say
			timed = true
			local e, from, long = list[i], now, SHAPES[name][#SHAPES[name]][1]
			e.Ended:Once(function()
				Diagnostics.note("buzz", string.format("%s: %.0f ms, meant for %.0f", name, (os.clock() - from) * 1000, long * 1000))
			end)
		end
		list[i]:Play()
	end)
	if not ok then
		works = false
		Diagnostics.fault("haptics", tostring(err))
	end
end

return Haptics
