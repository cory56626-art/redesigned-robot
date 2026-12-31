--!strict
-- The fog signal on Gannet Point. It takes a can of fuel and it'll go for as long as that lasts: and for as long as it's
-- going, there's nothing else in any of their heads. They come down to the water, and stand in it. There's air for it once
-- a night. (When each blast comes is worked out from when it was started, so nobody has to be told.)
local Horn = {
	FUEL = "fuel",
	LONG = 76, -- seconds, from the lever to the last of it dying away
	FIRST = 3.2, -- it has to get some air up first
	EVERY = 13.5,
	BLASTS = 6,
	QUIET = 9, -- hours the county's as good as empty for afterwards
	REST = 22, -- on the night they all come: how much longer than that before there are any more of them
}

-- Which blast is the last to have gone, so many seconds after the lever; 0 before the first
function Horn.blast(t: number): number
	return math.clamp(math.floor((t - Horn.FIRST) / Horn.EVERY) + 1, 0, Horn.BLASTS)
end

function Horn.at(i: number): number
	return Horn.FIRST + (i - 1) * Horn.EVERY
end

-- How many come up to see what it was, once it's stopped
function Horn.callers(since: number, crew: number): number
	return math.min(4, 1 + since // 5 + (crew - 1) // 2)
end

-- How many more there are about than anybody's met: they come down to the shore from all over, if there's somebody to see it
function Horn.crowd(since: number, many: number): number
	return math.clamp(math.floor((8 + since * 0.5) * many + 0.5), 4, 16)
end

return Horn
