--!strict
--!optimize 2
-- The infected as you see them. The server says where each one is and what it wants; the bodies, every step and every
-- stagger are worked out here. The nearest get everything, the furthest move a few times a second.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Acoustics = require(Shared:WaitForChild("Acoustics"))
local Crust = require(Shared:WaitForChild("Crust"))
local Sexton = require(Shared:WaitForChild("Sexton"))
local Grown = require(Shared:WaitForChild("Grown"))
local Hash = require(Shared:WaitForChild("Hash"))
local Items = require(Shared:WaitForChild("Items"))
local Moves = require(Shared:WaitForChild("Moves"))
local Land = require(Shared:WaitForChild("Land"))
local Climber = require(Shared:WaitForChild("Climber"))
local Lodger = require(Shared:WaitForChild("Lodger"))
local Net = require(Shared:WaitForChild("Net"))
local Plates = require(Shared:WaitForChild("Plates"))
local Rig = require(Shared:WaitForChild("Rig"))
local Surfaces = require(Shared:WaitForChild("Surfaces"))
local Traits = require(Shared:WaitForChild("Traits"))
local Walker = require(Shared:WaitForChild("Walker"))
local Wrack = require(Shared:WaitForChild("Wrack"))
local Learned = require(script.Parent.Learned)
local Body = require(script.Parent.Body)
local Caught = require(script.Parent.Caught)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Haptics = require(script.Parent.Haptics)
local Copse = require(script.Parent.Copse)
local Hooves = require(script.Parent.Hooves)
local Lodge = require(script.Parent.Lodge)
local Search = require(script.Parent.Search)
local Quality = require(script.Parent.Quality)
local Repeat = require(script.Parent.Repeat)
local Tether = require(script.Parent.Tether)
local Toll = require(script.Parent.Toll)
local Storm = require(script.Parent.Storm)
local Tide = require(script.Parent.Tide)
local Weed = require(script.Parent.Weed)
local Climb = require(script.Parent.Climb)

type Snap = { t: number, pos: Vector3, vel: Vector3, face: number, mood: number, state: number, look: number?, hp: number, limp: number, dark: boolean, arms: number, beat: number }
export type One = {
	companion: boolean?,
	ride: { t: number, from: Vector3, off: boolean }?, deck: CFrame?, -- a dog, in a boat; and the bit of it that's under its feet
	id: number, kind: string, look: string, seed: number, t: Traits.Traits, mesh: MeshPart, w: Walker.Walker,
	snaps: { Snap }, pos: Vector3, vel: Vector3, yaw: number, state: number, mood: string, since: number, hitAt: number?, stare: number?,
	dead: boolean, down: boolean, dist: number, level: number, owed: number, jaw: number, jawFor: number, voice: number, mine: number, thud: number?,
	open: { t: number, secs: number }?, -- somebody's knocked its arm aside: since when, and for how long
	push: Vector3, limp: number, seen: boolean, hush: number?, -- (till when it can't cry out)
	 arms: number?, maim: { boolean }?, -- which of its arms only hang there: left, right

	odd: number?, -- since when it's been up here and down on the server, or the reverse
	tool: BasePart?, toolAt: CFrame, flat: number, -- something it was carrying when it was somebody
	lamp: Part?, glow: number, -- and its torch, still on
	known: { [string]: boolean }?, -- what it's learnt (Lessons)
	rope: Tether.Hold?, -- it's got hold of his
	plates: { [string]: BasePart }, set: Plates.Set?, -- what's grown over it, and what of that is left
	numb: number, -- till when it can't feel its hands
	beats: { number }, -- how far round each hand was, at the line
	mound: Weed.Mound?, -- what it was lying under, and still has on
	wood: Copse.Timber?, -- it's a Stander, and this is as much of it as you've been let see
	lodge: any, -- it's a Lodger (Lodge.Guest), and it doesn't walk, or fall, or lie about like the rest of them
	climb: any, -- it's a Climber (Climb.Hold), and up a tree it doesn't stand on anything
	hoof: any, -- it's on hooves (Hooves.Hoof), and nothing about it goes the way a person's does
	bit: { dog: One, k: number, t: number }?, -- a dog's got it by the arm, and which
	torch: Search.Torch?, -- it's one of the search party, and it's still looking
	beat: number, -- whose steps it's walking in: nobody's, his with the bell, or one of yours (Toll)
}

local Herd = {
	all = {} :: { [number]: One }, fear = 0, near = 1e9, count = 0, shown = 0,
	prone = nil :: One?, facing = false, -- one on the floor by your feet; anyone upright within arm's length in front
	open = 1e9, -- how far to the nearest with nothing solid between you
	scabbed = -1e3, -- or on a scab
	shrugged = -1e3, -- when something far too big for it last took no notice of being shot
	skated = -1e3, -- when an edge of yours last skated off somebody's plate
	tapping = 1e9, -- how far to the nearest thing feeling about for you with its hands
	hidden = 1e9, -- and to the nearest that's only pretending not to be one of them. Nothing's to be given away by this but the birds
	-- one of them's put its foot down: TheSet wants to know
	footfall = nil :: ((id: number, at: Vector3, weight: number, heavy: boolean, dist: number) -> ())?,
	riding = {} :: { [number]: () -> CFrame }, -- the dogs there are in the boat, and where each of them sits; Boat fills this in
	-- a friend's body already lying there, about to become one of these; Others fills this in
	lying = nil :: ((look: string, at: Vector3) -> Walker.Walker?)?,
}

local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis
-- where each piece sits, whoever's grown it
local SITS: { [string]: { bone: string, at: CFrame, size: Vector3 } } = {}
for _, lot in { Crust, Grown, Sexton } :: { any } do
	for name, c in lot do
		SITS[name] = c
	end
end

local MOODS = { "idle", "curious", "hunt", "attack", "bash", "charge", "work", "root", "stalk", "creep", "froze", "rear", "clutch", "loom", "cower" }
local VOICE: { [string]: string } = { fresh = "Fresh", resident = "Resident", doorman = "Doorman", crusted = "Crusted", dowser = "Dowser", wrack = "Wrack", lodger = "Lodger", wendigo = "Wendigo", goat = "Goat", searcher = "Fresh", climber = "Fresh", repeater = "Lodger", bellwether = "Resident", dog = "Dog" }
local clamp, min, max, abs, pi = math.clamp, math.min, math.max, math.abs, math.pi

-- a hand that goes all the way round you. (What there is of it to get hold of, whichever one it is fills in)
local ARM: Caught.Hold = { secs = 2.2, label = "IT'S GOT YOU", tugs = { "Cloth", "HitCloth" }, free = "HitCloth", wrist = nil, elbow = 0.45 }
local CLOSED = { 0.7, 1.25 } -- one hand shut on what it's holding
local folder: Folder
local people: Folder
local clock = 0
local order: { One } = {}
local sortIn, lowIn = 0, 0
local frame = 0

local function ground(from: Vector3, down: number): (Vector3?, Vector3?)
	local hit = workspace:Raycast(from, -UP * down, Body.params)
	if hit then
		return hit.Position, hit.Normal
	end
	return nil, nil
end

-- what stands between a Dowser and where it wants to put its hands
local function wall(from: Vector3, to: Vector3): (Vector3?, Vector3?)
	local hit = workspace:Raycast(from, to - from, Body.params)
	if hit then
		return hit.Position, hit.Normal
	end
	return nil, nil
end

local function headOf(o: One): Vector3
	local h = o.w.pose.Head
	return if h then (h * CFrame.new(0, 0.35, 0)).Position else o.pos + UP * 5.4
end

-- One that's being a tree, for all anybody's to know, or a wall
local function hid(o: One): boolean
	if o.lodge then
		return Lodge.tucked(o.lodge)
	elseif o.climb then
		return Climb.hid(o.climb)
	end
	return o.wood ~= nil and not o.dead and (o.mood == "root" or o.mood == "stalk" or o.mood == "idle")
end

-- One that isn't after anybody
local function tame(o: One): boolean
	return o.hoof ~= nil and o.hoof.kind.tame
end

-- and there's nothing the matter with it. You can hit it if you like, but nothing's going to help you to; and nobody wants
-- to be told how to stamp on one that's only fainted
local function spared(o: One): boolean
	return o.companion == true or (tame(o) and o.limp <= 0)
end

-- Says something, and opens its mouth to say it
local function speak(o: One, what: string, vol: number?)
	if o.wood then
		Copse.speak(o.wood, what)
		return
	end
	local name = (VOICE[o.kind] or "Fresh") .. what
	if what == "Chase" and (o.kind == "doorman" or o.kind == "dowser") then
		name = VOICE[o.kind] .. "Idle"
	elseif what == "Scream" and o.dist > 190 then
		name = "WendigoFar"
	end
	Ear.play(name, if o.hoof and o.level == 4 then o.pos + UP * 4 else o.mesh, { vol = vol or 1, pitch = 0.93 + 0.14 * (o.seed % 17) / 17 })
	if what == "Scream" and o.dist < 130 then
		Haptics.play("hurt", 0.4 + 0.6 * (1 - o.dist / 130))
	end
	o.jawFor = if what == "Idle" then 0.7 elseif what == "Die" then 1.4 elseif what == "Charge" then 1.8 elseif what == "Scream" then 2.3 else 1
	o.voice = clock + (if what == "Chase" then 2.2 + math.random() * 3.2 elseif what == "Idle" then 6 + math.random() * 14 else 2.5 + math.random() * 2)
end

local function drop(o: One)
	if o.tool then
		o.tool:Destroy()
		o.tool = nil
	end
end

-- One of its plates has had enough. The real piece comes off, and lies where it lands
local function shed(o: One, name: string, push: Vector3): ()
	local p = o.plates[name]
	if o.set then
		o.set[name] = nil
	end
	if not p then
		return
	end
	o.plates[name] = nil
	if o.level < 4 then
		local at = p.CFrame
		local out = if push.Magnitude > 0.1 then push.Unit else UP
		if not Plates.scab(name) then -- (there's nothing left of those to fall)
			Fx.fall(p, p.Size, at, out * 7 + UP * 3, false)
		end
		Fx.impact(at.Position, out, Surfaces.all.set, 1.1)
		Fx.dust(at.Position, UP, Fx.CHALK, 1.4, 0.6)
		Ear.play("PlateBreak", at.Position, { vol = 1 })
	end
	p:Destroy()
	if name == "bell" then
		-- the wheel doesn't stay up there on its own. The other half's grown into his back, and there you are: that's him
		shed(o, "wheel", push * 0.4 + UP * 2)
	end
end

-- What's grown on it goes where it goes
local function carry(o: One)
	local rig = o.w.rig
	for name, p in o.plates do
		local c = SITS[name]
		p.CFrame = rig.world[rig.index[c.bone]] * c.at
	end
end

-- Everything that's come along with it
local function strip(o: One)
	for _, p in o.plates do
		p:Destroy()
	end
	table.clear(o.plates)
end

-- The torch somebody was carrying when they died. A light going about in the dark, from much further off than you could
-- make out what's holding it.
local function lantern(): Part
	local p = Instance.new("Part")
	p.Name = "Lamp"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.one * 0.24
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 232, 190)
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.AudioCanCollide, p.CastShadow = false, false, false, false, false
	local beam = Instance.new("SpotLight")
	beam.Angle, beam.Range, beam.Brightness, beam.Color, beam.Face, beam.Shadows = 52, 50, 3, Color3.fromRGB(255, 222, 168), Enum.NormalId.Front, false
	beam.Parent = p
	local spill = Instance.new("PointLight")
	spill.Range, spill.Brightness, spill.Color, spill.Shadows = 8, 0.5, Color3.fromRGB(255, 224, 180), false
	spill.Parent = p
	p.Parent = folder
	return p
end

local function shine(o: One, dt: number)
	local lamp = o.lamp
	if not lamp then
		return
	end
	local chest = if o.level < 4 then o.w.pose.Chest else nil
	local a, b = Hash.wander(clock * 0.7, o.seed), Hash.wander(clock * 0.9, o.seed + 7)
	local face = Vector3.new(math.sin(o.yaw), 0, math.cos(o.yaw))
	local at = if chest then (chest * CFrame.new(-0.45, -0.3, -0.8)).Position else o.pos + face * 0.8 + UP * 3.6
	lamp.CFrame = CFrame.lookAlong(at, face) * CFrame.Angles(if o.down then -0.05 else -0.34 + 0.2 * b, 0.45 * a, 0)
	if o.dead and o.glow > 0 then
		-- the battery goes with it
		o.glow = max(0, o.glow - dt / 7)
		local k = if o.glow <= 0 then 0 else o.glow * (if math.noise(clock * 9, o.seed * 0.37) > 0.12 then 0.25 else 1)
		for _, l in lamp:GetChildren() do
			if l:IsA("Light") then
				l.Brightness = k * (if l:IsA("SpotLight") then 3 else 0.5)
			end
		end
		lamp.Transparency = 1 - k
	end
end

local function spawn(id: number, kind: string, look: string, seed: number, pos: Vector3, face: Vector3, state: string, held: string?, lit: boolean?, plated: Plates.Set?, wears: { name: string, size: number, at: CFrame }?, known: { [string]: boolean }?)
	local old = Herd.all[id]
	if old then
		old.mesh:Destroy()
		drop(old)
		strip(old)
		if old.lamp then
			old.lamp:Destroy()
		end
		if old.mound then
			Weed.off(old.mound)
		end
		if old.wood then
			Copse.gone(old.wood)
		end
		if old.lodge then
			Lodge.gone(old.lodge)
		end
		if old.climb then
			Climb.gone(old.climb)
		end
		if old.torch then
			Search.gone(old.torch)
		end
	end
	local hoofed = Hooves.from(kind, look)
	local folk = ReplicatedStorage:FindFirstChild("Folk") -- (the ones who came after the rest)
	local from = hoofed or people:FindFirstChild(look) or (folk and folk:FindFirstChild(look)) or people:FindFirstChild("fresh_denim") :: Instance
	local mesh = from:Clone() :: MeshPart
	mesh.Name = look
	mesh.Anchored = true
	mesh.CanCollide, mesh.CanQuery, mesh.CanTouch = false, false, false
	mesh.CastShadow = Quality.level.shadows or kind == "stander" -- (as every other tree does)
	mesh.AudioCanCollide = false
	local rig = Rig.read(mesh)
	mesh.Parent = folder
	local w = if hoofed then Hooves.stand(rig, pos) else Walker.new(rig, kind, seed, pos, face, ground, known)
	w.wall = wall
	local o: One = {
		id = id, kind = kind, look = look, seed = seed, t = Traits.of(kind, seed, known), known = known, mesh = mesh, w = w, snaps = {}, pos = pos, vel = Vector3.zero, yaw = math.atan2(face.X, face.Z), state = 2, mood = "idle", since = 0, hitAt = nil, stare = nil,
		dead = false, down = false, dist = (pos - Ear.pos).Magnitude, level = 2, owed = 0, jaw = 0, jawFor = 0, voice = clock + math.random() * 9, mine = 0, thud = nil, push = Vector3.zero, limp = 0, seen = false, odd = nil,
		tool = nil, toolAt = CFrame.identity, flat = 0, lamp = if lit then lantern() else nil, glow = 1, plates = {}, set = plated, numb = 0, beats = { 0, 0 }, mound = if wears then Weed.wear(wears, seed, folder, w, pos, face) else nil,
		wood = if kind == "stander" then Copse.new(pos, math.atan2(face.X, face.Z), seed) else nil, lodge = nil, climb = nil, hoof = nil, torch = nil, beat = 0,
	}
	if kind == "searcher" then
		o.torch = Search.new(folder, face)
	end
	if plated or kind == "bellwether" then
		local wears_ = (if plated then table.clone(plated) else {}) :: { [string]: any }
		if kind == "bellwether" then
			-- (there are two halves to it, and one of those isn't ever coming off him)
			wears_.half = 1
			wears_.wheel = wears_.bell
		end
		for name in wears_ do
			local lot = (ReplicatedStorage :: any).Kit.Props:FindFirstChild(if Crust[name] then "crust" elseif Sexton[name] then "sexton" else "grown")
			local from = lot and lot:FindFirstChild(name)
			local c = SITS[name]
			if from and c then
				local p = from:Clone() :: BasePart
				p.Name = "plate"
				p.Size = c.size
				p.Anchored = true
				p.CanCollide, p.CanQuery, p.CanTouch, p.AudioCanCollide, p.CastShadow = false, false, false, false, Quality.level.shadows
				p.Parent = folder
				o.plates[name] = p
			end
		end
	end
	if hoofed then
		o.dead, o.down = state == "dead", state == "dead" or state == "down"
		if kind == "bellwether" and not (plated and plated.bell) then
			Toll.of(id).on = false
		end
		o.hoof = Hooves.new(o, state)
		Herd.all[id] = o
		sortIn = 0
		return
	end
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
	if o.mound then
		Walker.step(w, 1 / 60, { pos = pos, vel = Vector3.zero, face = face, mood = "attack", since = 0, jaw = 0, crawl = Weed.crawl(o.mound, w, 5, 1 / 60, nil, pos, Vector3.zero, face) }, true)
		o.dead = state == "dead"
		Herd.all[id] = o
		sortIn = 0
		return
	elseif o.wood then
		o.mood = "root"
		Copse.settle(o, pos, o.yaw)
	elseif kind == "lodger" then
		o.mood = "root"
		o.lodge = Lodge.new(o)
	elseif kind == "climber" then
		o.climb = Climb.new(o)
	end
	if o.wood and state == "dead" then
		o.dead, o.down = true, true
		Copse.fell(o.wood, o, Vector3.zero, true)
	elseif state == "dead" or state == "down" then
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
		Toll.gone(id)
		o.mesh:Destroy()
		drop(o)
		strip(o)
		if o.mound then
			Weed.off(o.mound)
		end
		if o.wood then
			Copse.gone(o.wood)
		end
		if o.lodge then
			Lodge.gone(o.lodge)
		end
		if o.climb then
			Climb.gone(o.climb)
		end
		if o.torch then
			Search.gone(o.torch)
			o.torch = nil
		end
		if o.lamp then
			o.lamp:Destroy()
			o.lamp = nil
		end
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
	elseif o.kind == "dowser" then
		return where == "armL" or where == "armR"
	elseif o.hoof then
		return o.hoof.kind.hard[where] == true
	end
	return false
end

-- Which plate a blow going that way would meet, if any
local function plateAt(o: One, where: string, way: Vector3): string?
	return if o.set then Plates.met(o.set, where, way, Vector3.new(math.sin(o.yaw), 0, math.cos(o.yaw)), o.down) else nil
end

-- What a blow looks and sounds like, whoever struck it
local function wound(o: One, where: string, push: Vector3, power: number, blade: boolean, at: Vector3, plate: string?)
	local dir = if push.Magnitude > 0.1 then push.Unit else UP
	if o.wood then
		Copse.chopped(o.wood, power, blade, at, dir)
		return
	elseif plate then
		-- chalk, and next to nothing else
		Fx.blood(at, (UP * 0.4 - dir).Unit, 0.5 + 0.7 * power, "plate")
		Ear.play(if blade then "PlateTink" elseif Plates.scab(plate) then "Scab" else "PlateHit", at, { vol = 0.55 + 0.6 * power })
		if plate == "bell" then
			return -- (and there'll be word of that from whoever's bell it is)
		end
		if not o.dead and not blade and math.random() < 0.5 then
			speak(o, "Hurt", 0.8)
		end
		return
	end
	local hard = setThere(o, where)
	Fx.blood(at, dir, (if blade then 1.1 else 0.75) * power * (if hard then 0.5 else 1), if o.hoof then Hooves.bleeds(o.hoof, hard) else o.kind)
	if hard then
		Ear.play(if power > 0.75 then "SetCrack" else "HitSet", at, { vol = 0.55 + 0.6 * power })
		Fx.impact(at, -dir, Surfaces.all.set, 0.45 * power)
	elseif where == "head" or power > 0.85 then
		Ear.play("HitFleshHard", at, { vol = 0.5 + 0.6 * power })
	else
		Ear.play("HitFlesh", at, { vol = 0.5 + 0.6 * power })
	end
	if (o.kind == "resident" or o.kind == "crusted") and not hard then
		Ear.play("HitSet", at, { vol = 0.3 * power })
	end
	if not o.dead and clock > (o.hush or 0 :: number) and math.random() < 0.7 then
		speak(o, "Hurt", 0.9)
	end
end

-- Out of its tree, with nothing under it for some way. How long till it finds something
local function untree(o: One): number?
	local up = if o.climb and Climb.off(o.climb) then ground(o.pos + UP, 60) else nil
	if not up or o.pos.Y - up.Y < 1.5 then
		return nil
	end
	o.w.plunging = true
	return math.sqrt((o.pos.Y - up.Y) * 2 / 41)
end

-- Off its feet
local function fall(o: One, push: Vector3)
	local long = untree(o)
	if o.wood then
		if not o.down then
			o.down, o.hitAt = true, nil
			Copse.fell(o.wood, o, push, false)
		end
		return
	elseif o.hoof then
		o.down, o.hitAt = true, nil
		Hooves.fall(o.hoof, push)
		return
	elseif not o.down then
		o.thud = clock + max(0.42, long or 0)
	end
	o.down, o.hitAt = true, nil
	Walker.drop(o.w, push)
end
-- and back on them
local function up(o: One)
	o.down = false
	if o.lodge then
		Lodge.rise(o.lodge)
	elseif o.hoof then
		Hooves.up(o.hoof)
	else
		Walker.getUp(o.w, o.pos)
	end
end
local function jolted(o: One, where: string, push: Vector3, loosen: number)
	if o.lodge then
		Lodger.shove(o.lodge.body, push, if where == "armL" or where == "legL" then -1 else 1)
	elseif o.hoof then
		Hooves.hurt(o.hoof, where, push, loosen)
	elseif o.climb and Climb.aloft(o.climb) then
		Climber.shove(o.climb.body, push, if where == "armL" or where == "legL" then -1 else 1)
	else
		Walker.shove(o.w, where, push, loosen)
	end
end
-- Knocked out of whatever it was about to do to you
local function balk(o: One)
	o.hitAt = nil
	if o.mood == "attack" or o.mood == "bash" then
		o.mood, o.since = "hunt", 0
	end
end

-- Where one of them has hold of somebody
function Herd.hand(id: number): Vector3?
	local o = Herd.all[id]
	if not o or not o.hoof then
		return nil
	end
	local _, at = Hooves.grip(o.hoof)
	return at
end

local function tell(what: string, ...: any)
	if what == "spawn" then
		spawn(...)
		return
	elseif what == "gone" then
		gone((...))
		return
	elseif what == "fallen" then
		Toll.fallen(...)
		return
	end
	local id, a, b, c, d, e, f, g, h = ...
	local o = if type(id) == "number" then Herd.all[id] else nil
	if not o then
		return
	end
	if what == "repeat" then
		Repeat.start(id, o, nil, a, b)
		return
	elseif what == "toll" then
		if a == "lies" then
			-- (what it was wearing's on the ground now, and there it stays)
			strip(o)
			Toll.left = if o.dist < 60 then os.clock() else Toll.left
		else
			Toll.told(o, a, b)
		end
		return
	elseif what == "hushed" then
		Repeat.hush(id)
		return
	elseif what == "companion" then
		o.companion = true
	elseif o.wood and what == "loom" then
		Copse.loom(o.wood, o, a) -- a: who it's stood over
	elseif o.wood and what == "stir" then
		Copse.stir(o.wood, o, a)
	elseif what == "voice" then
		speak(o, a)
	elseif what == "dogGrip" then
		-- o, a dog; a: what it's gone for; b: "leap", and then "arm" or "drag", and then "off"; c: how long for; d: which side
		local foe = Herd.all[a]
		if o.hoof then
			Hooves.grab(o.hoof, b, c, d, foe)
		end
		if foe then
			foe.w.tow = nil
			foe.bit = if b == "arm" or b == "drag" then { dog = o, k = if d > 0 then 2 else 1, t = clock } else nil
			if b ~= "off" then
				balk(foe)
			end
			if b == "arm" then
				local at = partAt(foe, if d > 0 then "armR" else "armL")
				Ear.play("HitCloth", at, { vol = 0.9, pitch = 0.85 })
				Fx.blood(at, UP * 0.3 - foe.vel * 0.1, 0.5, "fresh")
				speak(foe, "Hurt", 0.7)
			end
		end
	elseif o.climb and what == "perch" then
		-- which sort of tree, the foot of it, how big, and what there is of it to go to and fro; and how far up it is
		if not o.dead and not o.down then
			if d then
				o.pos = e
				table.clear(o.snaps)
			end
			Climb.perch(o.climb, a, b, c, d, e)
			o.mood, o.since, o.hitAt = "root", 0, nil
			sortIn = 0
		end
	elseif o.climb and what == "coil" then
		Climb.coil(o.climb)
		sortIn = 0
	elseif o.climb and what == "spring" then
		if not o.dead and not o.down then
			Climb.spring(o.climb, a, b, c, d)
		end
	elseif what == "torch" then
		if o.torch then
			Search.smash(o.torch)
		end
	elseif what == "wind" then
		o.hitAt = clock + a
		o.mood, o.since = "attack", 0
		speak(o, "Attack")
	elseif what == "windbash" then
		o.hitAt = clock + a
		if o.mound then
			speak(o, "Chase", 0.8)
		end
	elseif what == "hatch" then
		-- a: which wall; b: what it's doing at it; c: how long that'll take
		if o.lodge then
			Lodge.hatch(o.lodge, a, b, c)
			sortIn = 0
		end
	elseif o.hoof and (what == "peer" or what == "wait" or what == "reach" or what == "snatch") then
		-- a: the bottom of what it's at; b: which way's out; c: how high it goes; d: how long, or who
		Hooves.wall(o.hoof, what, a, b, c, d)
		if what == "reach" then
			speak(o, "Attack")
		elseif what == "snatch" then
			-- the wall first, and all of it. There'll be time for its voice
			local at = a + UP * (0.5 * c)
			Ear.play(if c < 5.6 then "HitGlass" else "HitWood", at, { vol = 2.2, pitch = 0.8 })
			Ear.play("HitWood", at, { vol = 1.3, pitch = 0.7, delay = 0.05 })
			task.delay(0.55, function()
				if Herd.all[id] == o and not o.dead then
					speak(o, "Alert")
				end
			end)
			if d == Players.LocalPlayer then
				local h = o.hoof
				local function by(): (Vector3?, Vector3?)
					if Herd.all[id] ~= o then
						return nil, nil
					end
					return Hooves.grip(h)
				end
				ARM.wrist = function(): (Vector3, Vector3)
					return Hooves.arm(h)
				end
				Caught.seize(o.id, function(): Vector3?
					return (by())
				end, ARM)
				Body.drag(a, b, by)
			end
		end
	elseif what == "caught" and o.lodge then
		Lodge.seize(o.lodge, a)
	elseif what == "caught" then
		-- a: who it's got
		if o.mound then
			Weed.hold(o.mound, a)
		end
		Weed.seized(o.pos + UP)
		if a == Players.LocalPlayer then
			Caught.seize(o.id, function(): Vector3?
				return if Herd.all[id] == o and not o.dead then o.pos + Vector3.new(math.sin(o.yaw), 0, math.cos(o.yaw)) * Wrack.HOLD else nil
			end)
		end
	elseif what == "loose" then
		if o.mound then
			Weed.hold(o.mound, nil)
		elseif o.lodge then
			Lodge.loose(o.lodge)
		elseif o.hoof then
			o.hoof.holds = nil
		end
		o.hitAt = nil
		if Caught.by == o.id then
			if o.hoof then
				local away = (Body.feet - o.pos) * FLAT
				Body.cut(if a == "thrown" and away.Magnitude > 0.1 then away.Unit * 19 else nil)
			end
			Caught.loose(a)
		end
	elseif what == "knock" then
		-- a, the opening; b, which knock this is
		o.hitAt = clock + 0.24
		o.mood, o.since = "bash", 0
	elseif what == "rise" then
		up(o)
	elseif what == "struck" then
		local where: string, push: Vector3, power: number, fate: string, blade: boolean, by: Player?, plate: string?, broke: boolean? = a, b, c, d, e, f, g, h
		if by ~= Players.LocalPlayer or clock - o.mine > 0.6 then
			jolted(o, where, push, power * 0.8)
			wound(o, where, push, power, blade, partAt(o, where), plate)
		end
		if plate and broke then
			shed(o, plate, push)
		end
		if o.kind == "doorman" and by == Players.LocalPlayer and power < 0.95 then
			Herd.shrugged = clock
		end
		if o.kind == "dowser" and (where == "armL" or where == "armR") then
			o.numb = clock + 4
			balk(o)
		end
		if fate == "down" or fate == "dead" then
			fall(o, push * 1.1)
		elseif fate == "stagger" then
			balk(o)
		end
		if fate == "dead" and not o.dead then
			o.dead = true
			drop(o) -- the server lays the real one beside it
			speak(o, "Die")
		end
	elseif what == "taken" then
		-- a: whose arm that is round its neck; b: for how long; c: whether anybody's going to hear about it
		o.hitAt, o.hush = nil, clock + b + 0.3
		jolted(o, "head", Vector3.new(math.sin(o.yaw), 0, math.cos(o.yaw)) * -13, 0.7)
		Ear.play("HitCloth", partAt(o, "chest"), { vol = 0.45, pitch = 0.8 })
		if not c then
			speak(o, "Hurt", 0.3)
		end
	elseif what == "ended" then
		local where: string, push: Vector3, edge: boolean, by: Player? = a, b, c, d
		if by ~= Players.LocalPlayer or clock - o.mine > 0.8 then
			jolted(o, where, push, 0.8)
			wound(o, where, push, if edge then 0.6 else 0.8, edge, partAt(o, where))
		end
		fall(o, push * 0.7)
		if not o.dead then
			o.dead = true -- and never a word
			drop(o)
		end
	elseif what == "leg" then
		-- a: which of them; b: what's left of it, 0 for all of it to 1 for none; c: it's only just happened
		if o.hoof then
			Hooves.leg(o.hoof, a, b, c)
		end
	elseif what == "faint" then
		if o.hoof and not o.down then
			o.down = true
			Hooves.faint(o.hoof)
		end
	elseif what == "shoved" then
		local push: Vector3, fate: string, by: Player? = a, b, c
		if by ~= Players.LocalPlayer or clock - o.mine > 0.6 then
			jolted(o, "chest", push * 0.7, 0.25)
			Ear.play(if o.wood then "HitWood" else "HitCloth", partAt(o, "chest"), { vol = 0.8 })
		end
		if fate == "down" then
			fall(o, push)
			speak(o, "Hurt", 0.8)
		elseif fate == "stagger" then
			balk(o)
		end
	elseif what == "turned" then
		-- a: which way it was sent; b: how long it's wide open for; c: who did it
		Herd.turned(o.id, c == Players.LocalPlayer, b, a)
		if c ~= Players.LocalPlayer then
			Ear.play("HitWood", partAt(o, "chest"), { vol = 0.7, pitch = 1.15 })
		end
	elseif what == "over" then
		-- there was an edge behind it. a: how fast it was going
		o.hitAt, o.down, o.thud = nil, true, nil
		untree(o)
		if o.hoof then
			Hooves.tumble(o.hoof, a)
		elseif not o.w.pts then
			o.w.v = a
			Walker.drop(o.w)
		end
		o.w.plunging = true
		speak(o, "Hurt", 0.9)
	elseif what == "landed" then
		-- a: how hard; b: and that was the end of it
		local at = partAt(o, "chest")
		Ear.play("BodyFall", at, { vol = 0.7 + 0.6 * a, pitch = 1.05 - 0.2 * a })
		if Tide.over(o.pos) > 0.5 then
			Ear.play("Splash", at, { vol = 0.7 })
			Tide.splash(o.pos + UP * Tide.over(o.pos), 0.6 * a)
		else
			Fx.dust(at - UP * 0.5, UP, Color3.fromRGB(96, 88, 74), 0.9 * a, 0.7)
		end
		if o.kind ~= "fresh" and not tame(o) then
			Ear.play("SetCrack", at, { vol = 0.9 * a })
		end
		if b and not o.dead then
			o.dead = true
			drop(o)
			speak(o, "Die")
		end
	elseif what == "sunk" then
		if not o.down then
			fall(o, Vector3.zero) -- it was only standing there, and the tide wasn't
			o.thud = nil
		end
		o.dead = true
		drop(o)
	elseif what == "slammed" then
		-- a wall, a dresser, a tree: something behind it that didn't give
		local at = partAt(o, "chest")
		if o.kind == "crusted" then
			-- all of it, head first
			Ear.play("PlateHit", at, { vol = 1.1, pitch = 0.85 })
			if o.dist < 40 then
				local k = 1 - o.dist / 40
				Body.jolt((math.random() - 0.5) * 1.6 * k, 0, (math.random() - 0.5) * 1.2 * k)
				Haptics.play("stomp", 0.4 + 0.6 * k)
			end
			Fx.dust(at, UP, Fx.CHALK, 1.2, 0.6)
			if b then
				shed(o, b, -(c :: Vector3) * 10)
			end
		end
		Ear.play("HitWood", at, { vol = 0.8, pitch = 0.8 })
		Ear.play("BodyFall", at, { vol = 0.7, pitch = 1.1 })
		if o.kind ~= "fresh" and not tame(o) then
			Ear.play("SetCrack", at, { vol = 0.5 })
		end
		Fx.dust(at, UP, Color3.fromRGB(140, 132, 118), 0.6, 0.5)
		if a then
			-- the top half stops there, and comes back a little. It doesn't go on through
			fall(o, o.w.v * FLAT * -1.2 * o.w.t.mass)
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
			local ms, fine = buffer.readu8(b, p + 11), Net.fine(o.kind)
			local s: Snap = {
				t = t, pos = Vector3.new(buffer.readi16(b, p + 2) / 32, buffer.readi16(b, p + 4) / 32, buffer.readi16(b, p + 6) / 32),
				vel = Vector3.new(buffer.readi8(b, p + 8) / fine, 0, buffer.readi8(b, p + 9) / fine), face = buffer.readu8(b, p + 10) / 255 * 2 * pi, mood = ms // 16, state = ms % 16,
				look = if buffer.readu8(b, p + 13) % 2 == 1 then buffer.readu8(b, p + 12) / 255 * 2 * pi else nil, dark = buffer.readu8(b, p + 13) // 2 % 2 == 1, beat = min(buffer.readu8(b, p + 13) // 16 % 4, 2), arms = buffer.readu8(b, p + 13) // 4 % 4, hp = buffer.readu8(b, p + 14) / 255, limp = buffer.readu8(b, p + 15) / 255,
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
			o.mesh.CastShadow = Quality.level.shadows or o.wood ~= nil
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
	o.beat = s.beat
	if s.arms ~= o.arms then
		-- one of its arms has gone. (If it was like that when you first saw it, it went some time ago)
		if o.arms and s.arms > 0 and not o.dead and o.level < 4 then
			Ear.play("LegCrack", o.pos + UP * 4, { vol = 0.55, pitch = 1.35 })
		end
		o.arms = s.arms
		o.maim = if s.arms > 0 then { s.arms % 2 == 1, s.arms >= 2 } else nil
	end
	if o.torch then
		Search.lit(o.torch, o, not s.dark)
	end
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
	if o.mound then
		return -- it's never anything but down
	end
	-- standing here and lying down on the server, or the other way about: the server's right
	local down = s.state == 10 or s.state == 12
	if down == o.down or o.dead or (now - s.t + 2048) % 4096 - 2048 > 0.4 then
		o.odd = nil
	elseif not o.odd then
		o.odd = clock
	elseif clock - (o.odd :: number) > 0.5 then
		o.odd = nil
		if down then
			fall(o, Vector3.zero)
			o.dead = s.state == 12
		else
			up(o)
		end
	end
end

local WETTED: { [string]: boolean } = { dirt = true, mud = true, asphalt = true, gravel = true, stone = true, sand = true }
local function steps(o: One)
	for _, s in o.w.steps do
		if o.dist < 95 then
			local hit = workspace:Raycast(s.at + UP * 0.6, -UP * 1.6, Body.params)
			local surface = if hit then Surfaces.of(hit.Material, hit.Instance) else Surfaces.all.dirt
			local heavy = o.kind == "doorman"
			local wet = Tide.over(s.at)
			if wet > 0.12 then
				surface = Surfaces.all.water
				if o.dist < 60 then
					Tide.splash(s.at + UP * wet, if o.vel.Magnitude > 6 then 0.2 else 0.05)
				end
			end
			if wet <= 0.12 and Body.puddle > 0.3 and WETTED[surface.name] and not Acoustics.houseAt(s.at) then
				Ear.play("StepWater", s.at, { vol = 0.16 + 0.2 * Body.puddle * s.weight, pitch = 1.15 })
			end
			if Herd.footfall and not o.companion then
				Herd.footfall(o.id, s.at, s.weight, heavy or o.kind == "crusted", o.dist)
			end
			local running = o.mood == "charge"
			local cased = o.set ~= nil and (o.set.shinL or o.set.shinR) ~= nil
			if cased then
				Ear.play("PlateTink", s.at, { vol = 0.4 + 0.3 * s.weight, pitch = 0.6, prio = 2 })
			end
			local vol = (if heavy then 1.5 elseif running then 1.4 elseif cased then 1.5 elseif o.kind == "crusted" then 1 elseif o.kind == "resident" then 0.75 elseif o.kind == "dowser" then 0.4 else 0.62) * (0.45 + 0.6 * s.weight) * (if o.beat > 0 then 0.6 else 1)
			Ear.play(surface.step, s.at, { vol = vol, pitch = if heavy then 0.62 elseif o.kind == "crusted" or cased then 0.78 elseif s.drag then 0.86 else 0.97 })
			if running and o.dist < 50 then
				-- you'd know that was coming with your eyes shut
				local k = 1 - o.dist / 50
				Ear.play("Land", s.at, { vol = 0.7, pitch = 0.75 })
				Body.jolt((math.random() - 0.5) * 0.4 * k, 0, (math.random() - 0.5) * 0.3 * k)
				Haptics.play("stomp", 0.2 + 0.6 * k)
			end
			if s.drag then
				Ear.play("Cloth", s.at, { vol = 0.5, pitch = 0.7 })
			end
			if o.kind ~= "fresh" and o.kind ~= "dowser" and math.random() < (if o.kind == "crusted" then 0.75 else 0.4) then
				Ear.play("Tick", o.mesh, { vol = if o.kind == "crusted" then 0.6 else 0.35, pitch = if o.kind == "crusted" then 0.7 else nil, prio = 2 })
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

-- What its hands come down on. You hear it, and where the two of you are standing on the same thing, you feel it too
local ON: { [string]: string } = { wood = "TapWood", stone = "TapStone", tile = "TapStone", asphalt = "TapStone", gravel = "TapStone", metal = "TapMetal", glass = "TapGlass", set = "TapStone" }
local function taps(o: One)
	for _, t in o.w.taps do
		if o.dist < 120 then
			local hit = workspace:Raycast(t.at + t.normal * 0.4, -t.normal, Body.params)
			local surface = if hit then Surfaces.of(hit.Material, hit.Instance) else Surfaces.all.dirt
			Ear.play(ON[surface.name] or "TapSoft", t.at, { vol = 0.45 + 0.55 * t.hard, pitch = 0.95 + 0.1 * (o.seed % 11) / 11 })
			if o.dist < 46 then
				local a, b = Acoustics.houseAt(o.pos + UP * 2), Acoustics.houseAt(Body.feet + UP * 2)
				local same = (a and b and a == b) or (a and not b and Body.leaning > 0.5)
				local far = if Body.leaning > 0.5 then 46 elseif a or b then 26 else 16
				if (same or (not a and not b and surface.carry > 0.2)) and o.dist < far then
					Haptics.play("tap", clamp((1 - o.dist / far) * t.hard * (if Body.leaning > 0.5 then 1.2 else 0.8), 0.15, 1), 0.05)
				end
			end
		end
	end
end

-- It's gone in over the side of the boat, and sits where it's been put: in her, and not where she was a moment ago. Or it's
-- on its way out again
local HOP = 0.5
local function aboard(o: One, was: Vector3, dt: number)
	local on = Herd.riding[o.id]
	local at = if on and not o.dead then on() else nil
	local r = o.ride
	if not at and not r then
		return
	elseif at and (not r or r.off) then
		r = { t = if (at.Position - was).Magnitude > 32 then HOP else 0, from = was, off = false }
	elseif not at and r and not r.off then
		r = { t = if (o.pos - was).Magnitude > 32 then HOP else 0, from = was, off = true }
	end
	local hop = r :: { t: number, from: Vector3, off: boolean }
	o.ride, o.deck = hop, nil
	hop.t += dt
	local to = if at then at.Position else o.pos
	if hop.t < HOP then
		local k = hop.t / HOP
		o.pos = hop.from:Lerp(to, k) + UP * (2.6 * math.sin(pi * k))
		o.vel = (to - hop.from) * FLAT / HOP
		o.mood = "stalk"
		if o.vel.Magnitude > 1 then
			o.yaw = math.atan2(o.vel.X, o.vel.Z)
		end
	elseif at then
		o.pos, o.vel, o.deck = to, Vector3.zero, at
		o.yaw = math.atan2(-at.ZVector.X, -at.ZVector.Z)
	else
		o.ride = nil
	end
end

local function one(o: One, dt: number, near: boolean, now: number, eye: Vector3)
	o.since += dt
	local was = o.mood
	local from = o.pos
	place(o, now)
	if o.companion then
		aboard(o, from, dt)
	end
	local wood = o.wood
	if wood then
		if wood.fell then
			Copse.falling(wood, o, dt)
			return
		end
		Copse.place(wood, o, dt)
	end
	local blind = o.kind == "dowser"
	if blind and o.mood == "curious" and was ~= "curious" and not o.down and clock > o.numb then
		Ear.play("Plant", o.pos + UP * 0.5, { vol = 0.9 }) -- and there's no more tapping till it's made up its mind
	end
	local face = Vector3.new(math.sin(o.yaw), 0, math.cos(o.yaw))
	local head = headOf(o)
	local look: Vector3?, gaze: number? = nil, nil
	if o.stare then
		look = head + Vector3.new(math.sin(o.stare), -0.12, math.cos(o.stare)) * 12
	end
	if not blind and (o.mood == "idle" or o.mood == "curious") and Storm.heard > 0.12 + (o.seed % 5) * 0.06 and Storm.heard < 1.9 + (o.seed % 3) * 0.3 then
		-- it's thundering, and they've all stopped, and they're all looking up
		look, gaze = head + (face * 0.8 + UP) * 12, 1
	elseif o.beat > 0 and o.mood == "idle" and o.kind ~= "bellwether" then
		look, gaze = head + (face * 0.55 - UP) * 8, 0.8 -- it's not looking at anything. It's listening
	elseif o.kind == "repeater" and Repeat.on(o.id) > 0.25 then
		look, gaze = head + (face * 0.9 + UP * 0.62) * 12, 1 -- head back, to let it all out
	elseif not blind and o.mood == "loom" then
		look, gaze = eye, 1 -- it's been watching you for a while
	elseif not blind and (o.mood == "hunt" or o.mood == "attack" or o.mood == "curious") then
		-- if it's looking your way at all, it's looking at you
		local d = (eye - head) * FLAT
		local aim = o.stare or o.yaw
		if d.Magnitude < (if o.torch then 150 else 70) and abs((math.atan2(d.X, d.Z) - aim + pi) % (2 * pi) - pi) < (if o.torch then 0.12 else 0.35) then
			look = eye
		end
	end
	o.jawFor -= dt
	local jaw = if o.kind == "repeater" and Repeat.on(o.id) > 0 then 1.15 * Repeat.on(o.id) elseif o.jawFor > 0 then 0.55 + 0.45 * math.noise(clock * 7, o.seed) else (if o.mood == "hunt" then 0.25 else 0.06)
	o.jaw += (jaw - o.jaw) * min(1, dt * 14)
	if o.hoof then
		Hooves.pose(o.hoof, dt, look, if o.hitAt and (o.mood == "attack" or o.mood == "bash") then max((o.hitAt :: number) - clock, -1.5) else nil)
		carry(o)
		return
	end
	local w = o.w
	local grip: { CFrame }?, much: { number }?, curl: { number }? = nil, nil, nil
	if o.torch then
		if o.stare and not look and o.mood == "idle" then
			local d = (eye - head) * FLAT
			if d.Magnitude < 150 and abs((math.atan2(d.X, d.Z) - (o.stare :: number) + pi) % (2 * pi) - pi) < 0.12 then
				look, gaze = eye, 1
			end
		end
		grip, much, curl = Search.grip(o.torch, o, dt, if look ~= nil and (look - eye).Magnitude < 0.01 then look else nil)
	end
	local rope = o.rope
	if rope and rope.much > 0.01 and not grip then
		grip, much, curl = Tether.grip(rope)
	end
	local open = o.open
	if open then
		local t = clock - open.t
		if t > open.secs or o.down or o.dead then
			o.open = nil
		elseif not o.torch then
			-- both arms out wide and behind it, and it takes it that long to get them back
			local k = min(1, t / 0.09) * min(1, (open.secs - t) / 0.4)
			local chest = w.pose.Chest or w.rig.world[w.rig.index.Chest]
			local lag = 0.12 * math.sin(t * 7) * (1 - t / open.secs)
			local function out(side: number): CFrame
				local at = chest * Vector3.new(side * 1.62, 0.42 + lag * side, 0.72)
				local y = (chest.Position + chest:VectorToWorldSpace(Vector3.new(side * 0.5, 0.4, 0)) - at).Unit
				local x = y:Cross(UP)
				x = if x.Magnitude > 0.05 then x.Unit else Vector3.xAxis
				return CFrame.fromMatrix(at, x, y, x:Cross(y))
			end
			grip, much, curl = { out(-1), out(1) }, { k, k }, { 0.15, 0.15 }
		end
	end
	local bit = o.bit
	if bit then
		local dog = bit.dog
		if Herd.all[dog.id] ~= dog or dog.dead or not dog.hoof or not dog.hoof.grab or o.dead then
			o.bit, w.tow = nil, nil
		else
			local jaw = Hooves.jaw(dog.hoof)
			if o.down then
				w.tow = { i = 9 + bit.k, at = jaw.Position }
			else
				-- its arm goes where the dog does, straight out from the shoulder, and its hand's no use to it
				w.tow = nil
				local d = jaw.Position - (w.pose.Chest or jaw).Position
				local y = if d.Magnitude > 0.1 then -d.Unit else UP
				local x = y:Cross(UP)
				x = if x.Magnitude > 0.05 then x.Unit else Vector3.xAxis
				local cf = CFrame.fromMatrix(jaw.Position, x, y, x:Cross(y))
				local m = min(1, (clock - bit.t) / 0.16)
				grip, much, curl = { cf, cf }, if bit.k == 1 then { m, 0 } else { 0, m }, { 0.7, 0.7 }
				look, gaze = dog.pos + UP * 2, 1
			end
		end
	end
	if o.limp > 0.05 then
		w.weak[3 - o.t.bad] = max(w.weak[3 - o.t.bad], o.limp * 0.45)
	end
	if w.pts then
		w.sea = Land.water(o.pos.X, o.pos.Z, Tide.level)
		if w.plunging and (w.rise > 0 or w.asleep) then
			w.plunging = false
		end
	end
	if o.lodge and Lodge.pose(o.lodge, dt) then
		return
	elseif o.climb and Climb.pose(o.climb, dt) then
		return
	end
	local mound = o.mound
	local hit = if o.hitAt and (o.mood == "attack" or o.mood == "bash") then max((o.hitAt :: number) - clock, -1.5) else nil
	Walker.step(w, dt, {
		pos = o.pos, vel = if o.down then Vector3.zero else o.vel, face = face, look = look, gaze = gaze, mood = o.mood, since = o.since,
		hit = hit, jaw = o.jaw, sway = if wood then Copse.sway(wood, o) else nil,
		grip = grip, much = much, curl = if mound then mound.curl elseif curl then curl elseif o.tool then CLOSED else nil, numb = clock < o.numb or nil, maim = o.maim,
		crawl = if mound and not o.dead then Weed.crawl(mound, w, o.state, dt, hit, o.pos, o.vel, face) else nil,
		beat = if o.beat > 0 and not o.down and not o.dead then Toll.beats[o.beat] else nil,
	}, near)
	if o.climb then
		Climb.ease(o.climb, dt)
	end
	if mound then
		Weed.carry(mound, w, dt, if o.dead then 0 else o.state, o.pos, face)
	end
	carry(o)
	if o.tool then
		o.flat = clamp(o.flat + dt * (if o.down then 2 else -1.2), 0, 1)
		o.tool.CFrame = Walker.lay(w.rig.world[w.rig.index.HandR] * Items.INHAND, o.flat) * o.toolAt
	end
	local splash = w.splash
	if splash then
		w.splash = nil
		Ear.play("Splash", splash.at, { vol = 0.5 + 0.8 * splash.power, near = 10, far = 170 })
		Tide.splash(splash.at, 0.4 + splash.power)
	end
	shine(o, dt)
	if o.torch then
		Search.hold(o.torch, o, dt)
	end
	if wood then
		Copse.steps(wood, o, dt)
		return
	end
	steps(o)
	if blind then
		taps(o)
	elseif o.mood == "work" then
		-- each time a hand comes back it sets down whatever it thinks it's holding, and there are still a few tins about
		for k = 1, 2 do
			local beat = (Walker.beat(w, k) + 0.1) % 1
			if beat < o.beats[k] and o.dist < 90 and math.random() < 0.7 then
				Ear.play("TinSet", (w.rig.world[w.rig.index[if k == 1 then "HandL" else "HandR"]] :: CFrame).Position, { vol = 0.5 + 0.5 * math.random() })
			end
			o.beats[k] = beat
		end
	end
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

-- The cosine of how far round something has to be before there's no seeing any of it: well past the edge of a wide screen,
-- and it can turn a good way in the frame or two before it's next gone over
local BEHIND = 0.05
-- Every how many frames this one's gone over. All of them, within reach of you; and all of them within eighty studs, if
-- you're looking at it. Anything behind you is only its feet coming down. And something with four legs costs as much as two
-- that have two: a goat lying down over the road was going through the lot, sixty times a second, to stay where it was
local function turns(o: One, off: Vector3, ahead: Vector3): number
	local d = o.dist
	local far = if o.level == 3 then Quality.level.rate else 1
	if d < 14 then
		return far
	elseif o.wood or o.climb or o.mound then
		return far -- (they've their own ideas about who's looking)
	elseif off:Dot(ahead) < BEHIND * d then
		return max(far, 3)
	elseif Body.narrow > 0.2 then
		return far -- down a sight it's as good as next to you
	elseif d > 150 or (d > 40 and o.hoof and o.vel.Magnitude < 0.5 and o.mood ~= "attack") then
		return max(far, 3)
	end
	return if d > 80 then max(far, 2) else far
end

function Herd.step(dt: number)
	clock += dt
	frame += 1
	Search.step(dt)
	Repeat.step(dt)
	Toll.step(dt, order)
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
			if hid(o) then
				-- as far off as the trees are, or it'd be the only one that came and went
				level = if o.lodge then 4 elseif o.dist < 70 then 2 elseif o.dist < max(q.reach, 340) then 3 else 4
			elseif o.dist > (if o.kind == "wendigo" then max(q.reach, 340) else q.reach) then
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
				if o.torch then
					Search.show(o.torch, level ~= 4)
				end
				for name, p in o.plates do
					p.Transparency = if level == 4 or (level == 3 and Plates.scab(name)) then 1 else 0
				end
				if o.mound then
					o.mound.part.Transparency = if level == 4 then 1 else 0
				end
				o.level = level
			end
			if level < 4 then
				Herd.shown += 1
			end
		end
	end
	local now = workspace:GetServerTimeNow() % 4096 - 0.13
	local fear, closest, tapping, hidden = 0, 1e9, 1e9, 1e9
	local crowd = Vector3.zero
	for i, o in order do
		if Herd.all[o.id] == o then
			local off = o.pos - eye
			o.dist = off.Magnitude
			if o.level < 4 then
				o.owed += dt
				local every = turns(o, off, ahead)
				if every == 1 or (frame + i) % every == 0 then
					one(o, min(o.owed, 0.1), o.level == 1 and every < 3, now, eye)
					o.owed = 0
				end
			else
				place(o, now)
				shine(o, dt)
				if o.torch then
					Search.far(o.torch, o, dt)
				end
				if o.hoof then
					Hooves.far(o.hoof, dt)
				end
			end
			if o.lodge and (hid(o) or Lodge.shy(o.lodge)) then
				continue
			elseif hid(o) then
				hidden = min(hidden, o.dist)
				local d = (Body.feet - o.pos) * FLAT
				if not o.climb and d.Magnitude < 2.1 and d.Magnitude > 0.01 then
					crowd += d.Unit * ((2.1 - d.Magnitude) * 30)
				end
				continue
			elseif not o.dead then
				local tamed = tame(o)
				closest = if tamed then closest else min(closest, o.dist)
				if o.kind == "dowser" and not o.down then
					tapping = min(tapping, o.dist)
				end
				if o.hoof and o.dist < 16 and abs(o.pos.Y - Body.feet.Y) < 5 then
					crowd += Hooves.crowd(o.hoof, Body.feet) * 8
				elseif o.dist < 11 and not o.down and not o.mound and abs(o.pos.Y - Body.feet.Y) < 5 then
					local d = (Body.feet - o.pos) * FLAT
					local need = if o.kind == "doorman" then 3 elseif o.kind == "crusted" then 2.4 else 2.15
					local m = d.Magnitude
					if m < need and m > 0.01 then
						crowd += d / m * (need - m) * 8
					end
				end
				if tamed then
					-- (it's more frightened than you are)
				elseif o.kind == "wendigo" and (o.mood == "hunt" or o.mood == "attack" or o.mood == "rear") then
					fear = max(fear, clamp(1.3 - o.dist / 130, 0, 1)) -- there's a good deal more of it, and it covers the ground
				elseif o.mood == "hunt" or o.mood == "attack" or o.mood == "charge" then
					fear = max(fear, clamp(1.15 - o.dist / 60, 0, 1))
				elseif o.mood == "bash" or (o.dist < 26 and o.mood == "curious") then
					fear = max(fear, 0.45 * clamp(1.3 - o.dist / 40, 0, 1))
				end
				-- it isn't always quiet
				if o.hoof and o.mood == "creep" then
					-- it's holding its breath. It's only got so much of it; and you'd have to be stood there with your ear to the wall
					if clock > o.voice then
						o.voice = clock + 4 + math.random() * 4
						Ear.play("WendigoIdle", o.mesh, { vol = 0.1 + 0.6 * Ear.listening, hush = Ear.listening < 0.4 })
					end
				elseif o.torch and (o.torch.on == false or not (o.mood == "hunt" or o.mood == "attack")) then
					-- in the dark there's only its feet. And with the light on, you're to think it's somebody
					Search.call(o.torch, o, dt)
				elseif o.kind == "repeater" and o.mood ~= "attack" then
					-- (it's never got anything to say for itself)
					if clock > o.voice then
						o.voice = clock + 9 + math.random() * 13
						if o.dist < 60 and Repeat.on(o.id) == 0 and o.mood ~= "hunt" then
							Repeat.idle(o)
						end
					end
				elseif clock > o.voice and o.beat == 0 and not o.down and not tamed and o.mood ~= "charge" and not (o.kind == "dowser" and o.mood == "curious") then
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
	Tether.step(dt, order)
	lowIn -= dt
	if lowIn <= 0 then
		lowIn = 0.1
		Herd.prone = if Body.alive then (Herd.floored(ahead, 4.6)) else nil
		Herd.facing = #Herd.front(eye, ahead, 5.8) > 0
		Herd.open = 1e9
		for _, o in order do
			if o.dist > 11 then
				break
			end
			if not o.dead and not hid(o) and not tame(o) and not (o.lodge and Lodge.shy(o.lodge)) and Herd.all[o.id] == o and o.dist < Herd.open and Body.cast(eye, (partAt(o, "chest") - eye) * 0.92) == nil then
				Herd.open = o.dist
			end
		end
	end
	fear = if Body.tow then 1 else fear
	Herd.fear += (fear - Herd.fear) * min(1, dt * (if fear > Herd.fear then 2.5 else 0.35))
	Herd.near = closest
	Herd.tapping, Herd.hidden = tapping, hidden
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
	{ "armL", "HandL", 2.8, 0.13, -0.3 }, { "armR", "HandR", 2.8, 0.13, -0.3 }, -- as far as a Dowser's fingers go
	{ "legL", "ThighL", "CalfL", 0.36, 0 }, { "legL", "CalfL", "FootL", 0.28, 0 }, { "legR", "ThighR", "CalfR", 0.36, 0 }, { "legR", "CalfR", "FootR", 0.28, 0 },
}

-- the bone it's hung on, and how far along that it goes; nothing if it's not a thing this one has
local function limb(o: One, s: { any }): (Vector3?, Vector3)
	local world, ix = o.w.rig.world, o.w.rig.index
	local from = world[ix[s[2]]]
	if type(s[3]) == "number" then
		if o.kind ~= "dowser" then
			return nil, UP
		end
		return from.Position, from.YVector * s[3]
	elseif typeof(s[3]) == "Vector3" then
		return from.Position, (from:VectorToWorldSpace(s[3]))
	elseif s[3] then
		return from.Position, world[ix[s[3]]].Position - from.Position
	end
	return from.Position + from.YVector * 0.12, from.YVector * 0.42
end

export type Hit = { id: number, where: string, at: Vector3, hard: boolean }

-- Does something moving from a to b (with the middle of the shaft going from ma to mb) meet anyone?
-- meant: where a point was being put. It goes in there, and not into whatever was a hair nearer on the way
-- only: whether it meets that one, whoever else it does
function Herd.sweep(a: Vector3, b: Vector3, ma: Vector3?, mb: Vector3, r: number, skip: { [any]: boolean }, meant: Vector3?, only: number?): Hit?
	local best: Hit?, score = nil, 0
	for _, o in order do
		if o.dist > 15 then
			break
		end
		if not o.dead and not o.companion and not skip[o.id] and (not only or o.id == only) and Herd.all[o.id] == o and not (o.lodge and hid(o)) then
			local wide = if o.kind == "doorman" then 1.7 else 1
			local plated = o.set and next(o.set) ~= nil
			for _, s in if o.hoof then Hooves.shapes(o.hoof) else SHAPES do
				local p, d = limb(o, s)
				if not p then
					continue
				end
				local thick = s[4] * (if plated and Plates.thick(o.set, s[1]) then 1.3 else wide)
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
					best = { id = o.id, where = s[1], at = q + (if out.Magnitude > 0.01 then out.Unit else UP) * min(thick, out.Magnitude), hard = setThere(o, s[1]) or plateAt(o, s[1], b - a) ~= nil }
				end
			end
		end
	end
	local o = if best then Herd.all[best.id] else nil
	if best and o and meant and (meant - b).Magnitude < 1.7 then
		local near = 0.3
		for _, s in if o.hoof then Hooves.shapes(o.hoof) else SHAPES do
			local p, d = limb(o, s)
			if p then
				local m, _, q = between(meant, Vector3.zero, p, d)
				if m - s[4] < near then
					near = m - s[4]
					best = { id = o.id, where = s[1], at = q + (if (b - q).Magnitude > 0.01 then (b - q).Unit else UP) * s[4], hard = setThere(o, s[1]) or plateAt(o, s[1], b - a) ~= nil }
				end
			end
		end
	end
	return best
end

-- Who's in the way of a bullet, nearest first, and which bit of each. It doesn't care how far off they are, and what's a
-- near miss is a miss
function Herd.shot(from: Vector3, way: Vector3, far: number): { { id: number, where: string, at: Vector3, d: number } }
	local out: { { id: number, where: string, at: Vector3, d: number } } = {}
	for _, o in order do
		if o.dead or o.companion or o.level == 4 or Herd.all[o.id] ~= o or (o.lodge and hid(o)) then
			continue
		end
		local mid = o.pos + UP * 3 - from
		local along = mid:Dot(way)
		local size = if o.kind == "wendigo" then 17 else 7
		if along < -size or along > far + size or (mid - way * along).Magnitude > size then
			continue
		end
		local wide = if o.kind == "doorman" then 1.7 else 1
		local where: string?, score, at, deep = nil, 0, from, 0
		for _, s in if o.hoof then Hooves.shapes(o.hoof) else SHAPES do
			local p, d = limb(o, s)
			if p then
				local thick = s[4] * wide * 0.94
				local m, a = between(from, way * far, p, d)
				local over = thick - m
				if over > 0 and over + s[5] > score then
					score, where = over + s[5], s[1]
					deep = max(0, (a - from):Dot(way) - math.sqrt(thick * thick - m * m))
					at = from + way * deep
				end
			end
		end
		if where then
			table.insert(out, { id = o.id, where = where, at = at, d = deep })
		end
	end
	table.sort(out, function(p: { d: number }, q: { d: number }): boolean
		return p.d < q.d
	end)
	return out
end

-- Whoever's nearest to where you're pointing, and how far off them that is (radians, up to cone): how much of it a thumb
-- can be forgiven is for whoever's asking to say. One that's only pretending to be a tree isn't given away, and nothing's
-- going to help you shoot a goat
-- whole: from its head to its feet, for somebody looking down a barrel, who may very well mean its legs
function Herd.lead(from: Vector3, way: Vector3, cone: number, whole: boolean?): (Vector3?, number, One?)
	local best: Vector3?, off, whose: One? = nil, cone, nil
	for _, o in order do
		if o.dead or o.level == 4 or o.dist > 260 or Herd.all[o.id] ~= o or hid(o) or tame(o) or (o.lodge and Lodge.shy(o.lodge)) then
			continue
		end
		local a = partAt(o, "belly")
		local b = headOf(o)
		local d = (a + b) / 2 - from
		local dist = d.Magnitude
		if dist < 0.5 or d.Unit:Dot(way) < math.cos(min(1.5, cone + (if o.hoof then 10 else 4) / dist)) then
			continue
		end
		-- (it's the legs of that one you want, so it's not to pull you up off them)
		local world, ix = o.w.rig.world, o.w.rig.index
		for i = 1, if o.hoof or whole then 3 else 1 do
			if i > 1 then
				a, b = world[ix[if i == 2 then "ThighL" else "ThighR"]].Position, world[ix[if i == 2 then "FootL" else "FootR"]].Position
			end
			local m, _, q = between(from, way * (dist + 12), a, b - a)
			local angle = math.asin(min(1, m / max(0.1, (q - from).Magnitude)))
			if angle < off and Body.cast(from, (q - from) * 0.97) == nil then
				best, off, whose = q, angle, o
			end
		end
	end
	return best, off, whose
end

-- One of yours, gone in. What it's done to them is for the server to say; this is what it looks like
function Herd.bullet(id: number, where: string, push: Vector3, power: number, at: Vector3)
	local o = Herd.all[id]
	if o and not o.companion then
		o.mine = clock
		jolted(o, where, push, power * 0.8)
		wound(o, where, push, power, false, at, plateAt(o, where, push))
	end
end

-- And one of these that's nothing in your hand at all, only an edge (Sawyer)
function Herd.sawn(id: number, where: string, push: Vector3, power: number, at: Vector3)
	local o = Herd.all[id]
	if o and not o.companion then
		o.mine = clock
		jolted(o, where, push, power * 0.7)
		wound(o, where, push, power, true, at, plateAt(o, where, push))
	end
end

-- Is it on the floor, or not far enough off it to matter?
local function prone(o: One): boolean
	if o.hoof then
		return Hooves.flat(o.hoof) -- (off its legs isn't the same as on its back)
	end
	return o.down or (o.w.pts ~= nil and o.w.rise < 0.9)
end

-- The one you're squaring up to, and the part of it you're looking at
-- near: how much sooner it'd be the closest of them than the one you're looking straight at
function Herd.target(eye: Vector3, look: Vector3, range: number, cone: number, near: number?): (Vector3?, One?)
	local by = near or 0
	local best: One?, point: Vector3?, score = nil, nil, cone + by * 3
	for _, o in order do
		if o.dist > range + 6 then
			break
		end
		if not o.dead and Herd.all[o.id] == o and not prone(o) and not spared(o) and not (o.lodge and hid(o)) then
			local world, ix = o.w.rig.world, o.w.rig.index
			for _, n in if o.hoof then o.hoof.kind.marks else { "Chest", "Head", "CalfL", "CalfR", "Pelvis" } do
				local p = world[ix[n]].Position
				if n == "Head" then
					p += world[ix[n]].YVector * 0.35
				end
				local d = p - eye
				local flat = (d * FLAT).Magnitude
				if flat < range and not ((o.hoof or o.climb) and d.Y > 3) then -- (there's no reaching that)
					local a = math.acos(clamp(d.Unit:Dot(look), -1, 1)) + (if n == "Chest" then -0.06 elseif n == "Head" then -0.09 else 0.02) + flat * (0.02 + by)
					if a < score then
						best, point, score = o, p, a
					end
				end
			end
		end
	end
	return point, best
end

-- Everyone on their feet within arm's length in front of you, nearest first
function Herd.front(eye: Vector3, look: Vector3, range: number): { One }
	local out: { One }, far: { [One]: number } = {}, {}
	local f = look * FLAT
	f = if f.Magnitude > 0.05 then f.Unit else Body.heading(Body.yaw)
	for _, o in order do
		if o.dist > range + 6 then
			break
		end
		if not o.dead and not hid(o) and not tame(o) and Herd.all[o.id] == o and not prone(o) then
			local p = partAt(o, "chest")
			local d = p - eye
			local flat = d * FLAT
			local m = flat.Magnitude - (if o.kind == "doorman" then 1 else 0)
			if m < range and abs(d.Y) < 4 and (m < 0.6 or flat.Unit:Dot(f) > (if m < 2.4 then 0.35 else 0.62)) and Body.cast(eye, d * 0.94) == nil then
				table.insert(out, o)
				far[o] = m
			end
		end
	end
	table.sort(out, function(p: One, q: One): boolean
		return far[p] < far[q]
	end)
	return out
end

-- where, bone, and how much you'd sooner hit it there
local LYING: { { any } } = { { "head", "Head", 1.3 }, { "chest", "Chest", 0.55 }, { "belly", "Pelvis", 0.3 }, { "legL", "CalfL", 0 }, { "legR", "CalfR", 0 } }

local function lyingAt(o: One, bone: string): Vector3
	local i = o.w.rig.index[bone]
	if not i then
		return o.pos
	end
	local cf = o.w.rig.world[i]
	return if bone == "Head" then cf.Position + cf.YVector * 0.3 else cf.Position
end

-- Something on the floor within reach of a boot, and which bit of it. You needn't be staring at it: near your feet and
-- more or less ahead will do, and if you are looking at some part of it, that's the part you meant
function Herd.floored(look: Vector3, range: number): (One?, string?, Vector3?)
	local eye = Body.cf.Position
	local f = look * FLAT
	f = if f.Magnitude > 0.05 then f.Unit else Body.heading(Body.yaw)
	local best: One?, part: string?, point: Vector3?, score = nil, nil, nil, 1e9
	for _, o in order do
		if o.dist > range + 9 then
			break
		end
		if not o.dead and Herd.all[o.id] == o and prone(o) and not spared(o) then
			for _, l in LYING do
				local p = lyingAt(o, l[2])
				local d = p - Body.feet
				local flat = d * FLAT
				local m = flat.Magnitude
				local toward = if m > 0.9 then flat.Unit:Dot(f) else 1
				if m < range and d.Y > -1.6 and d.Y < 2.8 and toward > 0.3 then
					local s = m * 0.55 - toward * 0.8 - l[3] - 1.4 * max(0, (p - eye).Unit:Dot(look))
					if s < score then
						best, part, point, score = o, l[1], p, s
					end
				end
			end
		end
	end
	-- not through a wall
	if best and point and Body.cast(eye, (point - eye) * 0.9) then
		return nil, nil, nil
	end
	return best, part, point
end

-- A flat ring that goes round that part of it: where, with Y along the limb, and how big it'd have to be to show
local ROUND: { [string]: { any } } = {
	head = { "Head", nil, 0.3, 0.84, 0.9 }, chest = { "Spine", "Neck", 0.5, 1.4, 0.88 }, belly = { "Pelvis", "Spine", 0.5, 1.22, 0.84 },
	armL = { "UpArmL", "LoArmL", 0.6, 0.56, 0.56 }, armR = { "UpArmR", "LoArmR", 0.6, 0.56, 0.56 }, legL = { "ThighL", "CalfL", 0.55, 0.78, 0.78 }, legR = { "ThighR", "CalfR", 0.55, 0.78, 0.78 },
}
function Herd.ring(id: number, where: string): (CFrame?, Vector3?)
	local o, r = Herd.all[id], ROUND[where]
	if not o or not r or o.hoof then
		return nil, nil
	end
	local world, ix = o.w.rig.world, o.w.rig.index
	local a = world[ix[r[1]]]
	if not a then
		return nil, nil
	end
	local b = if r[2] then world[ix[r[2]]] else nil
	local wide = if o.kind == "doorman" then 1.7 elseif o.kind == "crusted" then 1.18 else 1
	local along = if b then b.Position - a.Position else a.YVector * 0.8
	if along.Magnitude < 0.01 then
		return nil, nil
	end
	local y = along.Unit
	local x = a.XVector - y * a.XVector:Dot(y)
	x = if x.Magnitude > 0.05 then x.Unit else y:Cross(a.ZVector).Unit
	return CFrame.fromMatrix(a.Position + along * r[3], x, y), Vector3.new(r[4] * wide, 0.035, r[5] * wide)
end

-- Where that bit of it has got to
function Herd.part(id: number, where: string): Vector3?
	local o = Herd.all[id]
	if o then
		for _, l in LYING do
			if l[1] == where then
				return lyingAt(o, l[2])
			end
		end
	end
	return nil
end

-- What a swing is for: whoever's in front of you, or failing that whatever's at your feet. True if it's the second
function Herd.aim(eye: Vector3, look: Vector3, range: number, cone: number, near: number?): (Vector3?, boolean)
	local up = Herd.target(eye, look, range, cone, near)
	if not up or look.Y < -0.62 then
		local o, _, at = Herd.floored(look, 4.4)
		if o and at then
			return at, true
		end
	end
	return up, false
end

-- Whose that is, that a swing's for: which of them, and which bit of them. They don't stand still for it
export type Mark = { id: number, bone: number, up: number }
function Herd.mark(at: Vector3): Mark?
	local best: Mark?, near = nil, 0.75
	for _, o in order do
		if o.dist > 16 then
			break
		end
		if not o.dead and Herd.all[o.id] == o then
			for i, cf in o.w.rig.world do
				local up = clamp((at - cf.Position):Dot(cf.YVector), 0, 0.35)
				local d = (cf.Position + cf.YVector * up - at).Magnitude
				if d < near then
					best, near = { id = o.id, bone = i, up = up }, d
				end
			end
		end
	end
	return best
end

-- And where that's got to. Nothing, if they're dead, or they've got round behind you
function Herd.follow(mark: Mark): Vector3?
	local o = Herd.all[mark.id]
	local cf = if o and not o.dead then o.w.rig.world[mark.bone] else nil
	if not cf then
		return nil
	end
	local at = cf.Position + cf.YVector * mark.up
	local l = Body.cf:PointToObjectSpace(at)
	return if l.Z < -0.2 and abs(l.X) < -2 * l.Z then at else nil
end

-- Is that one only beside who it's for, and not in between? far: as long as they're near enough to be got to at all
function Herd.beside(id: number, mark: Mark, far: number): boolean
	local o, at = Herd.all[id], Herd.follow(mark)
	if not o or not at then
		return false
	end
	local eye = Body.cf.Position
	local a, b = (o.pos - eye) * FLAT, (at - eye) * FLAT
	if b.Magnitude > far then
		return false
	end
	return a.Magnitude > b.Magnitude - 0.5 or a.Unit:Dot(b.Unit) < 0.96
end

-- Where one of them is
function Herd.where(id: number): Vector3?
	local o = Herd.all[id]
	return if o then o.pos else nil
end

-- Is one of them stood on the other side of this, wanting in? at: the middle of the gap, at the floor, Z through it
function Herd.outside(at: CFrame, width: number, mine: number): boolean
	for _, o in order do
		if o.dist > 24 then
			break
		end
		if not o.dead and Herd.all[o.id] == o and not prone(o) and (o.mood == "hunt" or o.mood == "attack" or o.mood == "bash" or o.state == 8) then
			local p = at:PointToObjectSpace(o.pos)
			if p.Z * mine < 0 and abs(p.Z) < 8 and abs(p.X) < width / 2 + 2.5 and abs(p.Y) < 5 then
				return true
			end
		end
	end
	return false
end

-- Is there one in here with you, that you'd want to be hitting? On your side of that, near enough, and nothing between you.
-- One that's half through a window counts as in
function Herd.inside(at: CFrame, mine: number, far: number): boolean
	local eye = Body.cf.Position
	for _, o in order do
		if o.dist > far then
			break
		end
		if not o.dead and Herd.all[o.id] == o and not hid(o) and not tame(o) and not (o.lodge and Lodge.shy(o.lodge)) then
			local p = at:PointToObjectSpace(o.pos)
			if (p.Z * mine > -0.7 or o.state == 8) and abs(p.Y) < 9 and (Body.cast(eye, (partAt(o, "chest") - eye) * 0.92) == nil or Body.cast(eye, (headOf(o) - eye) * 0.92) == nil) then
				return true
			end
		end
	end
	return false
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

-- big: with everything you've got, and which of them this is that it's gone through
function Herd.hit(id: number, where: string, dir: Vector3, power: number, item: Items.Item, at: Vector3, big: number?)
	local o = Herd.all[id]
	if not o or o.companion then
		return
	end
	o.mine = clock
	local push = dir * Items.push(item) * power * (if big then Moves.heavy(item).throw else 1)
	local plate = plateAt(o, where, dir)
	local blade = item.blade > item.blunt
	if o.hoof then
		Hooves.hurt(o.hoof, where, push, power * 0.8)
	else
		Walker.shove(o.w, where, push, power * 0.8)
	end
	wound(o, where, push, power, blade, at, plate)
	if plate and blade then
		if Plates.scab(plate) then
			Herd.scabbed = clock
		else
			Herd.skated = clock
		end
	end
	if not plate and not setThere(o, where) and o.dist < 7 then
		Fx.wet = min(1, Fx.wet + 0.12 * power)
	end
	Net.Act:FireServer("hit", id, where, power, dir, big)
end

-- Both hands out at whoever's there. The nearest gets most of it
function Herd.shoved(list: { One }, look: Vector3, power: number)
	local ids = {}
	local ahead = look * FLAT
	ahead = if ahead.Magnitude > 0.05 then ahead.Unit else Body.heading(Body.yaw)
	for _, o in list do
		if o.companion then continue end
		if #ids >= 3 then
			break
		end
		table.insert(ids, o.id)
		o.mine = clock
		local away = (o.pos - Body.feet) * FLAT
		local d = (ahead * 0.4 + (if away.Magnitude > 0.1 then away.Unit else ahead) * 0.6)
		-- the top half goes at once; its feet go when the server says how far
		if o.hoof then
			Hooves.hurt(o.hoof, "chest", d * 10, 0.4 * power)
		else
			Walker.shove(o.w, "chest", d * (13 * power * (if #ids == 1 then 1 else 0.6)), 0.25)
		end
		if o.kind == "doorman" or o.kind == "wendigo" or o.mood == "charge" then
			Ear.play("HitSet", partAt(o, "chest"), { vol = 0.8, pitch = 0.7 })
		else
			balk(o)
			if math.random() < 0.55 then
				speak(o, "Hurt", 0.7)
			end
		end
	end
	Net.Act:FireServer("shove", ids, ahead, power)
end

-- What sort of a blow one of those throws
local function sort(o: One): string
	return if o.kind == "doorman" then "slab" elseif o.kind == "wendigo" then "rake" else "claw"
end

-- The ones whose blow's all but landed, that you're facing, and that could be knocked aside
function Herd.due(look: Vector3, thumb: boolean): { One }
	local out: { One } = {}
	local f = look * FLAT
	f = if f.Magnitude > 0.05 then f.Unit else Body.heading(Body.yaw)
	local known, ping: number = pcall(Players.LocalPlayer.GetNetworkPing, Players.LocalPlayer)
	ping = if known then ping else 0.05
	for _, o in order do
		if o.dist > Moves.REACH + 7 then
			break
		end
		local at = o.hitAt
		if at and o.mood == "attack" and #out < 3 and not o.dead and not o.down and not o.companion and not o.mound and Herd.all[o.id] == o and Moves.timely(at - clock, thumb, ping, Learned.sum.early) and not o.open then
			local d = (o.pos - Body.feet) * FLAT
			if d.Magnitude < Moves.REACH - 1.5 and (d.Magnitude < 1 or d.Unit:Dot(f) > Moves.FRONT + 0.05) and Moves.stop(o.kind, sort(o), 20) then
				table.insert(out, o)
			end
		end
	end
	return out
end

-- How long till that one's blow lands, if it's throwing one
function Herd.left(id: number): number?
	local o = Herd.all[id]
	return if o and o.hitAt and o.mood == "attack" then o.hitAt - clock else nil
end

-- Its arm's gone wide, and it's gone with it. mine: that was you, and it's only what you think has happened
function Herd.turned(id: number, mine: boolean, secs: number?, way: Vector3?)
	local o = Herd.all[id]
	if not o or o.dead or o.down then
		return
	end
	local stop = Moves.stop(o.kind, sort(o), 20)
	local again = o.open ~= nil and clock - o.open.t < 0.7
	o.open = { t = if again and o.open then o.open.t else clock, secs = secs or (if stop then stop.open else 1) }
	balk(o)
	if again then
		return
	end
	local d = way or (o.pos - Body.feet) * FLAT
	d = if d.Magnitude > 0.1 then d.Unit else Body.heading(Body.yaw)
	if o.hoof then
		Hooves.hurt(o.hoof, "chest", d * 14, 0.6)
	else
		Walker.shove(o.w, "chest", d * 15 * o.w.t.mass ^ 0.5, 0.5)
	end
	speak(o, "Hurt", 0.9)
end

-- One with its back to you that doesn't know it, and that you could get an arm round from here
function Herd.unwary(eye: Vector3, ahead: Vector3, close: number): number?
	local f = ahead * FLAT
	f = if f.Magnitude > 0.05 then f.Unit else Body.heading(Body.yaw)
	local best, far: number?, number = nil, 1e9
	for _, o in order do
		if o.dist > close + 7 then
			break
		end
		local d = (o.pos - Body.feet) * FLAT
		if d.Magnitude < far and d.Magnitude > 0.1 and d.Unit:Dot(f) > 0.7 and Herd.behind(o.id, close) and Body.cast(eye, (partAt(o, "chest") - eye) * 0.9) == nil then
			best, far = o.id, d.Magnitude
		end
	end
	return best
end
-- Is that still so? (All but whether there's anything in the way)
function Herd.behind(id: number, close: number): boolean
	local o = Herd.all[id]
	if not o or o.dead or o.down or o.companion or not Moves.quarry(o.kind) or prone(o) or not (o.mood == "idle" or o.mood == "curious" or o.mood == "work") then
		return false
	end
	local d = (Body.feet - o.pos) * FLAT
	return d.Magnitude < close and abs(Body.feet.Y - o.pos.Y) < 2.5 and d.Magnitude > 0.1 and d.Unit:Dot(Vector3.new(math.sin(o.yaw), 0, math.cos(o.yaw))) < Moves.BEHIND
end
-- The back of its neck, which way that's facing, and whether it's past caring
function Herd.nape(id: number): (Vector3, Vector3, boolean)
	local o = Herd.all[id]
	if not o then
		return Body.cf.Position + Body.cf.LookVector * 2, Body.heading(Body.yaw), true
	end
	local face = Vector3.new(math.sin(o.yaw), 0, math.cos(o.yaw))
	if o.kind == "bellwether" and not o.dead then
		-- in under the back of the rim, as far as you can get your arms
		return o.pos - face * 1.5 + UP * 2.1, face, false
	end
	return partAt(o, "head"), face, o.dead
end
-- Whereabouts the middle of it is, if it's there at all
function Herd.chest(id: number): Vector3?
	local o = Herd.all[id]
	return if o then partAt(o, "chest") else nil
end

-- Is there one of them in the way, between there and there?
function Herd.between(from: Vector3, to: Vector3): boolean
	local d = to - from
	for _, o in Herd.all do
		if not o.dead and not o.companion and ((o.pos - to) * FLAT).Magnitude < 9 then
			for i = 0, 3 do
				local q = from + d * (i / 3)
				if ((o.pos - q) * FLAT).Magnitude < 1.7 and q.Y > o.pos.Y - 0.3 and q.Y < partAt(o, "head").Y + 0.7 then
					return true
				end
			end
		end
	end
	return false
end

-- In it goes; or down it comes
function Herd.finish(id: number, edge: boolean, stab: boolean)
	local o = Herd.all[id]
	if not o or o.dead then
		return
	end
	o.mine = clock
	local where = if stab then "chest" else "head"
	local way = Vector3.new(math.sin(o.yaw), 0, math.cos(o.yaw))
	jolted(o, where, way * 9, 0.8)
	wound(o, where, way * 8, if edge then 0.6 else 0.8, edge, partAt(o, where))
	Net.Act:FireServer("finish", id)
end

-- A boot, landing. False if there's nothing under it any more
function Herd.stomp(id: number, where: string, look: Vector3, power: number): boolean
	local o = Herd.all[id]
	local at = Herd.part(id, where)
	if not o or o.companion or not at or o.dead or not prone(o) or ((at - Body.feet) * FLAT).Magnitude > 3.4 or abs(at.Y - Body.feet.Y) > 3 then
		return false
	end
	o.mine = clock
	local d = look * FLAT
	d = if d.Magnitude > 0.05 then d.Unit else Body.heading(Body.yaw)
	if o.hoof then
		Hooves.hurt(o.hoof, where, d * 6 - UP * 16, power)
	else
		Walker.thump(o.w, at, power)
	end
	wound(o, where, d * 6 - UP * 8, 0.62 * power + (if where == "head" then 0.3 else 0), false, at, plateAt(o, where, d))
	Net.Act:FireServer("stomp", id, where, power, d)
	return true
end


return Herd
