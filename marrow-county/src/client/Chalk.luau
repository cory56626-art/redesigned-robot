--!strict
-- What the Set grows on somebody's hands and forearms: thin at first, and hardly there, and then it isn't.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Grown = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Grown"))

export type Chalk = { parts: { { p: BasePart, bone: string, at: CFrame, size: Vector3, from: number, to: number } }, k: number }
local Chalk = {}

-- Which piece, which bone it rides on, how far along that and which way round, how big, and from how far on it comes. They're
-- the shells the infected wear on their upper arms, a good deal smaller. (A hand's palm is its +Z, and its fingers are +Y)
local ON: { any } = {}
for _, side in { "L", "R" } do
	local late = if side == "L" then 0 else 0.08 -- never quite the two of them at once
	local s = if side == "L" then -1 else 1
	for _, x in {
		{ "scabC", "Hand" .. side, CFrame.new(0, 0.2, 0.01), 0.36, 0.12, 0.42 },
		{ "scabE", "Hand" .. side, CFrame.new(0, 0.27, 0.01) * CFrame.Angles(0, 2.6 * s, 0), 0.34, 0.26, 0.6 },
		{ "scabE", "Index" .. side .. "1", CFrame.new(0, 0.03, 0) * CFrame.Angles(0, 0.7 * s, 0), 0.17, 0.3, 0.6 },
		{ "scabC", "Thumb" .. side .. "2", CFrame.new(0, 0.05, 0), 0.17, 0.4, 0.7 },
		{ "scabC", "Hand" .. side, CFrame.new(0, 0.1, 0.01) * CFrame.Angles(0, 1.6 * s, 0), 0.4, 0.5, 0.86 },
	} :: { any } do
		table.insert(ON, { x[1], x[2], x[3], x[4], x[5] + late, x[6] + late })
	end
end
-- (not on the other arm. You'd never see the watch)
table.insert(ON, { "scabE", "LoArmR", CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0.8, 0), 0.5, 0.44, 0.8 })
table.insert(ON, { "scabC", "LoArmR", CFrame.new(0, 0.36, 0) * CFrame.Angles(0, -1.1, 0), 0.6, 0.62, 0.96 })

function Chalk.new(folder: Instance): Chalk
	local c: Chalk = { parts = {}, k = 0 }
	local lot = (ReplicatedStorage :: any):WaitForChild("Kit"):WaitForChild("Props"):FindFirstChild("grown")
	for _, x in ON do
		local from = lot and lot:FindFirstChild(x[1])
		if from then
			local p = from:Clone() :: BasePart
			p.Name = "chalk"
			p.Anchored = true
			p.CanCollide, p.CanQuery, p.CanTouch, p.AudioCanCollide, p.CastShadow = false, false, false, false, false
			p.Transparency = 1
			p.Parent = folder
			table.insert(c.parts, { p = p, bone = x[2], at = x[3] * Grown[x[1]].at.Rotation, size = Grown[x[1]].size * x[4], from = x[5], to = x[6] })
		end
	end
	return c
end

-- k: how far it's got. It comes up out of the skin: under it to begin with, and then on top
function Chalk.set(c: Chalk, k: number, bone: (name: string) -> CFrame?, seen: boolean)
	for _, x in c.parts do
		local u = math.clamp((k - x.from) / (x.to - x.from), 0, 1)
		local on = if seen and u > 0 then bone(x.bone) else nil
		local shown = on ~= nil
		if (x.p.Transparency < 0.5) ~= shown then
			x.p.Transparency = if shown then 0 else 1
		end
		if on then
			if math.abs(c.k - k) > 0.004 or x.p.Size.X < 0.05 then
				x.p.Size = x.size * (0.7 + 0.3 * u)
			end
			x.p.CFrame = on * x.at
		end
	end
	if math.abs(c.k - k) > 0.004 then
		c.k = k
	end
end

function Chalk.drop(c: Chalk)
	for _, x in c.parts do
		x.p:Destroy()
	end
	table.clear(c.parts)
end

return Chalk
