-- Many bodies, many speeds, flat and sloping ground, shoves: does each keep up with the server and stay on its feet?
local Engine = require("./engine")
local roblox = require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
local e = Engine.open("build/x.rbxl", { quiet = true })
e.identity = CF.new()
local slope = 0
e.land = function(x, z) return slope * -z + math.noise(x * 0.09, z * 0.09, 3) * 0.8 end
local shared = e.game:GetService("ReplicatedStorage").Shared
local Rig, Walker = e:require(shared.Rig, "client"), e:require(shared.Walker, "client")
local kit = e.game:GetService("ReplicatedStorage").Kit.People
local function ground(from, down)
	local y = e.land(from.X, from.Z)
	if from.Y - y > down or from.Y < y - 2 then return nil, nil end
	return V.new(from.X, y, from.Z), V.new(e.land(from.X - 0.5, from.Z) - e.land(from.X + 0.5, from.Z), 1, e.land(from.X, from.Z - 0.5) - e.land(from.X, from.Z + 0.5)).Unit
end
local bad = 0
local function trial(look, kind, speed, sl, dt, shove, turn)
	slope = sl
	local worst, late, falls, steps, n, maxstep, low = 0, 0, 0, 0, 0, 0, 1e9
	for seed = 1, 8 do
		local m = kit[look]:Clone()
		m.Parent = e.game:GetService("Workspace")
		local w = Walker.new(Rig.read(m), kind, seed * 37, V.new(0, e.land(0, 0), 0), V.new(0, 0, -1), ground)
		local at, dir = V.new(0, 0, 0), 0
		local last
		for f = 1, math.floor(14 / dt) do
			e.now += dt
			local t = f * dt
			if turn then dir += turn * dt end
			local d = V.new(-math.sin(dir), 0, -math.cos(dir))
			local go = if t > 0.5 and t < 12 then speed else 0
			at += d * go * dt
			if shove and math.abs(t % 3 - 1.5) < dt / 2 then Walker.shove(w, "chest", V.new(shove, 0, 4), 0.4) end
			Walker.step(w, dt, { pos = V.new(at.X, e.land(at.X, at.Z), at.Z), vel = d * go, face = d, mood = "idle", since = 0, jaw = 0 }, true)
			local off = (w.x - at) * V.new(1, 0, 1)
			local r = V.new(-d.Z, 0, d.X)
			if t > 3 then worst = math.max(worst, math.abs(off:Dot(r))) late = math.max(late, math.abs(off:Dot(d))) end
			low = math.min(low, w.z - e.land(w.x.X, w.x.Z))
			for _, s in w.steps do
				steps += 1
				if last then maxstep = math.max(maxstep, (s.at - last).Magnitude) end
				last = s.at
			end
			if w.fell then falls += 1 w.fell = false end
			if w.x ~= w.x then error("not a number: " .. look .. " " .. seed) end
		end
		n += 1
		m:Destroy()
	end
	local ok = worst < 2.2 and late < 3 and (falls == 0 or shove ~= nil)
	if not ok then bad += 1 end
	print(string.format("%s %-9s v%-5.1f slope %.2f %dHz %s side %.2f ahead %.2f step/s %.2f longest %.2f lowest %.2f falls %d", ok and "ok  " or "BAD ", kind, speed, sl, math.round(1 / dt), (shove and "shove " .. shove or "") .. (turn and " turning" or ""), worst, late, steps / n / 11.5, maxstep, low, falls))
end
for _, dt in { 1 / 60, 1 / 30 } do
	for _, v in { 1.5, 4, 9, 15 } do trial("fresh_denim", "fresh", v, 0, dt) end
	for _, v in { 1.2, 3, 5.5 } do trial("resident_logger", "resident", v, 0, dt) end
	for _, v in { 1.5, 3 } do trial("doorman", "doorman", v, 0, dt) end
end
trial("fresh_denim", "fresh", 9, 0.35, 1 / 60)
trial("resident_farmer", "resident", 3, -0.35, 1 / 60)
trial("fresh_nurse", "fresh", 6, 0, 1 / 60, nil, 0.8)
trial("resident_teacher", "resident", 3, 0, 1 / 60, nil, 0.5)
for _, p in { 6, 12, 20 } do trial("fresh_denim", "fresh", 4, 0, 1 / 60, p) end
for _, p in { 6, 12, 20 } do trial("resident_logger", "resident", 3, 0, 1 / 60, p) end
print(bad == 0 and "all steady" or bad .. " unsteady")
