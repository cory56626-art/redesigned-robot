-- one or more bodies walking on a test ground; writes a snapshot
local process = require("@lune/process")
local Engine = require("./engine")
local Snapshot = require("./snapshot")
local roblox = require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
local e = Engine.open("build/x.rbxl", { quiet = false })
e.identity = CF.new()
local mode = process.args[1] or "walk"
local kinds = string.split(process.args[2] or "fresh_denim:fresh", ",")
local speed = tonumber(process.args[3] or "4")
local slope = tonumber(process.args[4] or "0")
e.land = function(x, z) return slope * -z + (if mode == "stairs" then math.clamp(math.floor((-z - 6) / 1.1) * 0.72, 0, 8) else math.noise(x * 0.09, z * 0.09, 3) * 0.7) end
local shared = e.game:GetService("ReplicatedStorage").Shared
local Rig, Walker = e:require(shared.Rig, "client"), e:require(shared.Walker, "client")
local Crust = e:require(shared.Crust, "client")
local kit = e.game:GetService("ReplicatedStorage").Kit.People
local function ground(from, down)
	local h = e:cast(from, V.new(0, -down, 0))
	if h then return h.Position, h.Normal end
	return nil, nil
end
local list = {}
for i, k in kinds do
	local look, kind = table.unpack(string.split(k, ":"))
	local m = kit[look]:Clone()
	m.Parent = e.game:GetService("Workspace")
	local x = (i - (#kinds + 1) / 2) * 5.5
	local w = Walker.new(Rig.read(m), kind, 11 * i + tonumber(process.args[6] or "3"), V.new(x, e.land(x, 0), 0), V.new(0, 0, -1), ground)
	local b = { w = w, x = x, z = 0, m = m, plates = {} }
	if kind == "crusted" then
		for name, c in Crust do
			local p = e.game:GetService("ReplicatedStorage").Kit.Props.crust[name]:Clone()
			p.Parent = m.Parent
			table.insert(b.plates, { p = p, c = c })
		end
	end
	table.insert(list, b)
end
local snap = Snapshot.new(e)
local dt = 1 / 30
local seconds = tonumber(process.args[5] or "4")
local t0 = os.clock()
local every = tonumber(process.args[7] or "3")
local stepped, tapped = 0, 0
for f = 1, math.floor(seconds * 30) do
	e.now += dt
	local t = f * dt
	for _, b in list do
		local go = if t > 0.5 and mode ~= "stand" then speed else 0
		if mode == "stop" and t > 2.2 then go = 0 end
		b.z -= go * dt
		local mood, hit, since, look = "idle", nil, 0, nil
		if mode == "hunt" then mood, look = "hunt", V.new(b.x, 5, b.z - 10) end
		if mode == "attack" then local c = t % 1.6 mood = "attack" hit = 0.5 - c since = c look = V.new(b.x, 5, b.z - 6) go = 0 b.z = 0 end
		if mode == "listen" and t > 1.6 then mood = "curious" since = t - 1.6 go = 0 b.z += speed * dt end
		if mode == "charge" and t > 1 then mood = "charge" since = t - 1 go = if since < 0.55 then 1.4 else math.min(13.5, 2.5 + (since - 0.55) * 15) b.z += (speed - go) * dt end
		local sway = nil
		if mode == "root" then mood, go, b.z = "root", 0, 0 sway = V.new(1, 0, 0.3).Unit * (0.03 * math.sin(t * 1.4)) end
		if mode == "stalk" then mood, look = "stalk", V.new(b.x, 5, b.z - 10) end
		if mode == "freeze" then mood, look = "stalk", V.new(b.x, 5, b.z - 10) if t > 2.2 then b.z += go * dt go = 0 mood = "root" end end
		if mode == "fell" then local c = t % 2.4 mood = "attack" hit = 0.9 - c since = c look = V.new(b.x, 5, b.z - 6) go = 0 b.z = 0 end
		if mode == "bash" then local c = t % 1.3 mood = "bash" hit = 0.35 - c since = t go = 0 b.z = 0 end
		if (mode == "shove" or mode == "fall") and f == 45 then Walker.shove(b.w, "chest", V.new(6, 0, 16), 0.5) end
		if (mode == "back" or mode == "front") and f == 5 then Walker.drop(b.w, V.new(1, 1, if mode == "back" then 15 else -15)) end
		if (mode == "back" or mode == "front") and f == 60 then Walker.getUp(b.w) end
		if mode == "back" or mode == "front" then go = 0 b.z = 0 end
		if mode == "fall" and f == 47 then Walker.drop(b.w, V.new(3, 2, 14)) end
		if mode == "fall" and f == 100 then Walker.getUp(b.w) end
		if mode == "fall" and t > 1.4 then go = 0 b.z += speed * dt end
		if mode == "head" and f == 45 then Walker.shove(b.w, "head", V.new(14, 0, 3), 0.6) end
		Walker.step(b.w, dt, { pos = V.new(b.x, e.land(b.x, b.z), b.z), vel = V.new(0, 0, -go), face = V.new(0, 0, -1), look = look, mood = mood, since = since, hit = hit, sway = sway, jaw = if mood == "idle" then 0.1 else 0.7 }, true)
		for _, q in b.plates do q.p.CFrame = b.w.rig.world[b.w.rig.index[q.c.bone]] * q.c.at end
		tapped += #(b.w.taps or {})
		stepped += #b.w.steps
		if process.env.TRACE and b == list[tonumber(process.env.TRACE)] and f % 2 == 0 then local w = b.w print(string.format("%.2f %s side %d st %.2f T %.2f x %.2f,%.2f v %.2f,%.2f z %.2f L %.2f,%.2f %s R %.2f,%.2f %s goal %.2f d %.2f,%.2f tip %.2f q %.2f,%.2f sway %.2f", t, w.walking and 'walk' or 'stand', w.side, w.st, w.T, w.x.X, w.x.Z, w.v.X, w.v.Z, w.z, w.feet[1].at.X, w.feet[1].at.Z, w.feet[1].down and 'd' or '-', w.feet[2].at.X, w.feet[2].at.Z, w.feet[2].down and 'd' or '-', b.z, w.d.X, w.d.Z, (w.d + w.dv / 2).Magnitude, w.q.X, w.q.Z, (w.x - w.r - w.d).X)) end
	end
	if f % every == 0 and t >= (tonumber(process.env.FROM or "0") :: number) then
		local b = list[1]
		local mid = V.new(0, e.land(0, b.w.x.Z) + tonumber(process.env.HIGH or "2.9"), b.w.x.Z)
		local view = process.args[8] or "side"
		local off = if view == "side" then V.new(9 + 5 * (#list - 1), 0.8, -1) elseif view == "front" then V.new(1, 0.8, -9 - 4 * (#list - 1)) else V.new(9, 3, -10)
		snap:take(CF.lookAt(mid + off * tonumber(process.env.FAR or "1"), mid), 40, string.format("%.2f %s", t, mode))
	end
end
for i, b in list do print(i, "at", tostring(b.w.x), "wanted", b.x, b.z, "upset", b.w.upset, b.w.fell and "FELL" or "") end
print(string.format("%d bodies x %d frames in %.2fs, %d steps taken, %d taps", #list, math.floor(seconds * 30), os.clock() - t0, stepped, tapped))
local land = Snapshot.ground(e.land, function(x, z) local c = if (math.floor(x / 2) + math.floor(z / 2)) % 2 == 0 then 0.2 else 0.26 return { c, c * 0.95, c * 0.8 } end, 0, list[1].z / 2, 60, 1)
snap:save("build/walk.json", land)
