-- Checks every drawing before anyone walks into it: is the furniture inside its room and out of the doorways, does any of
-- it stand in anything else, can you get to every room, is everything lying on something.
--   [ONLY=drug,bell] [OUT=build/plans.json] lune run tests/plans      (tools/plans.py draws what's in OUT)
local process = require("@lune/process")
local Engine = require("./engine")
local env = process.env
local e = Engine.open(env.PLACE or "build/x.rbxl", { quiet = true })
e.cx = "server"
local rs, sss = e.game:GetService("ReplicatedStorage"), e.game:GetService("ServerScriptService").Server
local Plans, Plan, Build = e:require(rs.Shared.Plans, "server"), e:require(rs.Shared.Plan, "server"), e:require(sss.Build, "server")
local Hollow = e:require(rs.Shared.Hollow, "server")

-- models that haven't been to Roblox yet
if env.SIZES then
	local more = require("@lune/serde").decode("json", require("@lune/fs").readFile(env.SIZES))
	local was = Build.sizeOf
	Build.sizeOf = function(name)
		local s = more[name]
		return if s then require("@lune/roblox").Vector3.new(s[1], s[2], s[3]) else was(name)
	end
end

local wanted = {}
for w in string.gmatch(env.ONLY or "", "[^,]+") do wanted[w] = true end
local bad, checked = 0, 0
local sheets = {}
local function say(b, ...)
	bad += 1
	print(string.format("  %-9s", b.name), ...)
end

local function box(d, grow)
	local s = Build.sizeOf(d.prop) * (d.scale or 1)
	return { x = d.x, z = d.z, a = Plan.yaw(d), hx = s.X * 0.47 + (grow or 0), hz = s.Z * 0.47 + (grow or 0), tall = s.Y, d = d }
end
local function corners(b)
	local out = {}
	local c, s = math.cos(b.a), math.sin(b.a)
	for _, q in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		local lx, lz = q[1] * b.hx, q[2] * b.hz
		table.insert(out, { b.x + lx * c + lz * s, b.z - lx * s + lz * c })
	end
	return out
end
local function holds(b, x, z, r)
	local dx, dz = x - b.x, z - b.z
	local c, s = math.cos(b.a), math.sin(b.a)
	local lx, lz = dx * c - dz * s, dx * s + dz * c
	return math.abs(lx) < b.hx + (r or 0) and math.abs(lz) < b.hz + (r or 0)
end
-- how far two boxes run into each other; nothing if they don't
local function into(p, q)
	local least = 1e9
	for _, a in { p.a, p.a + math.pi / 2, q.a, q.a + math.pi / 2 } do
		local ax, az = math.cos(a), -math.sin(a)
		local function reach(b)
			local lo, hi = 1e9, -1e9
			for _, c in corners(b) do
				local v = c[1] * ax + c[2] * az
				lo, hi = math.min(lo, v), math.max(hi, v)
			end
			return lo, hi
		end
		local l0, h0 = reach(p)
		local l1, h1 = reach(q)
		local over = math.min(h0, h1) - math.max(l0, l1)
		if over <= 0 then return nil end
		least = math.min(least, over)
	end
	return least
end

for _, b in Plans do
	if next(wanted) and not wanted[b.name] then continue end
	checked += 1
	Plan.settle(b, Build.sizeOf)
	local built = Plan.derive(b)
	local solids = {}
	local sheet = { name = b.name, rooms = b.rooms, gaps = b.gaps, boxes = {}, items = {}, rest = {}, knot = b.knot }
	table.insert(sheets, sheet)
	for _, it in b.items or {} do table.insert(sheet.items, { it.prop, it.x, it.z, it.y }) end
	for _, r in b.rest or {} do table.insert(sheet.rest, { r.look, r.x, r.z, r.face }) end
	for n, h in b.hollows or {} do
		local cf = Hollow.at(require("@lune/roblox").CFrame.new(), h)
		local mid = cf * require("@lune/roblox").Vector3.new(0, 0, -Hollow.DEEP / 2)
		local _, a = cf:ToOrientation()
		local q = { x = mid.X, z = mid.Z, a = a, hx = Hollow.WIDE / 2, hz = Hollow.DEEP / 2, tall = b.height, d = { prop = "hollow " .. n, x = mid.X, z = mid.Z, solid = true } }
		local r = b.rooms[Hollow.room(b, h)]
		local f = cf.LookVector
		table.insert(sheet.boxes, { name = "hollow " .. n, at = corners(q), solid = true, y = 0, tall = b.height, front = { mid.X + f.X, mid.Z + f.Z } })
		table.insert(solids, q)
		if not r then
			say(b, "hollow", n, "looks out of no room")
			continue
		end
		-- it has to be against that room's wall, and clear of the corners and whatever goes through the wall
		local on = if h.face == "e" then h.x == r.x0 elseif h.face == "w" then h.x == r.x1 elseif h.face == "s" then h.z == r.z0 else h.z == r.z1
		local t, lo, hi = if h.face == "e" or h.face == "w" then h.z else h.x, if h.face == "e" or h.face == "w" then r.z0 else r.x0, if h.face == "e" or h.face == "w" then r.z1 else r.x1
		if not on then say(b, "hollow", n, "isn't on a wall of the", r.name) end
		if t - Hollow.WIDE / 2 < lo + 0.28 or t + Hollow.WIDE / 2 > hi - 0.28 then say(b, "hollow", n, "goes into the corner of the", r.name, t - Hollow.WIDE / 2 - lo, hi - t - Hollow.WIDE / 2) end
		for i, g in b.gaps do
			local same = if h.face == "e" or h.face == "w" then g.x == h.x else g.z == h.z
			local d = math.abs((if h.face == "e" or h.face == "w" then g.z else g.x) - t)
			if same and d < g.w / 2 + Hollow.WIDE / 2 + 0.45 then say(b, "hollow", n, "is over", g.kind, i, g.w / 2 + Hollow.WIDE / 2 + 0.45 - d) end
		end
		-- and nothing grows into it
		if b.knot then
			local dx, dz = (mid.X - b.knot[1]) * b.knot[3] - 4.4, (mid.Z - b.knot[2]) * b.knot[4] - 4.4
			if math.sqrt(dx * dx + dz * dz) < 5.4 then say(b, "hollow", n, "is in among the knot", math.sqrt(dx * dx + dz * dz)) end
		end
	end
	for i, d in b.dress do
		local at = Plan.roomAt(b, d.x, d.z)
		local r = b.rooms[at]
		if not r then
			say(b, d.prop, string.format("at %.1f, %.1f is in no room", d.x, d.z))
			continue
		end
		local q = box(d)
		local fx, fz = -math.sin(q.a), -math.cos(q.a)
		table.insert(sheet.boxes, { name = d.prop, at = corners(q), solid = d.solid == true, y = d.y or 0, tall = q.tall, front = { d.x + fx * q.hz, d.z + fz * q.hz } })
		if d.solid then table.insert(solids, q) end
		for _, c in corners(q) do
			local out = math.max(r.x0 + 0.2 - c[1], c[1] - r.x1 + 0.2, r.z0 + 0.2 - c[2], c[2] - r.z1 + 0.2)
			if out > 0.25 and (d.solid or out > 0.6) then
				say(b, string.format("%s at %.1f, %.1f is %.1f into the wall of the %s", d.prop, d.x, d.z, out, r.name))
				break
			end
		end
		if d.solid and q.tall > (r.high or b.height) - 0.1 then
			say(b, d.prop, "is taller than the room", q.tall)
		end
	end
	for i = 1, #solids do
		for j = i + 1, #solids do
			local over = into(solids[i], solids[j])
			if over and over > 0.3 and not solids[i].d.y and not solids[j].d.y then
				say(b, string.format("%s (%.1f, %.1f) and %s (%.1f, %.1f) are %.1f into each other", solids[i].d.prop, solids[i].x, solids[i].z, solids[j].d.prop, solids[j].x, solids[j].z, over))
			end
		end
	end
	-- room to go through doors, and to climb in at windows
	for _, p in built.portals do
		local g = b.gaps[p.gap]
		if g.kind == "bars" then continue end
		for side = -1, 1, 2 do
			local room = if side > 0 then p.b else p.a
			if room == 0 then continue end
			local deep = if g.kind == "door" then 3.0 elseif g.kind == "arch" then 2.2 else 1.3
			local way = { x = p.x + p.nx * side * (deep / 2 + 0.3), z = p.z + p.nz * side * (deep / 2 + 0.3), a = 0, hx = if p.nx ~= 0 then deep / 2 else g.w / 2 - 0.35, hz = if p.nx ~= 0 then g.w / 2 - 0.35 else deep / 2 }
			for _, s in solids do
				if s.d.y then continue end
				if g.kind == "window" and s.tall < (g.sill or 2.9) + 0.9 then continue end
				local over = into(way, s)
				if over and over > (if g.kind == "window" then 0.7 else 0.25) then
					say(b, string.format("%s at %.1f, %.1f stands %.1f in the way of %s %d (%s, %.1f, %.1f)", s.d.prop, s.x, s.z, over, g.kind, p.gap, b.rooms[room].name, g.x, g.z))
				end
			end
		end
	end
	-- a person's width of floor, everywhere you'd want to go
	local R, STEP = 0.95, 0.5
	local nx, nz = math.floor((built.x1 - built.x0) / STEP), math.floor((built.z1 - built.z0) / STEP)
	local free, room = {}, {}
	for i = 0, nx do
		for k = 0, nz do
			local x, z = built.x0 + i * STEP, built.z0 + k * STEP
			local id = Plan.roomAt(b, x, z)
			local r = b.rooms[id]
			local ok = r ~= nil and x > r.x0 + 0.28 + R and x < r.x1 - 0.28 - R and z > r.z0 + 0.28 + R and z < r.z1 - 0.28 - R
			if not ok then
				for _, p in built.portals do
					local g = b.gaps[p.gap]
					if g.kind == "door" or g.kind == "arch" then
						local along, off = if p.nx ~= 0 then z - p.z else x - p.x, if p.nx ~= 0 then x - p.x else z - p.z
						if math.abs(along) < g.w / 2 - R * 0.9 and math.abs(off) < R + 0.8 then ok = true end
					end
				end
			end
			if ok then
				for _, s in solids do
					if not s.d.y and holds(s, x, z, R * 0.9) then ok = false break end
				end
			end
			free[i * 1000 + k], room[i * 1000 + k] = ok, id
		end
	end
	local start = nil
	for _, p in built.portals do
		if not start and b.gaps[p.gap].kind == "door" and (p.a == 0 or p.b == 0) then
			local side = if p.a == 0 then 1 else -1
			for off = 0.6, 3, 0.3 do
				local i, k = math.round((p.x + p.nx * side * off - built.x0) / STEP), math.round((p.z + p.nz * side * off - built.z0) / STEP)
				if free[i * 1000 + k] then start = i * 1000 + k break end
			end
		end
	end
	if not start then
		say(b, "nobody can get in at the front")
	else
		local seen, queue = { [start] = true }, { start }
		local head = 1
		while queue[head] do
			local c = queue[head]
			head += 1
			for _, o in { 1, -1, 1000, -1000 } do
				if free[c + o] and not seen[c + o] then
					seen[c + o] = true
					table.insert(queue, c + o)
				end
			end
		end
		local all, got = {}, {}
		for key, ok in free do
			if ok and room[key] > 0 then
				all[room[key]] = (all[room[key]] or 0) + 1
				if seen[key] then got[room[key]] = (got[room[key]] or 0) + 1 end
			end
		end
		for id, r in b.rooms do
			local share = (got[id] or 0) / math.max(1, all[id] or 0)
			if share < 0.85 then
				say(b, string.format("only %d%% of the floor of the %s can be reached (%d spots)", share * 100, r.name, all[id] or 0))
			end
		end
	end
	-- things to pick up, and people. Some furniture is tall behind and low in front
	local SEAT = { pew = 1.63, exam = 2.95, nailbins = 1.7, sofa = 1.4, armchair = 1.5, seats = 1.6, register = 1 }
	for _, it in b.items or {} do
		local s = Build.sizeOf(it.prop)
		local top, on, inside = 0, "the floor", nil
		for _, q in solids do
			if holds(q, it.x, it.z, 0.1) then
				local t = SEAT[q.d.prop] or q.tall
				if t > top then top, on = t, q.d.prop end
				inside = q
			end
		end
		if Plan.roomAt(b, it.x, it.z) == 0 then
			say(b, it.prop, "to pick up is outside")
		elseif it.y > top + 2.4 and not it.tilt and not it.hung and not it.hook then
			say(b, string.format("%s at %.1f, %.1f, %.1f hangs in the air over %s (%.1f)", it.prop, it.x, it.y, it.z, on, top))
		elseif inside and it.y < top - 0.4 and top > 4.6 == false then
			say(b, string.format("%s at %.1f, %.1f, %.1f is inside the %s (%.1f)", it.prop, it.x, it.y, it.z, on, top))
		end
	end
	for _, r in b.rest or {} do
		if Plan.roomAt(b, r.x, r.z) == 0 then say(b, r.look, "is outside") end
		for _, q in solids do
			if not q.d.y and holds(q, r.x, r.z, 0.5) then
				say(b, string.format("%s at %.1f, %.1f is standing in the %s", r.look, r.x, r.z, q.d.prop))
			end
		end
	end
end
if env.OUT then
	require("@lune/fs").writeFile(env.OUT, require("@lune/serde").encode("json", sheets))
end
print(string.format("PLANS %d drawings, %d things wrong", checked, bad))
