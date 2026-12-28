--!strict
-- What somebody else's torch looks like when it comes round to you: nothing but the light of it. You can't see who's behind
-- it. That's as true of a friend's as of anybody's.
local Players = game:GetService("Players")

local PICTURE = "rbxassetid://95927712451093"

export type Glare = { gui: BillboardGui, picture: ImageLabel, k: number }

local Glare = { image = PICTURE }

function Glare.new(lamp: BasePart): Glare
	local g = Instance.new("BillboardGui")
	g.Name = "Glare"
	g.Adornee = lamp
	g.Size = UDim2.fromScale(2, 2)
	g.LightInfluence = 0
	g.Brightness = 2
	g.AlwaysOnTop = false
	g.Enabled = false
	g.ResetOnSpawn = false
	local i = Instance.new("ImageLabel")
	i.BackgroundTransparency = 1
	i.Size = UDim2.fromScale(1, 1)
	i.Image = PICTURE
	i.ImageColor3 = Color3.fromRGB(255, 232, 196)
	i.ImageTransparency = 1
	i.Parent = g
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return { gui = g, picture = i, k = 0 }
end

-- much: how bright the lamp is just now, 0..1. from: where you're looking at it from
function Glare.step(g: Glare, lamp: BasePart, much: number, from: Vector3)
	local d = from - lamp.Position
	local far = d.Magnitude
	local square = if far > 0.1 then lamp.CFrame.LookVector:Dot(d.Unit) else 1
	local k = 0
	if much > 0.01 and square > 0.02 then
		-- a bit of it whichever side you're on, as long as it isn't the back; and all of it, once you're in the beam
		local into = math.clamp((square - 0.72) / 0.26, 0, 1)
		k = much * (0.16 * math.min(1, square * 3) + 0.84 * into * into)
	end
	if k < 0.01 then
		if g.k ~= 0 then
			g.k = 0
			g.gui.Enabled = false
		end
		return
	end
	g.k = k
	g.gui.Enabled = true
	-- it's never less than a spark, however far away; and close to, it's most of what there is to see
	local size = (2.2 + 0.11 * far) * (0.5 + 0.9 * k)
	g.gui.Size = UDim2.fromScale(size, size)
	g.picture.ImageTransparency = 1 - math.min(1, 0.25 + 0.85 * k)
end

function Glare.gone(g: Glare)
	g.gui:Destroy()
end

return Glare
