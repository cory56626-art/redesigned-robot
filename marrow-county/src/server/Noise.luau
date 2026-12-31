--!strict
-- Every sound that matters, on its way to every ear that cares. The same sums the player's own ears use.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Acoustics = require(ReplicatedStorage.Shared.Acoustics)
local Sea = require(ReplicatedStorage.Shared.Sea)
local Shore = require(ReplicatedStorage.Shared.Shore)
local Weather = require(ReplicatedStorage.Shared.Weather)

-- feel: it goes by what comes up out of the ground, and this is how sharply, in decibels either way. Nothing: it has ears
export type Ear = { pos: Vector3, house: number, floor: number, feel: number?, hear: (kind: string, at: Vector3, strength: number, who: Player?) -> () }

local Noise = {
	ears = {} :: { [any]: Ear },
	floor = 20, -- how loud the world itself is: wind, the Hum
	mask = 0, -- thunder, for as long as it's rolling round
	steady = {} :: { { at: Vector3, level: number, house: number } }, -- machines still running: in the same building as one, it's all you can hear
	drops = 0, -- rain on the ground outside, 0 to 1: every one of them's a footstep, to something that feels for those
	pour = 0, -- and how loud it is, to something that listens
	lit = 0, -- lightning, just now
	surf = 0, level = 0, -- the wave that's going over now, and how high it's going over
	source = 0, -- how loud the one that's on its way now was, where it was made
	also = nil :: ((Vector3, number, Player?) -> ())?, -- anything else that takes notice (Gulls)
	named = nil :: ((Vector3, number, string, Player?) -> ())?, with = nil :: string?, -- what remembers it (Echo); and for a gun, which
	-- for the test panel (Command): who can't be heard at all; and who's to be told of every sound there is, and how many heard it
	unheard = {} :: { [Player]: boolean }, told = nil :: ((Vector3, number, string, Player?, number) -> ())?,
}

local log10, max = math.log10, math.max

-- What the sky's doing to all of it
local looked = -1
function Noise.sky()
	local now = workspace:GetServerTimeNow()
	if math.abs(now - looked) > 0.1 then
		looked = now
		local t = now - ((workspace:GetAttribute("Began") or now) :: number)
		Noise.drops, Noise.mask, Noise.lit = Weather.rain(t), Weather.thunder(t), Weather.lit(t)
		Noise.pour = Weather.loud(Noise.drops)
	end
end

-- What reaches the hands of something feeling for it. Bare boards pass a footstep right across a building, a pavement
-- half that; moss and carpet hardly give it up at all. Very little gets from a house to the ground outside, or back.
-- sea: how loud the surf is there. A wave going over is felt a good way up the beach; and thunder's felt everywhere
function Noise.tremor(level: number, carry: number, distance: number, from: number, to: number, sea: number?): number
	local lost = if from == to then 0 elseif from == 0 or to == 0 then 10 else 20
	return level + 20 * log10(max(carry, 0.02)) - 12 - 40 * log10(max(distance, 2) / 4) - lost - (if to == 0 then Noise.drops * 22 + max(0, (sea or 0) - 44) * 0.6 else 0) - max(0, Noise.mask - 50) * 0.6
end

-- How loud the sea is, somewhere. Walls keep some of it out; the bluff keeps it out of the valley altogether
local heard = -1
function Noise.sea(p: Vector3, house: number): number
	if p.Z < 40 or p.X < 210 then
		return 0
	end
	local now = workspace:GetServerTimeNow()
	if math.abs(now - heard) > 0.1 then
		heard = now
		local t = now - ((workspace:GetAttribute("Began") or now) :: number)
		Noise.surf, Noise.level = Sea.surf(t), Sea.level(t)
	end
	return Shore.loud(Shore.far(p.X, p.Z, Noise.level), Noise.surf) - (if house == 0 then 0 else 15)
end

-- level: decibels at one metre. carry: how much of it goes into the structure it's touching (0..1).
function Noise.emit(at: Vector3, level: number, carry: number, who: Player?, kind: string)
	if who and Noise.unheard[who] then
		return
	end
	local house = Acoustics.houseAt(at)
	local heard = 0
	Noise.source = level
	if Noise.named then
		(Noise.named :: any)(at, level, kind, who)
	end
	if Noise.also and kind ~= "gull" then
		(Noise.also :: any)(at, level, who)
	end
	Noise.sky()
	local world = math.max(Noise.floor, Noise.mask)
	for _, ear in Noise.ears do
		local d = (ear.pos - at).Magnitude
		-- standing at the edge of the sea, that's mostly what there is to hear
		local sea = Noise.sea(ear.pos, ear.house)
		-- and out in the rain, that is. A roof keeps some of it off
		local floor = max(world, sea, if ear.house == 0 then Noise.pour else Noise.pour - 8)
		if ear.feel then
			local strength = Noise.tremor(level, carry, (ear.pos - Vector3.new(0, 5, 0) - at).Magnitude, if house then house.id else 0, ear.house, sea) + ear.feel
			-- it isn't quite deaf. Shout, and it'll turn its head
			strength = max(strength, Acoustics.arrives(level, { loss = if house and house.id ~= ear.house or not house and ear.house ~= 0 then 24 else 0, length = d }) - floor - 24)
			if strength > ear.floor then
				heard += 1
				ear.hear(kind, at, strength - ear.floor, who)
			end
			continue
		end
		for _, s in Noise.steady do
			if s.house == ear.house then
				floor = math.max(floor, Acoustics.arrives(s.level, { loss = 0, length = (ear.pos - s.at).Magnitude }))
			end
		end
		-- even across open ground it couldn't be heard: don't bother with the walls
		local best = Acoustics.arrives(level, { loss = 0, length = d })
		local least = floor + math.min(-4, ear.floor)
		if best > least or (house and house.id == ear.house) then
			local got = -99
			if best > least then
				got = Acoustics.arrives(level, Acoustics.path(at, ear.pos))
			end
			local strength = got - floor
			if house and house.id == ear.house and carry > 0.2 then
				-- through the boards; rain on the roof doesn't hide a footstep on the floor
				strength = math.max(strength, Acoustics.felt(level, carry, d) - 22 - (floor - 20) * 0.35)
			end
			if strength > ear.floor then
				heard += 1
				ear.hear(kind, at, strength - ear.floor, who)
			end
		end
	end
	if Noise.told then
		(Noise.told :: any)(at, level, kind, who, heard)
	end
end

return Noise
