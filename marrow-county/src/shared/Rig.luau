--!strict
--!optimize 2
-- Reads a skinned mesh's skeleton and poses it from world-space frames.
-- Every limb bone points down its limb along Y and hinges about X, with Z the way it folds (elbows) or away from it (knees).
local Rig = {}

export type Joint = { name: string, parent: number, rest: CFrame, bone: Bone }
export type Rig = {
	mesh: MeshPart,
	joints: { Joint },
	index: { [string]: number },
	home: { CFrame }, -- where each joint sits at rest, in the mesh's own space
	world: { CFrame }, -- where each joint is now
	floor: number, -- how far the soles are below the middle of the mesh
}

function Rig.read(mesh: MeshPart): Rig
	local joints: { Joint }, index: { [string]: number }, home: { CFrame } = {}, {}, {}
	local function walk(from: Instance, parent: number, cf: CFrame)
		for _, c in from:GetChildren() do
			if c:IsA("Bone") then
				table.insert(joints, { name = c.Name, parent = parent, rest = c.CFrame, bone = c })
				local i = #joints
				index[c.Name] = i
				home[i] = cf * c.CFrame
				walk(c, i, home[i])
			end
		end
	end
	walk(mesh, 0, CFrame.identity)
	return { mesh = mesh, joints = joints, index = index, home = home, world = table.clone(home), floor = mesh.Size.Y / 2 }
end

-- Puts one joint at a world frame. Parents must be put before their children.
function Rig.put(r: Rig, i: number, cf: CFrame)
	local j = r.joints[i]
	local p = if j.parent > 0 then r.world[j.parent] else r.mesh.CFrame
	r.world[i] = cf
	j.bone.Transform = (p * j.rest):Inverse() * cf
end

-- Leaves a joint where its parent carries it, turned by `turn` from rest
function Rig.carry(r: Rig, i: number, turn: CFrame?): CFrame
	local j = r.joints[i]
	local p = if j.parent > 0 then r.world[j.parent] else r.mesh.CFrame
	local cf = p * j.rest
	if turn then
		cf *= turn
		j.bone.Transform = turn
	else
		j.bone.Transform = CFrame.identity
	end
	r.world[i] = cf
	return cf
end

-- Two bones reaching from `from` to `to`. `fold` is the way the middle joint points (knees forward, elbows back).
-- Returns the middle joint, and where the end really got to.
function Rig.reach(from: Vector3, to: Vector3, a: number, b: number, fold: Vector3): (Vector3, Vector3)
	local d = to - from
	local len = d.Magnitude
	if len < 1e-4 then
		d, len = Vector3.new(0, -1e-3, 0), 1e-3
	end
	local u = d / len
	local full = (a + b) * 0.998
	if len > full then
		len = full
	elseif len < math.abs(a - b) + 0.05 then
		len = math.abs(a - b) + 0.05
	end
	local out = fold - u * fold:Dot(u)
	out = if out.Magnitude > 1e-3 then out.Unit else u:Cross(Vector3.xAxis).Unit
	local along = (a * a - b * b + len * len) / (2 * len)
	local off = math.sqrt(math.max(0, a * a - along * along))
	return from + u * along + out * off, from + u * len
end

-- Round a wrist, a little way up the sleeve: X back along the arm, Z into the wrist from the back of the hand, and Y across it,
-- which is up when you lift it to read the time
function Rig.cuff(r: Rig, side: string): CFrame
	local hand, low = r.world[r.index["Hand" .. side]], r.world[r.index["LoArm" .. side]]
	local a = low.YVector
	local z = hand.ZVector - a * hand.ZVector:Dot(a)
	z = if z.Magnitude > 0.05 then z.Unit else low.ZVector
	return CFrame.fromMatrix(hand.Position - a * 0.13, -a, a:Cross(z), z)
end

-- A wrist, with the fingers closed round a bar. at: middle of the grip; along: the bar, toward the thumb; way: where the
-- knuckles face; thick: half how thick it is
function Rig.grasp(side: string, at: Vector3, along: Vector3, way: Vector3, thick: number, tilt: number?): CFrame
	local a = tilt or 0.33
	local y0 = way - along * way:Dot(along)
	y0 = if y0.Magnitude > 0.01 then y0.Unit else along:Cross(Vector3.xAxis).Unit
	local x0 = if side == "R" then along else -along
	local z = x0:Cross(y0)
	local s = if side == "R" then 1 else -1
	local x = x0 * math.cos(a) - y0 * (math.sin(a) * s)
	local y = x0 * (math.sin(a) * s) + y0 * math.cos(a)
	return CFrame.fromMatrix(at - y * 0.3 - z * (0.075 + thick), x, y, z)
end

-- A frame at `at`, Y toward `to`, Z as near as possible to `z`
function Rig.aim(at: Vector3, to: Vector3, z: Vector3): CFrame
	local y = to - at
	y = if y.Magnitude > 1e-4 then y.Unit else -Vector3.yAxis
	local x = y:Cross(z)
	x = if x.Magnitude > 1e-4 then x.Unit else y:Cross(Vector3.new(0.3, 0.2, 0.9)).Unit
	return CFrame.fromMatrix(at, x, y, x:Cross(y))
end

return Rig
