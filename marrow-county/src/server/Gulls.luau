--!strict
-- Gulls. They sit on whatever stands up out of the harbour, and out on the flats when the tide's off them, and they won't
-- have anything come up underneath them: not you, and not one of the infected. When one goes up it says so. If that was
-- your doing, everything on the coast knows where you are. If it wasn't, now you know where something is.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Hash = require(Shared.Hash)
local Land = require(Shared.Land)
local Sea = require(Shared.Sea)
local Brain = require(script.Parent.Brain)
local Build = require(script.Parent.Build)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)

export type Gull = { part: BasePart, at: Vector3, low: boolean, there: boolean, back: number, again: number }

local Gulls = { all = {} :: { Gull } }

local FLAT = Vector3.new(1, 0, 1)
local clock, tick = 0, 0

-- low: it's standing on the sand, and goes when the tide comes
local function perch(at: Vector3, low: boolean): Gull
	local n = #Gulls.all + 1
	local part = Build.prop("gull", CFrame.new(at) * CFrame.Angles(0, Hash.at(240, n) * 6.28, 0), 1 + 0.16 * Hash.at(241, n))
	part.Name = "Gull"
	part.CanCollide, part.CanQuery, part.CastShadow = false, false, false
	part:SetAttribute("There", true)
	part:SetAttribute("Seed", n)
	CollectionService:AddTag(part, "Gull")
	local g: Gull = { part = part, at = at, low = low, there = true, back = 0, again = 0 }
	table.insert(Gulls.all, g)
	return g
end
Gulls.perch = perch

-- It's found somewhere else
function Gulls.gone(g: Gull)
	local i = table.find(Gulls.all, g)
	if i then
		table.remove(Gulls.all, i)
		g.part:Destroy()
	end
end

-- On top of whatever's there: a post, a ridge, a lamp
local look = RaycastParams.new()
look.FilterType = Enum.RaycastFilterType.Include
local function onto(x: number, z: number)
	look.FilterDescendantsInstances = { Build.folders.Dress, Build.folders.Shell }
	local hit = workspace:Raycast(Vector3.new(x, 80, z), Vector3.new(0, -72, 0), look)
	if hit then
		perch(hit.Position, false)
	end
end

function Gulls.start(high: { { number } }, low: { { number } })
	Noise.also = Gulls.startle
	for _, p in high do
		onto(p[1], p[2])
	end
	for _, p in low do
		perch(Vector3.new(p[1], Land.height(p[1], p[2]), p[2]), true)
	end
end

local function go(g: Gull, from: Vector3?, who: Player?)
	g.there = false
	g.back = clock + 45 + math.random() * 60
	g.part:SetAttribute("From", from)
	g.part:SetAttribute("There", false)
	if from then
		-- the ones beside it go too
		for _, o in Gulls.all do
			if o.there and o.again == 0 and o ~= g and (o.at - g.at).Magnitude < 22 then
				o.again = clock + 0.1 + math.random() * 0.6
				o.part:SetAttribute("From", from)
			end
		end
		if who then
			Noise.emit(g.at, 76, 0, who, "gull")
		end
	end
end

-- how near something that's going this fast can get to one
local function near(speed: number): number
	return if speed < 0.4 then 4 elseif speed < 4.6 then 7 elseif speed < 9 then 17 else 30
end

function Gulls.step(dt: number)
	clock += dt
	tick += dt
	if tick < 0.2 then
		return
	end
	tick = 0
	if #Gulls.all == 0 or #People.list == 0 then
		return
	end
	local sea = Sea.now()
	for _, g in Gulls.all do
		local wet = g.low and sea > g.at.Y - 0.15
		if g.there then
			if wet then
				go(g, nil, nil)
				continue
			end
			if g.again > 0 then
				if clock > g.again then
					g.again = 0
					go(g, g.part:GetAttribute("From") :: Vector3?, nil)
				end
				continue
			end
			for _, p in People.list do
				local d = p.pos - g.at
				if p.alive and d.Magnitude < near((p.vel * FLAT).Magnitude * (if p.crouch then 0.7 else 1)) then
					go(g, p.pos, p.player)
					break
				end
			end
			if g.there then
				for _, w in Brain.all do
					if not w.dead and w.state ~= "still" and w.vel.Magnitude > 0.5 and (w.pos - g.at).Magnitude < (if w.vel.Magnitude > 7 then 20 else 12) then
						go(g, w.pos, nil)
						break
					end
				end
			end
		elseif clock > g.back and not wet then
			g.again = 0
			local free = true
			for _, p in People.list do
				if ((p.pos - g.at) * FLAT).Magnitude < 48 then
					free = false
					break
				end
			end
			if free then
				for _, w in Brain.all do
					if not w.dead and ((w.pos - g.at) * FLAT).Magnitude < 22 then
						free = false
						break
					end
				end
			end
			if free then
				g.there = true
				g.part:SetAttribute("There", true)
			else
				g.back = clock + 6
			end
		end
	end
end

-- A bang, near enough to put them up
function Gulls.startle(at: Vector3, level: number, _who: Player?)
	if level < 76 or at.Z < 150 then
		return
	end
	for _, g in Gulls.all do
		if g.there and g.again == 0 and (g.at - at).Magnitude < (level - 70) * 5 then
			g.again = clock + 0.15 + math.random() * 0.7
			g.part:SetAttribute("From", at)
		end
	end
end

return Gulls
