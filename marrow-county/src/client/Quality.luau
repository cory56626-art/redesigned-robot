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

function Quality.start()
	Quality.index = if UIS.TouchEnabled and not UIS.MouseEnabled then 2 else 4
	Quality.level = LEVELS[Quality.index]
	Diagnostics.quality = Quality.index
end

function Quality.step(dt: number)
	-- a hitch or two (loading, the app coming back) isn't a trend; a run of slow frames is
	hitches = if dt > 0.06 then hitches + 1 else 0
	if dt > 0.25 or (hitches > 0 and hitches < 6) then
		return
	end
	smooth += (dt - smooth) * math.min(1, dt * 1.2)
	settle -= dt
	if settle > 0 then
		return
	end
	if smooth > 1 / 27 then
		set(Quality.index - 1)
		settle, calm = 5, 0
	elseif smooth < 1 / 52 then
		calm += dt
		if calm > 20 then
			set(Quality.index + 1)
			settle, calm = 10, 0
		end
	else
		calm = 0
	end
end

return Quality
