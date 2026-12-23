--!strict
--!optimize 2
-- The heaps the tide leaves, and what's under some of them. One with somebody in it goes up and down, if you'll only stop
-- and look at it, and leaves off when you get close, because it's listening as well. When it comes out it comes out wearing
-- the lot.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Walker = require(Shared:WaitForChild("Walker"))
local Wrack = require(Shared:WaitForChild("Wrack"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Haptics = require(script.Parent.Haptics)
local Quality = require(script.Parent.Quality)
local Tide = require(script.Parent.Tide)

-- One lying there. seed: whose breath it is, if there's anybody under it; much: how far it's going up and down, 0..1
type Lump = { part: BasePart, lie: CFrame, size: Vector3, seed: number?, much: number, was: number, up: boolean, dist: number, creak: number }
-- One that's on somebody's back. worn: how far on; home: where it'll be lying once it's under again
export type Mound = {
	part: BasePart, size: Vector3, from: CFrame, cf: CFrame, worn: number, home: CFrame?, shown: number, seed: number, t: number,
	holds: Player?, crawl: Walker.Crawl, curl: { number }, laps: number,
}

local Weed = {
	-- where the ankle is that somebody's being held by: Own knows yours, and Others everybody else's
	yours = nil :: (() -> Vector3?)?, theirs = nil :: ((Player, Vector3) -> Vector3?)?,
}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local BROWN, SAND = Color3.fromRGB(74, 62, 34), Color3.fromRGB(116, 104, 82)
local clamp, min, max, abs, exp, sin, pi = math.clamp, math.min, math.max, math.abs, math.exp, math.sin, math.pi

local lumps: { [BasePart]: Lump } = {}
local clock, sortIn = 0, 0

local function smooth(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function add(x: Instance)
	if x:IsA("BasePart") and not lumps[x] then
		lumps[x] = { part = x, lie = x.CFrame, size = x.Size, seed = nil, much = 0, was = 0, up = false, dist = 1e9, creak = 0 }
		sortIn = 0
	end
end

function Weed.start()
	for _, x in CollectionService:GetTagged("Heap") do
		add(x)
	end
	CollectionService:GetInstanceAddedSignal("Heap"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("Heap"):Connect(function(x: Instance)
		lumps[x :: BasePart] = nil
	end)
end

-- Is there a heap in front of you worth a word? perched: with a gull on it, or one that hasn't
function Weed.look(from: CFrame, most: number, perched: boolean): boolean
	for _, l in lumps do
		if l.dist < most and (l.part:GetAttribute("Perch") ~= nil) == perched then
			local d = l.lie.Position - from.Position
			if d.Unit:Dot(from.LookVector) > 0.86 and Body.cast(from.Position, d * 0.9) == nil then
				return true
			end
		end
	end
	return false
end

-- Somewhere on a heap to put the end of something, if there's one in front of you that near
function Weed.reach(from: CFrame, far: number): Vector3?
	local best: Vector3?, score = nil, 0.8
	for _, l in lumps do
		if l.dist < far + 4 then
			local mid = l.lie.Position
			local d = mid - from.Position
			local s = d.Unit:Dot(from.LookVector)
			if s > score then
				-- the near side of it, not the middle
				local hit = Body.cast(from.Position, d.Unit * (far + 0.4))
				if hit and hit.Instance == l.part then
					best, score = hit.Position, s
				end
			end
		end
	end
	return best
end

function Weed.step(dt: number)
	clock += dt
	sortIn -= dt
	local here = Body.feet
	if sortIn <= 0 then
		sortIn = 0.3
		for _, l in lumps do
			l.dist = (l.lie.Position - here).Magnitude
			l.seed = l.part:GetAttribute("Breath") :: number?
		end
	end
	for _, l in lumps do
		if not l.seed or l.dist > 80 then
			continue
		end
		-- it hears you as well as you'd hear it
		local d = ((l.lie.Position - here) * FLAT).Magnitude
		l.much += ((if d < Wrack.QUIET and Body.alive then 0 else 1) - l.much) * min(1, dt * (if d < Wrack.QUIET then 3.5 else 0.5))
		local b = Wrack.breath(clock, l.seed :: number) * l.much
		local up = b > l.was
		if up ~= l.up then
			l.up = up
			if l.much > 0.4 and d < 26 and clock > l.creak then
				l.creak = clock + 1.5
				local deep = Tide.over(l.lie.Position)
				if deep > 0.4 then
					if not up then
						Tide.splash(l.lie.Position + UP * deep, 0.02) -- somebody's breathing out down there
					end
				elseif deep < 0.4 then
					Ear.play("WeedCreak", l.lie.Position + UP * 0.6, { vol = if up then 0.8 else 0.5, pitch = if up then 1 else 0.86 })
				end
			end
		end
		if abs(b - l.was) > 0.004 or (b < 0.01 and l.was ~= 0) then
			l.was = if b < 0.01 then 0 else b
			l.part.CFrame = l.lie * CFrame.new(0, 0.24 * l.was, 0) * CFrame.Angles(0.05 * l.was, 0, 0.035 * l.was)
		end
	end
end

-- On somebody's back -----------------------------------------------------------------------------------------------------------

function Weed.wear(wears: { name: string, size: number, at: CFrame }, seed: number, folder: Instance, w: Walker.Walker, at: Vector3, face: Vector3): Mound?
	local kit = (ReplicatedStorage :: any).Kit.Props:FindFirstChild(wears.name)
	if not kit or not kit:IsA("BasePart") then
		return nil
	end
	local p = kit:Clone() :: BasePart
	p.Name = "worn"
	p.Size *= wears.size
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.AudioCanCollide, p.CastShadow = false, false, false, false, Quality.level.shadows
	p.CFrame = wears.at
	p.Parent = folder
	Walker.lie(w, at, face, 1.15)
	-- everything that was lying on it goes up, and so does some of what it was lying in
	local mid = wears.at.Position
	local deep = Tide.over(mid)
	if deep > 0.3 then
		Tide.splash(mid + UP * deep, 0.7)
		Ear.play("Splash", mid, { vol = 0.8 })
	else
		Fx.bits(mid, UP + face * 0.4, 12, 15, 0.7, Vector3.new(0.5, 0.03, 0.09), BROWN, Enum.Material.SmoothPlastic)
		Fx.bits(mid, UP + face * 0.7, 10, 12, 0.6, Vector3.new(0.12, 0.1, 0.12), SAND, Enum.Material.Sand)
	end
	Ear.play("WeedHeave", mid, { vol = 1.1 })
	return {
		part = p, size = p.Size, from = wears.at, cf = wears.at, worn = 0, home = nil, shown = 1, seed = seed, t = 0, holds = nil,
		crawl = { u = (seed % 7) / 7, go = 1, low = true, grab = nil, side = if seed % 2 == 0 then 2 else 1, bite = 0, fling = nil }, curl = { 0.5, 0.5 }, laps = 0,
	}
end

function Weed.off(m: Mound)
	m.part:Destroy()
end

-- What its arms are doing. state: the server's name for it by number (see Brain); hit: how long till it strikes, or since it did
function Weed.crawl(m: Mound, w: Walker.Walker, state: number, dt: number, hit: number?, at: Vector3, vel: Vector3, face: Vector3): Walker.Crawl
	m.t += dt
	local c = m.crawl
	local v = (vel * FLAT).Magnitude
	local held = m.holds
	-- up out of it all at once at the front; the legs come along after, if they come at all
	local deep, slow = 0, 0.22
	if state == 1 then
		deep, slow = 1.3, 1.3
	elseif m.t < 1.4 then
		slow = 0.75
	end
	w.sunk += (deep - w.sunk) * (1 - exp(-dt * (if state == 1 then 1.5 else 12)))
	w.mired += (slow - w.mired) * (1 - exp(-dt * 1.7))
	local before = m.laps
	if v > 0.25 then
		m.laps += dt * (0.1 + v / 2.8)
	elseif state == 4 or state == 9 then
		m.laps += dt * 0.18 -- feeling about
	end
	c.u = m.laps % 1
	if math.floor(m.laps * 2 + 0.28) > math.floor(before * 2 + 0.28) and v > 0.5 and (at - Body.feet).Magnitude < 60 then
		Ear.play("WeedDrag", at, { vol = 0.8, pitch = 0.92 + 0.16 * math.random() })
	end
	local hand = nil :: Vector3?
	if held then
		local find = if held == Players.LocalPlayer then Weed.yours else nil
		hand = if find then find() elseif Weed.theirs then Weed.theirs(held, at + face * Wrack.HOLD) else nil
		hand = hand or at + face * Wrack.HOLD + UP * 0.4
	end
	c.grab = hand
	c.bite = if hand and hit then (if hit > 0 then smooth(1 - hit / 0.36) else smooth(1 + hit / 0.5)) else 0
	c.fling = if not held and hit and state ~= 1 then (if hit > 0 then smooth(1 - hit / 0.24) else smooth(1 + hit / 0.55)) else nil
	c.fling = if c.fling and c.fling > 0.02 then c.fling else nil
	c.go = if state == 1 then 0.5 elseif held or c.fling or v > 0.25 then 1 else 0.55
	for k = 1, 2 do
		local shut = if held and k == c.side then 1.25 elseif c.fling then 0.15 else 0.55
		m.curl[k] += (shut - m.curl[k]) * min(1, dt * 18)
	end
	return c
end

function Weed.carry(m: Mound, w: Walker.Walker, dt: number, state: number, floor: Vector3, face: Vector3)
	local chest = w.pose.Chest
	if not chest then
		return
	end
	if state == 1 then
		m.worn = max(0, m.worn - dt / (Wrack.UNDER * 0.8))
		m.home = Wrack.rest(m.size, floor - face * Wrack.back(m.size), face)
	else
		m.worn = min(1, m.worn + dt / 0.34)
	end
	local k = smooth(m.worn)
	local s = 1 + (Wrack.worn(m.size) - 1) * k
	local x, y, z = chest.XVector, chest.YVector, chest.ZVector
	-- (the chest's own middle is a foot or so behind its neck)
	local on = CFrame.fromMatrix(chest.Position - y * (Wrack.back(m.size) - 1.18) + z * (m.size.Y * s / 2 - 0.5), x, z, -y)
	local to = on
	if k < 1 then
		to = (m.home or m.from):Lerp(on, k)
		if not m.home then
			to += UP * (0.7 * sin(pi * k)) -- thrown up before it's come down on it
		end
		m.cf = to
	else
		m.cf = m.cf:Lerp(to, 1 - exp(-dt * 13))
	end
	if abs(s - m.shown) > 0.004 then
		m.shown = s
		m.part.Size = m.size * s
	end
	m.part.CFrame = m.cf
end

-- It's got somebody, or it's lost them
function Weed.hold(m: Mound, who: Player?)
	m.holds = who
end

-- What it's like to be near one that's just got somebody
function Weed.seized(at: Vector3)
	Ear.play("WeedHeave", at, { vol = 0.8, pitch = 1.15 })
	if (at - Body.feet).Magnitude < 12 then
		Haptics.play("hurt", 0.6)
	end
end

return Weed
