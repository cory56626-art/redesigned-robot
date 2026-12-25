--!strict
-- The weather: when it rains, how hard, and when and where each bolt comes down. All of it's worked out from the clock,
-- like the tide, so everyone's under the same sky and nothing has to be sent.
--
-- Rain's on your side and against you. It covers the noise you make, and it blinds the ones that go by your footsteps:
-- out in it, every drop's a footstep. It covers theirs just as well, and it gets into your clothes. Thunder covers
-- anything at all, for about as long as it takes to drive a nail.
local Hash = require(script.Parent.Hash)

local Weather = { SOUND = 1125 } -- studs a second: how long after the flash you hear it

-- from: when the first drops fall. till: when the last do. hard: how hard it gets, 0 to 1. storm: how much lightning's in it
export type Bout = { from: number, till: number, hard: number, storm: number }
-- at: when you see it. far: how many studs off. way: which way, round from east
export type Bolt = { at: number, far: number, way: number }

-- The first night, in the middle of it, a couple of minutes, with thunder in it. The second, once you've met the ones that
-- feel for you: only rain, so you can find out what it does to them. And a dry day between
local FIRST: { [number]: Bout } = { [0] = { from = 455, till = 610, hard = 0.58, storm = 0.8 }, [2] = { from = 1820, till = 1965, hard = 0.42, storm = 0 } }
local START, EVERY = 780, 640 -- there's at most one in each stretch this long
local SEED = 71
local LEAD, SLACK = 50, 45 -- the sky closes over first, and opens again after
local SLOT = 7 -- seconds: no more than one bolt in each
local floor, clamp, min, max = math.floor, math.clamp, math.min, math.max

local function smooth(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- What somebody trying the game out has asked for instead (Command). It's kept on the workspace, so that everyone's under
-- the same sky still. One that isn't hard at all is a dry one
local wanted: Bout? = nil
local function ask()
	local x = string.split(tostring(workspace:GetAttribute("Weather") or ""), ",")
	local from, till, hard, storm = tonumber(x[1]), tonumber(x[2]), tonumber(x[3]), tonumber(x[4])
	wanted = if from and till and hard and storm then { from = from, till = till, hard = hard, storm = storm } else nil
end
if workspace then
	ask()
	workspace:GetAttributeChangedSignal("Weather"):Connect(ask)
end

-- Bout number n. 0 is the first night's; then one for each stretch, or none
function Weather.bout(n: number): Bout?
	if wanted then
		return if (wanted :: Bout).hard > 0 then wanted else nil
	elseif n < 3 then
		return FIRST[n]
	end
	-- Most of the time it doesn't. When it does it's mostly the sort you'd hardly put your hood up for; about one in five of
	-- them means it
	if Hash.at(n, SEED) > 0.5 then
		return nil
	end
	local hard = 0.16 + 0.84 * Hash.at(n, SEED, 3) ^ 2.4
	local long = 95 + 75 * Hash.at(n, SEED, 1) + 40 * hard
	local from = START + (n - 1) * EVERY + LEAD + 10 + Hash.at(n, SEED, 2) * (EVERY - long - LEAD - SLACK - 15)
	return { from = from, till = from + long, hard = hard, storm = if hard > 0.5 and Hash.at(n, SEED, 4) < 0.7 then 0.5 + 0.5 * Hash.at(n, SEED, 5) else 0 }
end

-- which of them a time belongs to
local function number(t: number): number
	return if t < START then 0 else floor((t - START) / EVERY) + 1
end

-- The next rain there'll be: the one that's falling now, if one is
function Weather.next(t: number): Bout?
	for n = number(t), number(t) + 6 do
		local b = Weather.bout(n)
		if b and b.till > t then
			return b
		end
	end
	return nil
end

-- How hard it's raining, 0 to 1. A few drops, and then more; and in squalls
function Weather.rain(t: number): number
	local b = Weather.bout(number(t))
	if not b or t <= b.from or t >= b.till then
		return 0
	end
	return b.hard * smooth((t - b.from) / 40) * smooth((b.till - t) / 50) * (0.74 + 0.26 * Hash.wander(t * 0.045, 31))
end

-- How low the sky's come down: the cloud gets here before the rain does and stays a while after it
function Weather.cloud(t: number): number
	local b = Weather.bout(number(t))
	if not b then
		return 0
	end
	return (0.4 + 0.6 * b.hard) * smooth((t - b.from + LEAD) / (LEAD + 10)) * smooth((b.till + SLACK - t) / (SLACK + 20))
end

-- How wet everything is out there. It takes a few minutes to dry, and it drips the whole time
function Weather.wet(t: number): number
	local n = number(t)
	local most = 0
	for i = max(0, n - 1), n do
		local b = Weather.bout(i)
		if b and t > b.from then
			most = max(most, min(1, b.hard * 1.4) * smooth((t - b.from) / 40) * (1 - smooth((t - b.till) / 260)))
		end
	end
	return most
end

-- The bolt in slot n, if there is one. They're a long way off to start with; then they're not
function Weather.bolt(n: number): Bolt?
	local at = (n + 0.18 + 0.64 * Hash.at(n, SEED, 11)) * SLOT -- (never two of them close enough together to flicker)
	local b = Weather.bout(number(at))
	if not b or b.storm <= 0 or at < b.from - 25 or at > b.till + 20 then
		return nil
	end
	local off = clamp(math.abs(at - (b.from + b.till) / 2) / ((b.till - b.from) / 2 + 25), 0, 1) -- 0 when it's overhead
	if Hash.at(n, SEED, 12) > b.storm * (0.66 - 0.3 * off) then
		return nil
	end
	return { at = at, far = 480 + (900 + 4600 * Hash.at(n, SEED, 13)) * (0.16 + 0.84 * off * off) + 900 * off, way = Hash.at(n, SEED, 14) * 2 * math.pi }
end

-- Every bolt you'd see between two moments
function Weather.bolts(a: number, b: number): { Bolt }
	local out: { Bolt } = {}
	for n = floor(a / SLOT), floor(b / SLOT) do
		local x = Weather.bolt(n)
		if x and x.at > a and x.at <= b then
			table.insert(out, x)
		end
	end
	return out
end

-- and every one you'd hear, between two moments
function Weather.claps(a: number, b: number): { Bolt }
	local out: { Bolt } = {}
	for n = floor(a / SLOT) - 2, floor(b / SLOT) do
		local x = Weather.bolt(n)
		if x then
			local heard = x.at + x.far / Weather.SOUND
			if heard > a and heard <= b then
				table.insert(out, x)
			end
		end
	end
	return out
end

-- How loud a clap is when it gets here, in decibels
function Weather.clap(far: number): number
	return 80 - 24 * math.log10(max(far, 480) / 700)
end

-- How bright it is with lightning just now, 0 to 1
function Weather.lit(t: number): number
	local most = 0
	for n = floor(t / SLOT) - 1, floor(t / SLOT) do
		local x = Weather.bolt(n)
		if x then
			most = max(most, Weather.flash(t - x.at, x.far))
		end
	end
	return most
end

-- How loud the thunder is just now: what's still rolling round, from anything in the last twelve seconds. 0 for none
function Weather.thunder(t: number): number
	local most = 0
	for n = floor(t / SLOT) - 2, floor(t / SLOT) do
		local x = Weather.bolt(n)
		if x then
			local since = t - x.at - x.far / Weather.SOUND
			if since >= 0 and since < 7 then
				most = max(most, Weather.clap(x.far) - max(0, since - 1.6) * 6)
			end
		end
	end
	return most
end

-- What the rain makes of the night, in decibels, to anything stood out in it
function Weather.loud(rain: number): number
	return if rain <= 0.01 then 0 else 30 + 22 * rain ^ 0.6
end

-- How bright the sky is with it, 0 to 1, so long after a bolt. Twice, quickly, and then it dies away; never more than that
function Weather.flash(since: number, far: number): number
	if since < 0 or since > 0.9 then
		return 0
	end
	local a = if since < 0.05 then 0.55 * since / 0.05 elseif since < 0.13 then 0.55 - 0.3 * (since - 0.05) / 0.08 elseif since < 0.17 then 0.25 + 0.75 * (since - 0.13) / 0.04 else (1 - (since - 0.17) / 0.73) ^ 2.6
	return a * clamp(1.15 - far / 7000, 0.25, 1)
end

return Weather
