--!strict
-- What comes out of a Repeater (see Repeaters, on the server), and out of the tin you can make with what was in one: things
-- you did, given back a little lower, with air in them. There's always the breath in first. After that you'd swear it was you.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("Repeater"))
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Haptics = require(script.Parent.Haptics)

-- o: whose throat it is (Herd.One), or part: which tin. t: since it breathed in. list: when, what, and whose it was
type Job = { o: any?, part: BasePart?, t: number, n: number, list: { { number | string } }, how: string, till: number }

local Repeat = {
	jobs = {} :: { [any]: Job },
	heard = 0, -- how many times you've heard it give you something back (Hints)
	mouthful = 0, -- and how many times it's been in your face
}

local LOCAL = Players.LocalPlayer
local clock, said = 0, -9 -- said: when it last finished giving you something back
local UP = Vector3.yAxis
local min, max, random = math.min, math.max, math.random

local function mouth(j: Job): (Vector3, CFrame?)
	local o = j.o
	if o then
		local h = o.w.pose.Head
		if h then
			return (h * CFrame.new(0, 0.2, -0.3)).Position, h
		end
		return o.pos + UP * 5, nil
	end
	return (j.part :: BasePart).Position + UP * 0.3, nil
end

local function say(j: Job, x: { number | string }, at: Vector3)
	local k = Rules.KINDS[x[2] :: string]
	if not k then
		return
	end
	local d = (at - Ear.pos).Magnitude
	-- (all at once, there's no telling one from another: that's one line of words, not five)
	local whole = j.how == "say"
	Ear.play(k.sound, at, { pitch = k.pitch * (0.985 + 0.03 * random()), vol = k.vol * (if whole then 1 else 0.6), far = k.far, hush = true })
	if whole then
		Ear.play("RepeatPipe", at, { vol = 0.9, pitch = 0.94 + 0.12 * random(), hush = true })
		if d < k.far then
			(Ear.heard :: BindableEvent):Fire(Rules.words(x[2] :: string, x[3] == LOCAL.UserId), at, 1)
		end
	end
end

-- how: "say" it, or a "burst" of it right in somebody's face, or the "last" of it, all let go
function Repeat.start(key: any, o: any?, part: BasePart?, list: { { number | string } }, how: string)
	local last = if #list > 0 then list[#list][1] :: number else 0
	local wait = if how == "say" then Rules.BREATH else 0
	local j: Job = { o = o, part = part, t = 0, n = 1, list = list, how = how, till = wait + last + 0.9 }
	Repeat.jobs[key] = j
	local at = mouth(j)
	local d = (at - Ear.pos).Magnitude
	if how == "say" then
		if #list == 0 then
			-- nothing to say for itself
			Ear.play("RepeatClick", at, { vol = 1 })
			j.till = 1.4
		else
			Ear.play("RepeatBreath", at, { vol = 1 })
			if d < 160 then
				Repeat.heard += 1
			end
		end
	else
		table.sort(list, function(a, b): boolean
			return (a[1] :: number) < (b[1] :: number)
		end)
		Ear.play("RepeatAll", at, { vol = if how == "burst" then 1 else 0.6, pitch = if how == "burst" then 1 else 0.86 })
		if how == "burst" and d < 24 then
			Repeat.mouthful += 1
			Haptics.play("hurt", 0.4 + 0.5 * (1 - d / 24))
		end
	end
end

function Repeat.hush(key: any)
	Repeat.jobs[key] = nil
end

-- Is it at it? How wide its mouth is: it's all the way open for as long as it lasts
function Repeat.on(key: any): number
	local j = Repeat.jobs[key]
	if not j then
		return 0
	elseif j.how == "say" and #j.list == 0 then
		return 0.2
	end
	return min(1, j.t * 3) * min(1, max(0, j.till - j.t) * 4)
end

-- With nothing else to do it goes over what it's got, very quietly. You'd have to be near enough to see it
function Repeat.idle(o: any)
	Ear.play("RepeatClick", mouth({ o = o, t = 0, n = 1, list = {}, how = "", till = 0 }), { vol = 0.3, hush = o.dist > 45 })
end

function Repeat.tips(): { string }
	return if clock - said < 1.5 then { "repeater" } else {}
end

function Repeat.step(dt: number)
	clock += dt
	for key, j in Repeat.jobs do
		local was = j.t
		j.t += dt
		local wait = if j.how == "say" then Rules.BREATH else 0
		while j.list[j.n] and j.t >= wait + (j.list[j.n][1] :: number) do
			local at, head = mouth(j)
			say(j, j.list[j.n], at)
			if head and (at - Ear.pos).Magnitude < 130 then
				-- it's a cold night, and there's a lot of breath behind it
				Fx.breathe(CFrame.lookAlong(at + UP * 0.25, head.LookVector), 1, 1, Vector3.zero)
			end
			j.n += 1
		end
		if j.t > j.till and j.o and j.how == "say" and #j.list > 0 and (mouth(j) - Ear.pos).Magnitude < 160 then
			said = clock
		end
		if j.t > j.till or (was > 0 and j.part and not (j.part :: BasePart).Parent) then
			Repeat.jobs[key] = nil
		end
	end
end

return Repeat
