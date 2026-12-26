--!strict
-- Pick a place once, then let the owner look around without walking the dog
-- in a circle. All positions here are floor positions, including at a bed.
local Nav = require(game:GetService("ReplicatedStorage").Shared.Nav)
local Footing = require(script.Parent.Footing)
local People = require(script.Parent.People)

local DogRest = {}
local FLAT, UP = Vector3.new(1,0,1), Vector3.yAxis
export type Trail = {
	last: Vector3, heading: Vector3, moved: number, pick: number,
	cell: number, origin: Vector3?, spot: Vector3?, door: Vector3?, bed: People.Bed?,
	avoid: {from: Vector3, to: Vector3}?, sidestep: number, settled: boolean,
}

local function distance(a: Vector3, b: Vector3): number
	return ((a-b)*FLAT).Magnitude
end

function DogRest.new(p: People.Person, now: number): Trail
	local v = p.vel * FLAT
	return {
		last=p.pos, heading=if v.Magnitude>.7 then v.Unit else p.root.CFrame.LookVector,
		moved=now, pick=0, cell=-1, settled=false, sidestep=0,
	}
end

local function inWay(from: Vector3, to: Vector3, spot: Vector3): boolean
	local line = (to-from)*FLAT
	if line.Magnitude < .2 then return false end
	local delta = (spot-from)*FLAT
	local along = delta:Dot(line.Unit)
	return along > 0 and along < line.Magnitude+1 and (delta-line.Unit*along).Magnitude < 2.1
end

function DogRest.aside(t: Trail, from: Vector3, to: Vector3, dog: Vector3, now: number)
	if now >= t.sidestep and (inWay(from,to,dog) or (t.spot and inWay(from,to,t.spot))) then
		t.avoid, t.sidestep, t.pick, t.origin = {from=from,to=to}, now+1, 0, nil
	end
end

local function doors(cell: number, at: Vector3): ({Nav.Way}, Vector3?)
	local ways, nearest, least = {}, nil, math.huge
	for _, way in Nav.ways do
		if way.kind == "window" or (way.a ~= cell and way.b ~= cell) then continue end
		local d = distance(way.pos,at)
		if d < 18 then table.insert(ways,way) end
		if cell ~= 0 and d < least then nearest, least = way.pos, d end
	end
	return ways, nearest
end

-- Allow for a dog's shoulders, the swing of a door and the other dogs'
-- destinations. Testing just the dog's centre let it sit in a door jamb.
local function clear(at: Vector3, cell: number, ways: {Nav.Way}, reserved: {Vector3}): boolean
	if Nav.cell(at) ~= cell then return false end
	if (Footing.confine(at,cell,1)-at).Magnitude > .04 then return false end
	if (Footing.clear(at,Vector3.zero,cell,1)-at).Magnitude > .04 then return false end
	for _, way in ways do
		local d = (at-way.pos)*FLAT
		local depth = d:Dot(way.normal)
		if math.abs(depth)<2.5 and (d-way.normal*depth).Magnitude < way.width/2+.85 then return false end
	end
	for _, spot in reserved do
		if distance(at,spot)<2.55 then return false end
	end
	return true
end

local function pick(t: Trail, p: People.Person, side: number, reserved: {Vector3}): Vector3?
	local cell, bed = t.cell, p.bed
	local view = if bed then bed.at.LookVector else p.root.CFrame.LookVector
	local ahead = if bed then view else t.heading
	local across = ahead:Cross(UP)*side
	local origin = if bed then bed.part.Position else p.pos
	local ways, door = doors(cell,origin)
	t.door = door
	local best, least = nil :: Vector3?, math.huge
	local function try(raw: Vector3, wall: boolean)
		local at = Vector3.new(raw.X,Footing.height(raw),raw.Z)
		local delta = (at-origin)*FLAT
		local dist = delta.Magnitude
		if dist < 2.9 or math.abs(at.Y-p.pos.Y)>3 then return end
		if not bed and delta:Dot(ahead) > .05 then return end
		if t.avoid and inWay(t.avoid.from,t.avoid.to,at) then return end
		local score
		if bed then
			-- Beside the footboard, clear of the sight line down the bed.
			local foot = origin + ahead*3
			local intoView = math.max(0, (at+UP*1.7-bed.at.Position).Unit:Dot(view)-.68)
			score = distance(at,foot) + 34*intoView + math.max(0,-delta:Dot(ahead))*2
		elseif wall then
			score = dist + math.max(0,delta.Unit:Dot(view))*4
		else
			score = math.abs(dist-5) + math.max(0,delta.Unit:Dot(view)+.1)*6
				+ math.abs(delta.Unit:Dot(across)-.57)
		end
		if score >= least or not clear(at,cell,ways,reserved) then return end
		if Footing.deep(at,at.Y) > .5 then return end
		best, least = at, score
	end
	if bed then
		for _,offset in {3.3,-3.3,4,-4,5,-5,6,-6} do
			for depth=4,0,-1 do try(origin+ahead*depth+across*offset,false) end
		end
	end
	for _,radius in {5,4.4,5.6} do
		for _,i in {2,-2,0,1,-1,3,-3,4,-4} do
			local a = i*math.pi/8
			try(origin + (across*math.sin(a) + ahead*(if bed then 1 else -1)*math.cos(a))*radius,false)
		end
		if best and least < .4 then break end
	end
	-- A ring won't fit in a box room. Prefer the nearest free wall
	-- there, keeping the ring as backup if furniture lines every wall.
	if cell ~= 0 then
		for _, h in Nav.houses do
			if h.id ~= cell//100 then continue end
			local room = h.plan.rooms[cell%100]
			if best and not bed then
				if math.min(room.x1-room.x0, room.z1-room.z0) > 10 then return best end
				least = math.huge
			end
			local x0,x1 = room.x0+1.3, room.x1-1.3
			local z0,z1 = room.z0+1.3, room.z1-1.3
			for x=x0,x1,.85 do
				try(h.cf*Vector3.new(x,0,z0),true)
				try(h.cf*Vector3.new(x,0,z1),true)
			end
			for z=z0,z1,.85 do
				try(h.cf*Vector3.new(x0,0,z),true)
				try(h.cf*Vector3.new(x1,0,z),true)
			end
			break
		end
	end
	return best
end

function DogRest.follow(t: Trail, p: People.Person, side: number, now: number, reserve: () -> {Vector3}): (Vector3?, boolean)
	local step = (p.pos-t.last)*FLAT
	if step.Magnitude > .16 then
		t.last,t.heading,t.moved = p.pos,step.Unit,now
	end
	local cell = if p.bed then Nav.near(p.bed.part.Position) else p.cell
	if cell ~= t.cell or t.bed ~= p.bed or (t.origin and distance(t.origin,p.pos)>7) then
		t.avoid = nil
		t.cell,t.bed,t.origin,t.spot,t.pick = cell,p.bed,nil,nil,0
	end
	if not t.origin and now >= t.pick then
		local stopped = p.bed ~= nil or now-t.moved >= .28
		t.spot = pick(t,p,side,reserve())
		t.pick = now + (if t.spot then .28 else .7)
		t.settled = false
		if stopped and t.spot then t.origin = p.pos end
		if t.spot then t.avoid = nil end
	end
	return t.spot, t.origin ~= nil and (p.bed ~= nil or t.settled or now-t.moved >= 2)
end

return DogRest
