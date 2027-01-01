--!strict
-- The boat in the shed on the Slip. Somebody at Gannet's had got her frame up, and a sheet of what she still wanted chalked on
-- the wall, and then there wasn't anybody. Eighteen foot, and she'll carry four: what goes on her and where, how she sits in
-- the water, and where you sit in her. Both sides work it out from here, so she's in the one place for everybody.
--
-- Her own frame: x across, y up from the bottom of her keel, and the bow's away down -z.
local Shared = script.Parent
local County = require(Shared.County)
local Items = require(Shared.Items)
local Land = require(Shared.Land)

local Hull = {
	LONG = 18, WIDE = 5.9, -- between the posts, and across the middle of her
	DRAFT = 0.48, FLOOR = 0.95, SEAT = 1.72, SIDE = 2.45, -- how much water she wants; and her floor, her seats and the top of her side, off the keel
	EASY = 3.6, FAST = 11, ROW = 4, BACK = 2.2, -- studs a second: left to herself, asked for more, what each oar's worth, and backwards
	CRACKS = 6, EACH = 0.11, -- how many planks can go, and how much slower each one makes her
	KNOCK = 5, -- how fast she's got to be going for it to matter what she hit
	PLACES = 12, -- squares in the hold
	AWAY = 90, -- how far off she's got to be before it's worth hauling her home
	SLIP = 402, -- what the slip runs down the middle of
	QUAY = 7.05,
}

export type Fit = { [string]: number }
export type Cost = { name: string, count: number }
-- verb, label: what the button says; line: what it says on the wall; n: how many there are to do; cost: for each of them;
-- secs: how long each takes; tool: a tool that goes into it, and isn't a supply
export type Job = { key: string, verb: string, label: string, line: string, n: number, cost: { Cost }, secs: number, tool: string?, hammer: boolean? }

Hull.JOBS = {
	{ key = "planks", verb = "NAIL ON", label = "PLANK", line = "12 PLANKS, 24 NAILS", n = 12, cost = { { name = "plank", count = 1 }, { name = "nails", count = 2 } }, secs = 1.5, hammer = true },
	{ key = "tar", verb = "TAR HER", label = "TIN", line = "3 TINS OF TAR", n = 3, cost = { { name = "tar", count = 1 } }, secs = 2.2 },
	{ key = "oars", verb = "STOW", label = "OAR", line = "2 OARS", n = 2, cost = { { name = "oar", count = 1 } }, secs = 1 },
	{ key = "mast", verb = "STEP THE MAST", label = "", line = "A LONG POLE FOR A MAST", n = 1, cost = {}, secs = 2.6, tool = "pole" },
	{ key = "sail", verb = "BEND ON THE SAIL", label = "", line = "SAILCLOTH", n = 1, cost = { { name = "sailcloth", count = 1 } }, secs = 2.6 },
	{ key = "rope", verb = "RIG", label = "CORD", line = "8 CORD", n = 8, cost = { { name = "cord", count = 1 } }, secs = 0.9 },
	{ key = "lamp", verb = "HANG A LAMP", label = "", line = "A LAMP: TIN, BOTTLE, OIL", n = 1, cost = { { name = "metal", count = 1 }, { name = "bottle", count = 1 }, { name = "lampoil", count = 1 } }, secs = 2.2 },
} :: { Job }
Hull.by = {} :: { [string]: Job }
for _, j in Hull.JOBS do
	Hull.by[j.key] = j
end

-- Where each of them goes: the middle of the bottom of it
Hull.PARTS = {
	frame = { mesh = "boat_frame", at = Vector3.new(0.001, -0.011, -0.505) }, hull = { mesh = "boat_hull", at = Vector3.new(-0.003, -0.011, -0.505) },
	tiller = { mesh = "boat_tiller", at = Vector3.new(0, -0.05, -0.582) }, mast = { mesh = "boat_mast", at = Vector3.new(0, -0.001, -1.398) },
	furl = { mesh = "boat_furl", at = Vector3.new(0, -0.06, -0.009) }, sail = { mesh = "boat_sail", at = Vector3.new(0, -10.42, 2.266) },
	lamp = { mesh = "boat_lamp", at = Vector3.new(0.007, 0, -0.405) }, oar = { mesh = "oar", at = Vector3.new(0, 0, -0.001) },
} :: { [string]: { mesh: string, at: Vector3 } }
Hull.PLANKS = {
	Vector3.new(-1.919, 1.271, 4.631), Vector3.new(1.919, 1.271, 4.631), Vector3.new(-1.249, 1.271, -4.902), Vector3.new(1.249, 1.271, -4.902),
	Vector3.new(-2.168, 1.656, 4.667), Vector3.new(2.168, 1.656, 4.667), Vector3.new(-1.38, 1.656, -5.006), Vector3.new(1.38, 1.656, -5.006),
	Vector3.new(-2.391, 2.04, 4.704), Vector3.new(2.391, 2.04, 4.704), Vector3.new(-1.498, 2.04, -5.11), Vector3.new(1.498, 2.04, -5.11),
} :: { Vector3 }
Hull.STRAKE = 4 -- this many to a tin of tar
Hull.STEP = Vector3.new(0, 0.95, -3.3) -- what the mast stands in
Hull.YARD = 11.6 -- how high the sail's hauled to, off the step
Hull.STERN = Vector3.new(0, 2.35, 9.05) -- where the lamp's hung
Hull.TILLER = CFrame.new(0, 0.1, 9.07) * CFrame.Angles(0.1705, 0, 0) -- what the rudder turns on: it leans, the way the back of her does
Hull.NAME = CFrame.new(0, 2.06, 9.36) * CFrame.Angles(0.1705, 0, 0) -- and where it's painted
Hull.POST = Vector3.new(0, 3.3, -8.9)
Hull.HOLD = Vector3.new(0, 1.55, 4.25)
Hull.OARLOCK = Vector3.new(2.72, 2.5, 0.4)

-- Who sits where. 1: her tiller, and everything that wants doing if there's only you. 2, 3: amidships, and there's oars. 4: the bow
export type Seat = { name: string, at: Vector3, out: number }
Hull.SEATS = {
	{ name = "THE TILLER", at = Vector3.new(0.75, 1.72, 6.9), out = 1 }, { name = "THE OARS", at = Vector3.new(0, 1.72, 1.7), out = -1 },
	{ name = "THE FRONT SEAT", at = Vector3.new(0, 1.72, -1.5), out = 1 }, { name = "THE BOW", at = Vector3.new(0, 1.72, -5.3), out = -1 },
} :: { Seat }
Hull.HELM, Hull.OARS = 1, 2
Hull.DOGS = { Vector3.new(1.05, 0.95, -3.5), Vector3.new(-1.05, 0.95, -3.5) } -- either side of the mast

-- What's been done ------------------------------------------------------------------------------------------------------------

function Hull.whole(): Fit
	local f = {}
	for _, j in Hull.JOBS do
		f[j.key] = j.n
	end
	return f
end

function Hull.fresh(): Fit
	local f = {}
	for _, j in Hull.JOBS do
		f[j.key] = 0
	end
	return f
end

function Hull.finished(fit: Fit): boolean
	for _, j in Hull.JOBS do
		if (fit[j.key] or 0) < j.n then
			return false
		end
	end
	return true
end

-- as it goes over the wire, and back
function Hull.pack(fit: Fit): string
	local out = {}
	for i, j in Hull.JOBS do
		out[i] = tostring(fit[j.key] or 0)
	end
	return table.concat(out, ",")
end
function Hull.unpack(s: any): Fit
	local f = Hull.fresh()
	local i = 0
	for n in string.gmatch(if type(s) == "string" then s else "", "%d+") do
		i += 1
		local j = Hull.JOBS[i]
		if j then
			f[j.key] = math.min(j.n, tonumber(n) or 0)
		end
	end
	return f
end

type Carried = any -- their slots, by number: { name = ... }
-- Something to drive a nail with, out of what they've got on them: which
function Hull.hammer(tools: Carried, hand: number?): number?
	local best: number?, good = nil, 0
	for i, t in tools do
		local item = Items.all[t.name]
		local n = if item then (item.nails or 0) + (if i == hand then 1 else 0) else 0
		if item and item.nails and n > good then
			best, good = i, n
		end
	end
	return best
end
function Hull.carrying(tools: Carried, name: string): number?
	for i, t in tools do
		if t.name == name then
			return i
		end
	end
	return nil
end

-- What's in the way of doing one more of something: nothing, if there's nothing. What it's short of, and how many
function Hull.short(job: Job, fit: Fit, counts: { [string]: number }, tools: Carried): (string?, number)
	if (fit[job.key] or 0) >= job.n then
		return "done", 0
	end
	for _, c in job.cost do
		local have = Items.have(counts, c.name)
		if have < c.count then
			return c.name, c.count - have
		end
	end
	if job.tool and not Hull.carrying(tools, job.tool) then
		return job.tool, 1
	elseif job.hammer and not Hull.hammer(tools) then
		return "hammer", 1
	end
	return nil, 0
end

-- The next thing they could do with what they've got
function Hull.next(fit: Fit, counts: { [string]: number }, tools: Carried): Job?
	for _, j in Hull.JOBS do
		if not Hull.short(j, fit, counts, tools) then
			return j
		end
	end
	return nil
end

-- Everything she still wants, in so many words
function Hull.wants(fit: Fit): { Cost }
	local out: { Cost } = {}
	for _, j in Hull.JOBS do
		local left = j.n - (fit[j.key] or 0)
		if left > 0 then
			for _, c in j.cost do
				table.insert(out, { name = c.name, count = c.count * left })
			end
			if j.tool then
				table.insert(out, { name = j.tool, count = left })
			end
		end
	end
	return out
end

-- On the water -------------------------------------------------------------------------------------------------------------------

local max, clamp, sin, cos = math.max, math.clamp, math.sin, math.cos

local River = County.land() == "ellery"

-- What she runs on, from the shed to the water: the floor of it, the quay, and the rails down the slip
local function run(z: number): number
	if z < 290 then
		return Hull.QUAY + 0.65
	elseif z < 296 then
		return Hull.QUAY + 0.65 - (z - 290) / 6 * 0.45
	end
	return 7.35 - (z - 295) * 0.1598
end

function Hull.ground(x: number, z: number): number
	local h = Land.height(x, z)
	if River then
		return h
	elseif z > 258 and z < 351 and math.abs(x - Hull.SLIP) < (if z < 290 then 11 else 6.8) then
		return max(h, run(z) - 0.25)
	elseif x < 308 and z < 345 then
		-- (the creek's not for the likes of her: there's a bar across the mouth of it, as far as she's concerned)
		return max(h, math.min(3.4, 3.4 - (x - 290) * 0.34))
	end
	return h
end

-- Which way she's pointing
function Hull.ahead(yaw: number): Vector3
	return Vector3.new(-sin(yaw), 0, -cos(yaw))
end

-- How she sits: afloat, or on the bottom, and how much of each (1 is afloat)
function Hull.ride(x: number, z: number, yaw: number, sea: number): (CFrame, number)
	local a = Hull.ahead(yaw)
	local bow, mid, stern = Hull.ground(x + a.X * 7.4, z + a.Z * 7.4), Hull.ground(x, z), Hull.ground(x - a.X * 7.4, z - a.Z * 7.4)
	local low = max(mid, (bow + stern) / 2)
	local float = sea - Hull.DRAFT
	local k = clamp((float - low) / 0.45 + 0.25, 0, 1)
	k = k * k * (3 - 2 * k)
	local pitch = math.atan2(bow - stern, 14.8) * (1 - k)
	-- (on the flat she goes over on to one side of her, a very little)
	local lie = 0.045 * (1 - k) * clamp(1 - math.abs(pitch) * 20, 0, 1)
	return CFrame.new(x, max(low, float), z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, lie), k
end

-- Up on her blocks in the shed, with her bow to the door
Hull.STOCKS = CFrame.new(Hull.SLIP, 9.01, 273.6) * CFrame.Angles(0, math.pi, 0)
Hull.DOWN = 78.4 -- and how far it is from there to where the slip lets go of her

-- That long after somebody's knocked the blocks out: how far she's gone, and how fast she's going
function Hull.slid(t: number): (number, number)
	t = max(0, t - 0.4)
	if t < 3.2 then
		return 2.5 * t * t, 5 * t
	end
	return 25.6 + 16 * (t - 3.2), 16
end

-- and where that has her
function Hull.going(t: number, sea: number): CFrame
	local far = Hull.slid(t)
	local z = Hull.STOCKS.Z + far
	local bow, stern = run(z + 7), run(z - 7)
	local drop = clamp(t / 0.34, 0, 1)
	local y = (bow + stern) / 2
	local cf = CFrame.new(Hull.SLIP, y + (Hull.STOCKS.Y - y) * (1 - drop * drop), z) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.atan2(bow - stern, 14), 0, 0)
	local k = clamp((z - 330) / 22, 0, 1)
	return if k > 0 then cf:Lerp((Hull.ride(Hull.SLIP, z, math.pi, sea)), k * k * (3 - 2 * k)) else cf
end

-- Where she is, whichever of those it is. gone: when she went down the slip
function Hull.place(phase: string, x: number, z: number, yaw: number, since: number, sea: number): CFrame
	if phase == "out" then
		return (Hull.ride(x, z, yaw, sea))
	end
	return if phase == "going" then Hull.going(since, sea) else Hull.STOCKS
end

-- How much less water there is than she wants, at the worst place along her. Nothing or less, and she's clear
local KEEL = { Vector3.new(0, 0, -8.6), Vector3.new(-1.8, 0, -4.5), Vector3.new(1.8, 0, -4.5), Vector3.zero, Vector3.new(-2.4, 0, 4.5), Vector3.new(2.4, 0, 4.5), Vector3.new(0, 0, 8.6) }
function Hull.shoal(x: number, z: number, yaw: number, sea: number): number
	local s, c = sin(yaw), cos(yaw)
	local worst = -1e9
	for _, p in KEEL do
		worst = max(worst, Hull.ground(x + p.X * c + p.Z * s, z - p.X * s + p.Z * c) + Hull.DRAFT - sea)
	end
	return worst
end

-- How much of the weather there is out there (0 to 1): past the buoy it closes in
function Hull.fog(x: number, z: number): number
	if River then
		-- (at Ellery it's down the river, the way you came)
		local u = clamp((z - 1086) / 62, 0, 1)
		return u * u * (3 - 2 * u)
	end
	local out = max((z - 548) / 62, max(0, z - 380) / 120 * (x - 690) / 45, max(0, z - 420) / 110 * (262 - x) / 40)
	local k = clamp(out, 0, 1)
	return k * k * (3 - 2 * k)
end
-- and where there's nothing else to see, and where you'd come out of it
Hull.LOST = 0.995
Hull.OUT = if River then { x = 22, z = 1070, yaw = -0.36 } else { x = 446, z = 586, yaw = 0 }
Hull.SLACK = { x = Hull.SLIP, z = Hull.STOCKS.Z + Hull.DOWN, yaw = math.pi } -- and where she lies, at the foot of the slip at home

-- It never lifts off that river. How far you can see up it, in studs, from the water: so far; and nearly double, if there's
-- somebody in the boat with a light up. By the landing there's hardly any of it
Hull.SEE, Hull.LIT = 48, 88
function Hull.sight(x: number, z: number, lit: boolean): number
	if not River then
		return 1e3
	end
	local clear = clamp((170 - z) / 130, 0, 1) * clamp((z + 260) / 120, 0.2, 1)
	return (if lit then Hull.LIT else Hull.SEE) * (1 + 3 * clear * clear)
end

-- What's written down about her -----------------------------------------------------------------------------------------------------

export type Kept = { fit: Fit, name: string, cracks: number, hold: { any }, at: { number }? }

-- Whatever it was, made whole
function Hull.tidy(old: any): Kept?
	if type(old) ~= "table" then
		return nil
	end
	local fit = Hull.fresh()
	local f = if type(old.fit) == "table" then old.fit else {}
	for _, j in Hull.JOBS do
		local n = f[j.key]
		fit[j.key] = if type(n) == "number" and n == n then clamp(math.floor(n), 0, j.n) else 0
	end
	local at: { number }? = nil
	if type(old.at) == "table" and #old.at == 3 then
		at = {}
		for i = 1, 3 do
			local v = old.at[i]
			if type(v) ~= "number" or v ~= v or math.abs(v) > 1e4 then
				at = nil
				break
			end
			(at :: { number })[i] = v
		end
	end
	return {
		fit = fit, name = if type(old.name) == "string" then string.sub(old.name, 1, 40) else "",
		cracks = if type(old.cracks) == "number" and old.cracks == old.cracks then clamp(math.floor(old.cracks), 0, Hull.CRACKS) else 0,
		hold = if type(old.hold) == "table" then old.hold else {}, at = if Hull.finished(fit) then at else nil,
	}
end

return Hull
