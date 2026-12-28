--!strict
-- What a dog that lives with people knows about them: when one of them's about to walk into it, and how to turn up again
-- when it's been left behind. It never appears or disappears in front of anybody.
local Nav = require(game:GetService("ReplicatedStorage").Shared.Nav)
local Brain = require(script.Parent.Brain)
local Footing = require(script.Parent.Footing)
local People = require(script.Parent.People)

local DogSense = {}
local FLAT, UP = Vector3.new(1, 0, 1), Vector3.yAxis
local FAR = 110 -- a dog's a speck beyond this

local function flat(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

-- Could anybody see something the size of a dog here? Close by counts whichever way they're facing. but: somebody whose eyes
-- are shut
function DogSense.watched(at: Vector3, but: People.Person?): boolean
	local top = at + UP * 1.8
	for _, p in People.list do
		if not p.alive or p == but then
			continue
		end
		local d = top - p.eye
		local m = d.Magnitude
		if m < 11 and (Nav.cell(at) == p.cell or Brain.clear(p.eye, top)) then
			return true
		elseif m < FAR and m > 0.1 and d.Unit:Dot(p.root.CFrame.LookVector) > 0.25 and Brain.clear(p.eye, top) then
			return true
		end
	end
	return false
end

-- Anything about that a dog ought to be minding instead of people's feet
function DogSense.calm(at: Vector3, cell: number): boolean
	for _, foe in Brain.all do
		if not foe.dead and not foe.k.tame and foe.state ~= "still" and foe.state ~= "root" and foe.cell // 100 == cell // 100 and flat(foe.pos, at) < 22 then
			return false
		end
	end
	return true
end

-- Room for a dog to stand here, without being pushed out of it by the furniture
function DogSense.fits(at: Vector3, cell: number): boolean
	return Nav.cell(at) == cell
		and (Footing.confine(at, cell, 0.95) - at).Magnitude < 0.1
		and (Footing.clear(at, Vector3.zero, cell, 0.95) - at).Magnitude < 0.1
		and Footing.deep(at, Footing.height(at)) < 1.6
end

-- spare: and this much clear of it
function DogSense.doorway(at: Vector3, cell: number, spare: number?): boolean
	local more = spare or 0
	for _, way in Nav.ways do
		if way.kind ~= "window" and (way.a == cell or way.b == cell) then
			local d = (at - way.pos) * FLAT
			local depth = d:Dot(way.normal)
			if math.abs(depth) < 1.9 + more and (d - way.normal * depth).Magnitude < way.width / 2 + 0.5 + more then
				return true
			end
		end
	end
	return false
end

-- Is somebody walking at a dog that's standing here? Then where it should get to: just to one side, the side it's already on
-- if there's room, and never blocking a doorway. Also which way they're going
function DogSense.yield(at: Vector3, cell: number): (Vector3?, People.Person?, Vector3?)
	for _, p in People.list do
		if not p.alive or p.down or p.bed or math.abs(p.pos.Y - at.Y) > 3.5 then
			continue
		end
		local v = p.vel * FLAT
		local pace = v.Magnitude
		local off = (at - p.pos) * FLAT
		if pace < 1.6 or off.Magnitude > 5 + pace then
			continue
		end
		local dir = v / pace
		local along = off:Dot(dir)
		local across = off - dir * along
		if along < -0.4 or along > pace * 0.95 + 2.4 or across.Magnitude > 2.7 or not Brain.clear(p.eye, at + UP * 1.6) then
			continue
		end
		local right = dir:Cross(UP)
		local side = if right:Dot(across) >= 0 then 1 else -1
		local line = p.pos + dir * along
		local fits, doorway = DogSense.fits, DogSense.doorway
		local stood = doorway(at, cell)
		for _, try in { { side, 3.2, 0 }, { side, 3.2, 1.6 }, { side, 3.2, -1.2 }, { -side, 3.2, 1 }, { side, 2.7, 0 }, { side, 2.7, 2.2 }, { -side, 2.7, 1.5 }, { side, 3, 4 }, { -side, 3, 4 } } do
			local spot = line + right * (try[1] * try[2]) + dir * try[3]
			spot = Vector3.new(spot.X, at.Y, spot.Z)
			if fits(spot, cell) and not doorway(spot, cell) then
				return spot, p, dir
			end
		end
		-- nowhere to the side: a passage, or a doorway. On ahead of them and out into the open, then
		for _, m in { 6, 4.5, 3 } do
			local spot = at + dir * m
			local there = Nav.cell(spot)
			if (stood or there == cell) and fits(Vector3.new(spot.X, at.Y, spot.Z), there) then
				return spot, p, dir
			end
		end
		return nil, p, dir
	end
	return nil, nil, nil
end

-- Where each of them has been on foot lately. If they could walk it, so can a dog
local trod: { [People.Person]: { Vector3 } } = setmetatable({}, { __mode = "k" }) :: any
function DogSense.remember(p: People.Person)
	local list = trod[p]
	if not list then
		list = {}
		trod[p] = list
	end
	local last = list[#list]
	if not p.alive or p.deep > 1.6 or (last and flat(last, p.pos) < 3.5) then
		return
	end
	if last and flat(last, p.pos) > 45 then
		table.clear(list) -- carried off somewhere
	end
	table.insert(list, p.pos)
	if #list > 14 then
		table.remove(list, 1)
	end
end

-- Dry, level ground all the way from here to there
local function open(from: Vector3, to: Vector3): boolean
	local n = math.ceil(flat(from, to) / 2)
	local y = from.Y
	for i = 0, n do
		local q = from:Lerp(to, i / n)
		local h = Footing.height(Vector3.new(q.X, y, q.Z))
		if math.abs(h - y) > 3 or Footing.deep(q, h) > 1.6 then
			return false
		end
		y = h
	end
	return true
end

-- Somewhere out of sight, close by, that it could have walked up from. near: a guess to try as well, as many times as you like
function DogSense.behind(p: People.Person, near: () -> Vector3?): Vector3?
	local list = trod[p] or {}
	for i = 1, #list do -- furthest back first
		local at = list[i]
		local far = flat(at, p.pos)
		if far > 13 and far < 48 and not DogSense.watched(at) then
			return at
		end
	end
	for _ = 1, 5 do
		local at = near()
		if at and not DogSense.watched(at) and (p.cell ~= 0 or open(at, p.pos)) then
			return at
		end
	end
	return nil
end

return DogSense
