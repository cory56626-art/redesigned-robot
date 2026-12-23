--!strict
-- Thunder, and the light that comes before it. You always see it first: how long there is between the two is how far off
-- it is, and how long you've got to have the nail in place.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Weather = require(Shared:WaitForChild("Weather"))
local Acoustics = require(Shared:WaitForChild("Acoustics"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Haptics = require(script.Parent.Haptics)
local Sky = require(script.Parent.Sky)

local BOLTS = "rbxassetid://114698491585849" -- three of them side by side
local OFF = 330 -- how far away it's drawn, whatever it is really

local Storm = { heard = 99, seen = 99 } -- seconds since the last clap got here, and since the last flash

local gui: BillboardGui?, picture: ImageLabel?, spot: Attachment?
local last: number? = nil
local shown: Weather.Bolt? = nil
local claps = 0

function Storm.start()
	local a = Instance.new("Attachment")
	a.Name = "Bolt"
	a.Parent = workspace.Terrain
	local g = Instance.new("BillboardGui")
	g.Name = "Bolt"
	g.Adornee = a
	g.Size = UDim2.fromScale(94, 282)
	g.LightInfluence = 0
	g.Brightness = 2.4
	g.AlwaysOnTop = false
	g.Enabled = false
	g.ResetOnSpawn = false
	local i = Instance.new("ImageLabel")
	i.BackgroundTransparency = 1
	i.Size = UDim2.fromScale(1, 1)
	i.Image = BOLTS
	i.ImageColor3 = Color3.fromRGB(224, 230, 255)
	i.ImageTransparency = 1
	i.Parent = g
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui, picture, spot = g, i, a
end

-- it's worth looking at if it's close enough to be more than a glow in the cloud
local function strike(x: Weather.Bolt)
	Storm.seen = 0
	local g, i, a = gui, picture, spot
	if not (g and i and a) or x.far > 3000 then
		return
	end
	shown = x
	local n = math.floor(x.way * 97) % 3
	i.ImageRectOffset, i.ImageRectSize = Vector2.new(n * 341, 0), Vector2.new(340, 1024)
	-- the further off, the smaller, and the lower down in it
	local k = math.clamp(1.15 - x.far / 3600, 0.35, 1)
	g.Size = UDim2.fromScale(94 * k, 282 * k)
	a.WorldPosition = Ear.pos + Vector3.new(math.cos(x.way) * OFF, 118 * k - 6, math.sin(x.way) * OFF)
end

local function clap(x: Weather.Bolt)
	Storm.heard = 0
	claps += 1
	local near = x.far < 1700
	local at = Ear.pos + Vector3.new(math.cos(x.way) * 280, 90, math.sin(x.way) * 280)
	-- (a house keeps the crack of it out, and none of the rest)
	Ear.play(if near then "Thunder" else "ThunderFar", at, { vol = if near then 1.25 - 0.45 * x.far / 1700 else math.clamp(1.05 - 0.6 * (x.far - 1700) / 4400, 0.3, 1.05), pitch = 1.04 - x.far / 26000 })
	if x.far < 1500 then
		Haptics.play("thunder", 1.1 - x.far / 2000)
		local h = Acoustics.houseAt(Ear.pos)
		if h then
			-- every loose thing in the house has something to say about it
			for _ = 1, 2 do
				Ear.play("Rattle", Ear.pos + Vector3.new(math.random() * 24 - 12, math.random() * 6 - 1, math.random() * 24 - 12), { vol = 0.4 + 0.3 * math.random(), delay = 0.1 + math.random() * 0.7 })
			end
		end
	end
end

-- Which things worth knowing about it are worth saying just now. tapping: how far off the nearest blind one is;
-- nailing: whether you're in the middle of putting a board up
function Storm.tips(tapping: number, nailing: boolean): { string }
	local out: { string } = {}
	if Sky.rain > 0.25 and Sky.inside < 0.3 then
		if tapping < 40 then
			table.insert(out, "numbed")
		end
		if Body.cold > 0.12 and Body.water < 0.5 then
			table.insert(out, "soaked")
		end
		table.insert(out, "rain")
	end
	if claps > 1 and Storm.heard < 20 then
		table.insert(out, if nailing then "count" else "thunder")
	end
	return out
end

function Storm.step(dt: number)
	Storm.heard += dt
	Storm.seen += dt
	local now = workspace:GetServerTimeNow()
	local t = now - ((workspace:GetAttribute("Began") or now) :: number)
	local from = last or t
	last = t
	if t > from and t - from < 2 then
		for _, x in Weather.bolts(from, t) do
			strike(x)
		end
		-- (Ear holds a sound back for as long as it takes to come from where it's put)
		local early = 294 / 1143
		for _, x in Weather.claps(from + early, t + early) do
			clap(x)
		end
	end
	local g, i, x = gui, picture, shown
	if g and i and x then
		local much = Weather.flash(t - x.at, x.far)
		local on = much > 0.03 and Sky.inside < 0.98
		if g.Enabled ~= on then
			g.Enabled = on
		end
		if on then
			i.ImageTransparency = 1 - 0.95 * math.min(1, much * 1.3)
		elseif t - x.at > 1 then
			shown = nil
		end
	end
end

return Storm
