--!strict
-- Turns a drawing of a building (rooms as rectangles, gaps as points) into walls, openings and a map for the infected.
-- Nothing here touches the engine beyond plain values, so a building can be checked without being built.
export type Room = {
	name: string, x0: number, z0: number, x1: number, z1: number,
	floor: string, -- a Material name
	floorColor: { number }, wall: { number }, wallMaterial: string?, open: boolean?, -- open: no ceiling (porches, barns)
	ceiling: { number }?, high: number?, -- high: how high the ceiling is, where it isn't the same as the rest
	ring: number?, -- how long a sound hangs in it, in seconds, where its shape doesn't say
}
export type Gap = {
	x: number, z: number, kind: string, -- door, window, arch; bars, which you can see and hear through but not pass
	w: number, sill: number?, head: number?, broken: boolean?, colour: { number }?, open: number?, -- open: starts ajar
	pane: boolean?, -- a door that's mostly glass
	boards: number?, -- how many planks somebody has nailed over it already; from the side the number points to, + or -
}
-- wall: pushed back against that wall of the room it's in, facing out from it; z or x is worked out
export type Dress = { prop: string, x: number, z: number, face: string?, wall: string?, turn: number?, y: number?, scale: number?, solid: boolean?, tilt: { number }?, pool: string? }
-- something to be picked up; use is what it goes by if that isn't the name of the model
export type Item = { prop: string, x: number, y: number, z: number, turn: number?, tilt: { number }?, count: number?, use: string?, wear: number?, load: number?, hung: boolean?, hook: boolean?, late: boolean? } -- load: rounds in it, if it's a gun; hung: on two pegs in the wall; hook: on the one; late: it came with a later version, so a county from before then has it still to find
-- somebody who was here when it happened, and hasn't moved since
export type Rest = { kind: string, look: string, x: number, z: number, face: string }
-- words on a wall or a door: where, which way they look out, how big
export type Words = { text: string, x: number, y: number, z: number, face: string, w: number, h: number, color: { number }?, font: string?, clear: number?, tilt: number?, back: { number }? }
-- somewhere hollow, boxed in against a wall: where along the wall it is, which way it looks out from it, and what's written
-- on the inside
export type Hollow = { x: number, z: number, face: string, says: string? }
export type Blueprint = {
	name: string, x: number, z: number, turn: number, base: number, height: number,
	rooms: { Room }, gaps: { Gap }, dress: { Dress },
	siding: { number }, trim: { number }, roof: { number }, roofPitch: number, sidingMaterial: string?,
	items: { Item }?, rest: { Rest }?, words: { Words }?,
	hollows: { Hollow }?,
	berths: { Dress }?, -- what somebody could bring in to sleep on, once it's theirs
	knot: { number }?, -- if one has grown here: the corner of the room it came up in (x, z), and which way the room lies from there (1 or -1 each)
	lair: { room: string, hold: { number }, how: string }?, -- what that room's called, which of its ways in are worth boarding, and where to look for them
	ridge: string?, -- "z" if the roof runs from front to back
	roofMaterial: string?, beams: number?, -- beams: how far apart the trusses are, where you can see up into it
	-- a shop: flat roof behind a front that stands higher than the rest of it
	front: number?, upper: number?, sign: { text: string, color: { number }, back: { number }, font: string? }?, awning: { number }?,
	title: string?, -- what people call it
}
export type Span = { t0: number, t1: number, gap: number }
export type Wall = { x0: number, z0: number, x1: number, z1: number, neg: number, pos: number, along: string, spans: { Span } }
export type Portal = { gap: number, x: number, z: number, nx: number, nz: number, a: number, b: number, along: string }
export type Built = { walls: { Wall }, portals: { Portal }, x0: number, z0: number, x1: number, z1: number }

local Plan = {}

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 0.05
end

-- Where a building's own middle is, at floor height, on ground this high
function Plan.stand(b: Blueprint, ground: number): CFrame
	return CFrame.new(b.x, ground + b.base, b.z) * CFrame.Angles(0, math.rad(b.turn), 0)
end

function Plan.derive(b: Blueprint): Built
	local walls: { Wall } = {}
	-- every line any room has an edge on, once
	local lines: { [string]: { along: string, c: number, cuts: { number } } } = {}
	local function line(along: string, c: number, s0: number, s1: number)
		local key = along .. math.round(c * 100)
		local l = lines[key]
		if not l then
			l = { along = along, c = c, cuts = {} }
			lines[key] = l
		end
		table.insert(l.cuts, s0)
		table.insert(l.cuts, s1)
	end
	local x0, z0, x1, z1 = 1e9, 1e9, -1e9, -1e9
	for _, r in b.rooms do
		line("x", r.z0, r.x0, r.x1)
		line("x", r.z1, r.x0, r.x1)
		line("z", r.x0, r.z0, r.z1)
		line("z", r.x1, r.z0, r.z1)
		x0, z0, x1, z1 = math.min(x0, r.x0), math.min(z0, r.z0), math.max(x1, r.x1), math.max(z1, r.z1)
	end
	local keys: { string } = {}
	for k in lines do
		table.insert(keys, k)
	end
	table.sort(keys, function(p: string, q: string)
		return p < q
	end)
	for _, k in keys do
		local l = lines[k]
		local cuts: { number } = l.cuts
		table.sort(cuts, function(p: number, q: number)
			return p < q
		end)
		local last: Wall? = nil
		for i = 1, #cuts - 1 do
			local s0, s1 = cuts[i], cuts[i + 1]
			if s1 - s0 > 0.05 then
				local mid = (s0 + s1) / 2
				local neg, pos = 0, 0
				for ri, r in b.rooms do
					if l.along == "x" and mid > r.x0 and mid < r.x1 then
						if near(r.z1, l.c) then
							neg = ri
						elseif near(r.z0, l.c) then
							pos = ri
						end
					elseif l.along == "z" and mid > r.z0 and mid < r.z1 then
						if near(r.x1, l.c) then
							neg = ri
						elseif near(r.x0, l.c) then
							pos = ri
						end
					end
				end
				if neg ~= 0 or pos ~= 0 then
					if last and last.neg == neg and last.pos == pos and near((if l.along == "x" then last.x1 else last.z1) :: number, s0) then
						if l.along == "x" then
							last.x1 = s1
						else
							last.z1 = s1
						end
					else
						local w: Wall = if l.along == "x" then { x0 = s0, z0 = l.c, x1 = s1, z1 = l.c, neg = neg, pos = pos, along = "x", spans = {} } else { x0 = l.c, z0 = s0, x1 = l.c, z1 = s1, neg = neg, pos = pos, along = "z", spans = {} }
						table.insert(walls, w)
						last = w
					end
				else
					last = nil
				end
			end
		end
	end
	local portals: { Portal } = {}
	for gi, g in b.gaps do
		local found = false
		for _, w: Wall in walls do
			local on = if w.along == "x" then near(w.z0, g.z) and g.x > w.x0 and g.x < w.x1 else near(w.x0, g.x) and g.z > w.z0 and g.z < w.z1
			if on then
				local t = if w.along == "x" then g.x - w.x0 else g.z - w.z0
				table.insert(w.spans, { t0 = t - g.w / 2, t1 = t + g.w / 2, gap = gi })
				table.insert(portals, { gap = gi, x = g.x, z = g.z, nx = if w.along == "x" then 0 else 1, nz = if w.along == "x" then 1 else 0, a = w.neg, b = w.pos, along = w.along })
				found = true
				break
			end
		end
		if not found then
			error(string.format("%s: gap %d (%s at %g, %g) isn't on a wall", b.name, gi, g.kind, g.x, g.z))
		end
	end
	for _, w: Wall in walls do
		local spans: { Span } = w.spans
		table.sort(spans, function(p: Span, q: Span)
			return p.t0 < q.t0
		end)
	end
	return { walls = walls, portals = portals, x0 = x0 :: number, z0 = z0 :: number, x1 = x1 :: number, z1 = z1 :: number }
end

local TURN: { [string]: number } = { n = 0, s = math.pi, e = -math.pi / 2, w = math.pi / 2 }

-- Which way a piece of furniture is turned
function Plan.yaw(d: Dress): number
	return (if d.face then TURN[d.face] else 0) + math.rad(d.turn or 0)
end

-- What's under a point: the top of the tallest thing standing there, and 0 for the floor
local function support(b: Blueprint, size: (string) -> Vector3, x: number, z: number, not_: Dress?): number
	local top = 0
	for _, d in b.dress do
		if d ~= not_ and d.solid and not d.y then
			local s = size(d.prop) * (d.scale or 1)
			local a = Plan.yaw(d)
			local dx, dz = x - d.x, z - d.z
			local lx, lz = dx * math.cos(a) - dz * math.sin(a), dx * math.sin(a) + dz * math.cos(a)
			if math.abs(lx) < s.X / 2 + 0.1 and math.abs(lz) < s.Z / 2 + 0.1 then
				top = math.max(top, s.Y)
			end
		end
	end
	return top
end

-- Pushes furniture back against the walls it's meant to stand against, and sets whatever's meant to be on top of
-- something down on it. size says how big each piece is.
local settled: { [Blueprint]: boolean } = {}
function Plan.settle(b: Blueprint, size: (string) -> Vector3)
	if settled[b] then
		return
	end
	settled[b] = true
	for _, d in b.dress do
		if d.wall then
			local r = b.rooms[Plan.roomAt(b, d.x, d.z)]
			if not r then
				error(string.format("%s: %s at %g, %g is outside", b.name, d.prop, d.x, d.z))
			end
			local off = 0.34 + size(d.prop).Z * (d.scale or 1) / 2
			if d.wall == "n" then
				d.z, d.face = r.z0 + off, "s"
			elseif d.wall == "s" then
				d.z, d.face = r.z1 - off, "n"
			elseif d.wall == "w" then
				d.x, d.face = r.x0 + off, "e"
			else
				d.x, d.face = r.x1 - off, "w"
			end
		end
	end
	for _, d in b.dress do
		if d.y and d.y > 0.2 then
			local top = support(b, size, d.x, d.z, d)
			if top > 0 and math.abs(d.y - top) < 0.75 then
				d.y = top
			end
		end
	end
	for _, it in b.items or {} do
		local s = size(it.prop)
		local t = it.tilt or { 0, 0, 0 }
		local turned = CFrame.Angles(0, math.rad(it.turn or 0), 0) * CFrame.Angles(math.rad(t[1]), math.rad(t[2]), math.rad(t[3]))
		local half = (math.abs(turned.XVector.Y) * s.X + math.abs(turned.YVector.Y) * s.Y + math.abs(turned.ZVector.Y) * s.Z) / 2
		local rest = support(b, size, it.x, it.z) + half
		if math.abs(it.y - rest) < 0.85 then
			it.y = rest + 0.02
		end
	end
end

-- Which room of the drawing a point is in; 0 is outside
function Plan.roomAt(b: Blueprint, x: number, z: number): number
	for i, r in b.rooms do
		if x >= r.x0 and x < r.x1 and z >= r.z0 and z < r.z1 then
			return i
		end
	end
	return 0
end

return Plan
