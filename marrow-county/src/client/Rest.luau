--!strict
-- Lying down, in a house that's yours. Keep still in the dark and your eyes get heavy; and once they've shut, it's the
-- server that says when they come open again, and how much of the night's gone by. They only ever come half open, and only
-- for a moment, and that's when you see what's in the room. Touch anything and you're awake.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Abed = require(Shared:WaitForChild("Abed"))
local Day = require(Shared:WaitForChild("Day"))
local Hash = require(Shared:WaitForChild("Hash"))
local Net = require(Shared:WaitForChild("Net"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Hud = require(script.Parent.Hud)
local Input = require(script.Parent.Input)
local Sky = require(script.Parent.Sky)
local Touch = require(script.Parent.Touch)

local Rest = {
	lid = 0, dull = 0, -- how far shut your eyes are; and how much of what there is to hear gets as far as you
	night = false, trying = false, -- it's going by; you're trying to let it
	since = 0, waited = 0, -- how long you've been lying there, and how long you've been trying
	out = nil :: (() -> ())?, -- you're up: whoever put your tools away can get them out again
}

local LID = "rbxassetid://122001617628953"
local TALL, EDGE = 1.3, 0.8 -- how tall each lid is, in screens, and how far down it the middle of its edge is
local OPEN, SHUT = Vector2.new(-0.3, 1.3), Vector2.new(0.72, 0.54) -- where the middles of the two edges go
local HEAVY, GONE = 2.4, 4.6 -- how long you've got to keep still for them to start going, and to have gone
local HALF = 0.66

local UP = Vector3.yAxis
local clock = 0
local upper: ImageLabel, lower: ImageLabel, dark: Frame
local blanket: BasePart?
local quiet, turned, pushed = 0, 0, 0
local want, rate = 0, 4
local lay = 0 -- what time it was when they shut
local yaw0, pitch0 = 0, 0
local half, beat = 0, 0
local turn, tilt = 0, 0 -- which way your head's lying, from straight along the bed
local blinks = 0

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function says(hour: number): string
	local s = Day.said(hour)
	return string.upper(string.sub(s, 1, 1)) .. string.sub(s, 2)
end

function Rest.start()
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "Lids", false, 2
	gui.ScreenInsets, gui.ZIndexBehavior = Enum.ScreenInsets.None, Enum.ZIndexBehavior.Sibling
	local function lid(name: string): ImageLabel
		local i = Instance.new("ImageLabel")
		i.Name, i.Image, i.BackgroundTransparency, i.BorderSizePixel = name, LID, 1, 0
		i.Size = UDim2.new(1, 8, TALL, 0)
		i.Visible = false
		i.Parent = gui
		return i
	end
	upper, lower = lid("Upper"), lid("Lower")
	lower.Rotation = 180
	dark = Instance.new("Frame")
	dark.Name, dark.BackgroundColor3, dark.BorderSizePixel, dark.Size, dark.Visible, dark.ZIndex = "Dark", Color3.fromRGB(11, 6, 6), 0, UDim2.fromScale(1, 1), false, 3
	dark.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function lids(to: number, secs: number)
	want, rate = to, 1 / math.max(secs, 0.05)
end

-- Off it, however that came about. now: there's no getting up to be done
local function leave(now: boolean)
	local bed = Body.bed
	Rest.night, Rest.trying = false, false
	lids(0, 0.2)
	Hands.letGo("bed")
	Touch.bed = false
	if blanket then
		blanket:Destroy()
		blanket = nil
	end
	if bed then
		if now then
			Body.bed = nil
		else
			bed.up = true
			Ear.play("Cloth", nil, { vol = 1 })
			Ear.play("BedCreak", bed.at.Position - UP, { vol = 0.8 })
			Body.noise("body", 42, 0.6, bed.at.Position - UP)
		end
		if Rest.out then
			(Rest.out :: any)()
		end
	end
end
Rest.leave = leave

local function down(at: CFrame, long: number, by: Vector3)
	local root = Body.root
	if not root then
		return
	end
	Rest.since, Rest.waited, quiet, turned, pushed = 0, 0, 0, 0, 0
	Rest.night, Rest.trying = false, false
	turn, tilt, blinks = 0, 0, 0
	yaw0, pitch0 = Body.yaw, Body.pitch
	Body.bed = { at = at, from = Body.cf.Position, u = 0, up = false }
	Body.crouched = false
	Touch.bed = true
	-- your feet stay by the side of it
	root.CFrame = CFrame.new(by + UP * 2.95) * CFrame.Angles(0, Body.yaw, 0)
	root.AssemblyLinearVelocity = Vector3.zero
	Hands.swing, Hands.bend = nil, nil
	Hands.equip("")
	if Hands.light then
		Hands.light = false
		Ear.play("Switch", nil, { vol = 0.5 })
	end
	for _, side in { "L", "R" } do
		local s = if side == "L" then -1 else 1
		Hands.reach(side, "bed", function(): CFrame
			local breath = 0.02 * math.sin(clock * 1.25)
			local e = smooth((Rest.since - 0.75) / 0.85)
			-- the edge of the blanket, and up with it to your chin
			return Hands.grasp(side, at * Vector3.new(0.4 * s, -0.5 + breath - 0.2 * (1 - e), -0.98 - 0.9 * (1 - e)), at.RightVector * -s, UP * 0.7 + at.LookVector * 0.55, 0.06)
		end, "fist", 0.5, 999)
	end
	local kit = ReplicatedStorage:FindFirstChild("Kit")
	local from = kit and (kit :: any).Props:FindFirstChild("blanket")
	if from then
		local b = from:Clone() :: MeshPart
		b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch, b.CastShadow, b.AudioCanCollide = true, false, false, false, false, false
		b.Size *= Vector3.new(1, 1, long)
		b.CFrame = CFrame.new(0, -500, 0)
		b.Parent = workspace:FindFirstChild("Fx")
		blanket = b
	end
	Ear.play("Cloth", nil, { vol = 0.9 })
	Ear.play("BedCreak", at.Position - UP, { delay = 0.55 })
	Ear.play("Cloth", nil, { vol = 1.1, delay = 1.15, pitch = 0.9 })
	Haptics.play("press", 0.8)
end

function Rest.tell(what: string, ...: any)
	if what == "bed" then
		local how: string, at: any, long: number, by: Vector3 = ...
		if how == "in" then
			down(at, long, by)
		elseif how == "out" then
			leave(at == "gone")
		else
			Hud.note(at, 3.2)
		end
		return
	end
	-- your eyes
	local how: string, secs: number, why: string, who: string, sight: Vector3? = ...
	if not Body.bed or Body.bed.up then
		return
	elseif how == "shut" then
		if Rest.trying then
			if not Rest.night then
				lay = Sky.hour
			end
			Rest.night = true
			lids(1, 0.6)
			quiet = GONE
		end
	elseif how == "half" then
		if Rest.trying then
			half = secs
			lids(HALF, 0.55)
			-- you've turned your head, or something's made you
			blinks += 1
			local at = Body.bed.at
			local d = if sight then at:PointToObjectSpace(sight) else nil
			if d and d.Magnitude < 26 and (d.Z < 0 or math.abs(d.X) > -d.Z) then
				turn = math.clamp(math.atan2(-d.X, -d.Z), -1.12, 1.12)
				tilt = math.clamp(math.atan2(d.Y, math.sqrt(d.X * d.X + d.Z * d.Z)) + 0.05, -0.2, 0.5)
			else
				turn = (if blinks % 2 == 0 then 1 else -1) * (0.18 + 0.5 * Hash.at(clock * 100, blinks))
				tilt = -0.02 + 0.18 * Hash.at(clock * 100, blinks, 7)
			end
			Body.yaw = math.atan2(-at.LookVector.X, -at.LookVector.Z) + turn
			Body.pitch = tilt
		end
	elseif Rest.night or Rest.trying then
		local gone = wrap((Sky.hour - lay) / 12 * math.pi) > 0.05
		local was = Rest.night
		Rest.night, Rest.trying = false, false
		quiet, Rest.waited = 0, 0
		if why == "light" then
			lids(0, 1.8)
			Hud.note(says(Sky.hour) .. ", and getting light.", 6)
			Ear.play("In0", nil, { vol = 0.5 })
		else
			lids(0, 0.22)
			if was and why ~= "hurt" and why ~= "caught" then
				local by = if who ~= "" and who ~= Players.LocalPlayer.DisplayName then who .. " woke you. " elseif why == "noise" or why == "knock" then "Something woke you. " else ""
				if by ~= "" or gone then
					Hud.note(by .. says(Sky.hour) .. ".", 4.5)
				end
				if why == "noise" or why == "knock" then
					Ear.play("Gasp", nil, { vol = 0.5 })
					Haptics.play("heart", 1)
				end
			end
		end
	end
end

-- What the one button does from here
function Rest.offer(): any
	local bed = Body.bed
	if not bed or bed.up then
		return nil
	end
	local shut = Rest.trying or Rest.lid > 0.5
	return {
		key = "bed", verb = if shut then "WAKE UP" else "GET UP", label = "", at = bed.at.Position + bed.at.LookVector * 2, score = 0, under = true,
		start = function()
			if not shut then
				Net.Act:FireServer("rise")
			end
		end,
	}
end

-- Somebody's still on their feet
function Rest.others(): boolean
	for _, p in Players:GetPlayers() do
		local c = p.Character
		if p ~= Players.LocalPlayer and c and c.Parent and not c:GetAttribute("Bed") and not c:GetAttribute("Down") then
			return true
		end
	end
	return false
end

local function lying(bed: any, dt: number)
	if not Body.alive or Body.fallen then
		leave(true)
		return
	elseif bed.up then
		bed.u -= dt / Abed.UP
		if bed.u <= 0 then
			Body.bed = nil
		end
		return
	end
	Rest.since += dt
	local before = bed.u
	bed.u = math.min(1, bed.u + dt / Abed.DOWN)
	local foot = math.atan2(-bed.at.LookVector.X, -bed.at.LookVector.Z)
	if bed.u < 1 then
		-- round, and down on to your back
		Body.yaw = yaw0 + wrap(foot - yaw0) * smooth(bed.u * 1.15)
		Body.pitch = pitch0 * (1 - smooth(bed.u * 2)) - 0.4 * math.sin(math.pi * math.min(1, bed.u * 1.1)) + 0.12 * smooth(bed.u)
	elseif before < 1 then
		Body.jolt(-0.35, 0, 0.12)
	end
	local b = blanket
	if b then
		-- drawn up over you from the end of it
		local e = smooth((Rest.since - 0.75) / 0.85)
		local long = b.Size.Z / 4.6
		b.CFrame = Abed.blanket(bed.at, long) * CFrame.new(0, b.Size.Y / 2 - 0.7 * (1 - e) + 0.012 * math.sin(clock * 1.25), -2.2 * (1 - e))
	end

	-- keeping still
	turned = turned * math.exp(-dt * 2.6) + Input.look.Magnitude
	local stir = turned > 0.14 or Input.move.Magnitude > 0.35 or (next(Input.pressed) ~= nil and Input.enabled)
	if bed.u < 1 then
		return
	elseif stir then
		quiet = 0
		if Rest.trying then
			Rest.trying, Rest.night = false, false
			lids(0, 0.2)
			Net.Act:FireServer("settle", false)
			return
		end
	else
		quiet += dt
	end
	-- sitting up
	pushed = if Input.move.Magnitude > 0.6 and Input.enabled and not Rest.trying then pushed + dt else 0
	if (pushed > 0.45 or ((Input.pressed.crouch or Input.pressed.climb) and Input.enabled)) and Rest.lid < 0.6 then
		pushed = -2
		Net.Act:FireServer("rise")
		return
	end
	local late = Sky.hour > 18.6 or Sky.hour < 5
	Sky.used = math.min(1, Sky.used + dt / 5)
	if not late then
		-- (nobody sleeps through the day here. It's still a bed)
		if not Rest.trying then
			lids(if clock % 5.3 < 0.13 then 0.9 else 0, 0.1)
		end
		return
	elseif Rest.night then
		if want == HALF then
			-- they don't want to be open
			half -= dt
			local heavy = 0.07 * Hash.wander(clock * 1.9, 5) + 0.22 * smooth((0.35 - half) / 0.35)
			Rest.lid = math.clamp(Rest.lid + heavy * dt * 3, 0, 1)
		end
		beat -= dt
		if beat <= 0 then
			beat = 1.45
			Haptics.play("heart", 0.35)
		end
		return
	elseif Rest.trying then
		Rest.waited += dt
		return
	end
	if quiet > GONE then
		Rest.trying = true
		Rest.waited = 0
		lay = Sky.hour
		lids(1, 0.8)
		Net.Act:FireServer("settle", true)
	elseif quiet > HEAVY then
		-- going, and coming back, and going
		local k = (quiet - HEAVY) / (GONE - HEAVY)
		lids(math.clamp(0.25 + 0.45 * k + 0.3 * math.sin(quiet * 5.2), 0, 0.92), 0.4)
	elseif want ~= 0 then
		lids(0, 0.35)
	end
end

function Rest.step(dt: number)
	clock += dt
	local bed = Body.bed
	if bed then
		lying(bed, dt)
	end
	-- the lids themselves
	if not bed or bed.up then
		Sky.used = math.max(0, Sky.used - dt / 4)
	end
	Hud.still = bed ~= nil and Rest.trying
	local d = want - Rest.lid
	Rest.lid += math.clamp(d, -dt * rate, dt * rate)
	local on = Rest.lid > 0.01
	if upper.Visible ~= on then
		upper.Visible, lower.Visible = on, on
	end
	if on then
		local k = smooth(Rest.lid)
		upper.Position = UDim2.new(0, -4, OPEN.X + (SHUT.X - OPEN.X) * k - EDGE * TALL, 0)
		lower.Position = UDim2.new(0, -4, OPEN.Y + (SHUT.Y - OPEN.Y) * k - (1 - EDGE) * TALL, 0)
	end
	local black = math.clamp((Rest.lid - 0.9) / 0.1, 0, 1)
	dark.Visible = black > 0
	dark.BackgroundTransparency = 1 - black
	local deep = if Rest.night then 1 else 0.45
	Rest.dull += (math.clamp(Rest.lid * 1.1, 0, 1) * 0.62 * deep - Rest.dull) * math.min(1, dt * 5)
	Sky.doze = math.clamp(Rest.lid, 0, 1) * deep
end

return Rest
