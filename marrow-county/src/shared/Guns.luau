--!strict
-- What the old world left that goes bang: rare, worn, and loud enough to move the whole neighbourhood. How each one's put
-- together, what it does, and how it lets you down. Everything's measured from the middle of the right hand's grip: -Z to
-- the muzzle, Y up. The models are assets/made/guns.py.
local Hash = require(script.Parent.Hash)
local Rig = require(script.Parent.Rig)

export type Piece = { name: string, at: Vector3 }
export type Gun = {
	name: string, pattern: string?, fault: string?, ammo: string, holds: number,
	works: string, -- how the next one gets round to the barrel: "wheel", "pump", "bolt"; "single", there isn't one; "strip", they push each other up; "lever"; "cross", it's a string and not a barrel
	whole: Vector3, pieces: { Piece }, -- the middle of the one-piece model, and of each piece of it in your own hands
	muzzle: Vector3, port: Vector3, -- where they come out of, and where the empties do
	sight: number, eye: number, -- how far your eye is over the grip, and behind it, with the sights lined up
	along: Vector3, way: Vector3, thick: number, tilt: number?, low: number?, -- the grip: toward your thumb, which way your knuckles face, half how thick it is, and how far it lies across your palm
	fore: Vector3?, -- where the other hand holds it, if it takes both
	damage: number, shot: number, spread: number, loose: number, -- each; how many of them; how far they stray (radians); and how much further from the hip
	near: number, far: number, -- full strength to here, and a third of it from there on
	push: number, impact: number, -- what each one does to its balance
	plate: number, past: number, through: number, -- what each does to plate, how much of it gets past, and how many it'll go through
	loud: number, -- at a metre, in decibels
	kick: Vector3, -- back, up, and round
	every: number, -- seconds before there can be another
	life: number, -- how many shots it's good for, from new
	nose: number, narrow: number, up: number, -- how it slows you turning; how close you look down it; how long it takes to bring up
	-- and what only some of them have:
	fickle: number?, -- how much likelier it is not to go off than something that came out of a factory
	breaks: boolean?, -- when it's worn out, it's in bits
	hinge: Vector3?, -- where the barrel tips
	most: number?, -- as far as it'll go at all
	lames: number?, -- what one does to a leg, over and above
	fire: number?, -- how long whatever it hits is alight for (seconds): it's a flare, and it goes on being one after
	fed: number?, -- how many go in at a time
	round: string?, -- what one looks like between your fingers, if it isn't what it says on the box
	power: number?, -- it throws arrows, and how hard: a bow all the way back is 1
	kit: string?, -- how well made it is, and what's on it, if that's anything out of the ordinary (Grades)
	quick: number?, -- what's left of how long it takes to load, with them there on the side of it
}

local Guns = { all = {} :: { [string]: Gun } }

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

Guns.all.gun38 = {
	name = "gun38", ammo = "round38", holds = 6, works = "wheel",
	whole = v(0, 0.0434, -0.2755),
	pieces = { { name = "gun38_frame", at = v(0, 0.0372, -0.2755) }, { name = "gun38_cyl", at = v(0, 0.1833, -0.3018) }, { name = "gun38_arm", at = v(0, 0.1522, -0.297) }, { name = "gun38_ham", at = v(0, 0.2311, -0.0637) } },
	muzzle = v(0, 0.2273, -0.6655), port = v(0, 0.1833, -0.14),
	sight = 0.2877, eye = 1.36,
	along = v(0, 0.953, -0.302), way = v(0, -0.302, -0.953), thick = 0.05, low = 0.06, fore = nil,
	damage = 75, shot = 1, spread = 0.006, loose = 0.045, near = 30, far = 130, push = 5, impact = 32, plate = 16, past = 0.15, through = 1,
	loud = 119, kick = v(2.6, 5.2, 1.1), every = 0.3, life = 170, nose = 0.6, narrow = 50, up = 0.2,
}
Guns.all.gun12 = {
	name = "gun12", ammo = "shell12", holds = 4, works = "pump",
	whole = v(0, -0.0435, -0.7407),
	pieces = { { name = "gun12_frame", at = v(0, -0.0435, -0.7407) }, { name = "gun12_pump", at = v(0, 0.0825, -1.2063) }, { name = "gun12_bolt", at = v(0.0484, 0.1632, -0.5793) } },
	muzzle = v(0, 0.176, -2.592), port = v(0.07, 0.163, -0.583),
	sight = 0.2435, eye = 1,
	along = v(0, 0.39, -0.92), way = v(-0.77, -0.59, -0.25), thick = 0.05, tilt = 0.8, fore = v(0, 0.077, -1.2),
	damage = 15, shot = 9, spread = 0.034, loose = 0.03, near = 22, far = 75, push = 2.6, impact = 17, plate = 8, past = 0.1, through = 1,
	loud = 123, kick = v(4.6, 4.4, 0.7), every = 0.75, life = 130, nose = 1, narrow = 54, up = 0.27,
}
Guns.all.rifle = {
	name = "rifle", ammo = "round762", holds = 5, works = "bolt",
	whole = v(0.0343, -0.0202, -0.8815),
	pieces = { { name = "rifle_frame", at = v(0, -0.0202, -0.8815) }, { name = "rifle_bolt", at = v(0.0562, 0.1797, -0.5366) }, { name = "rifle_cock", at = v(0.0092, 0.2365, -0.398) } },
	muzzle = v(0, 0.231, -2.765), port = v(0.02, 0.27, -0.56),
	sight = 0.309, eye = 1,
	along = v(0, 0.33, -0.944), way = v(-0.77, -0.6, -0.21), thick = 0.05, tilt = 0.8, fore = v(0, 0.075, -1.1),
	damage = 118, shot = 1, spread = 0.0016, loose = 0.03, near = 120, far = 400, push = 13, impact = 92, plate = 60, past = 0.6, through = 3,
	loud = 126, kick = v(4.2, 4.8, 0.9), every = 1.15, life = 150, nose = 1.1, narrow = 40, up = 0.33,
}

-- Three that nobody's deputy ever carried. A length of water pipe and a nail, on a bit of plank: somebody made it, and it
-- might even work
Guns.all.pipe38 = {
	name = "pipe38", ammo = "round38", holds = 1, works = "single",
	whole = v(0, 0.0162, -0.2728),
	pieces = { { name = "pipe38_frame", at = v(0, 0.0149, -0.206) }, { name = "pipe38_bar", at = v(0, 0.1718, -0.3711) } },
	muzzle = v(0, 0.198, -0.649), port = v(0, 0.198, -0.165), hinge = v(0, 0.11, -0.2893),
	sight = 0.262, eye = 1.36,
	along = v(0, 0.975, -0.222), way = v(0, -0.222, -0.975), thick = 0.05, low = 0.06, fore = nil,
	damage = 66, shot = 1, spread = 0.02, loose = 0.06, near = 14, far = 60, push = 6, impact = 34, plate = 14, past = 0.12, through = 1,
	loud = 123, kick = v(3.4, 6.4, 1.6), every = 0.35, life = 15, nose = 0.6, narrow = 54, up = 0.2,
	fickle = 0.07, breaks = true,
}
-- off a boat. It isn't for shooting anybody with, and it'll do it
Guns.all.flaregun = {
	name = "flaregun", ammo = "flare", holds = 1, works = "single",
	whole = v(0, 0.048, -0.2078),
	pieces = { { name = "flaregun_frame", at = v(0, 0.048, -0.1035) }, { name = "flaregun_bar", at = v(0, 0.1797, -0.3069) } },
	muzzle = v(0, 0.1943, -0.524), port = v(0, 0.1943, -0.172), hinge = v(0, 0.088, -0.2673),
	sight = 0.292, eye = 1.36,
	along = v(0, 0.966, -0.26), way = v(0, -0.26, -0.966), thick = 0.05, low = 0.06, fore = nil,
	damage = 30, shot = 1, spread = 0.012, loose = 0.035, near = 20, far = 60, push = 8, impact = 40, plate = 20, past = 0.4, through = 1,
	loud = 106, kick = v(2.4, 4.2, 1), every = 0.4, life = 70, nose = 0.6, narrow = 54, up = 0.2,
	most = 60, fire = 3.4, round = "shell12",
}
-- and a framing nailer some crew left on a job. It's quiet, there's any number of nails, and it'll put a board up
Guns.all.nailgun = {
	name = "nailgun", ammo = "nails", holds = 9, works = "strip",
	whole = v(0, 0.0334, -0.2536),
	pieces = { { name = "nailgun_frame", at = v(0, 0.0247, -0.2008) }, { name = "nailgun_tip", at = v(0, 0.2721, -0.4758) } },
	muzzle = v(0, 0.2237, -0.634), port = v(0.05, 0.2237, -0.5),
	sight = 0.4, eye = 1.36,
	along = v(0, 0.975, -0.222), way = v(0, -0.222, -0.975), thick = 0.055, low = 0.06, fore = nil,
	damage = 30, shot = 1, spread = 0.012, loose = 0.03, near = 18, far = 52, push = 1, impact = 14, plate = 7, past = 0.1, through = 1,
	loud = 85, kick = v(0.8, 1.2, 0.5), every = 0.34, life = 420, nose = 0.7, narrow = 56, up = 0.24,
	most = 62, lames = 0.16, fed = 9, round = "nailone",
}

-- On two pegs in the parlour at the Marsh place, since before the road was paved. It's fed by the gate in its side, from the same box
-- as a deputy's revolver, and there's nothing faster in the county that you hold with both hands
Guns.all.lever = {
	name = "lever", ammo = "round38", holds = 8, works = "lever",
	whole = v(0, 0.013, -0.6737),
	pieces = { { name = "lever_frame", at = v(0, -0.0059, -0.6737) }, { name = "lever_loop", at = v(0, -0.0702, -0.0338) }, { name = "lever_bolt", at = v(0, 0.2317, -0.4583) }, { name = "lever_ham", at = v(0, 0.2309, -0.131) } },
	muzzle = v(0, 0.1833, -2.354), port = v(0, 0.25, -0.44), hinge = v(0, 0.0367, -0.2713),
	sight = 0.253, eye = 1,
	along = v(0, 0.39, -0.92), way = v(-0.77, -0.59, -0.25), thick = 0.05, tilt = 0.8, fore = v(0, 0.075, -1.08),
	damage = 85, shot = 1, spread = 0.0036, loose = 0.03, near = 60, far = 240, push = 8, impact = 48, plate = 26, past = 0.3, through = 1,
	loud = 120, kick = v(2.8, 3.2, 0.7), every = 0.5, life = 200, nose = 0.9, narrow = 46, up = 0.24,
}
-- A plank, a leaf off a truck's spring, and fence wire. It takes the arrows a bow does and sends them harder, it'll stay
-- drawn as long as you like, and nobody hears it. Then you've to put your boot in it and haul
Guns.all.crossbow = {
	name = "crossbow", ammo = "arrows", holds = 1, works = "cross",
	whole = v(0, -0.0123, -0.5883),
	pieces = { { name = "crossbow_frame", at = v(0, -0.0123, -0.5883) } },
	muzzle = v(0, 0.186, -1.9), port = v(0, 0.1925, -0.6307),
	sight = 0.262, eye = 1,
	along = v(0, 0.39, -0.92), way = v(-0.77, -0.59, -0.25), thick = 0.05, tilt = 0.8, fore = v(0, 0.045, -1.05),
	damage = 90, shot = 1, spread = 0, loose = 0, near = 60, far = 240, push = 16, impact = 70, plate = 30, past = 0.3, through = 1,
	loud = 38, kick = v(0.9, 1.1, 0.4), every = 0.4, life = 60, nose = 0.9, narrow = 48, up = 0.26,
	breaks = true, round = "arrow", power = 1.3,
}

-- A condition belongs to the find, including when it changes hands. The
-- distinct item keys travel through the existing tool, chest and world saves.
Guns.factory = {"rifle", "gun12", "gun38"}
for _, name in Guns.factory do
	for _, fault in {"worn", "parts"} do
		local g = table.clone(Guns.all[name])
		g.pattern, g.fault, g.name = name, fault, fault.."_"..name
		Guns.all[g.name] = g
	end
end

-- The Hedger borrows the old shotgun grip and a single shell. No magazine.
local hedger = table.clone(Guns.all.gun12)
hedger.name, hedger.pattern, hedger.holds = "hedger", "gun12", 1
hedger.shot, hedger.damage, hedger.spread = 7, 14, .043
hedger.near, hedger.far, hedger.life, hedger.loud = 17, 60, 42, 125
hedger.up, hedger.every, hedger.nose = .33, 1.3, 1.15
Guns.all.hedger = hedger

-- Where the right wrist is on it; and it, from the wrist that's holding it
function Guns.wrist(g: Gun, side: string?): CFrame
	return Rig.grasp(side or "R", g.along * -(g.low or 0), g.along, g.way, g.thick, g.tilt)
end

-- One hand's enough for it. There's nothing to push anybody off with; but there's your other hand, and what that could hold
function Guns.small(name: string): boolean
	local g = Guns.all[name]
	return g ~= nil and g.fore == nil
end
-- Any two that work, one in each, unless there's two of them already
type Bagged = { name: string, mate: any }
function Guns.match(a: Bagged?, b: Bagged?): boolean
	return a ~= nil and b ~= nil and a ~= b and a.mate == nil and b.mate == nil and Guns.small(a.name) and Guns.small(b.name) and not Guns.all[a.name].fault and not Guns.all[b.name].fault
end
-- Whichever of what you've got would go with one of them, by where they are
function Guns.partners(slots: { [number]: Bagged }, at: number): { number }
	local out: { number } = {}
	for i, t in slots do
		if i ~= at and Guns.match(slots[at], t) then
			table.insert(out, i)
		end
	end
	return out
end
Guns.APART = 0.12 -- how long after the right one the left one goes
Guns.WIDE = 0.022 -- how much further they stray, with one in each hand and neither of them up to your eye
-- and what the other end of a big one's good for: how much further back it sends them, how much likelier it is to put them
-- down, and what it takes out of them
Guns.BUTT = { push = 1.3, luck = 0.2, damage = 12 }

-- What's in it, in one number: live ones, empties nobody's thrown out yet, how many good heaves it'll take to clear, and
-- whether the last thing it did was let you down
function Guns.load(live: number, spent: number, jam: number, rest: number): number
	return live + spent * 10 + jam * 100 + rest * 1000
end
function Guns.read(load: number?): (number, number, number, number)
	local x = math.max(0, (load or 0) // 1)
	return x % 10, x // 10 % 10, x // 100 % 10, x // 1000 % 10
end
-- and made sense of, whatever it was
function Guns.sane(g: Gun, load: number?): number
	local live, spent, jam, rest = Guns.read(if load == load then load else 0)
	live = math.min(live, g.holds)
	return Guns.load(live, math.min(spent, g.holds - live), math.min(jam, 4), math.min(rest, 1))
end

-- What happens the next time you pull the trigger. It's been decided already, by which gun it is and how many things
-- it's had done to it, so your own hands know at once and the server doesn't have to be asked
--   fire    what it's for
--   dud     a click. The round's no good
--   late    a click; and then, while you're looking at it, what it's for
--   stick   it goes off, and then it won't let go of the empty
--   bind    the cylinder won't come round
-- worn: 1 is new. rev: how many things have been done to it since you picked it up. The first pull of a strange gun is
-- good, and so's the one after it's let you down: even bad luck has a rest
function Guns.pull(g: Gun, worn: number, seed: number, rev: number, load: number): string
	local _, _, _, rest = Guns.read(load)
	if rest > 0 or rev == 0 or g.works == "cross" then
		return "fire"
	end
	local w = 1 - math.clamp(worn, 0, 1)
	local a, b = Hash.at(seed, rev, 1), Hash.at(seed, rev, 2)
	local dud, stuck = 0.012 + 0.16 * w ^ 1.6 + (g.fickle or 0), 0.004 + 0.17 * w ^ 2
	if g.works == "single" then
		stuck = 0 -- (there's nothing in there to stick)
	end
	if a < dud then
		return if b < 0.24 then "late" else "dud"
	elseif a < dud + stuck then
		return if g.works == "wheel" then "bind" else "stick"
	end
	return "fire"
end

-- What's in it once that's happened
function Guns.after(g: Gun, load: number, what: string, seed: number, rev: number): number
	local live, spent = Guns.read(load)
	if g.works == "cross" then
		return 0 -- (nothing left in it to throw out)
	end
	local wheel = g.works == "wheel" or g.works == "single"
	local heaves = 2 + math.floor(Hash.at(seed, rev, 3) * 2.99)
	if what == "bind" then
		return Guns.load(live, spent, heaves, 1)
	end
	live = math.max(0, live - 1)
	if wheel then
		return Guns.load(live, math.min(spent + 1, g.holds - live), 0, if what == "dud" then 1 else 0)
	end
	return Guns.load(live, 0, if what == "dud" then 1 elseif what == "stick" then heaves else 0, if what == "fire" then 0 else 1)
end

-- How long a round that's slow to catch takes about it
function Guns.late(seed: number, rev: number): number
	return 0.35 + 0.45 * Hash.at(seed, rev, 4)
end

-- How much of it's left after going that far
function Guns.reach(g: Gun, distance: number): number
	return 1 - 0.67 * math.clamp((distance - g.near) / (g.far - g.near), 0, 1)
end

function Guns.report(g: Gun, suppressed: boolean?): number
	return if suppressed and g.name == "gun38" then g.loud - 10 else g.loud
end

return Guns
