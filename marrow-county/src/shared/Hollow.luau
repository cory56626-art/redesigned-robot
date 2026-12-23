--!strict
-- The hollow places in a house: a flue nobody uses, a run of pipe, a cupboard somebody walled up. Each of them's boxed in
-- against a wall from floor to ceiling, with a way into it at the bottom that's been papered over.
local Plan = require(script.Parent.Plan)

local Hollow = {
	WIDE = 2.6, DEEP = 1.3, -- how much of the room it takes up
	THICK = 0.12, -- what it's boxed in with
	SKIN = 0.28, -- and the wall behind it
	HATCH = Vector3.new(1.9, 2.1, 0.06), -- the way in
	TOP = 6.6, -- there's nothing but wall above this
	LIFTS = 1.5, -- how far round the hatch comes when something's under it
}

local TURN: { [string]: number } = { n = 0, s = math.pi, e = -math.pi / 2, w = math.pi / 2 }

-- Stood on the floor, against the wall it's in, looking out of it
function Hollow.at(house: CFrame, h: Plan.Hollow): CFrame
	return house * CFrame.new(h.x, 0, h.z) * CFrame.Angles(0, TURN[h.face], 0) * CFrame.new(0, 0, -Hollow.SKIN)
end

-- Which room of the drawing it's in
function Hollow.room(b: Plan.Blueprint, h: Plan.Hollow): number
	local a = TURN[h.face]
	return Plan.roomAt(b, h.x - math.sin(a), h.z - math.cos(a))
end

-- The hatch, lifted so far (0..1). It's hung from its top edge, and it opens into the room
function Hollow.hatch(at: CFrame, lift: number): CFrame
	local s = Hollow.HATCH
	return at * CFrame.new(0, s.Y, -Hollow.DEEP - s.Z * 0.2) * CFrame.Angles(lift * Hollow.LIFTS, 0, 0) * CFrame.new(0, -s.Y / 2, 0)
end

return Hollow
