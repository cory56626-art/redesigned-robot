--!strict
-- Whoever's got the bell, they follow. What one of them does behind a bell, how many there'll be of them and on which days,
-- and how the feet go. Everybody's feet go by the one clock, so that wherever you're watching from they all come down at once.
local Terms = require(script.Parent.Terms)

local Bells = {
	BEAT = { 0.72, 0.5 }, -- seconds from one foot to the next: behind him; and behind you, because you're quicker
	EVERY = 6, -- it tolls once in so many feet
	GATHER = 48, -- and how near one of them has to be to fall in with the others
	FIRST = 4, -- the day he's first about

	-- What goes out along the ground when his rings. There's nothing in there for him to see with, so that's how he looks
	SPEED = 62, -- studs a second
	SPREAD = 84, -- how far it goes
	FEELS = { low = 24, walk = 58, run = 84 }, -- and how far off he'd feel somebody moving when it gets to them: creeping, walking, running
	LATE = { 0.18, 0.42 }, -- seconds after it's gone by you, when he makes up his mind. If you've stopped by the second, that wasn't anybody
	SLAM = 14.5, -- how near's too near
	STUCK = 2.8, -- and how long it is before he can get it out of the ground again
	TRIP = 9, -- how long before ringing it for him works on them again

	-- The one he leaves behind
	HEARD = 150, -- how far off they'll come to it from
	ROUND = 10, -- how many
	WAIT = 42, -- and how long they'll wait about for somebody to tell them something

	-- The hand bell
	REACH = 52, -- how far off it'll fetch one of them from
	HOLD = 8, -- and how long that lasts
	MOST = 6, -- as many as it'll fetch
	LOOK = 3, -- how long they look about them, once it stops
	QUICK = 12.4, -- any faster than that and you're running
	LOST = 62, -- as far as one of them can fall behind and still hear it
	SLOWEST = 0.62, -- as often as you can ring it
}

-- Which foot it is by that clock (even: the left), and how far into it
function Bells.foot(now: number, how: number): (number, number)
	local n = now / (Bells.BEAT[how] or 1)
	return math.floor(n), n % 1
end

-- Where the nth of them walks: how far behind, and how far off to one side
function Bells.place(n: number, how: number): (number, number)
	local row = (n + 1) // 2
	return (if how == 2 then 7.4 else 8.2) + (row - 1) * 4.7 + (if n % 2 == 0 then 0.5 else 0), (if n % 2 == 0 then 1 else -1) * 1.9
end

-- And where they stand when it stops: round behind it, with room to get in between. Which way (radians round from straight
-- behind), and how far off
function Bells.ring(n: number, of: number): (number, number)
	local u = if of > 1 then (n - 1) / (of - 1) - 0.5 else 0.12
	return u * (if of > 6 then 5.4 else 3.7), 8.4 + (n % 2) * 2.6
end

-- How far off he'd feel you, going like that. (Not at all, if you aren't going anywhere)
function Bells.felt(pace: number, low: boolean): number
	local f = Bells.FEELS
	return (if pace < 0.9 then 0 elseif pace > Bells.QUICK then f.run elseif low then f.low else f.walk) * math.clamp(Terms.k("keen"), 0.6, 1.2)
end

-- How many he's got with him. been: how many times he's been about already
function Bells.size(crew: number, been: number): number
	local n = if crew <= 1 then math.min(5, 3 + been // 2) else math.min(8, 4 + math.min(crew, 3) - 1 + been // 2)
	return math.clamp(math.floor(n * Terms.k("many") + 0.5), 1, 10)
end

-- Is he about today? The first day he can be, always; after that it's about every other one, and never when the Hum's coming
-- all the way in. roll: 0 to 1
function Bells.today(day: number, roll: number): boolean
	if day < Bells.FIRST or day % 7 == 0 then
		return false
	end
	return day == Bells.FIRST or roll < math.min(0.9, 0.5 * Terms.k("many"))
end

return Bells
