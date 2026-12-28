--!strict
-- What you've got on, as the server last said.
local Shared = game:GetService("ReplicatedStorage").Shared
local Outfit = require(Shared.Outfit)

local Worn = {
	on = {} :: Outfit.On,
	names = {} :: { [string]: string }, -- only what's where
	piece = Outfit.all, enough = Outfit.ENOUGH, first = Outfit.FIRST,
	changed = 0, -- goes up whenever any of it does
	sum = Outfit.sum(nil), -- and what it all comes to
}

function Worn.set(on: Outfit.On, wet: number?)
	Worn.on = on
	Worn.names = {}
	for at, w in on do
		Worn.names[at] = w.name
	end
	Worn.changed += 1
	Worn.sum = Outfit.sum(on, wet)
end

return Worn
