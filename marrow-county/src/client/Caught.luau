--!strict
-- Something's got hold of you: by the ankle, or by the eyes, or altogether. You can go as far as it lets you. Pull away from it for long
-- enough, any way you like, and it can't keep hold; hit it and it lets go; stand there, and it'll have you.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Wrack = require(Shared:WaitForChild("Wrack"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Haptics = require(script.Parent.Haptics)
local Input = require(script.Parent.Input)

export type Hold = {
	secs: number, label: string, -- how long it takes to get it off you, and what there is to say about it
	tugs: { string }, free: string, -- what pulling at it sounds like, and what getting loose does
	wrist: ((side: string) -> (Vector3, Vector3))?, -- something of its own you can get your hands on: where, and which way it runs
	elbow: number?, -- what hitting out at it's worth
}

local ANKLE: Hold = { secs = Wrack.PULL, label = "IT'S GOT YOUR ANKLE", tugs = { "Cloth", "WeedDrag" }, free = "WeedHeave", wrist = nil }

local Caught = {
	by = nil :: number?, progress = 0, -- which one; and how near you are to getting loose
	how = ANKLE,
	tug = false, -- the context button's being held for it
}

local pull, sendIn, jerkIn, jabIn = 0, 0, 0, 0
local lost = 0
local where: (() -> Vector3?)? = nil

-- at: where it's got you, as long as it has
function Caught.seize(id: number, at: () -> Vector3?, how: Hold?)
	local h = how or ANKLE
	Caught.by, Caught.progress, Caught.tug, Caught.how, where = id, 0, false, h, at
	pull, sendIn, jerkIn, lost, jabIn = 0, 0, 0.1, 0, 0
	local f = Body.heading(Body.yaw)
	Body.vel *= 0.1
	if h == ANKLE then
		Body.leash, Body.startled = at, 0.8
		local hand = at()
		local d = if hand then (hand - Body.feet) * Vector3.new(1, 0, 1) else Vector3.zero
		Body.stumble(if d.Magnitude > 0.05 then d.Unit else -f, 0.4)
		Body.dip(6)
	else
		-- your head goes back, and the rest of you goes after it
		Body.gripped = 1
		Body.stumble(-f, 0.35)
		Body.jolt(2.6, (math.random() - 0.5) * 1.5, (math.random() - 0.5) * 2)
	end
	Ear.play("Grunt", nil, { vol = 1 })
	Haptics.play("hurt", 1)
end

function Caught.loose(how: string?)
	if not Caught.by then
		return
	end
	Caught.by, Caught.progress, Caught.tug, where = nil, 0, false, nil
	Body.leash, Body.gripped = nil, 0
	if how == "pulled" then
		-- all at once, with your weight still behind it
		local m = Input.move
		local f = Body.heading(Body.yaw)
		local d = f * m.Y + Vector3.new(-f.Z, 0, f.X) * m.X
		Body.stumble(if d.Magnitude > 0.1 then d.Unit elseif Caught.how == ANKLE then -f else f, 0.9)
		Ear.play(Caught.how.free, nil, { vol = 0.6, pitch = 1.2 })
	end
	Haptics.play("land", 0.8)
end

-- An elbow, straight back into it. True: there was something there to have it
function Caught.jab(): boolean
	if not Caught.by or Caught.how == ANKLE then
		return false
	end
	if jabIn <= 0 then
		jabIn = 0.46
		pull += Caught.how.elbow or 0.85
		Net.Act:FireServer("shove", {}, Body.cf.LookVector, 1)
		Body.jolt(-1.2, 1.6 * (if math.random() < 0.5 then 1 else -1), (math.random() - 0.5) * 2)
		Body.effort = math.min(1.2, Body.effort + 0.1)
		Body.strain = 0.8
		Ear.play("WhooshMid", nil, { vol = 0.3, pitch = 0.85 })
		Ear.play("HitCloth", Body.cf * Vector3.new(0, -1.2, 0.9), { vol = 0.9 })
		Ear.play("Grunt", nil, { vol = 0.7 })
		Haptics.play("hit", 0.8)
	end
	return true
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
	jabIn -= dt
	local how = Caught.how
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
			Body.jolt(-0.7 - 0.5 * math.random(), (math.random() - 0.5) * (if how == ANKLE then 1.4 else 3.4), (math.random() - 0.5) * 2.2)
			Body.dip(1.6)
			Ear.play(how.tugs[math.random(#how.tugs)], if how == ANKLE then Body.feet else nil, { vol = 0.7 })
			Haptics.play("drag", 0.5 + 0.5 * k)
			if math.random() < 0.35 then
				Ear.play("Grunt", nil, { vol = 0.6 })
			end
			Body.strain = math.max(Body.strain, 0.6)
			Body.effort = math.min(1, Body.effort + 0.05)
		end
	end
	Caught.progress = math.clamp(pull / how.secs, 0.02, 0.97)
end

return Caught
