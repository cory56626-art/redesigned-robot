--!strict
--!optimize 2
-- The infected as you see them. The server says where each one is and what it wants; the bodies, every step and every
-- stagger are worked out here. The nearest get everything, the furthest move a few times a second.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Acoustics = require(Shared:WaitForChild("Acoustics"))
local Items = require(Shared:WaitForChild("Items"))
local Net = require(Shared:WaitForChild("Net"))
local Rig = require(Shared:WaitForChild("Rig"))
local Surfaces = require(Shared:WaitForChild("Surfaces"))
local Traits = require(Shared:WaitForChild("Traits"))
local Walker = require(Shared:WaitForChild("Walker"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Haptics = require(script.Parent.Haptics)
local Quality = require(script.Parent.Quality)

type Snap = { t: number, pos: Vector3, vel: Vector3, face: number, mood: number, state: number, look: number?, hp: number, limp: number }
export type One = {
	id: number, kind: string, look: string, seed: number, t: Traits.Traits, mesh: MeshPart, w: Walker.Walker,
	snaps: { Snap }, pos: Vector3, vel: Vector3, yaw: number, state: number, mood: string, since: number, hitAt: number?, stare: number?,
	dead: boolean, down: boolean, dist: number, level: number, owed: number, jaw: number, jawFor: number, voice: number, mine: number, thud: number?,
	push: Vector3, limp: number, seen: boolean,
	tool: BasePart?, toolAt: CFrame, flat: number, -- something it was carrying when it was somebody
}

local Herd = {
	all = {} :: { [number]: One }, fear = 0, near = 1e9, count = 0, shown = 0,
	-- a friend's body already lying there, about to become one of these; Others fills this in
	lying = nil :: ((look: string, at: Vector3) -> Walker.Walker?)?,
}

local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis
local MOODS = { "idle", "curious", "hunt", "attack", "bash" }
local VOICE: { [string]: string } = { fresh = "Fresh", resident = "Resident", doorman = "Doorman" }
local clamp, min, max, abs, pi = math.clamp, math.min, math.max, math.abs, math.pi

local CLOSED = { 0.7, 1.25 } -- one hand shut on what it's holding
local folder: Folder
local people: Folder
local clock = 0
local order: { One } = {}
local sortIn = 0
local frame = 0

local function ground(from: Vector3, down: number): (Vector3?, Vector3?)
	local hit = workspace:Raycast(from, -UP * down, Body.params)
	if hit then
		return hit.Position, hit.Normal
	end
	return nil, nil
end

local function headOf(o: One): Vector3
	local h = o.w.pose.Head
	return if h then (h * CFrame.new(0, 0.35, 0)).Position else o.pos + UP * 5.4
end

-- Says something, and opens its mouth to say it
local function speak(o: One, what: string, vol: number?)
	local name = (VOICE[o.kind] or "Fresh") .. what
	if o.kind == "doorman" and what == "Chase" then
		name = "DoormanIdle"
	end
	Ear.play(name, o.mesh, { vol = vol or 1, pitch = 0.93 + 0.14 * (o.seed % 17) / 17 })
	o.jawFor = if what == "Idle" then 0.7 elseif what == "Die" then 1.4 else 1
	o.voice = clock + (if what == "Chase" then 2.2 + math.random() * 3.2 elseif what == "Idle" then 6 + math.random() * 14 else 2.5 + math.random() * 2)
end

local function drop(o: One)
	if o.tool then
		o.tool:Destroy()
		o.tool = nil
	end
end

local function spawn(id: number, kind: string, look: string, seed: number, pos: Vector3, face: Vector3, state: string, held: string?)
	local old = Herd.all[id]
	if old then
		old.mesh:Destroy()
		drop(old)
	end
	local from = people:FindFirstChild(look) or people:FindFirstChild("fresh_denim") :: Instance
	local mesh = from:Clone() :: MeshPart
	mesh.Name = look
	mesh.Anchored = true
	mesh.CanCollide, mesh.CanQuery, mesh.CanTouch = false, false, false
	mesh.CastShadow = Quality.level.shadows
	mesh.AudioCanCollide = false
	local rig = Rig.read(mesh)
	mesh.Parent = folder
	local w = Walker.new(rig, kind, seed, pos, face, ground)
	local o: One = {
		id = id, kind = kind, look = look, seed = seed, t = Traits.of(kind, seed), mesh = mesh, w = w, snaps = {}, pos = pos, vel = Vector3.zero, yaw = math.atan2(face.X, face.Z), state = 2, mood = "idle", since = 0, hitAt = nil, stare = nil,
		dead = false, down = false, dist = (pos - Ear.pos).Magnitude, level = 2, owed = 0, jaw = 0, jawFor = 0, voice = clock + math.random() * 9, mine = 0, thud = nil, push = Vector3.zero, limp = 0, seen = false,
		tool = nil, toolAt = CFrame.identity, flat = 0,
	}
	local item = if held then Items.all[held] else nil
	local thing = if item and item.mesh then (ReplicatedStorage :: any).Kit.Props:FindFirstChild(item.mesh) else nil
	if item and thing then
		local p = thing:Clone() :: BasePart
		p.Name = "carried"
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.AudioCanCollide, p.CastShadow = false, false, false, false, Quality.level.shadows
		p.Parent = folder
		o.tool, o.toolAt = p, Items.offset(item, p.Size.Y)
	end
	Walker.step(w, 1 / 60, { pos = pos, vel = Vector3.zero, face = face, mood = "idle", since = 0, jaw = 0 }, true)
	if state == "dead" or state == "down" then
		o.dead = state == "dead"
		o.down = true
		o.flat = 1
		Walker.drop(w, Vector3.zero)
		local was = if Herd.lying then Herd.lying(look, pos) else nil
		if was and was.pts and was.old and w.pts then
			-- exactly as they fell
			w.pts, w.old, w.floor, w.yaw = table.clone(was.pts), table.clone(was.old), table.clone(was.floor), was.yaw
		end
	end
	Herd.all[id] = o
	sortIn = 0
end

local function gone(id: number)
	local o = Herd.all[id]
	if o then
		Herd.all[id] = nil
		o.mesh:Destroy()
		drop(o)
		sortIn = 0
	end
end

local PART: { [string]: string } = { head = "Head", chest = "Chest", belly = "Pelvis", armL = "LoArmL", armR = "LoArmR", legL = "CalfL", legR = "CalfR" }

local function partAt(o: One, where: string): Vector3
	local i = o.w.rig.index[PART[where] or "Chest"]
	return if i then o.w.rig.world[i].Position else o.pos + UP * 4
end

-- Is that bit of it plaster rather than flesh?
local function setThere(o: One, where: string): boolean
	if o.kind == "doorman" then
		return true
	elseif o.kind == "resident" then
		return where == (if o.t.bad == 1 then "armL" else "armR") or where == (if o.t.bad == 1 then "legL" else "legR")
	end
	return false
end

-- What a blow looks and sounds like, whoever struck it
local function wound(o: One, where: string, push: Vector3, power: number, blade: boolean, at: Vector3)
	local dir = if push.Magnitude > 0.1 then push.Unit else UP
	local hard = setThere(o, where)
	Fx.blood(at, dir, (if blade then 1.1 else 0.75) * power * (if hard then 0.5 else 1), o.kind)
	if hard then
		Ear.play(if power > 0.75 then "SetCrack" else "HitSet", at, { vol = 0.55 + 0.6 * power })
		Fx.impact(at, -dir, Surfaces.all.set, 0.45 * power)
	elseif where == "head" or power > 0.85 then
		Ear.play("HitFleshHard", at, { vol = 0.5 + 0.6 * power })
	else
		Ear.play("HitFlesh", at, { vol = 0.5 + 0.6 * power })
	end
	if o.kind == "resident" and not hard then
		Ear.play("HitSet", at, { vol = 0.3 * power })
	end
	if not o.dead and math.random() < 0.7 then
		speak(o, "Hurt", 0.9)
	end
end

local function tell(what: string, ...: any)
	if what == "spawn" then
		spawn(...)
		return
	elseif what == "gone" then
		gone((...))
		return
	end
	local id, a, b, c, d, e, f = ...
	local o = if type(id) == "number" then Herd.all[id] else nil
	if not o then
		return
	end
	if what == "voice" then
		speak(o, a)
	elseif what == "wind" then
		o.hitAt = clock + a
		o.mood, o.since = "attack", 0
		speak(o, "Attack")
	elseif what == "windbash" then
		o.hitAt = clock + a
	elseif what == "knock" then
		-- a, the opening; b, which knock this is
		o.hitAt = clock + 0.24
		o.mood, o.since = "bash", 0
	elseif what == "rise" then
		o.down = false
		Walker.getUp(o.w, o.pos)
	elseif what == "struck" then
		local where: string, push: Vector3, power: number, fate: string, blade: boolean, by: Player? = a, b, c, d, e, f
		if by ~= Players.LocalPlayer or clock - o.mine > 0.6 then
			Walker.shove(o.w, where, push, power * 0.8)
			wound(o, where, push, power, blade, partAt(o, where))
		end
		if fate == "down" or fate == "dead" then
			o.down = true
			Walker.drop(o.w, push * 1.1)
			o.thud = clock + 0.42
		end
		if fate == "dead" and not o.dead then
			o.dead = true
			drop(o) -- the server lays the real one beside it
			speak(o, "Die")
		end
	end
end

local function herd(b: buffer)
	local n = (buffer.len(b) - 4) // 16
	local t = buffer.readf32(b, 0)
	for i = 0, n - 1 do
		local p = 4 + i * 16
		local o = Herd.all[buffer.readu16(b, p)]
		if o then
			local ms = buffer.readu8(b, p + 11)
			local s: Snap = {
				t = t, pos = Vector3.new(buffer.readi16(b, p + 2) / 32, buffer.readi16(b, p + 4) / 32, buffer.readi16(b, p + 6) / 32),
				vel = Vector3.new(buffer.readi8(b, p + 8) / 6, 0, buffer.readi8(b, p + 9) / 6), face = buffer.readu8(b, p + 10) / 255 * 2 * pi, mood = ms // 16, state = ms % 16,
				look = if buffer.readu8(b, p + 13) == 1 then buffer.readu8(b, p + 12) / 255 * 2 * pi else nil, hp = buffer.readu8(b, p + 14) / 255, limp = buffer.readu8(b, p + 15) / 255,
			}
			local list = o.snaps
			-- they may arrive out of order; the clock goes round every hour or so
			if #list == 0 or (t - list[#list].t + 2048) % 4096 - 2048 > 0 then
				table.insert(list, s)
				if #list > 5 then
					table.remove(list, 1)
				end
			end
		end
	end
end

function Herd.start()
	folder = workspace:WaitForChild("World"):WaitForChild("Bodies") :: Folder
	people = ReplicatedStorage:WaitForChild("Kit"):WaitForChild("People") :: Folder
	Net.listen(tell)
	Net.Herd.OnClientEvent:Connect(herd);
	(Quality.changed :: BindableEvent).Event:Connect(function()
		for _, o in Herd.all do
			o.mesh.CastShadow = Quality.level.shadows
		end
	end)
end

local function around(a: number, b: number, k: number): number
	return a + ((b - a + pi) % (2 * pi) - pi) * k
end

-- Where it is right now, a moment behind the server so there's always something to move between
local function place(o: One, now: number)
	local list = o.snaps
	local n = #list
	if n == 0 then
		return
	end
	local a, b = list[n], nil :: Snap?
	for i = n, 1, -1 do
		local s = list[i]
		if (now - s.t + 2048) % 4096 - 2048 >= 0 then
			a, b = s, list[i + 1]
			break
		end
		a = s
	end
	if b then
		local k = clamp(((now - a.t + 2048) % 4096 - 2048) / max((b.t - a.t + 2048) % 4096 - 2048, 1e-3), 0, 1)
		o.pos = a.pos:Lerp(b.pos, k)
		o.vel = a.vel:Lerp(b.vel, k)
		o.yaw = around(a.face, b.face, k)
	else
		local late = clamp((now - a.t + 2048) % 4096 - 2048, 0, 0.25)
		o.pos = a.pos + a.vel * late
		o.vel = a.vel * (if late > 0.24 then 0.5 else 1)
		o.yaw = a.face
	end
	local s = b or a
	o.stare = s.look
	o.limp = s.limp
	local mood = MOODS[s.mood] or "idle"
	if s.state == 8 then
		mood = "bash"
	end
	if mood ~= o.mood and not (o.mood == "attack" and o.hitAt and clock < o.hitAt + 0.35) then
		o.mood, o.since = mood, 0
		if mood ~= "attack" and mood ~= "bash" then
			o.hitAt = nil
		end
	end
	o.state = s.state
end

local function steps(o: One)
	for _, s in o.w.steps do
		if o.dist < 95 then
			local hit = workspace:Raycast(s.at + UP * 0.6, -UP * 1.6, Body.params)
			local surface = if hit then Surfaces.of(hit.Material, hit.Instance) else Surfaces.all.dirt
			local heavy = o.kind == "doorman"
			local vol = (if heavy then 1.5 elseif o.kind == "resident" then 0.75 else 0.62) * (0.45 + 0.6 * s.weight)
			Ear.play(surface.step, s.at, { vol = vol, pitch = if heavy then 0.62 elseif s.drag then 0.86 else 0.97 })
			if s.drag then
				Ear.play("Cloth", s.at, { vol = 0.5, pitch = 0.7 })
			end
			if o.kind ~= "fresh" and math.random() < 0.4 then
				Ear.play("Tick", o.mesh, { vol = 0.35, prio = 2 })
			end
			if surface.name == "wood" and math.random() < 0.16 then
				Ear.play("FloorCreak", s.at, { vol = if heavy then 0.9 else 0.5 })
			end
			if heavy then
				Ear.play("Land", s.at, { vol = 0.8, pitch = 0.6 })
				if o.dist < 45 then
					local k = 1 - o.dist / 45
					Body.jolt((math.random() - 0.5) * 0.5 * k, 0, (math.random() - 0.5) * 0.4 * k)
					Haptics.play("stomp", 0.3 + 0.7 * k)
				end
			end
			if o.dist < 40 and (surface.name == "dirt" or surface.name == "leaves" or surface.name == "gravel") and o.vel.Magnitude > 6 then
				Fx.dust(s.at, UP, surface.dust, 0.12, 0.2)
			end
			-- palms on the wall: you feel it before you hear it
			if Body.leaning > 0.5 and o.dist < 46 then
				local a, b = Acoustics.houseAt(o.pos + UP * 2), Acoustics.houseAt(Body.feet + UP * 2)
				if (a and b and a == b) or (a and not b) then
					Haptics.play("tap", clamp((1 - o.dist / 46) * (0.6 + s.weight) * (if heavy then 2 else 1), 0.25, 1), 0.06)
				end
			end
		end
	end
end

local function one(o: One, dt: number, near: boolean, now: number, eye: Vector3)
	o.since += dt
	place(o, now)
	local face = Vector3.new(math.sin(o.yaw), 0, math.cos(o.yaw))
	local head = headOf(o)
	local look: Vector3? = nil
	if o.stare then
		look = head + Vector3.new(math.sin(o.stare), -0.12, math.cos(o.stare)) * 12
	end
	if o.mood == "hunt" or o.mood == "attack" or o.mood == "curious" then
		-- if it's looking your way at all, it's looking at you
		local d = (eye - head) * FLAT
		local aim = o.stare or o.yaw
		if d.Magnitude < 70 and abs((math.atan2(d.X, d.Z) - aim + pi) % (2 * pi) - pi) < 0.35 then
			look = eye
		end
	end
	o.jawFor -= dt
	local jaw = if o.jawFor > 0 then 0.55 + 0.45 * math.noise(clock * 7, o.seed) else (if o.mood == "hunt" then 0.25 else 0.06)
	o.jaw += (jaw - o.jaw) * min(1, dt * 14)
	local w = o.w
	if o.limp > 0.05 then
		w.weak[3 - o.t.bad] = max(w.weak[3 - o.t.bad], o.limp * 0.45)
	end
	Walker.step(w, dt, {
		pos = o.pos, vel = if o.down then Vector3.zero else o.vel, face = face, look = look, mood = o.mood, since = o.since,
		hit = if o.hitAt and (o.mood == "attack" or o.mood == "bash") then max((o.hitAt :: number) - clock, -1.5) else nil, jaw = o.jaw,
		curl = if o.tool then CLOSED else nil,
	}, near)
	if o.tool then
		o.flat = clamp(o.flat + dt * (if o.down then 2 else -1.2), 0, 1)
		o.tool.CFrame = Walker.lay(w.rig.world[w.rig.index.HandR] * Items.INHAND, o.flat) * o.toolAt
	end
	steps(o)
	if o.thud and clock > o.thud then
		o.thud = nil
		local at = w.pose.Chest and (w.pose.Chest :: CFrame).Position or o.pos
		Ear.play("BodyFall", at, { vol = if o.kind == "doorman" then 1.6 else 0.9, pitch = if o.kind == "doorman" then 0.7 else 1 })
		if o.kind ~= "fresh" then
			Ear.play("HitSet", at, { vol = 0.7, pitch = 0.8 })
		end
		Fx.dust(at - UP * 0.5, UP, Color3.fromRGB(120, 112, 98), 0.8, 0.5)
		if o.dist < 16 then
			Body.jolt(0.3, 0, 0.2)
		end
	end
end

function Herd.step(dt: number)
	clock += dt
	frame += 1
	local eye = Body.cf.Position
	local ahead = Body.cf.LookVector
	-- who matters most
	sortIn -= dt
	if sortIn <= 0 then
		sortIn = 0.25
		table.clear(order)
		for _, o in Herd.all do
			o.dist = (o.pos - eye).Magnitude
			table.insert(order, o)
		end
		table.sort(order, function(a: One, b: One): boolean
			return a.dist < b.dist
		end)
		local q = Quality.level
		local near, mid = 0, 0
		Herd.count, Herd.shown = #order, 0
		for _, o in order do
			local level
			if o.dist > q.reach then
				level = 4
			elseif near < q.near and o.dist < 75 then
				level, near = 1, near + 1
			elseif mid < q.mid and o.dist < 140 then
				level, mid = 2, mid + 1
			else
				level = 3
			end
			if level ~= o.level then
				if level == 4 then
					o.mesh.Parent = nil
				elseif o.level == 4 then
					o.mesh.Parent = folder
				end
				if o.tool then
					o.tool.Transparency = if level == 4 then 1 else 0
				end
				o.level = level
			end
			if level < 4 then
				Herd.shown += 1
			end
		end
	end
	local now = workspace:GetServerTimeNow() % 4096 - 0.13
	local fear, closest = 0, 1e9
	local crowd = Vector3.zero
	local far = Quality.level.rate
	for i, o in order do
		if Herd.all[o.id] == o then
			o.dist = (o.pos - eye).Magnitude
			if o.level == 1 then
				one(o, dt, true, now, eye)
			elseif o.level == 2 then
				one(o, dt, false, now, eye)
			elseif o.level == 3 then
				o.owed += dt
				if (frame + i) % far == 0 then
					one(o, min(o.owed, 0.1), false, now, eye)
					o.owed = 0
				end
			else
				place(o, now)
			end
			if not o.dead then
				closest = min(closest, o.dist)
				if o.dist < 11 and not o.down and abs(o.pos.Y - Body.feet.Y) < 5 then
					local d = (Body.feet - o.pos) * FLAT
					local need = if o.kind == "doorman" then 3 else 2.15
					local m = d.Magnitude
					if m < need and m > 0.01 then
						crowd += d / m * (need - m) * 8
					end
				end
				if o.mood == "hunt" or o.mood == "attack" then
					fear = max(fear, clamp(1.15 - o.dist / 60, 0, 1))
				elseif o.mood == "bash" or (o.dist < 26 and o.mood == "curious") then
					fear = max(fear, 0.45 * clamp(1.3 - o.dist / 40, 0, 1))
				end
				-- it isn't always quiet
				if clock > o.voice and not o.down then
					if o.dist < 130 then
						speak(o, if o.mood == "hunt" or o.mood == "attack" then "Chase" else "Idle", if o.mood == "idle" then 0.7 else 1)
					else
						o.voice = clock + 4
					end
				end
			end
			-- the first time you really see one
			if not o.seen and o.dist < 90 and ahead:Dot((o.pos + UP * 4 - eye).Unit) > 0.86 then
				o.seen = workspace:Raycast(eye, headOf(o) - eye, Body.params) == nil
			end
		end
	end
	Herd.fear += (fear - Herd.fear) * min(1, dt * (if fear > Herd.fear then 2.5 else 0.35))
	Herd.near = closest
	Body.crowd = if crowd.Magnitude > 9 then crowd.Unit * 9 else crowd
	Body.fear = Herd.fear
end

-- Hitting them -----------------------------------------------------------------------------------------------------

-- Nearest points of two lines, each a + (0..1) * d
local function between(a: Vector3, da: Vector3, b: Vector3, db: Vector3): (number, Vector3, Vector3)
	local r = a - b
	local A: number, E: number = da:Dot(da), db:Dot(db)
	local F: number = db:Dot(r)
	local s: number, t: number = 0, 0
	if A < 1e-6 then
		t = if E < 1e-6 then 0 else clamp(F / E, 0, 1)
	else
		local C: number = da:Dot(r)
		if E < 1e-6 then
			s = clamp(-C / A, 0, 1)
		else
			local B: number = da:Dot(db)
			local den: number = A * E - B * B
			s = if den > 1e-6 then clamp((B * F - C * E) / den, 0, 1) else 0
			t = (B * s + F) / E
			if t < 0 then
				t, s = 0, clamp(-C / A, 0, 1)
			elseif t > 1 then
				t, s = 1, clamp((B - C) / A, 0, 1)
			end
		end
	end
	local p, q = a + da * (s :: number), b + db * (t :: number)
	return (p - q).Magnitude, p, q
end

-- where, from bone, to bone, how thick, and how much to favour it
local SHAPES: { { any } } = {
	{ "head", "Head", nil, 0.5, 0.16 }, { "chest", "Spine", "Neck", 0.72, 0 }, { "belly", "Pelvis", "Spine", 0.66, 0 },
	{ "armL", "UpArmL", "LoArmL", 0.24, -0.1 }, { "armL", "LoArmL", "HandL", 0.22, -0.1 }, { "armR", "UpArmR", "LoArmR", 0.24, -0.1 }, { "armR", "LoArmR", "HandR", 0.22, -0.1 },
	{ "legL", "ThighL", "CalfL", 0.36, 0 }, { "legL", "CalfL", "FootL", 0.28, 0 }, { "legR", "ThighR", "CalfR", 0.36, 0 }, { "legR", "CalfR", "FootR", 0.28, 0 },
}

export type Hit = { id: number, where: string, at: Vector3, hard: boolean }

-- Does something moving from a to b (with the middle of the shaft going from ma to mb) meet anyone?
function Herd.sweep(a: Vector3, b: Vector3, ma: Vector3?, mb: Vector3, r: number, skip: { [any]: boolean }): Hit?
	local best: Hit?, score = nil, 0
	for _, o in order do
		if o.dist > 15 then
			break
		end
		if not o.dead and not skip[o.id] and Herd.all[o.id] == o then
			local wide = if o.kind == "doorman" then 1.7 else 1
			local world, ix = o.w.rig.world, o.w.rig.index
			for _, s in SHAPES do
				local from = world[ix[s[2]]]
				local p: Vector3, d: Vector3
				if s[3] then
					p = from.Position
					d = world[ix[s[3]]].Position - p
				else
					p, d = from.Position + from.YVector * 0.12, from.YVector * 0.42
				end
				local thick = s[4] * wide
				local m, _, q = between(a, b - a, p, d)
				local m2, _, q2 = between(ma or mb, mb - (ma or mb), p, d)
				local m3, _, q3 = between(mb, b - mb, p, d)
				if m2 < m then
					m, q = m2, q2
				end
				if m3 < m then
					m, q = m3, q3
				end
				local over = thick + r - m
				if over > 0 and over + s[5] > score then
					score = over + s[5]
					local out = b - q
					best = { id = o.id, where = s[1], at = q + (if out.Magnitude > 0.01 then out.Unit else UP) * min(thick, out.Magnitude), hard = setThere(o, s[1]) }
				end
			end
		end
	end
	return best
end

-- The one you're squaring up to, and the part of it you're looking at
function Herd.target(eye: Vector3, look: Vector3, range: number, cone: number): (Vector3?, One?)
	local best: One?, point: Vector3?, score = nil, nil, cone
	for _, o in order do
		if o.dist > range + 6 then
			break
		end
		if not o.dead and Herd.all[o.id] == o then
			local world, ix = o.w.rig.world, o.w.rig.index
			for _, n in { "Chest", "Head", "CalfL", "CalfR", "Pelvis" } do
				local p = world[ix[n]].Position
				if n == "Head" then
					p += world[ix[n]].YVector * 0.35
				end
				local d = p - eye
				local flat = (d * FLAT).Magnitude
				if flat < range then
					local a = math.acos(clamp(d.Unit:Dot(look), -1, 1)) + (if n == "Chest" then -0.06 elseif n == "Head" then -0.09 else 0.02) + flat * 0.02
					if a < score then
						best, point, score = o, p, a
					end
				end
			end
		end
	end
	return point, best
end

function Herd.nearest(eye: Vector3, look: Vector3, range: number, least: number): (number?, Vector3?)
	local best: number?, at: Vector3?, score = nil, nil, 1e9
	for _, o in order do
		if o.dist > range + 6 then
			break
		end
		if not o.dead and Herd.all[o.id] == o then
			local p = partAt(o, "chest")
			local d = p - eye
			if (d * FLAT).Magnitude < range and d.Unit:Dot(look) > least then
				local s = d.Magnitude - 2 * d.Unit:Dot(look)
				if s < score then
					best, at, score = o.id, p, s
				end
			end
		end
	end
	return best, at
end

-- Whatever hit you from there: is there a body to be seen doing it? (For the flight recorder; there always should be.)
function Herd.unseen(from: Vector3): string?
	local best: One?, far = nil, 1e9
	for _, o in Herd.all do
		if not o.dead then
			local d = ((o.w.x - from) * FLAT).Magnitude
			if d < far then
				best, far = o, d
			end
		end
	end
	if not best then
		return "no bodies at all"
	elseif far > 3.5 or best.level == 4 then
		local last = best.snaps[#best.snaps]
		return string.format("nearest is a %s %.1f away, level %d, %s, last heard of %.1fs ago, %d bodies", best.kind, far, best.level, if best.w.pts then "loose" else "up", if last then (workspace:GetServerTimeNow() % 4096 - last.t) % 4096 else -1, #order)
	end
	return nil
end

function Herd.hit(id: number, where: string, dir: Vector3, power: number, item: Items.Item, at: Vector3)
	local o = Herd.all[id]
	if not o then
		return
	end
	o.mine = clock
	local push = dir * (6 + item.mass * 6.5) * power
	Walker.shove(o.w, where, push, power * 0.8)
	wound(o, where, push, power, item.blade > item.blunt, at)
	if not setThere(o, where) and o.dist < 7 then
		Fx.wet = min(1, Fx.wet + 0.12 * power)
	end
	Net.Act:FireServer("hit", id, where, power, dir)
end

function Herd.shoved(id: number, dir: Vector3)
	local o = Herd.all[id]
	if not o then
		return
	end
	o.mine = clock
	local flat = dir * FLAT
	Walker.shove(o.w, "chest", (if flat.Magnitude > 0.01 then flat.Unit else dir) * 17, 0.25)
	if math.random() < 0.5 then
		speak(o, "Hurt", 0.7)
	end
	Net.Act:FireServer("shove", id, dir)
end


return Herd
