--!strict
-- Getting something in the way of it. Hold SHOVE, and whatever's in your hands is up in front of your face: it takes the
-- worst of a blow, and your breath pays for it. Press it just as they swing and you've knocked their arm aside, and there's
-- a moment when they can't do a thing about you.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Moves = require(Shared:WaitForChild("Moves"))
local Net = require(Shared:WaitForChild("Net"))
local Body = require(script.Parent.Body)
local Caught = require(script.Parent.Caught)
local Ear = require(script.Parent.Ear)
local Gun = require(script.Parent.Gun)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Herd = require(script.Parent.Herd)
local Input = require(script.Parent.Input)
local Touch = require(script.Parent.Touch)

local Guard = {
	up = false,
	now = false, -- one's coming that you could catch, this instant
	blocked = 0, turned = 0, -- how many of each, since you came
	spent = false, -- your arms came down by themselves
}

local TAP = 0.16 -- any longer than that and it wasn't a shove you wanted
local clock = 0
local button: string? = nil -- the one that's doing it
local since, again = 0, 0
local tap = false -- there's nobody near enough to shove: wait and see which it is
local told = false

local function able(): boolean
	return Body.alive and not Body.fallen and not Body.bed and not Body.climb and not Body.ladder and not Body.swimming and Body.afloat < 0.3 and Body.gripped <= 0
		and not Caught.by and Hands.up > 0.6 and Hands.stomping == nil and Hands.ending == nil and Hands.flail <= 0.5 and not Hands.flare and not Gun.up and not Body.locked
end

local function thumb(): boolean
	return Input.device == "touch"
end

-- It rings, or it knocks, or it's only your arms
local function meet(at: Vector3, power: number)
	local item = Hands.item
	if Hands.name == "" then
		Ear.play("HitCloth", at, { vol = 0.8 * power })
	else
		Ear.play(if item.metal > 0 then "HitMetal" else "HitWood", at, { vol = 0.75 * power, pitch = 1.15 })
	end
end

-- Has one of them just about got to you? Then that's what this was for. False if there's nothing to catch
function Guard.catch(): boolean
	if clock < again or Gun.two or not able() then
		return false
	end
	local list = Herd.due(Body.cf.LookVector, thumb())
	if #list == 0 then
		return false
	end
	again = clock + Moves.SECOND
	Guard.turned += 1
	Hands.swing, Hands.shoving = nil, 0
	Hands.turn = 0.001
	Body.effort = math.max(0, Body.effort - 0.14)
	Body.strain = 0
	local ids = {}
	for _, o in list do
		table.insert(ids, o.id)
		Herd.turned(o.id, true)
	end
	local at = Body.cf * Vector3.new(0.1, -0.5, -1.7)
	meet(at, 1.2)
	Ear.play("WhooshMid", nil, { vol = 0.5, pitch = 1.15 })
	Ear.play("Grunt", nil, { vol = 0.4, delay = 0.03 })
	Haptics.play("clang", 1)
	Body.jolt(0.5, -1.4, 0.9)
	Body.noise("hit", 62, 0.3, at)
	if list[1].kind == "doorman" then
		Body.push -= Body.heading(Body.yaw) * 13 -- you can turn it. You can't stop it
	end
	Net.Act:FireServer("turn", ids, Body.cf.LookVector)
	return true
end

-- That button's down. True if it's to wait and see: there's nobody there to push away, or nothing to push them away with. A
-- tap with something small in your hand is for whatever your other hand could have
function Guard.hold(action: string): boolean
	button, since, tap, Guard.spent = action, clock, false, false
	if Gun.small() then
		tap = Input.down[action] and (Gun.two or able())
		return true
	end
	if able() and Input.down[action] and #Herd.front(Body.cf.Position, Body.cf.LookVector, 6.4) == 0 then
		tap = true
	end
	return tap
end

-- One's got through as far as whatever you were holding up
function Guard.met(id: number, how: string, damage: number)
	local o = Herd.all[id]
	local stop = if o then Moves.stop(o.kind, how, damage) else nil
	Guard.blocked += 1
	Body.effort = math.min(1.2, Body.effort + (if stop then stop.tires else 0.15))
	Body.strain = 1
	local away = if o then (Body.feet - o.pos) * Vector3.new(1, 0, 1) else Vector3.zero
	local d = if away.Magnitude > 0.1 then away.Unit else -Body.heading(Body.yaw)
	Body.push += d * (if stop then stop.back else 4)
	local hard = math.clamp(damage / 22, 0.5, 1.6)
	meet(Body.cf * Vector3.new(0.1, -0.5, -1.6), 0.7 + 0.4 * hard)
	Ear.play("HitCloth", nil, { vol = 0.5 })
	Body.jolt(0.7 * hard, (math.random() - 0.5) * 1.6 * hard, (math.random() - 0.5) * 1.8 * hard)
	Hands.knocked(hard)
	Haptics.play("hit", 0.5 + 0.35 * hard)
	Body.noise("body", 56, 0.2)
	if Body.effort > 0.7 then
		Ear.play("Grunt", nil, { vol = 0.3 + 0.35 * Body.effort })
	end
end

function Guard.step(dt: number)
	clock += dt
	local b = button
	local down = b ~= nil and Input.down[b] == true and Input.enabled
	local can = able()
	if tap then
		if not down then
			-- that was a shove after all, at nobody
			tap = false
			if Gun.small() then
				if clock - since < 0.4 and Gun.busy ~= "nail" then
					Gun.couple()
				end
			elseif clock - since < 0.4 then
				Hands.shove()
			end
		elseif clock - since > TAP then
			tap = false
			if Gun.busy == "load" or Gun.busy == "clear" then
				Gun.shaken()
			end
		end
	end
	if not down then
		button, Guard.spent = nil, false
	end
	local want = down and can and not Gun.two and not tap and not Guard.spent and clock - since > TAP and Hands.swing == nil and (Hands.shoving == 0 or Hands.shoving > 0.3) and Hands.turn == 0
	if want and Body.effort > Moves.WEARY then
		-- nothing left to hold it up with
		want, Guard.spent = false, true
		Ear.play("Gasp", nil, { vol = 0.5 });
		(Hands.spent :: BindableEvent):Fire()
	end
	if want and not Guard.up then
		Hands.shoving = 0
		Ear.play("Cloth", nil, { vol = 0.6 })
		Haptics.play("press", 0.5)
	end
	Guard.up = want
	Hands.guard = math.clamp(Hands.guard + (if want then dt / 0.12 else -dt / 0.2), 0, 1)
	if want then
		Body.effort = math.min(1.2, Body.effort + dt * 0.018)
		Body.strain = math.max(Body.strain, 0.25)
		Input.pace = math.min(Input.pace, 0.6)
	end
	if want ~= told then
		told = want
		Net.Act:FireServer("guard", want)
	end
	Guard.now = can and not Gun.two and clock >= again and #Herd.due(Body.cf.LookVector, thumb()) > 0
	Touch.flash = if Guard.now then 1 else math.max(0, Touch.flash - dt * 8)
	Touch.guarding = Guard.up
	local s = Hands.swing
	Touch.ready = if s and s.phase == "wind" and s.charge >= 1 then 1 else Hands.set
end

return Guard
