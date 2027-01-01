--!strict
-- What's behind the way in: the harbour, from high up over the water, at the end of a bad day. A few people have got the
-- head of the pier and mean to keep it. Nobody's told them what happens: they pick who's nearest, shoot, reload, fall back
-- along the planks when there's too many, and go and get whoever's gone down.
-- None of it's in the county. It's on this screen and nowhere else, and it's all put away before you're let in.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local County = require(Shared:WaitForChild("County"))
local Guns = require(Shared:WaitForChild("Guns"))
local Hash = require(Shared:WaitForChild("Hash"))
local Items = require(Shared:WaitForChild("Items"))
local Outfit = require(Shared:WaitForChild("Outfit"))
local Rig = require(Shared:WaitForChild("Rig"))
local Walker = require(Shared:WaitForChild("Walker"))
local Body = require(script.Parent.Body)
local Dressed = require(script.Parent.Dressed)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Quality = require(script.Parent.Quality)
local Settings = require(script.Parent.Settings)
local Shots = require(script.Parent.Shots)

type Soul = {
	mesh: MeshPart, w: Walker.Walker, pos: Vector3, vel: Vector3, face: Vector3, seed: number, cell: number,
	hp: number, since: number, mood: string, down: number, dead: boolean, gone: number, shown: number,
}
type Holdout = Soul & {
	gun: Guns.Gun?, tool: BasePart?, toolAt: CFrame, suit: Dressed.Suit, cap: boolean, lamp: BasePart?, beam: SpotLight?,
	post: number, left: number, wait: number, load: number, aim: number, mark: Comer?, swing: number, friend: Holdout?, helped: number, kick: number, dress: string,
}
type Comer = Soul & { kind: string, speed: number, reach: number, hit: number?, rest: number, struck: boolean, prey: Holdout? }

-- How it's seen: a reel of it. Each goes from one place to another, looking at one thing and then the next, for so long; and
-- then it cuts. fight: there's fighting in it (once you're choosing what sort of county it is, those are all there are)
type Shot = { from: { Vector3 }, at: { Vector3 }, wide: number, secs: number, fight: boolean }
local v3 = Vector3.new
local REEL: { Shot } = {
	-- over the water, looking down on all of it
	{ from = { v3(512, 47, 346), v3(490, 53, 356) }, at = { v3(464, 9, 290), v3(468, 9, 286) }, wide = 46, secs = 15, fight = true },
	-- behind them, looking up the road at what's coming down it
	{ from = { v3(486, 19, 318), v3(472, 16, 314) }, at = { v3(468, 9, 270), v3(464, 9, 268) }, wide = 52, secs = 11, fight = true },
	-- the light on the Point
	{ from = { v3(446, 26, 604), v3(424, 34, 622) }, at = { v3(372, 32, 540), v3(372, 34, 540) }, wide = 50, secs = 9, fight = false },
	-- down in the road, with them going by
	{ from = { v3(501, 15, 273), v3(498, 11, 266) }, at = { v3(467, 8, 281), v3(462, 9, 274) }, wide = 52, secs = 11, fight = true },
	-- the town
	{ from = { v3(452, 44, 62), v3(452, 36, 30) }, at = { v3(452, 24, -30), v3(452, 25, -50) }, wide = 56, secs = 9, fight = false },
	-- down the road with them, and the sea past it
	{ from = { v3(482, 24, 240), v3(490, 21, 248) }, at = { v3(468, 7, 290), v3(470, 7, 292) }, wide = 52, secs = 11, fight = true },
	-- the farmhouse
	{ from = { v3(44, 20, 62), v3(26, 15, 58) }, at = { v3(2, 9, 6), v3(0, 9, 4) }, wide = 50, secs = 9, fight = false },
	-- straight down, or as near as makes no odds
	{ from = { v3(476, 70, 304), v3(468, 66, 296) }, at = { v3(474, 8, 284), v3(467, 8, 278) }, wide = 50, secs = 12, fight = true },
}
-- (and at Ellery, where there's nobody: the landing, from the river; the road, and the line along it; and the gate)
if County.land() == "ellery" then
	REEL = {
		{ from = { v3(64, 26, 66), v3(50, 22, 52) }, at = { v3(-40, 4, 4), v3(-50, 4, 2) }, wide = 48, secs = 15, fight = true },
		{ from = { v3(-58, 10, 26), v3(-76, 9, 24) }, at = { v3(-96, 5, 2), v3(-112, 5, 0) }, wide = 52, secs = 12, fight = true },
		{ from = { v3(40, 20, -96), v3(28, 24, -84) }, at = { v3(-4, 10, -182), v3(0, 10, -182) }, wide = 50, secs = 12, fight = true },
	}
end
local FADE = 0.55 -- going dark, and coming back

-- the ground they've got, in squares: which can be stood on, how high it is, and the way from any of them to anywhere
local X0, Z0, NX, NZ, SIDE = 388, 226, 88, 78, 2
local STEP = 1.3 -- how far up or down one square can be from the next
local high: { number } = {} -- 0: there's no standing there
local posts: { { at: Vector3, way: { number } } } = {}
local toward: { number } = {} -- to the nearest of the people
-- the first four are the head of the pier; the rest are back along it, for when that's no good
local POSTS = {
	Vector3.new(462, 0, 287), Vector3.new(478, 0, 285), Vector3.new(489, 0, 291), Vector3.new(469, 0, 294),
	Vector3.new(466, 0, 312), Vector3.new(470, 0, 317), Vector3.new(467, 0, 325), Vector3.new(471, 0, 331),
}
-- and where they come from: down the road out of the trees, between the houses, along the quay, and up the slip out of the sea
local WAYS = {
	Vector3.new(463, 0, 236), Vector3.new(470, 0, 232), Vector3.new(420, 0, 262), Vector3.new(432, 0, 252), Vector3.new(545, 0, 262), Vector3.new(552, 0, 288),
	Vector3.new(404, 0, 318), Vector3.new(400, 0, 312), Vector3.new(528, 0, 256),
}
local LOOKS = {
	{ "fresh", "fresh_fisher" }, { "fresh", "fresh_denim" }, { "resident", "resident_logger" }, { "fresh", "fresh_waitress" }, { "fresh", "fresh_fisher" },
	{ "resident", "resident_farmer" }, { "fresh", "fresh_nurse" }, { "crusted", "crusted_pumps" }, { "resident", "resident_teacher" }, { "fresh", "fresh_denim" },
}
local NATURE: { [string]: { hp: number, run: number, reach: number, wind: number, rest: number } } = {
	fresh = { hp = 72, run = 12.5, reach = 4.3, wind = 0.45, rest = 1.1 },
	resident = { hp = 135, run = 5.6, reach = 4.7, wind = 0.62, rest = 1.5 },
	crusted = { hp = 260, run = 4.4, reach = 4.7, wind = 0.7, rest = 1.6 },
}
local PEOPLE = {
	{ look = "b", gun = "gun12", on = "hardhatlamp workcoat", post = 1 }, { look = "a", gun = "rifle", on = "oilskin rubberboots", post = 4 },
	{ look = "d", gun = "gun38", on = "woolhatlamp hidecoat", post = 2 }, { look = "c", gun = "", on = "platevest", post = 3 },
}
local UP, FLAT = Vector3.yAxis, Vector3.new(1, 0, 1)
local DARK = 18.72 -- what time it is down there, always
local min, max, clamp, exp, sin, floor, pi = math.min, math.max, math.clamp, math.exp, math.sin, math.floor, math.pi

local Overlook = {
	on = false, ready = false, cf = CFrame.new(), fov = 46,
	choosing = false, -- they're deciding what sort of county it is: only the fighting, and further out of focus
	side = 0, -- how far over to the right whatever it's looking at is, in halves of the screen: there's writing on the left
	dip = 1, -- how dark it is, between one shot and the next
	shot = 1, -- which of them it's on
	heard = nil :: ((where: number, loud: number) -> ())?, -- a gun's gone off, that far across the screen
	many = 1, quick = 1, tough = 1, -- how bad it is down there: a county's own numbers, 1 as they come
	hard = 1,
	gleam = 0, -- the light off the Point going over, 0..1
	turn = -2, -- and which way it's pointing: nought's straight at you
	dull = 0.42, -- and how much of the noise is lost on the way up
	fallen = 0, -- how many of them they've put down
}

local folder: Folder?
local people: { Holdout } = {}
local comers: { Comer } = {}
local soft: BlurEffect?
local sweep: BasePart?
local flares: { { light: PointLight, tip: BasePart, seed: number } } = {}
local clock, due, flow, from, seed = 0, 0, 0, 0, 5
local ran = 0 -- how long this shot's been on
local leaving = false
local rng = Random.new()

-- The ground ---------------------------------------------------------------------------------------------------------------
local function index(p: Vector3): number
	local i, j = floor((p.X - X0) / SIDE), floor((p.Z - Z0) / SIDE)
	return if i < 0 or j < 0 or i >= NX or j >= NZ then 0 else j * NX + i + 1
end
local function middle(c: number): Vector3
	return Vector3.new(X0 + ((c - 1) % NX + 0.5) * SIDE, high[c], Z0 + ((c - 1) // NX + 0.5) * SIDE)
end

local function survey()
	for c = 1, NX * NZ do
		local at = Vector3.new(X0 + ((c - 1) % NX + 0.5) * SIDE, 40, Z0 + ((c - 1) // NX + 0.5) * SIDE)
		local hit = workspace:Raycast(at, Vector3.new(0, -40, 0), Body.params)
		high[c] = if hit and hit.Normal.Y > 0.75 and hit.Position.Y > 1.5 and hit.Position.Y < 19 then hit.Position.Y else 0
		if c % 700 == 0 then
			task.wait() -- (not all in one frame)
			if not Overlook.on then
				return
			end
		end
	end
end

-- how many squares it is from everywhere to the nearest of these
local SIDES = { -1, 1, -NX, NX }
local function spread(starts: { number }, out: { number }): { number }
	table.clear(out)
	local list, n = {}, 0
	for _, c in starts do
		if c > 0 and high[c] ~= 0 and not out[c] then
			n += 1
			list[n], out[c] = c, 0
		end
	end
	local i = 0
	while i < n do
		i += 1
		local c = list[i]
		local x = (c - 1) % NX
		for k, by in SIDES do
			local d = c + by
			if d >= 1 and d <= NX * NZ and not out[d] and high[d] ~= 0 and math.abs(high[d] - high[c]) < STEP and not (k == 1 and x == 0) and not (k == 2 and x == NX - 1) then
				n += 1
				list[n], out[d] = d, out[c] + 1
			end
		end
	end
	return out
end

-- the nearest square to there that's joined on to the rest of it
local function nearest(p: Vector3, way: { number }?): number
	local best, least = 0, 1e9
	for c, y in high do
		if y ~= 0 and (not way or way[c]) then
			local d = ((middle(c) - p) * FLAT).Magnitude
			if d < least then
				best, least = c, d
			end
		end
	end
	return best
end

-- which way from here, going down the numbers. Looks a few squares on, so it isn't all corners
local function lead(p: Vector3, way: { number }): Vector3
	local c = index(p)
	if c == 0 or not way[c] then
		local near = nearest(p, way)
		return if near > 0 then (middle(near) - p) * FLAT else Vector3.zero
	end
	for _ = 1, 4 do
		local best, least = c, way[c]
		local x = (c - 1) % NX
		for k, by in SIDES do
			local d = c + by
			if way[d] and way[d] < least and not (k == 1 and x == 0) and not (k == 2 and x == NX - 1) then
				best, least = d, way[d]
			end
		end
		if best == c then
			break
		end
		c = best
	end
	return (middle(c) - p) * FLAT
end

local function ground(at: Vector3, down: number): (Vector3?, Vector3?)
	local hit = workspace:Raycast(at, -UP * down, Body.params)
	if hit then
		return hit.Position, hit.Normal
	end
	return nil, nil
end

-- Moves one along, and keeps it off the edge
local function move(s: Soul, want: Vector3, dt: number, sharp: number)
	s.vel = s.vel:Lerp(want, min(1, dt * sharp))
	local to = s.pos + s.vel * dt
	local c = index(to)
	if c > 0 and high[c] ~= 0 and math.abs(high[c] - s.pos.Y) < 2.2 then
		s.cell = c
		s.pos = Vector3.new(to.X, s.pos.Y + (high[c] - s.pos.Y) * min(1, dt * 9), to.Z)
	else
		-- along it, then, if not over it
		for _, slide in { Vector3.new(s.vel.X, 0, 0), Vector3.new(0, 0, s.vel.Z) } do
			local d = index(s.pos + slide * dt)
			if d > 0 and high[d] ~= 0 and math.abs(high[d] - s.pos.Y) < 2.2 then
				s.pos += slide * dt
				s.vel = slide
				return
			end
		end
		s.vel *= 0.3
	end
end

-- Who's there --------------------------------------------------------------------------------------------------------------
local function plain(p: BasePart)
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.AudioCanCollide = false, false, false, false
	p.CastShadow = Quality.level.shadows
	p.Parent = folder
end

local function body(look: string, kind: string, at: Vector3, face: Vector3): (MeshPart, Walker.Walker, number)
	local kit = (ReplicatedStorage :: any).Kit.People
	local mesh = (kit:FindFirstChild(look) or kit.fresh_denim):Clone() :: MeshPart
	mesh.Name = "far off"
	plain(mesh)
	seed += 1
	local w = Walker.new(Rig.read(mesh), kind, seed * 7, at, face, ground)
	return mesh, w, seed * 7
end

local function person(i: number)
	local who = PEOPLE[i]
	local start = middle(nearest(POSTS[who.post], posts[1].way))
	local mesh, w, s = body("survivor_" .. who.look, "person", start, -Vector3.zAxis)
	local item = Items.all[if who.gun ~= "" then who.gun else "axe"] or Items.all.hatchet or Items.all.fists
	local tool: BasePart? = nil
	local kit = (ReplicatedStorage :: any).Kit.Props
	local thing = item.mesh and kit:FindFirstChild(item.mesh)
	if thing then
		local p = thing:Clone() :: BasePart
		plain(p)
		tool = p
	end
	local on = Outfit.read(who.on)
	local suit = Dressed.new("friend", folder :: Folder)
	Dressed.set(suit, w.rig, on, who.look)
	if suit.bare then
		mesh.Transparency = 1
	end
	local lamp: BasePart?, beam: SpotLight? = nil, nil
	if on.head and Outfit.all[on.head].lamp then
		local p = Instance.new("Part")
		p.Name, p.Size, p.Transparency = "Lamp", Vector3.one * 0.1, 1
		plain(p)
		p.CastShadow = false
		local b = Instance.new("SpotLight")
		b.Angle, b.Range, b.Brightness, b.Color, b.Face, b.Shadows = 74, 44, 3.4, Color3.fromRGB(255, 226, 176), Enum.NormalId.Front, false
		b.Parent = p
		lamp, beam = p, b
	end
	local g = Guns.all[who.gun]
	people[i] = {
		mesh = mesh, w = w, pos = start, vel = Vector3.zero, face = -Vector3.zAxis, seed = s, cell = index(start), hp = 100, since = 0, mood = "person", down = 0, dead = false, gone = 0, shown = 1,
		gun = g, tool = tool, toolAt = if tool then Items.offset(item, tool.Size.Y) else CFrame.identity, suit = suit, cap = lamp ~= nil, lamp = lamp, beam = beam,
		post = who.post, left = if g then g.holds else 0, wait = 0.6 + 0.7 * i, load = 0, aim = 0, mark = nil, swing = 9, friend = nil, helped = 0, kick = 0, dress = who.on,
	}
end

local function comer()
	from = from % #WAYS + 1
	local at = WAYS[(from * 5) % #WAYS + 1]
	local c = nearest(at + Vector3.new(rng:NextNumber(-5, 5), 0, rng:NextNumber(-3, 3)), toward)
	if c == 0 then
		return
	end
	local pick = LOOKS[rng:NextInteger(1, #LOOKS)]
	local kind = pick[1]
	if kind == "crusted" then
		for _, o in comers do
			if o.kind == "crusted" and not o.dead then
				kind, pick = "fresh", LOOKS[1] -- one of those is plenty
				break
			end
		end
	end
	local n = NATURE[kind]
	local start = middle(c)
	local face = lead(start, toward)
	face = if face.Magnitude > 0.1 then face.Unit else -Vector3.zAxis
	local mesh, w, s = body(pick[2], kind, start, face)
	mesh.Transparency = 1
	table.insert(comers, {
		mesh = mesh, w = w, pos = start, vel = Vector3.zero, face = face, seed = s, cell = c, hp = n.hp * Overlook.tough, since = 0, mood = "hunt", down = 0, dead = false, gone = 0, shown = 0,
		kind = kind, speed = n.run * rng:NextNumber(0.82, 1.08), reach = n.reach, hit = nil, rest = 0, struck = false, prey = nil,
	})
end

local function part(s: Soul)
	s.mesh:Destroy()
end

-- What they do to each other -----------------------------------------------------------------------------------------------
local function hurt(o: Comer, much: number, way: Vector3, power: number, blood: number)
	local chest = o.pos + UP * 3.9
	Fx.blood(chest, way, blood, o.kind)
	o.hp -= much
	if o.dead then
		return
	elseif o.hp <= 0 then
		o.dead, o.hit = true, nil
		Overlook.fallen += 1
		if not o.w.pts then
			Walker.drop(o.w, way * power)
		else
			Walker.shove(o.w, "chest", way * power, 0.8)
		end
	else
		Walker.shove(o.w, "chest", way * power * 0.6, 0.5)
		if power > 16 and rng:NextNumber() < 0.45 and o.kind ~= "crusted" and not o.w.pts then
			o.down = rng:NextNumber(1.2, 2)
			o.hit = nil
			Walker.drop(o.w, way * power * 0.8)
		end
	end
end

-- where a gun is when it's up, by whoever has it
local function hold(p: Holdout, dt: number): ({ CFrame }?, { number }?, { number }?)
	local chest = p.w.pose.Chest
	if not chest or p.w.pts then
		return nil, nil, nil
	end
	local ix = p.w.rig.index
	local mid = (p.w.rig.world[ix.UpArmL].Position + p.w.rig.world[ix.UpArmR].Position) / 2
	local mark = p.mark
	local dir = p.face
	if mark and p.aim > 0.3 then
		local d = mark.pos + UP * (if mark.w.pts then 1 else 4) - (mid + UP * 0.5)
		dir = if d.Magnitude > 1 then d.Unit else dir
	end
	local g = p.gun
	p.kick *= exp(-dt * 9)
	if g then
		local loading = p.load > 0
		local side = dir:Cross(UP)
		side = if side.Magnitude > 0.05 then side.Unit else Vector3.xAxis
		-- down across them until there's somebody to point it at, and nose up while the next lot goes in
		local up = p.aim * p.aim * (3 - 2 * p.aim)
		local nose = if loading then 0.5 else -0.55 * (1 - up)
		local at = mid + dir * (if g.fore then 0.85 else 1.45 - 0.4 * (1 - up)) + side * (if g.fore then 0.42 else 0.12) + UP * (0.2 * up - 0.75 * (1 - up)) - dir * p.kick * 0.35
		local gun = CFrame.lookAlong(at, dir) * CFrame.Angles(nose + p.kick * 0.22, if g.fore then 0.5 * (1 - up) else 0, 0)
		local right = gun * Guns.wrist(g)
		local fore = g.fore or Vector3.new(-0.06, -0.12, 0.05)
		if loading then
			fore += Vector3.new(0, -0.3 - 0.35 * math.abs(sin(p.load * 5)), 0.3)
		end
		local left = Rig.grasp("L", gun * fore, -gun.LookVector, (gun.RightVector - gun.UpVector * 0.7).Unit, 0.09)
		return { left, right }, { 1, 1 }, { 1.1, 1.1 }
	end
	-- both hands on a long handle: up over one shoulder, and across
	local s = clamp(p.swing / 0.55, 0, 1)
	local turn = if s < 1 then (if s < 0.45 then -1.1 * (s / 0.45) else -1.1 + 2.5 * min(1, (s - 0.45) / 0.3)) else 0
	local lift = if s < 1 then (if s < 0.45 then 1.9 * (s / 0.45) else 1.9 - 2.1 * min(1, (s - 0.45) / 0.3)) else 0.7
	local base = CFrame.lookAlong(mid, p.face) * CFrame.Angles(0, -turn, 0)
	local haft = (base * CFrame.Angles(lift, 0, 0)).UpVector:Lerp(base.LookVector, 0.35).Unit
	local at = (base * CFrame.new(0.35, -0.5 + 0.35 * lift, -1.15)).Position
	return { Rig.grasp("L", at - haft * 0.75, haft, base.LookVector, 0.07), Rig.grasp("R", at, haft, base.LookVector, 0.07) }, { 1, 1 }, { 1.25, 1.25 }
end

-- how many times as wide as it's high
local function wide(): number
	local cam = workspace.CurrentCamera
	local size = if cam then cam.ViewportSize else Vector2.new(16, 9)
	return if size.Y > 1 then size.X / size.Y else 1.6
end

local function shoot(p: Holdout, g: Guns.Gun, o: Comer)
	local tool = p.tool
	local at = if tool then tool.CFrame * CFrame.new(g.muzzle - g.whole) else CFrame.new(p.pos + UP * 4.5)
	local aim = o.pos + UP * (if o.w.pts then 0.8 else 4) - at.Position
	local way = if aim.Magnitude > 0.1 then aim.Unit else p.face
	Shots.bang(g.name, CFrame.lookAlong(at.Position, way), false, false)
	local heard = Overlook.heard
	if heard then
		local d = Overlook.cf:PointToObjectSpace(at.Position)
		heard(if d.Z < -1 then clamp(0.5 + 0.5 * d.X / -d.Z / (math.tan(math.rad(Overlook.fov / 2)) * wide()), 0.02, 0.98) else 0.5, clamp(1.2 - d.Magnitude / 170, 0.25, 1))
	end
	p.kick, p.left = 1, p.left - 1
	p.wait = g.every + rng:NextNumber(0.35, 1.25)
	local far = aim.Magnitude
	if rng:NextNumber() < clamp(1.05 - far / 80, 0.3, 0.86) then
		local all = g.damage * g.shot
		hurt(o, all * (if g.shot > 1 then clamp(1.2 - far / 40, 0.25, 1) else 1), way, clamp(g.push * g.shot * 0.9, 9, 26), if g.shot > 1 then 1.3 else 0.9)
	end
	if p.left <= 0 then
		p.load = if g.holds > 4 then 2.4 else 2.9
	end
end

-- One of the people, for one frame
local function stand(p: Holdout, i: number, dt: number, crowded: boolean)
	p.since += dt
	p.wait -= dt
	p.swing += dt
	-- down, till somebody comes
	if p.down > 0 then
		p.vel *= exp(-dt * 8)
		p.aim = 0
		local by: Holdout? = nil
		for _, o in people do
			if o.friend == p and o.down <= 0 and ((o.pos - p.pos) * FLAT).Magnitude < 4.6 then
				by = o
			end
		end
		if by then
			if p.helped == 0 then
				Walker.getUp(p.w, p.pos)
			end
			p.helped = min(1, p.helped + dt / 2.2)
		elseif p.helped > 0 then
			p.helped = 0
			Walker.drop(p.w)
		end
		p.down += dt
		if p.helped >= 1 or p.down > 16 then
			if p.helped < 1 then
				Walker.getUp(p.w, p.pos)
			end
			p.down, p.helped, p.hp = 0, 0, 100
			for _, o in people do
				if o.friend == p then
					o.friend = nil
				end
			end
		end
	else
		-- who's nearest, and whether they're near enough to be the only thing that matters
		local mark: Comer?, close = nil, 1e9
		for _, o in comers do
			if not o.dead and o.shown > 0.5 then
				local d = ((o.pos - p.pos) * FLAT).Magnitude + (if o.w.pts then 9 else 0)
				if d < close then
					mark, close = o, d
				end
			end
		end
		p.mark = if close < 62 then mark else nil
		-- somebody's down, and nobody's gone
		if not p.friend and close > 6 then
			for _, o in people do
				if o ~= p and o.down > 1.2 then
					local taken = false
					for _, q in people do
						taken = taken or q.friend == o
					end
					if not taken then
						p.friend = o
						break
					end
				end
			end
		end
		local go, pace = Vector3.zero, 8.5
		local friend = p.friend
		if friend then
			local d = (friend.pos - p.pos) * FLAT
			go = if d.Magnitude > 3 then d else Vector3.zero
			pace = 14
		else
			local want = posts[if crowded then 4 + i else p.post]
			local off = (want.at - p.pos) * FLAT
			if off.Magnitude > 2.2 then
				go = lead(p.pos, want.way)
				pace = if crowded then 12.5 else 8.5
			elseif mark and close < 7 and p.gun then
				go = (p.pos - mark.pos) * FLAT -- give it a bit of room
				pace = 6
			end
		end
		if p.load > 0 then
			pace *= 0.75
			p.load -= dt
			if p.load <= 0 and p.gun then
				p.left = p.gun.holds
			end
		end
		local apart = Vector3.zero
		for _, o in people do
			if o ~= p then
				local d = (p.pos - o.pos) * FLAT
				if d.Magnitude < 2.6 and d.Magnitude > 0.05 and o.down <= 0 then
					apart += d.Unit * (2.6 - d.Magnitude) * 3
				end
			end
		end
		move(p, (if go.Magnitude > 0.2 then go.Unit * pace else Vector3.zero) + apart, dt, 7)
		local look = if mark and not friend and close < 62 then (mark.pos - p.pos) * FLAT elseif p.vel.Magnitude > 1 then p.vel elseif friend then (friend.pos - p.pos) * FLAT else p.face
		p.face = if look.Magnitude > 0.2 then p.face:Lerp(look.Unit, min(1, dt * 9)) else p.face
		p.face = if p.face.Magnitude > 0.05 then p.face.Unit else -Vector3.zAxis
		local g = p.gun
		local up = mark and not friend and p.load <= 0 and close < 58
		p.aim = clamp(p.aim + dt * (if up then 3.4 else -4), 0, 1)
		if mark and not friend and close < 5.4 and not mark.w.pts and p.wait <= 0 then
			-- too near for that: the stock of it, or the axe
			local way = ((mark.pos - p.pos) * FLAT).Unit
			p.wait = if g then 1.3 else 0.95
			p.swing = 0
			p.kick = -1.2
			hurt(mark, if g then 16 else 95, way, if g then 19 else 13, if g then 0.2 else 1.1)
			Ear.play("HitFlesh", mark.pos + UP * 4, { vol = 0.8, hush = true })
		elseif mark and g and p.aim >= 1 and p.wait <= 0 and p.left > 0 and close > 4 then
			shoot(p, g, mark)
		end
	end
	local grip, much, curl = hold(p, dt)
	Walker.step(p.w, dt, {
		pos = p.pos, vel = p.vel, face = p.face, look = if p.mark then p.mark.pos + UP * 4 else p.pos + p.face * 12 + UP * 4, mood = "person", since = p.since, jaw = 0,
		grip = grip, much = much, curl = curl, help = if p.down > 0 and p.helped > 0 then p.helped else nil,
	}, true)
	local rig = p.w.rig
	local tool = p.tool
	if tool then
		tool.CFrame = rig.world[rig.index.HandR] * Items.INHAND * p.toolAt
	end
	Dressed.step(p.suit, true)
	local lamp, head = p.lamp, p.w.pose.Head
	if lamp and head then
		lamp.CFrame = CFrame.lookAlong((head * CFrame.new(0, 0.44, -0.74)).Position, if p.w.pts then head.LookVector else (p.face - UP * 0.2).Unit)
	end
end

-- and one of the others. True once there's nothing left to see of it
local function come(o: Comer, dt: number): boolean
	o.since += dt
	o.rest -= dt
	if o.dead then
		o.gone += dt
		o.vel = Vector3.zero
		if o.gone > 11 then
			o.shown = max(0, o.shown - dt / 1.6)
		end
	else
		o.shown = min(1, o.shown + dt / 0.9)
		if o.w.pts then
			o.down -= dt
			o.vel = Vector3.zero
			if o.down <= 0 and o.w.rise == 0 then
				Walker.getUp(o.w, o.pos)
			end
		else
			local prey: Holdout?, close = nil, 1e9
			for _, p in people do
				local d = ((p.pos - o.pos) * FLAT).Magnitude + (if p.down > 0 then 14 else 0)
				if d < close then
					prey, close = p, d
				end
			end
			o.prey = prey
			local to = if prey then (prey.pos - o.pos) * FLAT else o.face
			local hit = o.hit
			if hit and prey then
				o.hit = hit - dt
				o.mood = "attack"
				o.vel *= exp(-dt * 6)
				if hit - dt <= 0 and not o.struck then
					o.struck = true
					if to.Magnitude < o.reach + 1 and prey.down <= 0 then
						local way = if to.Magnitude > 0.1 then to.Unit else o.face
						prey.hp -= rng:NextNumber(16, 34) * Overlook.hard
						Fx.blood(prey.pos + UP * 4.2, way, 0.7, "you")
						Walker.shove(prey.w, "chest", way * 10, 0.45)
						Ear.play("HitFlesh", prey.pos + UP * 4, { vol = 0.7, hush = true })
						if prey.hp <= 0 then
							prey.down, prey.helped, prey.friend = 0.01, 0, nil
							Walker.drop(prey.w, way * 9)
						end
					end
				elseif hit - dt < -0.7 then
					o.hit, o.rest, o.struck, o.mood, o.since = nil, NATURE[o.kind].rest, false, "hunt", 0
				end
			else
				local go = if close < 9 then to else lead(o.pos, toward)
				local pace = o.speed * Overlook.quick * (if o.rest > 0 then 0.25 else 1)
				local apart = Vector3.zero
				for _, q in comers do
					if q ~= o and not q.dead then
						local d = (o.pos - q.pos) * FLAT
						if d.Magnitude < 2.4 and d.Magnitude > 0.05 then
							apart += d.Unit * (2.4 - d.Magnitude) * 2.5
						end
					end
				end
				if close < o.reach - 0.4 then
					go = Vector3.zero
				end
				move(o, (if go.Magnitude > 0.2 then go.Unit * pace else Vector3.zero) + apart, dt, 4)
				if prey and close < o.reach and o.rest <= 0 and prey.down <= 0 then
					o.hit, o.struck, o.mood, o.since = NATURE[o.kind].wind, false, "attack", 0
				end
			end
			local look = if close < 14 then to else o.vel
			if look.Magnitude > 0.5 then
				local f = o.face:Lerp(look.Unit, min(1, dt * 6))
				o.face = if f.Magnitude > 0.05 then f.Unit else o.face
			end
		end
	end
	o.mesh.Transparency = 1 - o.shown
	local prey = o.prey
	Walker.step(o.w, dt, {
		pos = o.pos, vel = o.vel, face = o.face, look = if prey then prey.pos + UP * 4.4 else nil, mood = o.mood, since = o.since,
		hit = if o.mood == "attack" and o.hit then max(o.hit :: number, -1.5) else nil, jaw = if o.mood == "attack" then 0.8 else 0.3 + 0.2 * sin(clock * 3 + o.seed),
	}, Quality.index > 2 or o.seed % 14 == 0)
	return o.dead and o.shown <= 0
end

-- The light ----------------------------------------------------------------------------------------------------------------
local EVERY = 11 -- seconds for the lamp out on the Point to come round
local function light(dt: number)
	-- The Point's too far off for any lamp the engine has. This one hangs over the harbour and is turned the same way
	local lamp = sweep
	local u = (clock / EVERY) % 1
	local a = (u - 0.5) * 2 * pi
	Overlook.gleam, Overlook.turn = exp(-(a / 0.34) ^ 2), a
	if lamp then
		local at = Vector3.new(474, 46, 318)
		local way = CFrame.Angles(0, a * 1.15, 0) * Vector3.new(0, 0, -1)
		lamp.CFrame = CFrame.lookAlong(at, (way - UP * 0.95).Unit)
		local s = lamp:FindFirstChildOfClass("SpotLight")
		if s then
			s.Brightness = 5.5 * Overlook.gleam
		end
	end
	for _, f in flares do
		local k = 0.8 + 0.2 * Hash.wander(clock * 7, f.seed) + 0.12 * sin(clock * 31 + f.seed)
		f.light.Brightness = 3.6 * k
	end
end

local function flare(at: Vector3, s: number)
	local c = nearest(at)
	if c == 0 then
		return
	end
	local tip = Instance.new("Part")
	tip.Name, tip.Shape, tip.Size, tip.Material, tip.Color = "Flare", Enum.PartType.Ball, Vector3.one * 0.5, Enum.Material.Neon, Color3.fromRGB(255, 150, 120)
	plain(tip)
	tip.CastShadow = false
	tip.CFrame = CFrame.new(middle(c) + UP * 0.3)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = Color3.fromRGB(255, 72, 46), 30, 3.6, false
	l.Parent = tip
	table.insert(flares, { light = l, tip = tip, seed = s })
end

-- Where from -----------------------------------------------------------------------------------------------------------------
local function look(dt: number)
	-- it doesn't start till there's something to look at
	ran += if Overlook.ready then dt else 0
	local shot = REEL[Overlook.shot]
	if ran >= shot.secs or (Overlook.choosing and not shot.fight and ran < shot.secs - FADE) then
		if ran >= shot.secs then
			repeat
				Overlook.shot = Overlook.shot % #REEL + 1
			until REEL[Overlook.shot].fight or not Overlook.choosing
			ran = 0
			shot = REEL[Overlook.shot]
		else
			ran = shot.secs - FADE
		end
	end
	Overlook.dip = if not Overlook.ready then 1 elseif leaving then min(1, Overlook.dip + dt / 0.45) else clamp(1 - min(ran, shot.secs - ran) / FADE, 0, 1)
	local still = Settings.motion
	-- all the way across at the one pace; or held in the middle of it, for whoever'd rather nothing moved
	local u = 0.5 + (ran / shot.secs - 0.5) * min(1, still * 1.4)
	local eye, at = shot.from[1]:Lerp(shot.from[2], u), shot.at[1]:Lerp(shot.at[2], u)
	eye += Vector3.new(sin(clock * 0.31), sin(clock * 0.43 + 1) * 0.7, sin(clock * 0.37 + 2)) * 0.22 * still
	local turn = math.atan(Overlook.side * math.tan(math.rad(shot.wide / 2)) * wide())
	Overlook.cf = CFrame.lookAt(eye, at) * CFrame.Angles(0, turn, 0)
	Overlook.fov = shot.wide
	if soft then
		(soft :: BlurEffect).Size += ((if Overlook.choosing then 9 else 4) - (soft :: BlurEffect).Size) * (1 - exp(-dt * 1.4))
	end
end

-- In and out ---------------------------------------------------------------------------------------------------------------
function Overlook.start()
	if Overlook.on then
		return
	end
	Overlook.on, Overlook.ready = true, false
	Overlook.shot, ran, Overlook.dip = 1, 0, 1
	local b = Instance.new("BlurEffect")
	b.Name, b.Size = "Overlook", 24
	b.Parent = Lighting
	soft = b
	local f = Instance.new("Folder")
	f.Name = "Overlook"
	f.Parent = workspace
	folder = f
	if County.land() ~= "coast" then
		Overlook.ready = true
		return
	end
	survey()
	if not Overlook.on then
		return
	end
	-- wherever the head of the pier can be got to from
	local all = spread({ nearest(POSTS[4]) }, {})
	for i, at in POSTS do
		local c = nearest(at, all)
		posts[i] = { at = middle(c), way = spread({ c }, {}) }
	end
	for i = 1, if Quality.index >= 3 then 4 else 3 do
		person(i)
	end
	flare(Vector3.new(468, 0, 279), 3)
	if Quality.index >= 3 then
		flare(Vector3.new(496, 0, 281), 17)
	end
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency = "Sweep", Vector3.one * 0.2, 1
	plain(p)
	p.CastShadow = false
	local s = Instance.new("SpotLight")
	s.Angle, s.Range, s.Brightness, s.Color, s.Face, s.Shadows = 62, 60, 0, Color3.fromRGB(226, 236, 240), Enum.NormalId.Front, false
	s.Parent = p
	sweep = p
	flow, due = 0, 0
	Overlook.ready = true
	-- it's been going on for a while
	for _ = 1, 40 do
		Overlook.step(0.1)
	end
end

function Overlook.step(dt: number)
	if not Overlook.on then
		return
	end
	clock += dt
	look(dt)
	if not Overlook.ready or #posts == 0 then
		return
	end
	light(dt)
	flow -= dt
	if flow <= 0 then
		flow = 0.35
		local at = {}
		for _, p in people do
			local c = index(p.pos)
			table.insert(at, if c > 0 and high[c] ~= 0 then c else nearest(p.pos, posts[1].way))
		end
		spread(at, toward)
	end
	local living, near = 0, 0
	for _, o in comers do
		if not o.dead then
			living += 1
			for _, p in people do
				if ((p.pos - o.pos) * FLAT).Magnitude < 13 then
					near += 1
					break
				end
			end
		end
	end
	local level = Quality.index
	local most = floor((if level >= 4 then 13 elseif level == 3 then 11 elseif level == 2 then 8 else 6) * Overlook.many + 0.5)
	due -= dt
	if due <= 0 and living < most and #comers < most + 6 then
		due = rng:NextNumber(0.25, 1.1) / Overlook.many
		comer()
	end
	for i, p in people do
		stand(p, i, dt, near >= 4)
	end
	for i = #comers, 1, -1 do
		if come(comers[i], dt) then
			part(comers[i])
			table.remove(comers, i)
		end
	end
end

-- that's enough of it: it goes dark, and stays it
function Overlook.leave()
	leaving = true
end

function Overlook.stop()
	Overlook.on, Overlook.ready = false, false
	for _, p in people do
		Dressed.drop(p.suit)
	end
	table.clear(people)
	table.clear(comers)
	table.clear(flares)
	table.clear(high)
	table.clear(posts)
	table.clear(toward)
	sweep = nil
	if folder then
		(folder :: Folder):Destroy()
		folder = nil
	end
	if soft then
		(soft :: BlurEffect):Destroy()
		soft = nil
	end
	Overlook.gleam, Overlook.many, Overlook.quick, Overlook.tough = 0, 1, 1, 1
end

-- how many there are down there, for the checks
function Overlook.count(): (number, number, number)
	local living, down = 0, 0
	for _, o in comers do
		living += if o.dead then 0 else 1
	end
	for _, p in people do
		down += if p.down > 0 then 1 else 0
	end
	return #people, living, down
end
Overlook.DARK = DARK

return Overlook
