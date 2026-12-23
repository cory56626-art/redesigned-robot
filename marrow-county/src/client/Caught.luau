--!strict
-- Something's got you by the ankle. You can go as far as your leg does. Pull away from it for long enough, any way you like, and
-- it can't keep hold; hit it and it lets go; stand there, and it'll have the foot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Wrack = require(Shared:WaitForChild("Wrack"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Haptics = require(script.Parent.Haptics)
local Input = require(script.Parent.Input)

local Caught = {
	by = nil :: number?, progress = 0, -- which one; and how near you are to getting loose
	tug = false, -- the context button's being held for it
}

local pull, sendIn, jerkIn = 0, 0, 0
local lost = 0
local where: (() -> Vector3?)? = nil

-- at: where your foot is, as long as it's got it
function Caught.seize(id: number, at: () -> Vector3?)
	Caught.by, Caught.progress, Caught.tug, where = id, 0, false, at
	pull, sendIn, jerkIn, lost = 0, 0, 0.1, 0
	Body.leash, Body.startled = at, 0.8
	local hand = at()
	local d = if hand then (hand - Body.feet) * Vector3.new(1, 0, 1) else Vector3.zero
	Body.vel *= 0.1
	Body.stumble(if d.Magnitude > 0.05 then d.Unit else -Body.heading(Body.yaw), 0.4)
	Body.dip(6)
	Ear.play("Grunt", nil, { vol = 1 })
	Haptics.play("hurt", 1)
end

function Caught.loose(how: string?)
	if not Caught.by then
		return
	end
	Caught.by, Caught.progress, Caught.tug, where = nil, 0, false, nil
	Body.leash = nil
	if how == "pulled" then
		-- all at once, with your weight still behind it
		local m = Input.move
		local f = Body.heading(Body.yaw)
		local d = f * m.Y + Vector3.new(-f.Z, 0, f.X) * m.X
		Body.stumble(if d.Magnitude > 0.1 then d.Unit else -f, 0.9)
		Ear.play("WeedHeave", nil, { vol = 0.6, pitch = 1.2 })
	end
	Haptics.play("land", 0.8)
end

function Caught.step(dt: number)
	if not Caught.by then
		return
	end
	if not Body.alive or not where or where() == nil then
		lost += dt
		if lost > 0.4 or not Body.alive then
			Caught.loose()
		end
		return
	end
	lost = 0
	local k = if Caught.tug then 1 elseif Body.frozen > 0 or not Input.enabled then 0 else math.min(1, Input.move.Magnitude)
	Caught.tug = false
	Body.strain_ = k
	if k > 0.15 then
		pull += dt * (0.35 + 0.65 * k)
		sendIn -= dt
		if sendIn <= 0 then
			sendIn = 0.16
			Net.Act:FireServer("wrench", k)
		end
		jerkIn -= dt * (0.6 + 0.4 * k)
		if jerkIn <= 0 then
			-- it gives a bit, and takes it back
			jerkIn = 0.38 + 0.14 * math.random()
			Body.jolt(-0.7 - 0.5 * math.random(), (math.random() - 0.5) * 1.4, (math.random() - 0.5) * 2.2)
			Body.dip(1.6)
			Ear.play(if math.random() < 0.5 then "Cloth" else "WeedDrag", Body.feet, { vol = 0.7 })
			Haptics.play("drag", 0.5 + 0.5 * k)
			if math.random() < 0.35 then
				Ear.play("Grunt", nil, { vol = 0.6 })
			end
			Body.strain = math.max(Body.strain, 0.6)
			Body.effort = math.min(1, Body.effort + 0.05)
		end
	end
	Caught.progress = math.clamp(pull / Wrack.PULL, 0.02, 0.97)
end

return Caught
