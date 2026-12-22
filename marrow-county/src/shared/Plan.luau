--!strict
-- Turns a drawing of a building (rooms as rectangles, gaps as points) into walls, openings and a map for the infected.
-- Nothing here touches the engine beyond plain values, so a building can be checked without being built.
export type Room = {
	name: string, x0: number, z0: number, x1: number, z1: number,
	floor: string, -- a Material name
	floorColor: { number }, wall: { number }, wallMaterial: string?, open: boolean?, -- open: no ceiling (porches, barns)
}
export type Gap = {
	x: number, z: number, kind: string, -- door, window, arch
	w: number, sill: number?, head: number?, broken: boolean?, colour: { number }?, open: number?, -- open: starts ajar
}
export type Dress = { prop: string, x: number, z: number, face: string?, turn: number?, y: number?, scale: number?, item: string?, count: number?, hold: string?, solid: boolean?, tilt: { number }? }
export type Blueprint = {
	name: string, x: number, z: number, turn: number, base: number, height: number,
	rooms: { Room }, gaps: { Gap }, dress: { Dress },
	siding: { number }, trim: { number }, roof: { number }, roofPitch: number, sidingMaterial: string?,
}
export type Span = { t0: number, t1: number, gap: number }
export type Wall = { x0: number, z0: number, x1: number, z1: number, neg: number, pos: number, along: string, spans: { Span } }
export type Portal = { gap: number, x: number, z: number, nx: number, nz: number, a: number, b: number, along: string }
export type Built = { walls: { Wall }, portals: { Portal }, x0: number, z0: number, x1: number, z1: number }

local Plan = {}

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 0.05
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
