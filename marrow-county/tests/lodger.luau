-- one Lodger, being put through everything it does, against a wall with a hollow in it. Writes a snapshot
--   lune run tests/lodger MODE SECONDS EVERY VIEW [SPEED]
local process = require("@lune/process")
local Engine = require("./engine")
local Snapshot = require("./snapshot")
local roblox = require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
local e = Engine.open(process.env.PLACE or "build/x.rbxl", { quiet = false })
e.identity = CF.new()
local mode, seconds, every = process.args[1] or "crawl", tonumber(process.args[2] or "3"), tonumber(process.args[3] or "3")
local view, speed = process.args[4] or "side", tonumber(process.args[5] or "4")
e.land = function() return 0 end
local shared = e.game:GetService("ReplicatedStorage").Shared
local Rig, Lodger, Hollow = e:require(shared.Rig, "client"), e:require(shared.Lodger, "client"), e:require(shared.Hollow, "client")
local kit = e.game:GetService("ReplicatedStorage").Kit.People
local m = kit.lodger_paper:Clone()
m.Parent = e.game:GetService("Workspace")
local function ground(from, down)
	return if from.Y < down + 0.01 then V.new(from.X, 0, from.Z) else nil, V.new(0, 1, 0)
end
local hole = CF.lookAlong(V.new(0, 0, 0), V.new(0, 0, -1)) -- the wall's along x, and the room's toward -z
local function box(size, cf, color, clear)
	local p = roblox.Instance.new("Part")
	p.Size, p.CFrame, p.Color, p.Transparency, p.Anchored = size, cf, color, clear or 0, true
	p.Parent = e.workspace
	return p
end
local inside = mode == "fold" or mode == "out" or mode == "in" or mode == "burst" or mode == "peek"
if inside then
	box(V.new(9, 8, 0.2), CF.new(0, 4, 0.1), roblox.Color3.new(0.3, 0.27, 0.25))
	local c = roblox.Color3.new(0.5, 0.48, 0.4)
	for s = -1, 1, 2 do
		box(V.new(0.12, 8, 1.3), CF.new(s * 1.24, 4, -0.65), c)
	end
	if mode ~= "burst" and not process.env.OPEN then
		box(V.new(2.6, 5.9, 0.12), CF.new(0, 5.05, -1.24), c, if process.env.CLEAR then 1 else 0)
	end
end
local start = if inside then V.new(0, 0, -0.6) else V.new(0, 0, 0)
local b = Lodger.new(Rig.read(m), tonumber(process.env.SEED or "3"), start, V.new(0, 0, -1), ground)
local snap = Snapshot.new(e)
local dt = 1 / 30
local pos = start
local eyes = CF.lookAlong(V.new(0, 5.3, 0), V.new(0, 0, -1))
local bed: any = nil
if mode == "over" then -- BED=cot|bed|bunks|sofa N=1
	local Abed = e:require(shared.Abed, "client")
	local name, n = process.env.BED or "bed", tonumber(process.env.N or "1")
	local p = e.game:GetService("ReplicatedStorage").Kit.Props[name]:Clone()
	p.Anchored = true
	p.CFrame = CF.new(0, p.Size.Y / 2, 0)
	p.Parent = e.workspace
	bed = Abed.places(p)[n]
	local you = kit.survivor_b:Clone()
	you.Parent = e.workspace
	Abed.lie(Rig.read(you), bed, 0, 0.1, if name == "sofa" then 1 else 0)
	pos = V.new(-(p.Size.X / 2 + 1.1), 0, bed.Position.Z - (if bed.Position.Y > 5 then 2 else 0.35))
	b.at = pos
	eyes = bed * CF.Angles(0.1, 0, 0)
end
if mode == "clutch" or mode == "rear" then
	local you = kit.survivor_b:Clone()
	you.Anchored = true
	you.CFrame = CF.new(0, you.Size.Y / 2, 0)
	you.Parent = e.game:GetService("Workspace")
	pos = V.new(0, 0, Lodger.BEHIND)
	b.at = pos
end
local taps = 0
local w: any = nil -- a loose one, while it is
local Walker = e:require(shared.Walker, "client")
if mode == "heap" then
	w = Walker.new(b.rig, "lodger", 3, start, V.new(0, 0, -1), ground)
end
local t0 = os.clock()
for f = 1, math.floor(seconds * 30) do
	e.now += dt
	local t = f * dt
	local g = { pos = pos, vel = V.new(0, 0, 0), face = V.new(0, 0, -1), mode = mode, jaw = 0.2, look = nil }
	if mode == "crawl" then
		local v = if t < 0.4 then 0 else speed
		pos += V.new(0, 0, -v * dt)
		g.pos, g.vel, g.look = pos, V.new(0, 0, -v), pos + V.new(2, 5, -9)
	elseif mode == "turn" then
		local a = t * 1.6
		local d = V.new(math.sin(a), 0, -math.cos(a))
		pos += d * speed * dt
		g.pos, g.vel, g.face, g.mode = pos, d * speed, d, "crawl"
	elseif mode == "freeze" then
		local v = if t < 1.1 then speed else 0
		pos += V.new(0, 0, -v * dt)
		g.pos, g.vel, g.look, g.mode = pos, V.new(0, 0, -v), pos + V.new(4, 5, -7), if t < 1.1 then "crawl" else "still"
	elseif mode == "fold" then
		g.hole = hole
		if process.env.OPEN and t > 1 then g.look = V.new(1, 5, -6) end
	elseif mode == "out" or mode == "in" then
		local T = tonumber(process.env.T or "1.6")
		local u = math.clamp((t - 0.3) / T, 0, 1)
		g.hole, g.u = hole, u
		pos = if mode == "out" then V.new(0, 0, -0.6):Lerp(V.new(0, 0, -3), u) else V.new(0, 0, -3):Lerp(V.new(0, 0, -0.6), u)
		g.pos = pos
		if mode == "out" and u >= 1 then g.mode = "crawl" pos += V.new(0, 0, -4 * dt) g.vel = V.new(0, 0, -4) end
		if mode == "in" then g.face = V.new(0, 0, 1) if u <= 0 then g.mode = "crawl" pos += V.new(0, 0, 0) end if u >= 1 then g.mode, g.face = "fold", V.new(0, 0, -1) end end
	elseif mode == "burst" then
		local T = tonumber(process.env.T or "1.15")
		local u = math.clamp((t - 0.4) / T, 0, 1)
		g.hole = hole
		g.mode = if u < 0.28 then "fold" elseif u < 1 then "rear" else "crawl"
		pos = V.new(0, 0, -0.6):Lerp(V.new(0, 0, -3), u * u * (3 - 2 * u))
		g.pos, g.look = pos, V.new(0, 5, -9)
	elseif mode == "peek" then
		g.hole, g.mode = hole, "out"
		g.u = tonumber(process.env.U or "0.3") * math.clamp((t - 0.2) / 0.7, 0, 1)
	elseif mode == "heap" then
		-- off its feet, on the floor a while, and up again
		g.mode = if t < 0.6 then "rear" else "crawl"
		g.look = V.new(0, 5, -8)
		if t > 0.6 and t < 2.4 then
			if not w.pts then
				local ix = b.rig.index
				w.pose.Pelvis, w.pose.Chest, w.pose.Head = b.rig.world[ix.Pelvis], b.rig.world[ix.Chest], b.rig.world[ix.Head]
				w.v = V.zero
				w.feet[1].at = V.new(0, 0, 0)
				Walker.drop(w, V.new(6, 0, 14))
			end
			Walker.step(w, dt, { pos = pos, vel = V.zero, face = V.new(0, 0, -1), mood = "idle", since = t, jaw = 0.2 }, true)
			g = nil
		elseif t >= 2.4 and w.pts then
			w.pts, w.old = nil, nil
			Lodger.take(b, pos)
		end
	elseif mode == "clutch" then
		g.mode = if t < 0.5 then "crawl" elseif t < 1.2 then "rear" else "clutch"
		g.head = eyes
		g.pull = if t > 2 then math.min(1, (t - 2) / 1.2) else 0
	elseif mode == "rear" then
		g.head = eyes
		g.mode = if t < 0.5 then "crawl" else "rear"
	elseif mode == "over" then
		g.mode = if t < 0.4 then "rear" else "over"
		g.head, g.face, g.look = bed, V.new(1, 0, 0), bed.Position
	elseif mode == "swipe" then
		local c = t % 1.4
		g.mode, g.hit, g.look = "swipe", 0.45 - c, V.new(0, 5, -4)
	elseif mode == "shove" then
		g.mode = "crawl"
		g.look = V.new(0, 5, -8)
		if f == 12 then Lodger.shove(b, V.new(4, 0, 18), 1) end
	end
	if g then Lodger.step(b, dt, g) end
	taps += #b.taps
	if f % every == 0 and t >= tonumber(process.env.FROM or "0") then
		local mid = V.new(if mode == "turn" then pos.X else 0, tonumber(process.env.HIGH or "2.2"), if inside then -1.6 else pos.Z)
		local off = if view == "side" then V.new(10, 1, 0.5) elseif view == "front" then V.new(1.5, 1.6, -10) elseif view == "back" then V.new(3, 2.5, 9) elseif view == "top" then V.new(0.5, 12, -1) else V.new(7, 2.6, -7.5)
		if view == "eyes" then
			snap:take(eyes, 68, string.format("%.2f %s", t, g.mode))
			continue
		end
		snap:take(CF.lookAt(mid + off * tonumber(process.env.FAR or "1"), mid), 40, string.format("%.2f %s", t, if g then g.mode else "loose"))
	end
end
print(string.format("%d frames in %.2fs, %d taps", math.floor(seconds * 30), os.clock() - t0, taps))
local land = Snapshot.ground(e.land, function(x, z) local c = if (math.floor(x / 2) + math.floor(z / 2)) % 2 == 0 then 0.2 else 0.26 return { c, c * 0.95, c * 0.8 } end, 0, if inside then -3 else pos.Z / 2, 40, 1)
snap:save(process.env.OUT or "build/lodger.json", land)
