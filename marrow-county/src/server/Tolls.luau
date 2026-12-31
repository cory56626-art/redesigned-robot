--!strict
-- What he leaves behind him. The bell stays where it came down, and it's still a bell: give it a good shove and it'll ring,
-- three or four times, before it's had enough. The ordinary ones that hear it come and stand round it with their heads down,
-- waiting to be told. For as long as that goes on they're not anywhere else.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Bells = require(Shared.Bells)
local Net = require(Shared.Net)
local Sexton = require(Shared.Sexton)
local Build = require(script.Parent.Build)
local Flock = require(script.Parent.Flock)
local Footing = require(script.Parent.Footing)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)

-- body: what you'd walk into, and put your hand to. left: how many times it's got in it. flock: whoever's stood round it
export type Fallen = { id: number, at: Vector3, face: Vector3, body: BasePart, shown: { BasePart }, left: number, flock: Flock.Flock?, next: number }
type Due = { id: number, at: Vector3, face: Vector3, due: number }

local Tolls = { all = {} :: { Fallen }, due = {} :: { Due } }

local LATER = 1.15 -- seconds from when it goes over to when it's stopped
local RINGS = 4
local MOST = 2 -- as many of them as there'll be lying about
local clock = 0
local rng = Random.new()

function Tolls.leave(id: number, at: Vector3, face: Vector3)
	table.insert(Tolls.due, { id = id, at = at, face = face, due = clock + LATER })
end

local function clear(f: Fallen)
	if f.flock and not f.flock.over then
		f.flock.till = 0
	end
	for _, p in f.shown do
		p:Destroy()
	end
	f.body:Destroy()
end

local function lay(d: Due)
	local floor = Footing.height(d.at + Vector3.yAxis * 2)
	local face = d.face * Vector3.new(1, 0, 1)
	face = if face.Magnitude > 0.1 then face.Unit else Vector3.zAxis
	-- sat on its mouth, more or less, with one side of it gone into the ground
	local lean = CFrame.Angles(rng:NextNumber(-0.05, 0.05), 0, (if rng:NextNumber() < 0.5 then -1 else 1) * rng:NextNumber(0.16, 0.24))
	local sits = CFrame.lookAlong(Vector3.new(d.at.X, floor - 0.35, d.at.Z), face) * lean
	local own = Sexton.mouth.at:Inverse()
	local shown = {}
	local from = (ReplicatedStorage :: any).Kit.Props.sexton
	for _, name in { "bell", "half", "wheel" } do
		local c = Sexton[name]
		local p = from[name]:Clone() :: BasePart
		p.Name = "FallenBell"
		p.Size = c.size
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery, p.AudioCanCollide = false, false, false, false
		p.CFrame = sits * own * c.at
		p.Parent = Build.folders.Dress
		table.insert(shown, p)
	end
	local body = Instance.new("Part")
	body.Name = "FallenBell"
	body.Size = Vector3.new(4.3, 5.4, 4.3)
	body.CFrame = sits * CFrame.new(0, 2.5, 0)
	body.Transparency, body.Anchored, body.CanTouch, body.CastShadow = 1, true, false, false
	body:SetAttribute("Surface", "stone")
	body:SetAttribute("Use", "ring")
	body:SetAttribute("Fallen", RINGS)
	CollectionService:AddTag(body, "Use")
	body.Parent = Build.folders.Dress
	table.insert(Tolls.all, { id = d.id, at = Vector3.new(d.at.X, floor, d.at.Z), face = face, body = body, shown = shown, left = RINGS, flock = nil, next = 0 } :: Fallen)
	if #Tolls.all > MOST then
		clear(table.remove(Tolls.all, 1) :: Fallen)
	end
	Net.Tell:FireAllClients("toll", d.id, "lies")
end

local function ring(f: Fallen, who: Player?)
	if clock < f.next or f.left <= 0 then
		return
	end
	f.next = clock + 2.5
	f.left -= 1
	f.body:SetAttribute("Fallen", f.left)
	if f.left <= 0 then
		f.body:SetAttribute("Use", nil)
	end
	Net.Tell:FireAllClients("fallen", f.at, f.left)
	local g = f.flock
	if not g or g.over then
		g = Flock.new(nil, nil, Bells.ROUND)
		g.spot, g.halted = f.at, f.face
		f.flock = g
	end
	local n = Flock.gather(g :: Flock.Flock, f.at, Bells.HEARD, false);
	(g :: Flock.Flock).till = Flock.clock() + Bells.WAIT
	if who then
		Recorder.note(who, "bell", string.format("rang the one he left: %d coming, %d left in it", n, f.left))
	end
end

function Tolls.ring(p: People.Person, on: BasePart)
	for _, f in Tolls.all do
		if f.body == on then
			ring(f, p.player)
		end
	end
end

-- Hit it with something, and it rings just the same
function Tolls.struck(on: BasePart, who: Player?): boolean
	for _, f in Tolls.all do
		if f.body == on then
			ring(f, who)
			return true
		end
	end
	return false
end

function Tolls.step(dt: number)
	clock += dt
	for i = #Tolls.due, 1, -1 do
		if clock > Tolls.due[i].due then
			lay(table.remove(Tolls.due, i) :: Due)
		end
	end
end

return Tolls
