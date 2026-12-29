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
	lamp = false, -- there's a light on your hat, so there needn't be one in your hand
}

local wetness: number? = nil
local extra = 0 -- how many more tools than four there are about you

-- The places there are for a tool, in the order they come round: what's to hand, your back, then the belt and the pack
function Worn.places(): { number }
	local out = {}
	for _, i in Outfit.ORDER do
		if Outfit.open(Worn.on, i) then
			table.insert(out, i)
		end
	end
	return out
end

function Worn.carrying(tools: { any })
	extra = Outfit.extra(tools)
	Worn.sum = Outfit.sum(Worn.on, wetness, extra)
end

function Worn.set(on: Outfit.On, wet: number?)
	wetness = wet
	Worn.on = on
	Worn.names = {}
	for at, w in on do
		Worn.names[at] = w.name
	end
	Worn.lamp = Outfit.lamp(on)
	Worn.changed += 1
	Worn.sum = Outfit.sum(on, wet, extra)
end

return Worn
