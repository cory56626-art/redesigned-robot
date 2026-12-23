--!strict
-- The Wrack: how far it can reach, how it lies under its heap, and how much it takes to get your foot back. The server goes
-- by these, and so does every body drawn from them.
local Wrack = {
	NEAR = 3.1, -- this close to the middle of its heap, and it comes for you
	OUT = 2.7, -- as far as it can throw itself from there, half buried
	HOLD = 1.7, -- how far in front of its neck your foot is, once it has it
	LEASH = 0.85, -- how far your feet can get from its hand
	PULL = 2.8, -- seconds of pulling as hard as you can
	NAPE = 0.3, -- how far behind its neck what's on its back begins
	WIDE = 4.4, -- and no wider than this, once it's on: the rest's been left in the sand
	SETTLED = 0.18, -- how far a heap has settled into the sand
	QUIET = 7, -- come nearer than this and it stops breathing
	UNDER = 2.3, -- seconds it takes to get itself back under
}

-- How much of a heap that size goes along with it; and how far behind its neck the middle of that comes
function Wrack.worn(size: Vector3): number
	return math.min(0.82, Wrack.WIDE / size.X)
end
function Wrack.back(size: Vector3): number
	return size.Z * Wrack.worn(size) / 2 + Wrack.NAPE
end

-- Where a heap of this size lies, if the middle of it's on the ground here and it's turned this way
function Wrack.rest(size: Vector3, at: Vector3, face: Vector3): CFrame
	return CFrame.lookAlong(at + Vector3.new(0, size.Y / 2 - Wrack.SETTLED, 0), face)
end

-- How far a living one's risen (0..1) at a time: in slowly, held a moment, and out. Never in time with the sea
function Wrack.breath(t: number, seed: number): number
	local u = (t / (4.2 + 0.9 * (seed % 10) / 10) + seed * 0.37) % 1
	return if u < 0.42 then 0.5 - 0.5 * math.cos(math.pi * u / 0.42) elseif u < 0.5 then 1 elseif u < 0.82 then 0.5 + 0.5 * math.cos(math.pi * (u - 0.5) / 0.32) else 0
end

return Wrack
