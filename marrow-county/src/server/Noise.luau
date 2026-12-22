--!strict
-- Every sound that matters, on its way to every ear that cares. The same sums the player's own ears use.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Acoustics = require(ReplicatedStorage.Shared.Acoustics)

export type Ear = { pos: Vector3, house: number, floor: number, hear: (kind: string, at: Vector3, strength: number, who: Player?) -> () }

local Noise = {
	ears = {} :: { [any]: Ear },
	floor = 20, -- how loud the world itself is: wind, rain, the Hum
	mask = 0, -- thunder, for the moment it lasts
	steady = {} :: { { at: Vector3, level: number, house: number } }, -- machines still running: in the same building as one, it's all you can hear
}

-- level: decibels at one metre. carry: how much of it goes into the structure it's touching (0..1).
function Noise.emit(at: Vector3, level: number, carry: number, who: Player?, kind: string)
	local house = Acoustics.houseAt(at)
	local floor = math.max(Noise.floor, Noise.mask)
	local world = floor
	for _, ear in Noise.ears do
		local d = (ear.pos - at).Magnitude
		floor = world
		for _, s in Noise.steady do
			if s.house == ear.house then
				floor = math.max(floor, Acoustics.arrives(s.level, { loss = 0, length = (ear.pos - s.at).Magnitude }))
			end
		end
		-- even across open ground it couldn't be heard: don't bother with the walls
		local best = Acoustics.arrives(level, { loss = 0, length = d })
		if best > floor - 4 or (house and house.id == ear.house) then
			local got = -99
			if best > floor - 4 then
				got = Acoustics.arrives(level, Acoustics.path(at, ear.pos))
			end
			local strength = got - floor
			if house and house.id == ear.house and carry > 0.2 then
				-- through the boards; rain on the roof doesn't hide a footstep on the floor
				strength = math.max(strength, Acoustics.felt(level, carry, d) - 22 - (floor - 20) * 0.35)
			end
			if strength > ear.floor then
				ear.hear(kind, at, strength - ear.floor, who)
			end
		end
	end
end

return Noise
