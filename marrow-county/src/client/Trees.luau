--!strict
--!optimize 2
-- The trees nearest you lean with the wind, each on its own time but all of them to the same gusts, which come through the
-- wood from the west. Whatever's standing among them and isn't one gets it wrong.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Hash = require(Shared:WaitForChild("Hash"))
local Body = require(script.Parent.Body)
local Quality = require(script.Parent.Quality)
local Sky = require(script.Parent.Sky)

type Tree = { part: BasePart, foot: CFrame, up: CFrame, seed: number, tall: number, much: number, wanted: boolean, d: number }

local MANY = { 5, 8, 12, 18, 26 } -- how many, for each step of Quality
local REACH = 95
local WAY = Vector3.new(0.894, 0, 0.447) -- the way the wind goes, wherever it's going
local OVER = Vector3.yAxis:Cross(WAY) -- and what a tree turns about, to lean that way
local Trees = { WAY = WAY, OVER = OVER }
local min, max, sin = math.min, math.max, math.sin

local all: { Tree } = {}
local moving: { Tree } = {}
local parts: { BasePart }, to: { CFrame } = {}, {}
local clock, sortIn = 0, 0

function Trees.start()
	for _, p in workspace:WaitForChild("World"):WaitForChild("Plants"):GetChildren() do
		if p:IsA("BasePart") and (string.sub(p.Name, 1, 4) == "pine" or string.sub(p.Name, 1, 4) == "snag") then
			local half = CFrame.new(0, p.Size.Y / 2, 0)
			table.insert(all, { part = p, foot = p.CFrame * half:Inverse(), up = half, seed = p.Position.X * 0.31 + p.Position.Z * 0.17, tall = p.Size.Y, much = 0, wanted = false, d = 1e9 })
		end
	end
end

-- What there is of a gust there just now, 0 to 1 and a bit. One gets to a tree before it gets to the next
function Trees.gust(at: Vector3): (number, number)
	local t = clock - (at.X * WAY.X + at.Z * WAY.Z) / 34
	return 0.5 + 0.5 * Hash.wander(t * 0.16, 3) + 0.2 * Hash.wander(t * 0.43, 8), t
end

-- How far something this tall and rooted there is leaning just now, in radians, the way the wind's going
function Trees.lean(at: Vector3, tall: number, seed: number): number
	local gust, t = Trees.gust(at)
	local blow = Sky.wind.Magnitude
	local own = 1.5 * (50 / max(tall, 20)) ^ 0.5 * (0.92 + 0.16 * (seed % 1)) -- how fast it goes to and fro by itself
	return (0.0035 + 0.017 * blow) * max(gust, 0.1) + (0.0032 + 0.0085 * blow) * (0.35 + 0.65 * gust) * sin(t * own + seed * 2.1)
end

function Trees.step(dt: number)
	clock += dt
	sortIn -= dt
	if sortIn <= 0 then
		sortIn = 0.6
		local eye, look = Body.cf.Position, Body.cf.LookVector
		local near: { Tree } = {}
		for _, t in all do
			t.wanted = false
			local d = (t.foot.Position - eye) * Vector3.new(1, 0, 1)
			local m = d.Magnitude
			if m < REACH and (m < 14 or d:Dot(look) > m * 0.25) then
				t.d = m
				table.insert(near, t)
			end
		end
		table.sort(near, function(a: Tree, b: Tree)
			return a.d < b.d
		end)
		for i = 1, min(#near, MANY[Quality.index]) do
			local t = near[i]
			t.wanted = true
			if t.much == 0 then
				t.much = 0.001
				table.insert(moving, t)
			end
		end
	end
	if #moving == 0 then
		return
	end
	table.clear(parts)
	table.clear(to)
	for i = #moving, 1, -1 do
		local t = moving[i]
		-- (they start and leave off gently, or you'd see it happen)
		t.much = if t.wanted then min(1, t.much + dt * 0.7) else max(0, t.much - dt * 0.7)
		local a = Trees.lean(t.foot.Position, t.tall, t.seed) * t.much
		local across = 0.3 * a * sin(clock * 0.9 + t.seed)
		table.insert(parts, t.part)
		table.insert(to, CFrame.new(t.foot.Position) * CFrame.fromAxisAngle(OVER, a) * CFrame.fromAxisAngle(WAY, across) * t.foot.Rotation * t.up)
		if t.much == 0 then
			table.remove(moving, i)
		end
	end
	workspace:BulkMoveTo(parts, to, Enum.BulkMoveMode.FireCFrameChanged)
end

return Trees
