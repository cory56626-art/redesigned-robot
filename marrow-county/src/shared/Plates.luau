--!strict
-- Who has plate grown over them, and which piece of it a blow meets. Both sides ask: the server, for what the blow does;
-- your own device, for how it feels in your hands before the answer's back.
-- (A Crusted's skull and shoulders. The rest is what the others have grown since they learnt what kills them: Lessons.)
export type Set = { [string]: number }

-- what's on each limb: the thick of it, or else the scabs
local LIMB: { [string]: { string } } = { legL = { "shinL", "scabD" }, legR = { "shinR", "scabB" }, armL = { "clubL", "scabC" }, armR = { "clubR", "scabE" } }

local Plates = {
	-- how much blunt weight each will take before it comes away
	FULL = { headR = 60, headL = 60, backR = 76, backL = 76 } :: Set,
	NAMES = { "headR", "headL", "backR", "backL" },
	BELL = 60, -- and there's more bell to a Bellwether than there is of him
}

function Plates.grown(kind: string): Set?
	return if kind == "crusted" then table.clone(Plates.FULL) elseif kind == "bellwether" then { bell = Plates.BELL } else nil
end

-- where: the part of it that was hit. way: which way the blow was going. face: which way it's facing, on the level.
-- The skull's covered all round, and the shoulders and back; the front of it, below the chin, never closed over.
function Plates.met(set: Set, where: string, way: Vector3, face: Vector3, floored: boolean): string?
	local flat = way * Vector3.new(1, 0, 1)
	flat = if flat.Magnitude > 0.05 then flat.Unit else -face
	local limb = LIMB[where]
	if limb then
		-- (nothing's closed over all of a leg or an arm but what grew there for it)
		return if set[limb[1]] then limb[1] elseif set[limb[2]] then limb[2] else nil
	end
	if set.bell then
		-- it goes all the way round, and he's inside it. (His head isn't, or not all of it, if you can get down to where it is)
		return if where == "chest" or where == "belly" then "bell" else nil
	end
	local side = flat:Dot(Vector3.new(-face.Z, 0, face.X)) -- 1: going toward its right
	local near, far = if side < 0 then "R" else "L", if side < 0 then "L" else "R"
	local lot: string? = nil
	if where == "head" then
		lot = "head"
	elseif where == "chest" and (floored or flat:Dot(face) > -0.62) then
		lot = "back"
	elseif where ~= "chest" then
		return nil
	end
	if where == "chest" and set.breast and not floored and flat:Dot(face) < -0.1 then
		return "breast"
	elseif not lot then
		return if set.scabA then "scabA" else nil
	end
	local name = lot :: string
	if set[name .. near] then
		return name .. near
	elseif math.abs(side) < 0.45 and set[name .. far] then
		return name .. far -- more or less straight on: what's left of the other half is in the way as well
	end
	return if where == "chest" and set.scabA then "scabA" else nil
end

-- A scab's no armour. An edge won't go in; but it's brittle, and something heavy takes it off and hurts more for it
function Plates.scab(name: string?): boolean
	return name ~= nil and string.sub(name, 1, 4) == "scab"
end

-- How much of a blow goes into whatever it's met. There's no edge that'll do anything to a bell but ring it; nor will knuckles
function Plates.weight(name: string, blunt: number, blade: number, edge: boolean): number
	return if name == "bell" then (if edge or blunt < 12 then 0 else blunt) else blunt + blade * 0.12
end

-- and out of a gun. (It's only thin: it was never meant for anything but the noise)
function Plates.shot(name: string, weight: number): number
	return if name == "bell" then weight * 1.5 else weight
end

-- How much of it's up at the top, and wants to come down
function Plates.top(set: Set?): number
	local n = 0
	for _, name in Plates.NAMES do
		if set and set[name] then
			n += 1
		end
	end
	return n
end

-- Does it make that part of them any thicker?
function Plates.thick(set: Set?, where: string): boolean
	if not set then
		return false
	elseif where == "head" then
		return (set.headR or set.headL) ~= nil
	elseif where == "chest" then
		return (set.backR or set.backL or set.breast or set.bell) ~= nil
	end
	local limb = LIMB[where]
	return limb ~= nil and set[limb[1]] ~= nil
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
