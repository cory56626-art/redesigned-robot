--!strict
-- The seventh night, from where you're stood. The Hum stops: no wind, no owls, nothing. Then it comes in, and the underside
-- of the cloud goes the colour of rust, which is at least enough to see them by. (What's happening is the server's to say:
-- server/Swell. It's written on the workspace, so somebody who comes in late sees the same as everybody else.)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Day = require(Shared:WaitForChild("Day"))
local Rules = require(Shared:WaitForChild("Swell"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Haptics = require(script.Parent.Haptics)
local Hud = require(script.Parent.Hud)
local Sky = require(script.Parent.Sky)

local Swell = { phase = "", wave = 0, of = 0, ahead = 0, from = Vector3.xAxis }

local warned = 0 -- the last day anything was said about it

local function read(name: string): number
	local x = workspace:GetAttribute(name)
	return if type(x) == "number" then x else 0
end

-- The night it is, or the one coming
function Swell.night(): number
	return if Sky.hour > 5.5 then Sky.day else Sky.day - 1
end

-- Is it tonight?
function Swell.tonight(): boolean
	return Swell.phase ~= "out" and Rules.number(Swell.night()) ~= nil
end

-- How long until the next lot, in seconds
function Swell.left(): number
	return if Swell.ahead <= 0 then 0 else math.max(0, (Swell.ahead - Rules.late(Sky.hour)) * 480 / 10.5 * Day.long)
end

-- What there is to do about it. toward: puts a direction into words. Nil if it's an ordinary night
function Swell.goal(indoors: boolean, toward: (Vector3) -> string): (string?, string, string)
	local p = Swell.phase
	if p == "hush" then
		return "swellhush", "LISTEN", "The Hum's stopped. It never stops."
	elseif p == "wave" or p == "in" then
		if not indoors then
			return "swellout", "GET INDOORS", "They know where you are, wherever you are. Get some walls round you."
		elseif p == "wave" then
			return "swell" .. Swell.wave, "KEEP THEM OUT", "Most of them are coming from " .. toward(Swell.from) .. "." .. (if Swell.wave >= Swell.of then " These are the last." else "")
		end
		return "swellgap" .. Swell.wave, if Swell.wave == 0 then "GET READY" else "MEND WHAT'S BROKEN", (if Swell.wave == 0 then "They're on their way. The first will be here at " else "There are more coming, at ") .. Day.written(Swell.ahead) .. "."
	elseif p == "eve" or (Swell.tonight() and Sky.hour > 16) then
		return "swelleve", "BE READY BY NINE", "They all come tonight. Boards on the doors, something in your hands, and nobody left outside."
	end
	return nil, "", ""
end

local function turned(was: string)
	local p = Swell.phase
	if p == "in" and was == "hush" then
		Hud.hint("It's coming in. They know where you are.", 5, true)
		Ear.play("PierGroan", nil, { vol = 1.2, pitch = 0.42 })
		Ear.play("ThunderFar", nil, { vol = 1, pitch = 0.5, delay = 0.7 })
		Haptics.play("slam", 0.7)
		Body.jolt(0.8, 0, 0.6)
	elseif p == "wave" then
		-- all of them at once, from wherever they've got to
		local ear = Body.cf.Position
		for i = 1, 6 do
			local a = math.atan2(Swell.from.Z, Swell.from.X) + (math.random() - 0.5) * 1.5
			local at = ear + Vector3.new(math.cos(a), 0, math.sin(a)) * (70 + math.random() * 40) + Vector3.new(0, 4, 0)
			Ear.play(if i % 2 == 0 then "ResidentAlert" else "FreshAlert", at, { vol = 1.1, pitch = 0.72 + math.random() * 0.2, delay = (i - 1) * 0.32 + math.random() * 0.3 })
		end
		if Swell.wave >= Swell.of then
			Hud.hint("This is the last of them.", 4, true)
		end
	elseif p == "out" and was ~= "" then
		Hud.hint("It's gone back out, and they're going with it.", 7, true)
		Ear.play("PierGroan", nil, { vol = 0.8, pitch = 0.36 })
	end
end

function Swell.start()
	local function look()
		local was = Swell.phase
		local x = workspace:GetAttribute("Swell")
		Swell.phase = if type(x) == "string" then x else ""
		Swell.wave, Swell.of, Swell.ahead = read("SwellWave"), read("SwellOf"), read("SwellNext")
		local side = read("SwellSide")
		Swell.from = Vector3.new(math.cos(side), 0, math.sin(side))
		if Swell.phase ~= was and Body.alive then
			turned(was)
		end
	end
	workspace:GetAttributeChangedSignal("SwellTurn"):Connect(look)
	look()
end

function Swell.step(dt: number)
	local p = Swell.phase
	local much = if Sky.pose then 0 elseif p == "wave" then 1 elseif p == "in" then 0.72 elseif p == "eve" then 0.16 else 0
	Sky.swell += (much - Sky.swell) * math.min(1, dt * (if p == "hush" then 0.9 elseif much > Sky.swell then 0.16 else 0.12))
	local still = if p == "hush" and not Sky.pose then 1 else 0
	Sky.still += (still - Sky.still) * math.min(1, dt * (if still > 0 then 3.2 else 0.5))
	-- not everybody's near a radio of a morning
	if Body.alive and Sky.hour > 6 and Sky.hour < 18 and warned ~= Sky.day and not Sky.pose then
		warned = Sky.day
		if Rules.number(Sky.day) then
			Hud.hint("It's tonight. The Hum comes all the way in, and they all come with it. Be behind something by nine.", 9)
		elseif Rules.number(Sky.day + 1) then
			Hud.hint("Tomorrow night they all come. Board what you mean to keep.", 7)
		end
	end
end

return Swell
