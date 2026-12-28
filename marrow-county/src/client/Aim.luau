--!strict
-- What a thumb or a stick's forgiven. A shot that's nearly right goes where you meant it to: as nearly right with the sights
-- up as from the hip. And with them up, they come round to whoever you're all but looking at and stay with them, a little
-- behind; a mouse needs none of that. Herd.lead leaves out cover, whoever's hidden, dogs and goats.
local Flight = require(game:GetService("ReplicatedStorage").Shared.ArrowFlight)
local Herd = require(script.Parent.Herd)
local Input = require(script.Parent.Input)
local Settings = require(script.Parent.Settings)

local Aim = {}
-- radians: with the sights up, and from the hip
local HELP: { [string]: { number } } = { touch = { .105, .105 }, pad = { .08, .08 }, keys = { 0, .03 } }
local SETTLE, WIDE = .34, .2 -- how long it takes the sights to come round as they go up, and from how far off
local STAY = .1 -- and how far off somebody they'll still stay with them

local on: any, bearing = nil, 0 -- who they're on, and which way that was

function Aim.strength(): number
	return if Settings.aimAssist then math.clamp(Settings.aimStrength,0,1) else 0
end

function Aim.shot(eye: Vector3, way: Vector3, raised: number, draw: number?): (Vector3, number)
	local strength = Aim.strength()
	if strength <= 0 then return way, 0 end
	local angles = HELP[Input.device]
	local cone = angles[2] + (angles[1]-angles[2])*raised
	if draw then cone = math.max(cone,angles[2]*.76) end
	if cone <= 0 then return way, 0 end
	local to = Herd.lead(eye,way,cone,not draw and raised > .5)
	if not to then return way, 0 end
	local delta = to-eye
	local want = if draw then Flight.aim(delta,draw) else delta.Unit
	if not want then return way, 0 end
	return way:Lerp(want,strength).Unit, strength
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end
local function yaw(d: Vector3): number
	return math.atan2(-d.X, -d.Z)
end

-- How much further round, and up, your head goes by itself this instant, with the sights that far up (0 to 1) and for that
-- long. thumb: how far you've turned it yourself. Yours always wins: it's never held on to somebody you're turning from
function Aim.follow(eye: Vector3, look: Vector3, raised: number, since: number, thumb: Vector2, dt: number): (number, number)
	local strength = Aim.strength()
	if strength <= 0 or raised <= 0 or Input.device == "keys" or dt <= 0 then
		on = nil
		return 0, 0
	end
	local settle = since < SETTLE
	local to, _, who = Herd.lead(eye, look, if settle then WIDE else STAY, true)
	if not to or not who then
		on = nil
		return 0, 0
	end
	local d, there = to - eye, yaw(who.pos - eye)
	local off = wrap(yaw(d) - yaw(look))
	local turn, tilt = 0, 0
	if settle then
		local k = 1 - math.exp(-dt * 13 * strength)
		turn, tilt = off * k, (math.asin(d.Unit.Y) - math.asin(math.clamp(look.Unit.Y, -1, 1))) * k
	else
		turn = off * (1 - math.exp(-dt * 2.4 * strength))
	end
	if on == who.id then
		-- they've moved, or you have
		turn += math.clamp(wrap(there - bearing), -2 * dt, 2 * dt) * .85 * strength
	end
	on, bearing = who.id, there
	if math.abs(thumb.X) > 0.0004 and thumb.X * turn > 0 then
		turn *= .2 -- (a thumb going right is a turn the other way, as these things are counted)
	end
	if math.abs(thumb.Y) > 0.0004 then
		tilt *= .2
	end
	return turn, tilt
end

return Aim
