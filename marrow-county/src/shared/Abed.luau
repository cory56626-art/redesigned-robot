--!strict
-- Lying down: what there is in a house to lie on, where your head goes on it, how you get there and back, and how it looks
-- to somebody else.
local Rig = require(script.Parent.Rig)

-- eye: where your eyes are once you're down, from the middle of the foot of it. foot: which way your feet are, measured
-- round from the end the pillow's at. long: how much of its length there is to stretch out in
type Place = { eye: Vector3, foot: number, long: number }

local Abed = {
	KINDS = {
		bed = { { eye = Vector3.new(-0.55, 3.42, 2.42), foot = 0, long = 1 }, { eye = Vector3.new(1.05, 3.36, 2.42), foot = 0, long = 1 } },
		cot = { { eye = Vector3.new(0, 3.12, 2.05), foot = 0, long = 0.89 } },
		bunks = { { eye = Vector3.new(0, 3.32, 2.6), foot = 0, long = 1 }, { eye = Vector3.new(0, 6.14, 2.6), foot = 0, long = 1 } },
		sofa = { { eye = Vector3.new(-1.62, 2.44, -0.2), foot = -math.pi / 2, long = 0.62 } },
	} :: { [string]: { Place } },
	SIZES = { bed = 4.1, cot = 3.03, bunks = 3.8, sofa = 5.24 } :: { [string]: number }, -- how wide each of them is when it's as big as it was made
	NAMES = { bed = "BED", cot = "COT", bunks = "BUNK", sofa = "SOFA" } :: { [string]: string },
	UNDER = 1.2, -- how far under your eyes what you're lying on is, with your head up on a pillow
	DOWN = 1.5, UP = 0.8, -- how long it takes to get into it, and out of it again
}

local UP = Vector3.yAxis

-- Where your eyes are on each of the places there are on something, looking along yourself at your feet
function Abed.places(p: BasePart): { CFrame }
	local out = {}
	local foot, k = p.CFrame * CFrame.new(0, -p.Size.Y / 2, 0), p.Size.X / (Abed.SIZES[p.Name] or p.Size.X)
	for _, x in Abed.KINDS[p.Name] or {} do
		table.insert(out, foot * CFrame.new(x.eye * k) * CFrame.Angles(0, x.foot, 0))
	end
	return out
end

function Abed.long(name: string, n: number): number
	local k = Abed.KINDS[name]
	return if k and k[n] then k[n].long else 1
end

-- Where your eyes go between the one and the other: down on to the edge of it, and back. u: 0 on your feet, 1 with your
-- head on the pillow
function Abed.path(up: Vector3, at: CFrame, u: number): Vector3
	local sat = at.Position + at.LookVector * 1.7 + UP * 1.6
	return up * ((1 - u) * (1 - u)) + sat * (2 * u * (1 - u)) + at.Position * (u * u)
end

-- Where the middle of the blanket goes, on whatever's being lain on, with its top end toward your chin
function Abed.blanket(at: CFrame, long: number): CFrame
	return at * CFrame.new(0, -Abed.UNDER, -1 - 2.3 * long)
end

-- Somebody else, on their back, with both hands on the edge of the blanket. breath: -1..1. turned: how far round their
-- head is, + to their left. knees: 1 if there isn't the length for them to lie out flat, and their knees are up
function Abed.lie(rig: Rig.Rig, at: CFrame, breath: number, turned: number, knees: number)
	local ix, home, joints, world = rig.index, rig.home, rig.joints, rig.world
	local foot = at.LookVector
	-- stood up, its feet are at y 0 and it's facing -z. Laid down, the top of it's toward the pillow and it's facing the ceiling
	local r = CFrame.fromMatrix(Vector3.zero, foot:Cross(UP), -foot, -UP)
	-- (home's from the middle of the mesh)
	local tall = home[ix.Head].Position.Y
	local lies = at.Position + foot * 0.2 - UP * (Abed.UNDER - 0.44)
	local base = CFrame.new(lies - r * Vector3.new(0, tall, 0)) * r
	rig.mesh.CFrame = base
	for i in joints do
		Rig.put(rig, i, base * home[i])
	end
	local up = UP * (0.025 * breath)
	Rig.put(rig, ix.Chest, base * home[ix.Chest] + up)
	-- a pillow under their head
	Rig.carry(rig, ix.Neck, CFrame.Angles(-0.3, 0, 0))
	Rig.carry(rig, ix.Head, CFrame.Angles(-0.32, 0, 0) * CFrame.Angles(0, turned, 0))
	if ix.Jaw then
		Rig.carry(rig, ix.Jaw, CFrame.Angles(-0.08, 0, 0))
	end
	for _, side in { "L", "R" } do
		local s = if side == "L" then -1 else 1
		Rig.carry(rig, ix["Clav" .. side])
		local u, l, h = ix["UpArm" .. side], ix["LoArm" .. side], ix["Hand" .. side]
		local from = (world[ix["Clav" .. side]] * joints[u].rest).Position
		-- on the edge of it, under their chin
		local to = base * Vector3.new(0.36 * s, tall - 0.98, -0.66) + up
		local fold = base:VectorToWorldSpace(Vector3.new(0.75 * s, -0.7, 0.8))
		local mid, stop = Rig.reach(from, to, joints[l].rest.Position.Magnitude, joints[h].rest.Position.Magnitude, fold)
		local out = (from + stop) / 2 - mid
		out = if out.Magnitude > 0.05 then out else -fold
		Rig.put(rig, u, Rig.aim(from, mid, out))
		Rig.put(rig, l, Rig.aim(mid, stop, out))
		-- the back of the hand uppermost
		local y = base:VectorToWorldSpace(Vector3.new(-0.5 * s, 0.75, -0.1)).Unit
		local z = -UP
		z = (z - y * z:Dot(y)).Unit
		Rig.put(rig, h, CFrame.fromMatrix(stop, y:Cross(z), y, z))
		if knees > 0 then
			Rig.carry(rig, ix["Thigh" .. side], CFrame.Angles((0.95 + 0.1 * s) * knees, 0, 0))
			Rig.carry(rig, ix["Calf" .. side], CFrame.Angles(-(1.95 + 0.1 * s) * knees, 0, 0))
			Rig.carry(rig, ix["Foot" .. side], CFrame.Angles(0.5 * knees, 0, 0))
		else
			-- (the blanket's got the shape of them in it already. Theirs sink into the bed, out of its way)
			Rig.carry(rig, ix["Thigh" .. side], CFrame.Angles(-0.33, 0, 0))
			Rig.carry(rig, ix["Calf" .. side])
			Rig.carry(rig, ix["Foot" .. side], CFrame.Angles(-0.7, 0, 0))
		end
		for _, f in { "Fing" .. side .. "1", "Fing" .. side .. "2" } do
			if ix[f] then
				Rig.carry(rig, ix[f], CFrame.Angles(1, 0, 0))
			end
		end
		for _, f in { "Thumb" .. side .. "1", "Thumb" .. side .. "2" } do
			if ix[f] then
				Rig.carry(rig, ix[f], CFrame.Angles(0.45, 0, 0))
			end
		end
	end
end

return Abed
