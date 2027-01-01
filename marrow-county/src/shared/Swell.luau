--!strict
-- The Swell. The Hum comes and goes the way the tide does, a little of it every night. Every seventh night it comes all the
-- way in, and so do they: to wherever you are, in one lot after another, until it goes out again. There's no last one of
-- these. Each is worse than the one before, up to a point. How much of all this there is, is up to whoever's county it is.
local County = require(script.Parent.County)
local Terms = require(script.Parent.Terms)

-- hours run on past midnight here: 26 is two in the morning
local Swell = { EVERY = 7, EVE = 18.6, HUSH = 20.4, FIRST = 21, LAST = 27.2, OVER = 28.6 }

-- When it comes, how many are in it, and how many of those at once. last: whoever leads the last of them comes too
export type Wave = { hour: number, all: number, most: number, last: boolean }

function Swell.late(hour: number): number
	return if hour < 12 then hour + 24 else hour
end

-- One that came while you were up the river, and had nobody to come for. It's waited (Home): which night it'll be, and which
-- of them it is
local function owed(): (number?, number)
	local on, n = workspace:GetAttribute("OwedOn"), workspace:GetAttribute("Owed")
	if type(on) == "number" and type(n) == "number" and County.land() == "coast" and Terms.k("swell") > 0 then
		return on, n
	end
	return nil, 0
end

-- Which of them it is tonight, the first being 1. Nil if it isn't one of those nights. (They don't come to Ellery)
function Swell.number(night: number): number?
	local on, n = owed()
	if on == night then
		return n
	elseif County.land() ~= "coast" then
		return nil
	end
	if night < Swell.EVERY or night % Swell.EVERY ~= 0 or Terms.k("swell") <= 0 then
		return nil
	end
	return night // Swell.EVERY
end

-- How many nights there are to go. 0: it's tonight
function Swell.toGo(night: number): number
	local left = (Swell.EVERY - night % Swell.EVERY) % Swell.EVERY
	local on = owed()
	return if on and on >= night then math.min(left, on - night) else left
end

local function times(n: number, k: number): number
	return math.max(1, math.floor(n * k + 0.5))
end

function Swell.waves(n: number, crew: number): { Wave }
	local k = Terms.k("swell") * Terms.k("many")
	local of = if n <= 1 then 3 elseif n < 5 then 4 else 5
	local deep = math.min(n, 9)
	local out: { Wave } = {}
	for i = 1, of do
		out[i] = {
			hour = Swell.FIRST + (Swell.LAST - Swell.FIRST) * (i - 1) / (of - 1),
			all = math.min(60, times((4 + 0.8 * deep + 1.2 * (i - 1)) * (1 + 0.7 * (crew - 1)), k)),
			-- (as many as a phone can draw and a house has windows for)
			most = math.min(18, times(math.min(4 + (deep + 1) // 2, 8) + 2 * (crew - 1), math.sqrt(k))),
			last = i == of,
		}
	end
	return out
end

-- Who's in it. have: how many of those that take some stopping are up and about already; roll: 0 to 1
function Swell.draw(n: number, i: number, have: number, roll: number): string
	if have < 1 + n // 2 then
		local crusted = math.min(0.22, 0.03 + 0.03 * n + 0.04 * (i - 1))
		local dowser = math.min(0.18, 0.03 + 0.02 * n + 0.03 * (i - 1))
		if roll < crusted then
			return "crusted"
		elseif roll < crusted + dowser then
			return "dowser"
		end
	end
	-- (and as often one sort as the other, whatever's left of it)
	return if roll * 977 % 1 < 0.5 then "fresh" else "resident"
end

-- What the county has to say about it in the morning, for the night to come
local COUNT = { "One night", "Two nights", "Three nights", "Four nights", "Five nights", "Six nights" }
function Swell.said(night: number): string?
	if Terms.k("swell") <= 0 then
		return nil
	end
	local left = Swell.toGo(night)
	if left == 0 then
		return "Tonight the Hum comes all the way in, and they will come in with it. Be behind something by nine."
	elseif left == 1 then
		return "Tomorrow night the Hum comes all the way in. Board what you mean to keep."
	elseif left == Swell.EVERY - 1 and night > Swell.EVERY then
		return "The Hum has gone out. Six nights until it's back."
	end
	return COUNT[left] .. " until the Hum comes all the way in."
end

-- What's in the box on the step in the morning. fell: somebody died of it. roll: 0 to 1, for the best of what's in there
local BEST = { "gun12", "lever", "gun38", "crossbow", "nailgun", "axe", "sledge" }
function Swell.box(n: number, fell: boolean, roll: number): ({ [string]: number }, string?)
	local k = Terms.k("find") * (if fell then 0.5 else 1)
	local deep = math.min(n, 6)
	local counts = {
		round38 = times(6 + 2 * deep, k), shell12 = times(3 + deep, k), round762 = times(2 + deep, k), nails = times(12, k),
		rags = 2, medbox = 1, food = 2, water = 1, tape = 1, metal = 1 + deep // 2, fuel = 1,
	}
	return counts, if fell then nil else BEST[math.min(#BEST, 1 + math.floor(roll * #BEST))]
end

return Swell
