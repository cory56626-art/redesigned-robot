--!strict
-- Who has plate grown over them, and which piece of it a blow meets. Both sides ask: the server, for what the blow does;
-- your own device, for how it feels in your hands before the answer's back.
export type Set = { [string]: number }

local Plates = {
	-- how much blunt weight each will take before it comes away
	FULL = { headR = 60, headL = 60, backR = 76, backL = 76 } :: Set,
	NAMES = { "headR", "headL", "backR", "backL" },
}

function Plates.grown(kind: string): Set?
	return if kind == "crusted" then table.clone(Plates.FULL) else nil
end

-- where: the part of it that was hit. way: which way the blow was going. face: which way it's facing, on the level.
-- The skull's covered all round, and the shoulders and back; the front of it, below the chin, never closed over.
function Plates.met(set: Set, where: string, way: Vector3, face: Vector3, floored: boolean): string?
	local flat = way * Vector3.new(1, 0, 1)
	flat = if flat.Magnitude > 0.05 then flat.Unit else -face
	local side = flat:Dot(Vector3.new(-face.Z, 0, face.X)) -- 1: going toward its right
	local near, far = if side < 0 then "R" else "L", if side < 0 then "L" else "R"
	local lot
	if where == "head" then
		lot = "head"
	elseif where == "chest" and (floored or flat:Dot(face) > -0.62) then
		lot = "back"
	else
		return nil
	end
	if set[lot .. near] then
		return lot .. near
	elseif math.abs(side) < 0.45 and set[lot .. far] then
		return lot .. far -- more or less straight on: what's left of the other half is in the way as well
	end
	return nil
end

-- How many pieces are still on it
function Plates.left(set: Set?): number
	local n = 0
	if set then
		for _ in set do
			n += 1
		end
	end
	return n
end

return Plates
