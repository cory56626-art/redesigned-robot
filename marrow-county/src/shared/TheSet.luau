--!strict
-- What the Set does when it's you that's got it: from 0, which is nothing, to 1, which is the end of you. Both sides go by
-- this. It gives you something first, and it's a good while before it wants paying.
local TheSet = {
	HOURS = 72, -- how long it takes from one end to the other, if you do nothing at all
	FELT = 0.06, -- and how far along it's got before there's anything to notice (your dog's quicker)
	JUG = 0.24, -- what a jug of vinegar takes off it
	HOLD = 16, -- and how many hours it's kept from growing back
	RAW = 100, -- seconds a new wound can be washed out in
}

local function ramp(k: number, from: number, to: number): number
	return math.clamp((k - from) / (to - from), 0, 1)
end

-- How far off you can hear one of them walk, whatever's in between
function TheSet.ears(k: number): number
	return if k < TheSet.FELT then 0 else 34 + 60 * ramp(k, TheSet.FELT, 0.95) ^ 0.8
end

-- How much of their old quickness there is left in your hands
function TheSet.deft(k: number): number
	return 1 - 0.42 * ramp(k, 0.14, 0.9)
end

-- How much louder you come down on your feet, in decibels
function TheSet.loud(k: number): number
	return 7 * ramp(k, 0.28, 0.9)
end

-- As well as you can ever be
function TheSet.most(k: number): number
	return 100 - 50 * ramp(k, 0.48, 0.95)
end

-- And how often they shut and won't open, and for how long. Nothing till it's a good way on
function TheSet.locks(k: number): (number?, number)
	if k < 0.6 then
		return nil, 0
	end
	local u = ramp(k, 0.6, 1)
	return 52 - 28 * u, 0.8 + 0.7 * u
end

-- What a jug does. Early on, that's the last of it
function TheSet.washed(k: number): number
	return if k <= TheSet.JUG then 0 else k - TheSet.JUG
end

return TheSet
