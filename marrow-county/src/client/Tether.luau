--!strict
-- The rope that used to ring it. It still runs back off the wheel, and whoever's walking behind has hold of it: the one hand,
-- the inside one, the same as they'd have done for anybody. When it stops they let go, and it lies there.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Land = require(Shared:WaitForChild("Land"))
local Sexton = require(Shared:WaitForChild("Sexton"))

-- What one of them's got to do with it. much: how far it's got hold; side: which hand, -1 the left; at: where that goes
export type Hold = { much: number, side: number, at: CFrame }

local Tether = {}

local BITS = 4 -- lengths of it, from one hand to the next
local MOST = 10
local FAR = 150
local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis
local HEMP = Color3.fromRGB(128, 112, 84)
-- parts: the lengths of it; long: how long each was last told to be; shown: how many there are to see; due: frames till it's
-- worth laying out again
type Rope = { parts: { BasePart }, long: { number }, shown: number, due: number, bits: number }
local ropes: { [number]: Rope } = {}
local folder: Instance? = nil
local min, max, clamp = math.min, math.max, math.clamp

local function lengths(id: number): Rope
	local r = ropes[id]
	if r then
		return r
	end
	local where: Instance = folder or Instance.new("Folder")
	if not folder then
		where.Name = "Tether"
		where.Parent = workspace
		folder = where
	end
	local new: { BasePart } = {}
	for k = 1, BITS * MOST do
		local p = Instance.new("Part")
		p.Name = "Rope"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.AudioCanCollide = true, false, false, false, false, false
		p.Material = Enum.Material.Fabric
		p.Color = HEMP
		p.Transparency = 1
		p.Parent = where
		new[k] = p
	end
	local rope: Rope = { parts = new, long = table.create(BITS * MOST, 0), shown = 0, due = 0, bits = BITS }
	ropes[id] = rope
	return rope
end

local function away(id: number)
	local r = ropes[id]
	if r then
		for _, p in r.parts do
			p:Destroy()
		end
		ropes[id] = nil
	end
end

local function low(p: Vector3): Vector3
	return Vector3.new(p.X, max(p.Y, Land.height(p.X, p.Z) + 0.08), p.Z)
end

-- order: everybody there is, once they've all been stood where they are (Herd)
function Tether.step(dt: number, order: { any })
	local seen: { [number]: boolean } = {}
	for _, o in order do
		if o.kind ~= "bellwether" or o.dead or o.level > 3 or o.dist > FAR or not o.plates.wheel then
			continue
		end
		seen[o.id] = true
		local face = Vector3.new(math.sin(o.yaw), 0, math.cos(o.yaw))
		local goes = o.vel.Magnitude > 0.8
		-- who's behind him, nearest first
		local line = {}
		for _, f in order do
			if f.beat == 1 and f ~= o and not f.hoof and not f.dead and not f.down and f.level < 4 then
				local off = (f.pos - o.pos) * FLAT
				local far = off.Magnitude
				if far < 46 then
					table.insert(line, { f = f, far = far })
				end
			end
		end
		table.sort(line, function(a: any, b: any): boolean
			return a.far < b.far
		end)
		local on = o.w.rig.world[o.w.rig.index[Sexton.rope.bone]] * Sexton.rope.at
		local nodes: { Vector3 } = { on.Position }
		local rope = lengths(o.id)
		rope.due -= 1
		local lay = rope.due <= 0
		if lay then
			rope.due = if o.dist < 42 then 1 elseif o.dist < 80 then 2 else 4
		end
		for _, l in line do
			local f = l.f
			local ahead = Vector3.new(math.sin(f.yaw), 0, math.cos(f.yaw))
			local right = ahead:Cross(UP)
			local side = ((nodes[#nodes] - f.pos) * FLAT):Dot(right)
			local h: Hold = f.rope or { much = 0, side = if side < 0 then -1 else 1, at = CFrame.identity }
			f.rope = h
			local holds = goes and f.mood == "idle" and f.vel.Magnitude > 0.6 and #nodes < MOST - 1 and ((f.pos - nodes[#nodes]) * FLAT).Magnitude < 12
			h.much = clamp(h.much + dt * (if holds then 1.6 else -2.4), 0, 1)
			if h.much < 0.05 and math.abs(side) > 0.6 then
				h.side = if side < 0 then -1 else 1
			end
			local at = f.pos + right * (h.side * 0.95) + ahead * 1.05 + UP * 2.95
			local y = (f.pos + UP * 4.7 + right * (h.side * 0.7) - at).Unit
			local x = y:Cross(ahead)
			x = if x.Magnitude > 0.05 then x.Unit else right
			h.at = CFrame.fromMatrix(at, x, y, x:Cross(y))
			if h.much > 0.25 then
				if not lay then
					table.insert(nodes, at)
					continue
				end
				local k = f.w.rig.index[if h.side < 0 then "HandL" else "HandR"]
				local hand = f.w.rig.world[k] * Vector3.new(0, -0.3, -0.12)
				table.insert(nodes, low(hand:Lerp(low(hand - UP * 6), 1 - h.much)))
			end
		end
		if not lay then
			continue
		end
		-- and what's left over drags along behind
		local last = nodes[#nodes]
		local back = if #nodes > 1 then ((last - nodes[#nodes - 1]) * FLAT) else -face
		back = if back.Magnitude > 0.1 then back.Unit else -face
		table.insert(nodes, low(last * FLAT + back * (if #nodes > 1 then 1.8 else 3.4)))
		table.insert(nodes, low(nodes[#nodes] * FLAT + back * 3.5))
		local bits = if o.dist < 34 then BITS else 2
		local n = 0
		for i = 1, #nodes - 1 do
			local a, b = nodes[i], nodes[i + 1]
			local far = (b - a).Magnitude
			local sag = if i == #nodes - 1 then 0 else min(1.5, 0.11 * far)
			local lies = i >= #nodes - 2 -- (the only two of them that ever get near the ground)
			local was = a
			for k = 1, bits do
				local u = k / bits
				local p = a:Lerp(b, u) - UP * (4 * sag * u * (1 - u))
				if lies and k < bits then
					p = low(p)
				end
				local long = (p - was).Magnitude
				if long > 0.02 and n < #rope.parts then
					n += 1
					local bit_ = rope.parts[n]
					if math.abs(long - rope.long[n]) > 0.03 then
						rope.long[n] = long
						bit_.Size = Vector3.new(0.15, 0.15, long + 0.07)
					end
					bit_.CFrame = CFrame.lookAt((p + was) / 2, p)
				end
				was = p
			end
		end
		for i = rope.shown + 1, n do
			rope.parts[i].Transparency = 0
		end
		for i = n + 1, rope.shown do
			rope.parts[i].Transparency = 1
		end
		rope.shown = n
	end
	for id in ropes do
		if not seen[id] then
			away(id)
		end
	end
end

-- Which hand, and how much of it: for one of them that's got hold (Walker)
function Tether.grip(h: Hold): ({ CFrame }, { number }, { number })
	return { h.at, h.at }, if h.side < 0 then { h.much, 0 } else { 0, h.much }, { 0.85, 0.85 }
end

return Tether
