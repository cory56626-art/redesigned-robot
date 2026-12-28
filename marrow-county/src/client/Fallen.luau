--!strict
-- On the floor, with a friend still on their feet somewhere. You can lie still and quiet until whatever did it loses
-- interest, drag yourself along by the arms, or shout, and have them come to you instead of to whoever's coming for you.
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Input = require(script.Parent.Input)
local Touch = require(script.Parent.Touch)

local Fallen = { left = 0, since = 0, LIFT = 3.2 } -- LIFT: how long it takes to get somebody up; the server's figure too

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local PULL = 0.95 -- seconds from one arm going out to the other
local OUT = 2.45 -- how far ahead a hand goes down
local REST = { L = 1.6, R = 1.8 } -- and where they are when you're not going anywhere
local clock, pull, hauling = 0, 0, false
local side = "R"
local planted: { [string]: CFrame } = {}
local shoutAt, beatAt = -9, 0

-- a palm on whatever's in front of you, near enough an arm's length off
local function plant(which: string, out: number)
	local f = Body.heading(Body.yaw)
	local r = Vector3.new(-f.Z, 0, f.X)
	local at = Body.feet + f * out + r * (if which == "R" then 0.58 else -0.58)
	local hit = Body.cast(at + UP * 1.2, -UP * 2.6)
	local wall = Body.cast(Body.feet + UP * 0.5, (at - Body.feet) * FLAT)
	if wall then
		at = wall.Position + wall.Normal * 0.15
		hit = Body.cast(at + UP * 0.6, -UP * 2)
	end
	local on, n = if hit then hit.Position else at, if hit then hit.Normal else UP
	planted[which] = Hands.palm(which, on, n, f + r * (if which == "R" then -0.12 else 0.12))
end

local function reach(which: string, time: number)
	Hands.reach(which, "crawl", function()
		return planted[which]
	end, "splay", time, 0.4)
end

function Fallen.start(secs: number)
	Fallen.left, Fallen.since = secs, 0
	pull, hauling = 0, false
	Body.fall()
	Hands.swing, Hands.bend = nil, nil
	Hands.light = false
	Hands.equip("")
	Touch.fallen = true
	Touch.letGo("breath")
	plant("L", REST.L)
	plant("R", REST.R)
	Ear.play("Pain", nil, { vol = 1 })
	Ear.play("BodyFall", nil, { vol = 0.9, delay = 0.35 })
	Haptics.play("slam", 1)
end

-- back on your feet, or past helping
function Fallen.stop()
	if not Body.fallen then
		Touch.fallen = false
		return
	end
	Body.fallen, Body.lifted, Body.haul = false, 0, 0
	Body.crouched = false
	Touch.fallen = false
	Hands.letGo("crawl")
end

-- What the buttons do from down there
function Fallen.act(on: { [string]: boolean })
	if on.use and clock - shoutAt > 1.7 then
		shoutAt = clock
		Ear.play("Pain", nil, { vol = 1.2, pitch = 1.1 })
		Body.noise("voice", 74, 0.2)
		Body.effort = math.min(1.2, Body.effort + 0.12)
		Body.jolt(0.8, 0, 0)
		Haptics.play("press", 1)
	end
end

function Fallen.step(dt: number)
	clock += dt
	if not Body.fallen or not Body.alive then
		return
	end
	Fallen.since += dt
	local model = Body.model
	local left = model and model:GetAttribute("Down") :: number?
	if left then
		Fallen.left = left
	end
	-- somebody has you by the shoulders
	local helped = model ~= nil and model:GetAttribute("Helped") ~= nil
	Body.lifted = if helped then math.min(1, Body.lifted + dt / (Fallen.LIFT * (((model :: Model):GetAttribute("Quick") or 1) :: number))) else math.max(0, Body.lifted - dt * 2)
	-- your own heart, and slower as it goes
	beatAt -= dt
	if beatAt <= 0 then
		beatAt = 0.75 + 0.6 * (1 - math.clamp(Fallen.left / 20, 0, 1))
		Haptics.play("heart", 0.6)
	end

	-- an arm out, and the rest of you dragged up to it
	local go = Input.move.Magnitude > 0.2 and Input.enabled and not helped and Fallen.since > 0.7
	if go or pull % 1 > 0.05 then
		local before = math.floor(pull)
		pull += dt / PULL
		if not hauling or math.floor(pull) > before then
			hauling = true
			if not go then
				pull = 0
			else
				side = if side == "R" then "L" else "R"
				plant(side, OUT)
				reach(side, 0.24)
				Ear.play("Cloth", nil, { vol = 0.9 })
				Ear.play(Body.surface.step, nil, { vol = 0.4, pitch = 0.8, delay = 0.26 })
				if math.random() < 0.3 then
					Ear.play("Grunt", nil, { vol = 0.35, delay = 0.2 })
				end
				Haptics.play("drag", 0.6)
				Body.noise("body", 45, 0.35)
				Body.effort = math.min(1.2, Body.effort + 0.045)
				Body.jolt(-0.25, if side == "R" then -0.3 else 0.3, if side == "R" then -0.5 else 0.5)
				Fx.drip(Body.feet + Vector3.new(math.random() - 0.5, 0.6, math.random() - 0.5))
			end
		end
		local u = pull % 1
		Body.haul = if go and u > 0.22 then math.sin(math.pi * (u - 0.22) / 0.78) else 0
	else
		Body.haul, hauling = 0, false
		-- propped on both hands, nearer in
		for _, k in { "L", "R" } do
			local p = planted[k]
			local ahead = if p then ((p.Position - Body.feet) * FLAT):Dot(Body.heading(Body.yaw)) else 0
			if not p or math.abs(ahead - REST[k]) > 0.55 then
				plant(k, REST[k])
			end
		end
	end
	reach("L", 0.26)
	reach("R", 0.26)
end

return Fallen
