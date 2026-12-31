--!strict
-- The horn on Gannet Point, from where you're stood: the can and the lever, if you're the one at it, and then the sound of it
-- going, which gets everywhere. (Who comes, and what they do, is the server's: server/Horn. When it was started is written on
-- the workspace, and each blast of it's worked out from that.)
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Land = require(Shared:WaitForChild("Land"))
local Net = require(Shared:WaitForChild("Net"))
local Rules = require(Shared:WaitForChild("Horn"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Hud = require(script.Parent.Hud)
local Sky = require(script.Parent.Sky)

local Horn = { going = false }

local REST, THROWN = 0.75, 2.45 -- how the lever stands, and how it does when it's down
local POUR, HOLD = 2.2, 3 -- how long there's fuel going in, and how long it takes altogether
local lever: BasePart?, knob: BasePart? = nil, nil
local turn, mine = REST, nil :: number? -- mine: somebody's hand is on it, and it's yours
local gone, was, looked = 0, 0, 0
local engine: any = nil
local can: BasePart? = nil

local function started(): number
	local x = workspace:GetAttribute("Horn")
	return if type(x) == "number" then x else 0
end

local function find(): BasePart?
	if not (lever and lever.Parent) and os.clock() > looked then
		lever, looked = nil, os.clock() + 1
		for _, p in CollectionService:GetTagged("Use") do
			if p:GetAttribute("Use") == "horn" and p:GetAttribute("Pin") then
				lever = p :: BasePart
				local on = p:FindFirstChild("Knob")
				knob = if on and on:IsA("ObjectValue") then on.Value :: any else nil
			end
		end
	end
	return lever
end

local function set(p: BasePart, a: number)
	p.CFrame = (p:GetAttribute("Pin") :: CFrame) * CFrame.Angles(a, 0, 0) * CFrame.new(0, 0.6, 0)
	if knob then
		knob.CFrame = p.CFrame * CFrame.new(0, 0.62, 0)
	end
end

local function ease(x: number): number
	local t = math.clamp(x, 0, 1)
	return t * t * (3 - 2 * t)
end

-- The can, over the neck of the tank. k: how far it's been tipped up
local function tipped(neck: CFrame, k: number): CFrame
	return neck * CFrame.new(0, 0.62 + 0.16 * k, 0.62 - 0.1 * k) * CFrame.Angles(-1.15 * k, 0, 0)
end

local function putAway()
	if can then
		can:Destroy()
		can = nil
	end
end

-- How long till it stops, in seconds
function Horn.left(): number
	return if Horn.going then math.max(0, Rules.LONG - (workspace:GetServerTimeNow() - started())) else 0
end

-- What there is to do about the lever, and how. fuel: how many cans of it you've got
function Horn.choice(p: BasePart, score: number, fuel: number): any
	local ready = p:GetAttribute("Ready") == true
	local pin, neck = p:GetAttribute("Pin") :: CFrame, p:GetAttribute("Neck") :: CFrame
	if not ready or fuel <= 0 then
		return {
			key = "horn", verb = if ready then "NO FUEL" else "NO AIR LEFT", label = if ready then "THE HORN TAKES A CAN OF IT" elseif Horn.going then "THE HORN'S GOING" else "IT'LL BE BACK UP BY NOON", at = p.Position, score = score, hold = 0.35,
			start = function()
				Ear.play("Rattle", p.Position, { vol = 0.5, pitch = 0.8 })
			end,
			keep = function(_dt: number)
				return Body.speed < 5
			end,
			done = function()
				Hud.hint(if ready then "It won't start dry. A can of fuel: garages, boats, toolsheds, the boot of a car." else "That's all the air it had. It takes till noon to fill up again.", 5, true)
			end,
			stop = function() end,
		}
	end
	local t, stream, thrown = 0, nil :: any, false
	local function finish()
		Hands.letGo("horn")
		if stream then
			stream:stop(0.2)
			stream = nil
		end
		putAway()
		mine = nil
	end
	return {
		key = "horn", verb = "SOUND IT", label = "THE FOGHORN  ·  1 CAN OF FUEL", at = p.Position, score = score, hold = HOLD,
		start = function()
			t, thrown = 0, false
			putAway()
			local kit = ReplicatedStorage:FindFirstChild("Kit") :: any
			local from = kit and kit.Props:FindFirstChild("jerrycan")
			if from then
				local c = from:Clone() :: BasePart
				c.Anchored, c.CanCollide, c.CanQuery, c.CanTouch, c.CastShadow = true, false, false, false, false
				c.CFrame = tipped(neck, 0)
				c.Parent = workspace
				can = c
			end
			Ear.play("Pickup", neck.Position, { vol = 0.6, pitch = 0.7 })
			-- both hands to the can; and then the right one's for the lever
			Hands.reach("L", "horn", function()
				local c = if can then can.CFrame else tipped(neck, 0)
				return Hands.grasp("L", (c * CFrame.new(-0.34, -0.2, 0.1)).Position, c.UpVector, neck.LookVector, 0.12)
			end, "grip", 0.25, 2)
			Hands.reach("R", "horn", function()
				if thrown then
					return Hands.grasp("R", p.Position + p.CFrame.UpVector * 0.42, p.CFrame.UpVector, neck.LookVector, 0.1)
				end
				local c = if can then can.CFrame else tipped(neck, 0)
				return Hands.grasp("R", (c * CFrame.new(0.1, 0.72, 0)).Position, c.RightVector, neck.LookVector, 0.12)
			end, "grip", 0.25, 2)
		end,
		keep = function(dt: number)
			t += dt
			if can then
				can.CFrame = tipped(neck, ease((t - 0.25) / 0.5) * (1 - ease((t - POUR + 0.25) / 0.3)))
				if t > 0.55 and not stream and t < POUR - 0.2 then
					stream = Ear.loop("Trickle", neck.Position, { vol = 0.8, pitch = 0.82, fade = 0.2 })
				end
				if t > POUR then
					putAway()
					thrown = true
					Ear.play("Chain", pin.Position, { vol = 0.5, pitch = 0.8 })
				end
			end
			if t > POUR and stream then
				stream:stop(0.2)
				stream = nil
			end
			mine = REST + (THROWN - REST) * ease((t - POUR - 0.2) / (HOLD - POUR - 0.25))
			return Body.speed < 3
		end,
		done = function()
			finish()
			turn = THROWN
			Ear.play("LeverDown", pin.Position, { vol = 1, pitch = 0.6 })
			Body.jolt(0.4, 0, 0)
			Haptics.play("slam", 0.5)
			Net.Act:FireServer("horn", p)
		end,
		stop = finish,
	}
end

local function near(): (Vector3?, number)
	local p = find()
	if not p then
		return nil, 1e9
	end
	local mouth = CollectionService:GetTagged("HornMouth")[1] :: BasePart?
	local at = if mouth then mouth.Position else p.Position
	return at, (at - Body.feet).Magnitude
end

local function blast()
	local at, d = near()
	if not at then
		return
	end
	Ear.play("Horn", at, {})
	local mouth = CollectionService:GetTagged("HornMouth")[1]
	local steam = mouth and mouth:FindFirstChildOfClass("ParticleEmitter")
	if steam then
		steam.Enabled = true
		task.delay(3.4, function()
			steam.Enabled = false
		end)
	end
	if d < 260 then
		task.delay(d / 1143, function()
			-- it goes right through you
			local much = 1 - d / 260
			Haptics.play("drag", 0.3 + 0.9 * much, 2.6)
			Body.jolt(0.5 * much, 0, 0)
		end)
	end
end

function Horn.start()
	was = started()
	-- (it was going before you got here)
	if was > 0 then
		gone = Rules.blast(workspace:GetServerTimeNow() - was - 1)
	end
end

function Horn.step(dt: number)
	local at = started()
	if at ~= was then
		if at > 0 then
			gone = 0
		elseif was > 0 and Body.alive and not Sky.pose then
			local here = Land.country(Body.feet) == "point"
			Hud.hint(if here and workspace:GetAttribute("Swell") == "in" then "It's stopped. There are more of them yet tonight, and they know who that was." elseif here then "It's stopped, and they've their wits about them again. One or two will want to see what that was." else "The horn's stopped. It'll be quiet for a while.", 7, true)
		end
		was = at
	end
	local t = if at > 0 then workspace:GetServerTimeNow() - at else 0
	Horn.going = at > 0 and t < Rules.LONG and not Sky.pose
	if Horn.going then
		local n = Rules.blast(t)
		if n > gone then
			gone = n
			blast()
		end
	end
	local p = find()
	if not p then
		return
	end
	local want = mine or (if Horn.going then THROWN else REST)
	if mine then
		turn = want
	else
		turn += (want - turn) * math.min(1, dt * (if Horn.going then 14 else 3))
	end
	if (p.Position - Body.feet).Magnitude < 90 then
		set(p, turn)
	end
	-- and the engine, chugging away underneath
	if Horn.going and not engine then
		engine = Ear.loop("HornEngine", p.Position, { vol = 0.9, fade = 1.2 })
	elseif not Horn.going and engine then
		engine:stop(2.2)
		engine = nil
	end
end

return Horn
