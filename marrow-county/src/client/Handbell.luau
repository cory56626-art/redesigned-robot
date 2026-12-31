--!strict
-- Your end of a bell on a stick: ringing it, how long that's good for, and how many there are behind you. (Who comes, and
-- when they stop, is the server's business: Handbells.)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bells = require(Shared:WaitForChild("Bells"))
local Items = require(Shared:WaitForChild("Items"))
local Net = require(Shared:WaitForChild("Net"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)

-- left: seconds, before they stop. behind: how many. rung: how many times you've rung it
local Handbell = { active = false, left = 0, behind = 0, rung = 0, said = Instance.new("BindableEvent") }

local wait_, warned = 0, false

function Handbell.bag(bag: any)
	local t = bag and bag.tools and bag.tools[bag.hand]
	Handbell.active = t ~= nil and Items.all[t.name] ~= nil and Items.all[t.name].bell == true
end

function Handbell.press()
	if not Handbell.active or not Hands.item.bell or wait_ > 0 or Hands.up < 0.75 or Hands.flare or Body.climb or Body.ladder then
		return
	end
	wait_ = Bells.SLOWEST + 0.03
	Handbell.rung += 1
	Hands.ringing = 1e-3
	Body.heard(66)
	Ear.play("HandBell", nil, { vol = 1, pitch = 0.98 + 0.04 * math.random() })
	Haptics.play("clang", 0.5)
	Net.Act:FireServer("chime")
end

-- Word of it. how: "rang"; "seen", they've no use for it, they've got you; and how it ended: "out", "ran", "hit", "gone"
function Handbell.told(secs: number, n: number, how: string)
	local had = Handbell.behind
	Handbell.left, Handbell.behind = secs, n
	warned = false;
	(Handbell.said :: BindableEvent):Fire(how, n, had)
end

function Handbell.step(dt: number)
	wait_ = math.max(0, wait_ - dt)
	if Handbell.left > 0 then
		Handbell.left = math.max(0, Handbell.left - dt)
		if Handbell.left < 2 and not warned then
			warned = true -- (you can feel it go)
			Haptics.play("press", 0.6)
		end
	end
end

-- How much of it there is still to go: 0 to 1
function Handbell.share(): number
	return math.clamp(Handbell.left / Bells.HOLD, 0, 1)
end

return Handbell
