--!strict
-- Right behind one that hasn't noticed: the big button ends it. One arm goes round it, and then whatever's in the other hand.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Moves = require(Shared:WaitForChild("Moves"))
local Net = require(Shared:WaitForChild("Net"))
local Learned = require(script.Parent.Learned)
local Body = require(script.Parent.Body)
local Caught = require(script.Parent.Caught)
local Ear = require(script.Parent.Ear)
local Gun = require(script.Parent.Gun)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Herd = require(script.Parent.Herd)
local Input = require(script.Parent.Input)
local Touch = require(script.Parent.Touch)

local Takedown = {
	mark = nil :: number?, -- the one you could do that to, right now
	busy = nil :: number?, -- and the one you're doing it to
	done = 0,
}

local FLAT, UP, pi = Vector3.new(1, 0, 1), Vector3.yAxis, math.pi
local clock, look, t = 0, 0, 0
local take: Moves.Take? = nil
local landed = false
local low = false -- you were down on your haunches when it started, and will be again
local under = false -- it's the one you've to get down underneath

local function able(): boolean
	return Body.alive and not Body.fallen and not Body.bed and not Body.climb and not Body.ladder and not Body.swimming and Body.grounded and Body.afloat < 0.3 and Body.gripped <= 0
		and not Caught.by and Hands.up > 0.6 and not Hands.stomping and Hands.shoving == 0 and not Hands.flare and not Gun.up and not Body.locked and Input.enabled
end

local function letGo()
	Takedown.busy, Hands.ending = nil, nil
	if low then
		low, Body.crouched = false, Body.alive
	elseif under then
		Body.crouched = false
	end
	under = false
	Hands.letGo("neck")
end

-- It's got away from you, or it was never yours to take
function Takedown.slipped(id: number)
	if Takedown.busy == id and not landed then
		letGo()
	end
end

-- The big button, with one of them there for the taking. False if there isn't
function Takedown.press(): boolean
	local id = Takedown.mark
	local how = Moves.take(Hands.item)
	if Takedown.busy then
		return true
	elseif not id or not how or not able() or (Hands.swing and Hands.swing.phase == "strike") or not Herd.behind(id, how.close + 0.4) then
		return false
	end
	how.secs *= Learned.sum.neck
	Takedown.busy, Takedown.mark, take, t, landed = id, nil, how, 0, false
	Hands.swing = nil
	-- up off your haunches for it: it's no good trying that from down there
	local o = Herd.all[id]
	under = o ~= nil and o.kind == "bellwether"
	low, Body.crouched = Body.crouched, under
	Hands.ending = { t = 0, secs = how.secs, stab = how.stab, long = Hands.item.thrust == true, bare = Hands.name == "" }
	Body.effort = math.min(1.2, Body.effort + 0.06)
	Ear.play("Cloth", nil, { vol = 0.5 })
	Haptics.play("press", 0.8)
	Net.Act:FireServer("neck", id)
	local function round(side: string, across: number): () -> CFrame
		return function(): CFrame
			-- over its shoulder, and across the front of it
			local neck, face = Herd.nape(id)
			local right = face:Cross(UP)
			return Hands.palm(side, neck + face * 0.42 - UP * 0.1 + right * across, face, right * (if side == "L" then 1 else -1) + UP * 0.25)
		end
	end
	if not Hands.item.thrust then
		Hands.reach("L", "neck", round("L", 0.1), "grip", 0.16, how.secs + 0.08)
	end
	if Hands.name == "" then
		Hands.reach("R", "neck", round("R", -0.12), "grip", 0.22, how.secs + 0.08)
	end
	return true
end

function Takedown.step(dt: number)
	clock += dt
	local id = Takedown.busy
	local e = Hands.ending
	if id and take and e then
		t += dt
		e.t = t
		local neck, face, dead = Herd.nape(id)
		if not landed and (dead or not able() or (neck - Body.feet).Magnitude > 9) then
			letGo()
			return
		end
		if not landed then
			-- close up behind it, and square to it
			Input.pace = math.min(Input.pace, 0.25)
			local to = (neck - face * take.off - Body.feet) * FLAT
			if to.Magnitude > 0.15 then
				Body.push += to.Unit * math.min(to.Magnitude * 60, 70) * dt
			end
			local d = (neck - Body.cf.Position)
			local yaw = math.atan2(-d.X, -d.Z)
			local k = math.min(1, dt * 9)
			Body.yaw += ((yaw - Body.yaw + pi) % (2 * pi) - pi) * k
			Body.pitch += (math.clamp(math.atan2(d.Y - 0.35, (d * FLAT).Magnitude), -0.7, 0.4) - Body.pitch) * k
			if t >= take.secs then
				landed = true
				Takedown.done += 1
				Herd.finish(id, take.edge, take.stab)
				Body.jolt(-0.5, 0.25, 0.2)
				Haptics.play("hit", 1)
				if not take.edge then
					Body.noise("hit", if Hands.name == "" then 38 else 44, 0.2, neck)
				end
			end
		elseif t > take.secs + 0.36 then
			letGo()
		end
		Touch.useLabel = ""
		return
	end
	look -= dt
	if look <= 0 then
		look = 0.08
		local how = Moves.take(Hands.item)
		Takedown.mark = if how and able() and Body.speed < 9 then Herd.unwary(Body.cf.Position, Body.cf.LookVector, how.close) else nil
	end
	if Takedown.mark then
		local o = Herd.all[Takedown.mark]
		Touch.useLabel, Touch.held = if o and o.kind == "bellwether" then "HUSH IT" else "END IT", true
	end
end

return Takedown
