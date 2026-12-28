--!strict
-- Breathing, properly. It speeds up with effort, falls in with your feet when you run, smokes in the cold, and can be
-- heard. Holding it makes you silent for as long as you can stand it, and then it gives you away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Hash = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Hash"))
local Learned = require(script.Parent.Learned)
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Haptics = require(script.Parent.Haptics)
local Input = require(script.Parent.Input)
local Touch = require(script.Parent.Touch)
local Worn = require(script.Parent.Worn)

local Breath = { air = 1, holding = false, exhaled = Instance.new("BindableEvent"), cold = 0.6, spent = 0, pulse = 1.1, beat = 0 } -- pulse: beats a second; beat: how far it is from the last to the next

local phase, out = 0, false
local heart = 0
local since = 0 -- since the last gasp
local hunger, chatter = 30, 12

local function level(e: number): number
	return math.clamp(math.floor(e * 3.4), 0, 3)
end

function Breath.gasp()
	Breath.holding = false
	Body.held = false
	since = 0
	Ear.play("Gasp", nil, { vol = 0.95 })
	Body.noise("gasp", 62, 0.05)
	Body.effort = math.min(1.2, math.max(Body.effort, 0.72))
	Body.jolt(1.1, 0, 0)
	Haptics.play("hurt", 0.4)
	phase, out = 0.5, true
	Breath.spent = 1.6
end

function Breath.step(dt: number)
	if not Body.alive then
		Body.held = false
		return
	end
	local v = Body.speed
	local e = Body.effort
	since += dt
	-- what this costs, and how fast it comes back
	local fed = 0.45 + 0.55 * math.clamp(math.min(Body.food, Body.water_) * 3, 0, 1)
	if Body.swimming then
		-- and there's nowhere to stop for a rest
		e += dt * (if v > 5.4 then 1 / 15 elseif v > 1 then 1 / 60 else -1 / 25) * (1 + Body.cold)
	elseif Body.sprinting and v > 11 then
		e += dt / 13.5 * (1 + 0.4 * (1 - fed)) * (1 + 0.15 * Worn.sum.weight * Learned.sum.load) * Learned.sum.run -- (all of it's got to come with you)
	elseif v > 8.5 then
		e += (0.42 - e) * dt * 0.09
	elseif Body.strain > 0 then
		-- not while you're still throwing yourself at something
		Body.strain -= dt
	elseif v > 1.5 then
		e -= dt / 15 * fed * Learned.sum.wind
	else
		e -= dt / 8.5 * fed * (if Body.crouched then 1.15 else 1) * Learned.sum.wind
	end
	if Body.brace > 0 then
		e += dt * 0.04 * Body.brace
	end
	Body.effort = math.clamp(e, 0, 1.2)

	-- holding it
	local want = Input.down.breath == true and Breath.spent <= 0 and Body.climb == nil and not Body.swimming
	Breath.spent = math.max(0, Breath.spent - dt)
	if want and not Breath.holding then
		Breath.holding = true
		Ear.play("In" .. level(Body.effort), nil, { vol = 0.35 })
	elseif not want and Breath.holding then
		Breath.holding = false
		-- let go early and you can let it out slowly
		if Breath.air < 0.35 then
			Breath.gasp()
		else
			Ear.play("Out0", nil, { vol = 0.4 })
			Body.noise("breath", 30, 0)
			phase, out = 0, false
		end
	end
	if Breath.holding then
		local lungs = 18 * Learned.sum.lungs * (1 - 0.72 * math.min(1, Body.effort)) * (1 - 0.3 * Body.pain)
		Breath.air -= dt / math.max(lungs, 2.5) * (if v > 2 then 1.6 else 1)
		if Breath.air <= 0 then
			Breath.air = 0
			Touch.letGo("breath")
			Input.release("breath")
			Breath.gasp()
		end
	else
		Breath.air = math.min(1, Breath.air + dt / 5)
	end
	Body.held = Breath.holding

	-- in and out
	if not Breath.holding then
		local rate = 0.22 + 0.72 * math.min(1, Body.effort) + 0.12 * Body.pain
		if v > 9 then
			-- two steps in, two steps out
			local long = 1.3 + 0.255 * v
			rate = rate * 0.3 + v / long / 4 * 0.7
		end
		phase += dt * rate
		local e2 = Body.effort
		local n = level(e2)
		if not out and phase >= 0.45 then
			out = true
			local vol = 0.1 + 0.75 * math.min(1, e2) ^ 1.25 + 0.2 * Body.pain
			local cold = e2 < 0.35 and Breath.cold > 0.5
			Ear.play(if cold then "OutCold" else "Out" .. n, nil, { vol = vol, pitch = 0.97 + 0.05 * Hash.wander(os.clock(), 2) })
			-- this is the sound that gives you away
			Body.noise("breath", 24 + 27 * math.min(1, e2) + 5 * Body.pain - (if Body.fallen then 8 else 0), 0); -- into the ground, if you're lying on it
			(Breath.exhaled :: BindableEvent):Fire(math.min(1, 0.3 + e2))
		elseif phase >= 1 then
			phase -= 1
			out = false
			local vol = 0.08 + 0.6 * math.min(1, e2) ^ 1.3 + 0.15 * Body.pain
			if e2 > 0.12 or Breath.cold > 0.5 then
				Ear.play(if e2 < 0.35 and Breath.cold > 0.5 then "InCold" else "In" .. n, nil, { vol = vol })
			end
		end
		Body.breath = phase * 6.283 - 1.2
	else
		Body.breath += (1.57 - Body.breath % 6.283) * dt * 2
	end

	-- the heart: heard when it's hard at work, when you're hurt, or when everything else goes quiet
	local fear = math.clamp(Body.fear, 0, 1)
	local pulse = 1.1 + 1.1 * math.min(1, Body.effort) + 0.5 * fear + 0.4 * Body.pain
	Breath.pulse += (pulse - Breath.pulse) * math.min(1, dt * 1.5)
	Breath.beat += dt * Breath.pulse
	local loud = math.max((Body.effort - 0.8) * 1.4, if Breath.holding then 0.25 + 0.6 * (1 - Breath.air) else 0, fear * 0.55, (0.45 - Body.hp / 100) * 1.6, Body.leaning * 0.12)
	heart += (math.clamp(loud, 0, 1) - heart) * math.min(1, dt * 2)
	if Breath.beat >= 1 then
		Breath.beat -= 1
		if heart > 0.06 then
			Ear.play("Heart", nil, { vol = heart * 0.8, pitch = 0.95 + 0.1 * fear })
			Haptics.play("heart", heart, 0.3)
		end
	end

	-- an empty stomach and a cold jaw don't care who's listening
	hunger -= dt
	if hunger < 0 then
		hunger = 22 + math.random() * 40
		if Body.food < 0.25 then
			Ear.play("Stomach", nil, { vol = 0.45 + 0.4 * (1 - Body.food * 4) })
			Body.noise("body", 40 + 6 * (1 - Body.food * 4), 0.1)
		end
	end
	chatter -= dt
	if chatter < 0 then
		local cold = math.max(Breath.cold - 0.5, Body.cold)
		chatter = (9 + math.random() * 16) * (1.15 - 0.75 * cold)
		if cold > 0.35 and v < 5 and not Breath.holding and not Body.swimming then
			Ear.play("Chatter", nil, { vol = 0.3 + 0.4 * cold })
			Body.noise("body", 36 + 8 * cold, 0.05)
		end
	end
end

return Breath
