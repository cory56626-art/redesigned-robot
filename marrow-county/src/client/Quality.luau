--!strict
-- Watches how long frames really take on this device and trades detail for smoothness, slowly and never back and forth.
local UIS = game:GetService("UserInputService")
local Diagnostics = require(script.Parent.Diagnostics)

export type Level = { near: number, mid: number, rate: number, voices: number, drops: number, grit: number, shadows: boolean, reach: number }

-- near: infected with every joint alive; mid: same walk, fewer sums; rate: how often the far ones move (frames)
local LEVELS: { Level } = {
	{ near = 2, mid = 5, rate = 4, voices = 14, drops = 40, grit = 0.35, shadows = false, reach = 160 },
	{ near = 4, mid = 8, rate = 3, voices = 20, drops = 80, grit = 0.55, shadows = false, reach = 220 },
	{ near = 7, mid = 12, rate = 2, voices = 26, drops = 120, grit = 0.8, shadows = true, reach = 280 },
	{ near = 12, mid = 20, rate = 2, voices = 36, drops = 170, grit = 1, shadows = true, reach = 360 },
	{ near = 20, mid = 30, rate = 1, voices = 48, drops = 170, grit = 1, shadows = true, reach = 460 },
}

local Quality = { index = 3, level = LEVELS[3], changed = Instance.new("BindableEvent") }

local smooth, settle, calm, hitches = 1 / 60, 6, 0, 0

-- What it started on; and how it's been doing over the last few seconds. A device that's a bit short of smooth never used to
-- be let off: an iPad sat on everything at once for twenty-five minutes, at 54 a second, because nothing happened till 27
local WINDOW = 8
local first, frames, secs, short = 3, 0, 0, 0
-- the most it's to go back up to, and how long for. Each time that turns out to be too much it's left longer
local most, wait, rest = #LEVELS, 0, 120

local function set(i: number)
	i = math.clamp(i, 1, #LEVELS)
	if i ~= Quality.index then
		Quality.index = i
		Quality.level = LEVELS[i]
		Diagnostics.quality = i
		Diagnostics.note("quality", "level " .. i .. string.format(" at %.1f ms", smooth * 1000));
		(Quality.changed :: BindableEvent):Fire(i)
	end
end

-- Everything as it is to begin with, at this level
function Quality.reset(at: number)
	Quality.index, Quality.level, Diagnostics.quality, first = at, LEVELS[at], at, at
	smooth, settle, calm, hitches, frames, secs, short, most, wait, rest = 1 / 60, 6, 0, 0, 0, 0, 0, #LEVELS, 0, 120
end

function Quality.start()
	Quality.reset(if UIS.TouchEnabled and not UIS.MouseEnabled then 2 else 4)
end

-- Down one, and not back up to there for a good while
local function ease()
	settle, calm, short = 5, 0, 0
	if Quality.index > 1 then
		most, wait = Quality.index - 1, rest
		rest = math.min(1800, rest * 3)
		set(Quality.index - 1)
	end
end

function Quality.step(dt: number)
	-- a hitch or two (loading, the app coming back) isn't a trend; a run of slow frames is
	hitches = if dt > 0.06 then hitches + 1 else 0
	if dt > 0.25 or (hitches > 0 and hitches < 6) then
		return
	end
	smooth += (dt - smooth) * math.min(1, dt * 1.2)
	settle -= dt
	wait -= dt
	if wait <= 0 then
		most = #LEVELS
	end
	if settle > 0 then
		frames, secs = 0, 0
		return
	end
	if smooth > 1 / 27 then
		ease()
		return
	end
	frames += 1
	secs += dt
	if secs < WINDOW then
		return
	end
	-- only what it's been given on top of what it started with comes off for being a bit short, and the shadows stay. A
	-- good deal short and it's whatever it takes; but a screen that only does 30 is as smooth as it's going to be
	local rate = frames / secs
	frames, secs = 0, 0
	short = if rate < 55 then short + 1 else 0
	calm = if rate > 57 then calm + 1 else 0
	if short >= 2 and Quality.index > (if rate < 46 and rate > 33 then 2 else math.max(first, 3)) then
		ease()
	elseif calm >= 3 and Quality.index < most then
		set(Quality.index + 1)
		settle, calm = 10, 0
	end
end

return Quality
