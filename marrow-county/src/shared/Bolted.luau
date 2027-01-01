--!strict
-- What's been bolted on to a thing, where you can see it: wound round the grip, clamped to the head, taped under the barrel.
-- They're plain parts, hung on whatever they're on, and nothing ever touches them. Places are in the thing's own model,
-- measured from the bottom of it (and a gun's from its grip, as everything about a gun is).
local Grades = require(script.Parent.Grades)
local Items = require(script.Parent.Items)
local Look = require(script.Parent.EquipmentLook)

local Bolted = {}
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local M = Enum.Material
local CLOTH = { Color3.fromRGB(126, 118, 100), Color3.fromRGB(104, 97, 82) }
local STEEL, BRIGHT, DARK = Color3.fromRGB(112, 114, 112), Color3.fromRGB(186, 190, 190), Color3.fromRGB(44, 43, 41)
local CORD, TAPE, HIDE = Color3.fromRGB(166, 139, 96), Color3.fromRGB(128, 130, 128), Color3.fromRGB(94, 68, 46)
local PAINT = Color3.fromRGB(214, 138, 42)
local LENS, BEAD = Color3.fromRGB(255, 238, 196), Color3.fromRGB(240, 236, 220)

-- How thick each of them is where you hold it: the middle of the shaft, and half of it each way
type Shaft = { x: number, z: number, rx: number, rz: number }
local function shaft(x: number, z: number, rx: number, rz: number): Shaft
	return { x = x, z = z, rx = rx, rz = rz }
end
local SHAFT: { [string]: Shaft } = {
	hammer = shaft(-0.017, -0.007, 0.043, 0.028), crowbar = shaft(0, -0.103, 0.034, 0.031), wrench = shaft(0.066, 0.002, 0.052, 0.03),
	hatchet = shaft(0.002, -0.114, 0.034, 0.076), machete = shaft(0, -0.026, 0.065, 0.066), bat = shaft(0, 0, 0.048, 0.048), axe = shaft(0.002, -0.147, 0.042, 0.066),
	spade = shaft(0, 0.024, 0.052, 0.053), sledge = shaft(0, 0, 0.074, 0.063), boathook = shaft(0.01, 0.184, 0.063, 0.063), leg = shaft(0, 0, 0.083, 0.082),
	pipe = shaft(0, 0, 0.061, 0.061), haft = shaft(0, 0.05, 0.052, 0.078), pole = shaft(0, 0, 0.058, 0.057), bow = shaft(0, -0.29, 0.1, 0.098),
	stonespear = shaft(0, 0, 0.09, 0.088), mallet = shaft(0.002, 0.025, 0.086, 0.088), stoneaxe = shaft(-0.007, 0.172, 0.084, 0.086),
	ironpick = shaft(0.002, 0.075, 0.083, 0.08), pickaxe = shaft(-0.008, 0.12, 0.084, 0.08),
}
-- (a bow's bent, and the wood of it comes back toward you the further you go from the middle)
local function bend(mesh: string, y: number): number
	return if mesh == "bow" then 0.25 * math.max(0, math.abs(y - 1.96) - 0.3) ^ 1.4 else 0
end
-- A band's round the heavy end of it. size: nothing, if it only goes round the shaft there
local BAND: { [string]: { { y: number, at: Vector3?, size: Vector3?, r: number? } } } = {
	hammer = { { y = 0.955, at = V(-0.017, 0, 0), size = V(0.1, 0.12, 0.105) } }, crowbar = { { y = 1.42, r = 0.05 } }, wrench = { { y = 1.05, at = V(0, 0, 0.002), size = V(0.29, 0.08, 0.085) } },
	bat = { { y = 2.3, r = 0.118 }, { y = 2.68, r = 0.116 } }, leg = { { y = 1.56, r = 0.103 }, { y = 1.86, r = 0.103 } }, pipe = { { y = 2.3, r = 0.076 }, { y = 2.56, r = 0.076 } },
	haft = { { y = 2.42, at = V(0, 0, 0.024), size = V(0.125, 0.09, 0.225) }, { y = 2.72, at = V(0, 0, 0.018), size = V(0.125, 0.09, 0.235) } },
	spade = { { y = 3.5, at = V(0, 0, -0.03), size = V(0.58, 0.07, 0.075) } }, sledge = { { y = 3.18, at = V(0, 0, 0), size = V(0.22, 0.33, 0.325) } },
	mallet = { { y = 1.28, at = V(0, 0, -0.16), size = V(0.4, 0.4, 0.05) }, { y = 1.28, at = V(0, 0, 0.19), size = V(0.4, 0.4, 0.05) } },
	pickaxe = { { y = 2.23, at = V(0, 0, 0.08), size = V(0.33, 0.1, 0.27) } }, ironpick = { { y = 2.23, at = V(0, 0, 0.08), size = V(0.32, 0.1, 0.25) } },
}
-- and an edge is let into what does the cutting. lean: how far it tips, top forward
local EDGE: { [string]: { y: number, z: number, size: Vector3, lean: number } } = {
	axe = { y = 1.87, z = 0.25, size = V(0.03, 0.42, 0.04), lean = 0.05 }, hatchet = { y = 1.12, z = 0.222, size = V(0.026, 0.25, 0.034), lean = 0 },
	machete = { y = 1.5, z = 0.036, size = V(0.026, 1.2, 0.03), lean = 0.011 }, stoneaxe = { y = 1.27, z = -0.35, size = V(0.06, 0.36, 0.05), lean = 0 },
}
-- From the top of a handle down to just under whatever's been tied on to it
local UNDER = 0.66
local BAR: { [string]: number } = { boathook = 5.25, stonespear = 4.2, pole = 5.1 }

-- and a gun's: where the stock ends and how deep it is there; how wide; and the top and the side of the barrel
type Stock = { back: number, low: number, high: number, wide: number, cheek: number, barrel: Vector3 }
local STOCK: { [string]: Stock } = {
	gun12 = { back = 1.11, low = -0.33, high = 0.095, wide = 0.083, cheek = 0.62, barrel = V(0, 0.03, -1.82) },
	rifle = { back = 1.01, low = -0.31, high = 0.07, wide = 0.067, cheek = 0.56, barrel = V(0, 0.11, -1.66) },
	lever = { back = 1.01, low = -0.262, high = 0.104, wide = 0.071, cheek = 0.58, barrel = V(0, 0.05, -1.55) },
	crossbow = { back = 1.01, low = -0.275, high = 0.104, wide = 0.058, cheek = 0.56, barrel = V(0, 0.04, -1.2) },
}

-- All of it, for one of those with this done to it, and where each bit goes from the middle of it. own: it's in your own
-- hands, and a suppressor's seen to there
function Bolted.on(on: BasePart, name: string, kit: any, own: boolean?, center: Vector3?): { Look.Trim }
	local out: { Look.Trim } = {}
	local item = Items.all[name]
	local parts = Grades.fitted(Grades.sane(name, kit))
	local grade = Grades.read(Grades.sane(name, kit))
	if #parts == 0 and grade < 4 or not item then
		return out
	end
	local shift, id = CFrame.identity, ""
	local function piece(size: Vector3, at: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): BasePart
		local p = Instance.new("Part")
		p.Name = "Bolted"
		p.Anchored, p.CanTouch, p.CanCollide, p.CanQuery, p.CastShadow = true, false, false, false, false
		if shape then
			p.Shape = shape
		end
		p.Size, p.Color, p.Material = size, color, material
		local rel = shift * at
		p.CFrame = on.CFrame * rel
		p.Parent = on
		table.insert(out, { part = p, at = rel, loose = false, id = id })
		return p
	end
	-- (a cylinder lies along X)
	local UPRIGHT, AHEAD = A(0, 0, math.pi / 2), A(0, math.pi / 2, 0)
	local function ring(at: CFrame, r: number, tall: number, color: Color3, material: Enum.Material)
		piece(V(tall, r * 2, r * 2), at * UPRIGHT, color, material, Enum.PartType.Cylinder)
	end
	-- a torch with its end toward -Z, and what holds it there
	local function torch(at: CFrame)
		piece(V(0.34, 0.1, 0.1), at * AHEAD, DARK, M.Metal, Enum.PartType.Cylinder)
		piece(V(0.09, 0.14, 0.14), at * C(0, 0, -0.18) * AHEAD, DARK, M.Metal, Enum.PartType.Cylinder)
		piece(V(0.012, 0.112, 0.112), at * C(0, 0, -0.228) * AHEAD, LENS, M.Glass, Enum.PartType.Cylinder).Name = "Lens"
	end

	local g = item.gun
	if g then
		shift = C(-(center or g.whole))
		local s = STOCK[g.pattern or name]
		if grade == 4 and s then
			-- (the company painted what was its own)
			piece(V(s.wide * 2 + 0.02, s.high - s.low + 0.012, 0.045), C(0, (s.low + s.high) / 2, s.back - 0.42), PAINT, M.SmoothPlastic)
		end
		for _, x in parts do
			id = x.id
			if x.id == "wrap" then
				-- round what you hold, where it comes out below your hand
				local turn = CFrame.fromMatrix(Vector3.zero, g.along:Cross(-g.way).Unit, g.along, -g.way)
				for i = 0, 3 do
					local at = turn * C(0, -0.205 + i * 0.044, -0.014) * A(0.12 - 0.24 * (i % 2), 0, 0.05)
					piece(V(g.thick * 2 + 0.024, 0.052, 0.112), at, CLOTH[i % 2 + 1], M.Fabric)
					piece(V(g.thick * 1.3, 0.052, 0.15), at, CLOTH[i % 2 + 1], M.Fabric)
				end
			elseif x.id == "bead" then
				piece(V(0.026, 0.026, 0.026), C(0, g.sight - 0.016, g.muzzle.Z + 0.06), BEAD, M.Neon, Enum.PartType.Ball)
				piece(V(0.012, math.max(0.02, g.sight - g.muzzle.Y - 0.02), 0.03), C(0, (g.sight + g.muzzle.Y) / 2 - 0.014, g.muzzle.Z + 0.06), DARK, M.Metal)
			elseif x.id == "quiet" and not own then
				piece(V(0.46, 0.139, 0.139), C(g.muzzle) * C(0, 0, -0.18) * AHEAD, DARK, M.Metal, Enum.PartType.Cylinder)
			elseif s and x.id == "lamp" then
				local at = C(s.barrel) * C(0, -0.07, 0)
				torch(at)
				for _, z in { 0.07, -0.07 } do
					piece(V(0.125, 0.24, 0.05), at * C(0, 0.075, z) * A(0, 0, 0.03 * z), TAPE, M.Fabric)
				end
			elseif s and x.id == "pad" then
				local mid, tall = (s.low + s.high) / 2, s.high - s.low
				for i = 0, 3 do
					local far = s.back - 0.05 - i * 0.085
					local less = i * 0.022
					piece(V(s.wide * 2 + 0.045, tall + 0.035 - less, 0.092), C(0, mid + less / 2, far) * A(0.05 - 0.1 * (i % 2), 0, 0), CLOTH[i % 2 + 1], M.Fabric)
				end
				piece(V(s.wide * 2 + 0.056, tall + 0.03, 0.022), C(0, mid, s.back - 0.1), CORD, M.Fabric)
			elseif s and x.id == "shells" then
				-- down the side nearest you
				local at = C(s.wide - 0.004, -0.045, s.cheek - 0.06)
				piece(V(0.026, 0.085, 0.4), at, HIDE, M.Leather)
				for i = 0, 3 do
					local a = at * C(0.022, 0, -0.144 + i * 0.096)
					if g.ammo == "arrows" then
						piece(V(0.018, 0.018, 0.9), at * C(0.024, -0.03 + i * 0.022, -0.1), Color3.fromRGB(150, 122, 84), M.Wood)
					else
						local shell = g.ammo == "shell12"
						piece(V(0.13, 0.055, 0.055), a * UPRIGHT, if shell then Color3.fromRGB(138, 48, 38) else Color3.fromRGB(176, 142, 78), if shell then M.SmoothPlastic else M.Metal, Enum.PartType.Cylinder)
					end
				end
			end
		end
		return out
	end

	local mesh = (if item.made then item.made.handle else item.mesh) :: string
	local s = SHAFT[mesh]
	if not s then
		return out
	end
	local h = on.Size.Y
	shift = C(0, -h / 2, 0)
	local axis = C(s.x, 0, s.z)
	local front = A(0, -math.rad(item.turn), 0) -- (so that -Z's the way it strikes)
	-- round the shaft, at that height: a ring of it, or for a flat sort of handle one with the corners off
	local even = math.max(s.rx, s.rz) < math.min(s.rx, s.rz) * 1.3
	local function round(y: number, more: number, tall: number, color: Color3, material: Enum.Material, tip: number?)
		local at = axis * C(0, y, bend(mesh, y)) * A(tip or 0, 0, (tip or 0) * 0.6)
		local rx, rz = s.rx + more, s.rz + more
		if even then
			ring(at, math.max(rx, rz), tall, color, material)
			return
		end
		local off = math.min(rx, rz) * 0.55
		piece(V(rx * 2, tall, (rz - off) * 2), at, color, material)
		piece(V((rx - off) * 2, tall, rz * 2), at, color, material)
	end
	if grade == 4 then
		for _, y in { item.grip + 0.62, item.grip + 0.7 } do
			round(y, 0.006, 0.045, PAINT, M.SmoothPlastic)
		end
	end
	for _, x in parts do
		id = x.id
		if x.id == "wrap" then
			-- (above your hand as well as under it)
			for i = 0, 6 do
				local y = item.grip - 0.16 + i * 0.1
				if y > 0.04 then
					round(y, 0.012 + 0.004 * (i % 2), 0.108, CLOTH[i % 2 + 1], M.Fabric, 0.07 - 0.14 * (i % 2))
				end
			end
			round(item.grip + 0.5, 0.019, 0.022, CORD, M.Fabric)
		elseif x.id == "string" then
			-- bound on at both ends of it, where it always goes
			for _, y in { 0.36, 0.47, 3.45, 3.56 } do
				ring(C(0, y, 0.085 - 0.45 * (math.min(y, 3.92 - y) - 0.36)), 0.058, 0.07, CORD, M.Fabric)
			end
		elseif x.id == "band" then
			for _, b in BAND[mesh] or {} do
				local size = b.size
				if size then
					piece(size, C(b.at :: Vector3) * C(0, b.y, 0), STEEL, M.Metal)
					piece(V(size.X + 0.022, 0.032, 0.032), C(b.at :: Vector3) * C(0, b.y, 0), DARK, M.Metal, Enum.PartType.Cylinder)
				else
					ring(axis * C(0, b.y, 0), b.r :: number, 0.075, STEEL, M.Metal)
					piece(V((b.r :: number) * 2 + 0.03, 0.03, 0.03), axis * C(0, b.y, 0), DARK, M.Metal, Enum.PartType.Cylinder)
				end
			end
		elseif x.id == "edge" then
			local e = EDGE[mesh]
			if e then
				piece(e.size, C(0, e.y, e.z) * A(e.lean, 0, 0), BRIGHT, M.Metal)
			end
		elseif x.id == "collar" then
			local y = h - (if item.made and item.made.head == "spikes" then 1.15 else UNDER)
			round(y, 0.02, 0.07, STEEL, M.Metal)
			piece(V((s.rx + 0.04) * 2, 0.034, 0.034), axis * C(0, y, 0), DARK, M.Metal, Enum.PartType.Cylinder)
		elseif x.id == "bar" then
			local y = BAR[mesh] or h - 1
			piece(V(0.72, 0.046, 0.046), axis * C(0, y, 0), STEEL, M.Metal, Enum.PartType.Cylinder)
			round(y, 0.016, 0.1, DARK, M.Metal)
		elseif x.id == "loop" then
			round(0.07, 0.014, 0.03, CORD, M.Fabric)
			for _, k in { -1, 1 } do
				piece(V(0.018, 0.27, 0.018), axis * C(k * 0.035, -0.07, 0) * A(0, 0, k * 0.16), CORD, M.Fabric)
			end
			piece(V(0.12, 0.018, 0.018), axis * C(0, -0.2, 0), CORD, M.Fabric)
		elseif x.id == "lamp" then
			-- on the side of it, up past your hands, and facing the same way as you
			local y = item.grip + 0.72
			local at = axis * C(0, y, 0) * front * C(0.1 + math.max(s.rx, s.rz), 0, -0.02)
			torch(at)
			for _, z in { 0.05, -0.06 } do
				piece(V(0.16 + 2 * math.max(s.rx, s.rz), 0.13, 0.04), axis * C(0, y, 0) * front * C(0.055, 0, z), TAPE, M.Fabric)
			end
		end
	end
	return out
end

-- On something that's lying about, and isn't going to move
function Bolted.put(on: BasePart, name: string, kit: any)
	if kit then
		Bolted.on(on, name, kit)
	end
end

-- Where a lamp taped to it shines from, in that thing's own model
function Bolted.lens(name: string, height: number): CFrame?
	local item = Items.all[name]
	local g = item and item.gun
	if g then
		local s = STOCK[g.pattern or name]
		return if s then C(s.barrel + V(0, -0.07, -0.3)) else nil -- (from the grip, as a gun's always are)
	end
	local s = item and item.mesh and SHAFT[if item.made then item.made.handle else item.mesh]
	if not s then
		return nil
	end
	return C(s.x, item.grip + 0.72 - height / 2, s.z) * A(0, -math.rad(item.turn), 0) * C(0.1 + math.max(s.rx, s.rz), 0, -0.3)
end

return Bolted
