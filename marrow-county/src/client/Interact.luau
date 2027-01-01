--!strict
-- What's in front of you, and what your hands could do about it. One thing at a time: whatever you're really looking
-- at wins, and the button says what it will do before you press it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Abed = require(Shared:WaitForChild("Abed"))
local Acoustics = require(Shared:WaitForChild("Acoustics"))
local Craft = require(Shared:WaitForChild("Craft"))
local Grades = require(Shared:WaitForChild("Grades"))
local Items = require(Shared:WaitForChild("Items"))
local Net = require(Shared:WaitForChild("Net"))
local Outfit = require(Shared:WaitForChild("Outfit"))
local Learned = require(script.Parent.Learned)
local Barrels = require(script.Parent.Barrels)
local Boat = require(script.Parent.Boat)
local Body = require(script.Parent.Body)
local Caught = require(script.Parent.Caught)
local Doors = require(script.Parent.Doors)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Fieldwork = require(script.Parent.Fieldwork)
local Gun = require(script.Parent.Gun)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Horn = require(script.Parent.Horn)
local Held = require(script.Parent.Held)
local Herd = require(script.Parent.Herd)
local Input = require(script.Parent.Input)
local Others = require(script.Parent.Others)
local Rules = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TheSet"))
local Rest = require(script.Parent.Rest)
local Strip = require(script.Parent.Strip)
local Touch = require(script.Parent.Touch)
local Weed = require(script.Parent.Weed)
local Worn = require(script.Parent.Worn)

export type Choice = {
	key: string, verb: string, label: string, at: Vector3, score: number,
	hold: number?, -- seconds to hold it; nil for a tap
	tap: (() -> ())?, done: (() -> ())?, start: (() -> ())?, keep: ((dt: number) -> boolean)?, stop: (() -> ())?,
	low: boolean?, -- your own business: only offered when there's nothing else
	again: (() -> boolean)?, -- done, but there's more of the same: true to go straight on while the button's still held
	button: string?, -- what to press for it, if it isn't the usual
	way: Doors.Way?, -- the door or the gap it's about
}
-- What the shove button would do instead, when there's nobody in front of it to shove
export type Second = { verb: string, act: () -> () }
export type Vault = { verb: string, at: Vector3 }
type Boarding = { way: Doors.Way, slot: number, since: number, which: number, blows: number, sunk: number, queued: number, waiting: boolean, near: number }

local Interact = {
	choice = nil :: Choice?, active = nil :: Choice?, progress = 0, use = nil :: string?, -- what the big button does instead of swinging
	bag = { tools = {}, hand = 1, counts = {}, torch = true } :: any, house = {} :: { [number]: string }, notes = Instance.new("BindableEvent"), hint = Instance.new("BindableEvent"),
	boarding = nil :: Boarding?, bracing = nil :: Doors.Way?, alone = false, -- alone: this one finishes without the button being held
	second = nil :: Second?, -- the shove button's got something better to do, and this is what
	vault = nil :: Vault?, -- the jump/climb button's own ledge offer, separate from context/search/board
	stomp = false, -- the shove button would bring a boot down instead
	fire = nil :: ((pit: BasePart)->())?,
	bench = nil :: ((p: BasePart) -> ())?, -- what to do about a workbench: that's Bench's business
	lack = nil :: string?, -- what you'd need before you could board up what you're looking at: tool, plank, nails, hand (it's in the bag), shut; loose: a board there wants its other nail
}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
-- Everything there is to use, take or look in, all over the county, and the few of them anywhere near you. There are over a
-- thousand; going through the lot every time you looked at something was a late frame ten times a second on an iPad. So they're
-- gone over a few at a time, all of them twice a second, and what you're looking at is only ever looked for among the near ones
local usable: { BasePart } = {}
local usableAt: { [BasePart]: number } = {}
local nearby: { [BasePart]: boolean } = {}
local usableNext, usableFrom = 1, Vector3.one * 1e6
local CLOSE = 34 -- further than you could go in half a second and still reach anything
local lookIn, heldFor = 0, 0
local want: Doors.Way? = nil -- where a board would go
local boardAsk, usedIn = 0, 0
local clock = 0
local knots: { BasePart } = {}
local ledge: Body.Ledge? = nil
local ledgeIn = 0
local lastBrace, sentBrace = 0, -1
local stepped, pressed = 0, 0 -- seconds spent stepping off a door, or walking into one
local bracedAt, there, palms = -99, false, 0 -- since when; whether you've got to it yet; 1 with your hands on it, -1 with your back
local leftOff: Doors.Way?, leftAt = nil, -99 -- the last one you let go of on purpose

local NAMES: { [string]: string } = {
	counter = "KITCHEN DRAWERS", drawers = "CHEST OF DRAWERS", dresser = "DRESSER", nightstand = "BEDSIDE TABLE", fridge = "FRIDGE", metalshelf = "SHELVES", shelves = "BATHROOM SHELF", toolbox = "TOOLBOX",
	crate = "CRATE", crate2 = "CRATE", box = "BOX", trashbag = "RUBBISH", car = "THE CAR", mailbox = "MAILBOX",
	counter2 = "UNDER THE COUNTER", gondola1 = "SHOP SHELVES", gondola2 = "SHOP SHELVES", freezer = "FREEZER", medcabinet = "MEDICINE CABINET", rack = "SHELVES", nailbins = "NAIL BINS", toolchest = "TOOL CHEST", lockers = "LOCKERS", desk = "DESK",
	cart = "TROLLEY", sedan1 = "THE CAR", sedan2 = "THE CAR", pickup = "THE TRUCK", dumpster = "DUMPSTER", bin = "BIN", suitcase = "SUITCASE",
	kelp1 = "WEED", kelp2 = "WEED", net1 = "NET", net2 = "NET", fishbox = "FISH BOX", barrel = "BARREL", creel = "CREEL",
}
local SOFT: { [string]: boolean } = { trashbag = true, box = true, suitcase = true, creel = true }
local METAL: { [string]: boolean } = { fridge = true, counter = true, metalshelf = true, counter2 = true, gondola1 = true, gondola2 = true, freezer = true, medcabinet = true, rack = true, toolchest = true, lockers = true, desk = true, cart = true, sedan1 = true, sedan2 = true, pickup = true, dumpster = true, bin = true }

local function count(name: string): number
	return Interact.bag.counts[name] or 0
end

local heatSources:{[BasePart]:boolean}={}
function Interact.start()
	local function register(p:Instance)
		if p:IsA("BasePart") then heatSources[p]=true end
	end
	CollectionService:GetInstanceAddedSignal("Heat"):Connect(register)
	CollectionService:GetInstanceRemovedSignal("Heat"):Connect(function(p) heatSources[p :: any]=nil end)
	for _,p in CollectionService:GetTagged("Heat") do register(p) end
	local function use(p: Instance)
		if p:IsA("BasePart") and not usableAt[p] then
			table.insert(usable, p)
			usableAt[p] = #usable
			nearby[p] = true -- (till it's been looked at: it may have been put down at your feet)
		end
	end
	CollectionService:GetInstanceAddedSignal("Use"):Connect(use)
	CollectionService:GetInstanceRemovedSignal("Use"):Connect(function(x)
		local p = x :: any
		local i, last = usableAt[p], usable[#usable]
		if i then
			usable[i], usableAt[last] = last, i
			usable[#usable] = nil
			usableAt[p], nearby[p] = nil, nil
		end
	end)
	for _, p in CollectionService:GetTagged("Use") do
		use(p)
	end
	for _, k in CollectionService:GetTagged("Knot") do
		table.insert(knots, k :: BasePart)
	end
end

-- Which of them are near you: some of them each frame, or all of them at once if you're suddenly somewhere else
local function handy(eye: Vector3, dt: number)
	local n = #usable
	local share = if (eye - usableFrom).Magnitude > 12 then n else math.ceil(n * math.min(1, dt * 2))
	usableFrom = eye
	for _ = 1, math.min(share, n) do
		usableNext = if usableNext >= n then 1 else usableNext + 1
		local p = usable[usableNext]
		nearby[p] = if (p.Position - eye).Magnitude < CLOSE + p.Size.Magnitude * 0.3 then true else nil
	end
end

-- The knot, or what's left of it, that's nearest to somewhere, and which house it's in
function Interact.knotBy(at: Vector3, most: number): (BasePart?, number)
	local best: BasePart? = nil
	local far = most
	for _, k in knots do
		local d = (k.Position - at).Magnitude
		if k.Parent and d < far then
			best, far = k, d
		end
	end
	return best, if best then (best:GetAttribute("House") or 1) :: number else 0
end

local function sees(eye: Vector3, at: Vector3, on: Instance?): boolean
	local hit = Body.cast(eye, at - eye)
	if hit == nil or hit.Instance == on then
		return true
	end
	-- (in among whatever it's lying on is near enough; the far side of a wall isn't)
	return (hit.Position - at).Magnitude < (if hit.Instance:FindFirstAncestor("Shell") then 0.5 else 1.1)
end

-- An iron ladder: down it if you're at the top, up it if you aren't. Where on it to be looking, and which
-- Only burners are tagged. A distant stove on the other side of a
-- wall never makes a pinned recipe light up.
function Interact.heat(): BasePart?
	local eye=Body.cf.Position
	local near:BasePart?=nil
	local distance=7.8
	for p in heatSources do
		if not p.Parent or (p:GetAttribute("Gas") or 0)<=0 then continue end
		local d=(p.Position-eye).Magnitude
		if d<distance and sees(eye,p.Position,p) then near,distance=p,d end
	end
	return near
end

-- Stood at a workbench, as the server'll see it
function Interact.atBench(): boolean
	local eye = Body.cf.Position
	for p in nearby do
		if p.Parent and p:GetAttribute("Use") == "bench" and (p.Position - eye).Magnitude < 7.8 and sees(eye, p.Position, p) then
			return true
		end
	end
	return false
end

local function ladderAt(p: BasePart, eye: Vector3): (Vector3, boolean)
	local edge, out = p:GetAttribute("Edge") :: Vector3, p:GetAttribute("Out") :: Vector3
	local line = edge - out * 0.85
	local above = Body.feet.Y > edge.Y - 1.4
	if above then
		return line + UP * 0.45, true
	end
	-- wherever up or down it you happen to be looking
	local far = ((line - eye) * FLAT).Magnitude
	return Vector3.new(line.X, math.clamp(eye.Y + far * math.tan(math.clamp(Body.pitch, -1.2, 1.2)), line.Y - (p:GetAttribute("Deep") :: number), line.Y + 1.2), line.Z) + out * 0.2, false
end

-- a grip on a door's handle, from whichever side you're on
local function handle(w: Doors.Way): CFrame
	local leaf = Doors.leafAt(w)
	local side = if leaf:PointToObjectSpace(Body.cf.Position).Z > 0 then 1 else -1
	local at = leaf * Vector3.new(w.size.X / 2 - 0.34, -0.35, side * 0.34)
	return Hands.palm("L", at + leaf.ZVector * (side * 0.06), leaf.ZVector * side, UP + leaf.XVector * (0.8 * side))
end

local function takeIt(p: BasePart)
	local at = p.Position
	Hands.reach("L", "take", function()
		return Hands.palm("L", at + UP * 0.1, UP, Body.cf.LookVector * FLAT)
	end, "hook", 0.13, 0.17)
	Ear.play("Pickup", nil, { delay = 0.1 })
	Haptics.play("press", 0.8)
	Body.noise("item", 40, 0.2, at)
	task.delay(0.13, function()
		if p.Parent then
			p.LocalTransparencyModifier = 1
			Net.Act:FireServer("take", p)
			task.delay(1, function()
				if p.Parent then
					p.LocalTransparencyModifier = 0
				end
			end)
		end
	end)
end

local function lootIt(p: BasePart)
	local at = p.Position
	for _, side in if Hands.free.R or Hands.name == "" then { "L", "R" } else { "L" } do
		Hands.reach(side, "take", function()
			return Hands.palm(side, at + UP * 0.35 + Body.cf.RightVector * (if side == "L" then -0.3 else 0.3), UP, Body.cf.LookVector * FLAT)
		end, "hook", 0.16, 0.34)
	end
	Ear.play("Pickup", nil, { delay = 0.16 })
	Haptics.play("press", 1)
	Body.noise("item", 46, 0.25, at)
	Net.Act:FireServer("loot", p)
end

local function searchIt(p: BasePart): Choice
	local kind = p.Name
	local at = p.Position
	local sound = if METAL[kind] then "Cabinet" elseif SOFT[kind] then "Cloth" elseif p:HasTag("Heap") then "WeedDrag" else "Drawer"
	local rummage = if METAL[kind] then "Rattle" elseif SOFT[kind] then "Cloth" elseif p:HasTag("Heap") then "StepLeaves" else "Paper"
	local lap, heard = 0, false
	return {
		key = "search", verb = "SEARCH", label = NAMES[kind] or "SEARCH", at = at, score = 0, hold = 1.25 * Learned.sum.search,
		start = function()
			lap, heard = 0, false
			local top = at + UP * (p.Size.Y * 0.15)
			local from = Body.cf.Position
			local out = (from - top) * FLAT
			out = if out.Magnitude > 0.1 then out.Unit else -Body.heading(Body.yaw)
			local near = Vector3.new(from.X, math.clamp(from.Y - 1.6, at.Y - p.Size.Y / 2 + 0.4, at.Y + p.Size.Y / 2), from.Z) - out * 1.9
			for _, side in { "L", "R" } do
				local s = if side == "L" then -1 else 1
				Hands.reach(side, "search", function()
					local rummage = Vector3.new(math.noise(clock * 3, s * 4) * 0.35, math.noise(clock * 3.4, s * 9) * 0.25, 0)
					return Hands.palm(side, near + Body.cf.RightVector * (0.42 * s) + rummage, UP * 0.8 + out * 0.6, -out)
				end, "hook", 0.22, 1.6)
			end
			Ear.play(sound, at)
			Body.noise("item", 46, 0.3, at)
		end,
		keep = function(dt: number)
			lap += dt
			if lap > 0.42 then
				lap -= 0.42
				if not heard then
					Ear.play(rummage, at, { vol = 0.52, pitch = 0.91, plain = true })
					heard = true
				end
				Haptics.play("press", 0.4)
			end
			return Body.speed < 3
		end,
		done = function()
			Hands.letGo("search")
			p:SetAttribute("Mine", true)
			Net.Act:FireServer("search", p)
		end,
		stop = function()
			Hands.letGo("search")
		end,
	}
end

-- What you've put away, in any house you've kept
local function chestIt(p: BasePart, score: number): Choice
	local at = p.Position
	return {
		key = "chest", verb = "OPEN", label = "YOUR CHEST", at = at, score = score,
		start = function()
			local out = (Body.cf.Position - at) * FLAT
			out = if out.Magnitude > 0.1 then out.Unit else -Body.heading(Body.yaw)
			for _, side in { "L", "R" } do
				local s = if side == "L" then -1 else 1
				Hands.reach(side, "chest", function()
					return Hands.palm(side, at + UP * (p.Size.Y * 0.5 - 0.1) + Body.cf.RightVector * (0.6 * s) + out * 0.35, UP, -out)
				end, "flat", 0.25, 0.7)
			end
			Ear.play("Cabinet", at)
			Haptics.play("press", 1)
			Net.Act:FireServer("chest")
		end,
	}
end

-- Your weight against it -----------------------------------------------------------------------------------------------
-- One press puts you there and you stay put until you step off it or press again. Hands flat on it while you're facing it;
-- turn round and it's your back.

-- Is there anything here to lean on?
local function solid(w: Doors.Way): boolean
	return Doors.count(w) > 0 or (w.kind == "door" and not Doors.broken(w) and w.leaf ~= nil and Doors.open(w) < 0.3)
end

-- Something's trying to get through this to you
local function threat(w: Doors.Way): boolean
	return Doors.threat(w, Body.feet) or Herd.outside(w.at, w.width, Doors.side(w, Body.feet))
end

-- How much of a blow you can take: it goes with your breath and a bad arm, but there's always some of you behind it
local function weight(): number
	return math.clamp(1.15 - 0.5 * Body.effort - 0.3 * Body.arm, 0.35, 1)
end

local function brace(w: Doors.Way)
	if Interact.bracing == w then
		return
	end
	Interact.unbrace()
	Interact.bracing = w
	Body.brace = 1
	lastBrace, sentBrace, bracedAt = -9, -1, clock
	stepped, palms, there = 0, 0, false
end

function Interact.unbrace()
	local w = Interact.bracing
	if w then
		Interact.bracing = nil
		Body.brace = 0
		Hands.letGo("brace")
		lookIn = 0
		if there then
			Net.Act:FireServer("brace", w.id, 0)
		end
	end
end

-- Both hands on whatever's there: the leaf, or the boards. What you're holding goes flat across it under your palm.
local function lay(w: Doors.Way)
	local armed = Hands.name ~= ""
	for _, side in { "L", "R" } do
		local s = if side == "L" then -1 else 1
		Hands.reach(side, "brace", function()
			local leaf = if Doors.broken(w) or not w.leaf then w.at * CFrame.new(0, 3.4, 0) else Doors.leafAt(w)
			local p = leaf:PointToObjectSpace(Body.cf.Position)
			local z = if p.Z > 0 then 1 else -1
			-- under your own shoulders, not in the middle of the door
			local x = math.clamp(p.X, -w.width / 2 + 0.9, w.width / 2 - 0.9) + z * s * 0.62
			local y, out = math.min(p.Y, 1.9) - 0.66 + 0.14 * s, 0.13
			local far, high = 1.4, y
			for b in w.boards do
				-- a board on your side of it is what your hands go to
				local q = leaf:PointToObjectSpace(b.Position)
				if q.Z * z > 0 and math.abs(q.Y - y) < far then
					far, high, out = math.abs(q.Y - y), math.clamp(y, q.Y - 0.28, q.Y + 0.08), math.abs(q.Z) + 0.12
				end
			end
			local at = leaf * Vector3.new(x, high, z * (out + math.abs(w.rattle) * 0.05))
			local n, right = leaf.ZVector * z, leaf.XVector * z
			if side == "R" and armed then
				return Hands.grasp("R", at + n * 0.08, UP * 0.66 - right * 0.75, UP * 0.75 + right * 0.66, 0.03)
			end
			return Hands.palm(side, at, n, UP + leaf.XVector * (z * s * 0.25))
		end, if side == "R" and armed then "grip" else "splay", 0.13, 1e9)
	end
end

-- something on the other side of the door you're holding
function Interact.slam(force: number)
	local k = math.clamp(force / 60, 0.25, 1.6)
	local w = Interact.bracing
	local back = if w then w.at.ZVector * Doors.side(w, Body.feet) else -Body.heading(Body.yaw)
	Body.jolt(-0.6 * k, (math.random() - 0.5) * 0.8 * k, (math.random() - 0.5) * 1.4 * k)
	Body.push += back * (6.5 * k)
	Body.dip(0.9 * k)
	-- it takes it out of you, and there's no getting your breath back while it keeps on
	Body.effort = math.min(1.2, Body.effort + 0.1 * k)
	Body.strain = 1.1
	Haptics.play("slam", math.min(1, 0.5 + 0.5 * k))
	if math.random() < 0.6 then
		Ear.play("Grunt", nil, { vol = 0.6 })
	end
	if k > 0.6 and Body.surface then
		Ear.play("Cloth", nil, { vol = 0.8, pitch = 0.8 })
	end
end

local function holding(dt: number)
	local yaw = Body.heading(Body.yaw)
	local move = yaw * Input.move.Y + Vector3.new(-yaw.Z, 0, yaw.X) * Input.move.X
	local w = Interact.bracing
	if not w then
		-- walking into a door that something's trying to come through is as good as asking
		local into: Doors.Way? = nil
		if move.Magnitude > 0.4 and Body.grounded and not Body.climb and not Interact.boarding and not Hands.swing and Hands.shoving == 0 then
			for _, x in Doors.list do
				if x.kind ~= "arch" and (x.at.Position - Body.feet).Magnitude < 6 then
					local p = x.at:PointToObjectSpace(Body.feet)
					local n = x.at.ZVector * (if p.Z > 0 then 1 else -1)
					if math.abs(p.X) < x.width / 2 + 0.3 and math.abs(p.Z) < 2.7 and math.abs(p.Y) < 3 and move:Dot(-n) > 0.4 and yaw:Dot(-n) > 0.5 and solid(x) and threat(x) and not (leftOff == x and clock - leftAt < 1.5) and not (want and want ~= x) then
						into = x
					end
				end
			end
		end
		pressed = if into then pressed + dt else 0
		if into and pressed > 0.16 then
			pressed = 0
			brace(into)
		end
		return
	end
	local p = w.at:PointToObjectSpace(Body.feet)
	local side = if p.Z > 0 then 1 else -1
	local n = w.at.ZVector * side
	-- stepping off it: back, or along the wall
	local off, along = move:Dot(n), math.abs(move:Dot(w.at.XVector))
	stepped = if off > 0.35 or (along > 0.62 and off > -0.35) then stepped + dt else 0
	if stepped > 0.14 or not solid(w) or Body.climb or Body.loss > 0 or Interact.boarding or Hands.swing or Hands.shoving > 0 or Hands.stomping then
		Interact.unbrace()
		return
	end
	-- boots find somewhere to push from, arms bent. From across the room you throw yourself at it; a blow shoves you back
	-- off it and you lean in again
	local out = 0
	for b in w.boards do
		if w.at:PointToObjectSpace(b.Position).Z * side > 0 then
			out = 0.6
		end
	end
	local facing = yaw:Dot(-n) > 0.25
	local want = Vector3.new(math.clamp(p.X, -w.width / 2 + 0.9, w.width / 2 - 0.9), 0, side * (out + (if facing then 1.4 else 1)))
	local err = (w.at * Vector3.new(want.X, p.Y, want.Z) - Body.feet) * FLAT
	local far = err.Magnitude
	Body.push = Body.push:Lerp(if far > 2.2 then err.Unit * 13 else err * 5.5, math.min(1, dt * (if there then 7 else 12)))
	if not there and far < 1.7 then
		there = true
		Body.jolt(-0.5, 0, 0)
		Ear.play("HandOnWood", w.at * Vector3.new(0, 4, 0))
		Haptics.play("press", 0.9)
	elseif far > 4.5 and there or not there and clock - bracedAt > 1.3 then
		Interact.unbrace() -- something in the way, or you've been thrown right off it
		return
	end
	local how = if not there then 0 elseif facing then 1 else -1
	if how ~= palms then
		palms = how
		if how == 1 then
			lay(w)
		else
			Hands.letGo("brace")
			if how == -1 then
				Ear.play("Cloth", nil, { vol = 0.8 })
			end
		end
	end
	Body.against = if facing then 1 else -1
	local strength = weight()
	if there and (clock - lastBrace > 2 or (clock - lastBrace > 0.3 and math.abs(strength - sentBrace) > 0.05)) then
		lastBrace, sentBrace = clock, strength
		Net.Act:FireServer("brace", w.id, strength)
	end
end

local function drives(): boolean
	return (Hands.item.nails or 0) > 0
end

-- Does the view pass through this gap, and how far off are you? Also how far wide of it you're looking (0 if it's right through
-- it) and how far away that is, for choosing between two that are side by side.
local function overWay(w: Doors.Way, eye: Vector3, look: Vector3): (number?, number, number, number)
	local p = w.at:PointToObjectSpace(eye)
	local d = w.at:VectorToObjectSpace(look)
	local flat = Vector3.new(math.max(0, math.abs(p.X) - w.width / 2), 0, p.Z).Magnitude
	if flat > 7.5 or p.Y > w.head + 3 or p.Y < -3 then
		return nil, flat, 0, 0
	end
	if math.abs(d.Z) > 0.08 and p.Z * d.Z < 0 then
		local t = -p.Z / d.Z
		local q = p + d * t
		if t < 11 and math.abs(q.X) < w.width / 2 + 0.7 and q.Y > w.sill - 1.6 and q.Y < w.head + 1.4 then
			local wide = math.max(0, math.abs(q.X) - w.width / 2) + math.max(0, w.sill - q.Y, q.Y - w.head)
			return 0.05 + flat * 0.02, flat, wide, t
		end
	end
	return nil, flat, 0, 0
end

-- The one door or window you're looking at. Only ever one: with two side by side, what the buttons say has to be about the one
-- in the middle of the screen, whatever's going on at the other. If it's between the two, one that's being broken into comes first
local function aimedAt(eye: Vector3, look: Vector3): (Doors.Way?, number)
	local best: Doors.Way?, score, least = nil, 0, 1e9
	for _, w in Doors.list do
		if w.kind ~= "arch" then
			local s, _, wide, t = overWay(w, eye, look)
			if s then
				local miss = wide + t * 0.02 - (if wide > 0 and threat(w) then 1 else 0)
				if miss < least then
					best, score, least = w, s, miss
				end
			end
		end
	end
	return best, score
end

-- Could this be boarded up, and if not, what's missing?
-- Says whether there's one hanging by a nail.
local function boardable(w: Doors.Way, boards: number, ready: boolean): boolean
	if w.width <= 2 or w.slots == 0 then
		return false
	end
	local mine = Doors.side(w, Body.feet)
	local loose = false
	for p in w.boards do
		if p:GetAttribute("Nails") == 1 and p:GetAttribute("Hung") ~= 0 and p:GetAttribute("Side") == mine then
			loose = true
		end
	end
	if not loose and boards >= w.slots then
		return false
	end
	local nails, planks = Items.have(Interact.bag.counts, "nails") + Gun.nails(), Items.have(Interact.bag.counts, "plank")
	if drives() and ready and (loose and nails >= 1 or planks > 0 and nails >= 2) then
		want = w
		return loose
	end
	if (w.at.Position - Body.feet).Magnitude < 7 then
		local tool = false
		for i = 1, #Interact.bag.tools do
			local t = Interact.bag.tools[i]
			local item = t and Items.all[t.name]
			tool = tool or (item ~= nil and (item.nails or 0) > 0)
		end
		Interact.lack = if loose and (nails < 1 or not tool) then "loose" elseif not tool then "tool" elseif planks < 1 and not loose then "plank" elseif nails < 2 then "nails" elseif not drives() then "hand" elseif not ready then "shut" else nil
	end
	return loose
end

local function endBoarding(drop: boolean)
	local b = Interact.boarding
	if b then
		Interact.boarding = nil
		Hands.letGo("plank")
		if drop then
			Net.Act:FireServer("unhold", b.way.id, b.slot)
		end
	end
end

-- A plank, up across it
local function lift(w: Doors.Way)
	if clock - boardAsk > 0.8 then
		boardAsk = clock
		Interact.unbrace()
		Net.Act:FireServer("board", w.id)
		Hands.reach("L", "plank", function()
			return Hands.palm("L", Body.cf * Vector3.new(-0.5, -0.5, -1.7), -Body.cf.LookVector, UP)
		end, "flat", 0.18, 0.7)
	end
end

-- Open it in their faces. It's a shove, with a door on the end of it
local function throwOpen(w: Doors.Way)
	if Doors.open(w) >= 0.3 or Doors.broken(w) or not Hands.shove() then
		return
	end
	leftOff, leftAt = w, clock
	local power = Hands.push
	Interact.unbrace()
	task.delay(0.13, function()
		if Body.alive and Doors.open(w) < 0.3 and not Doors.broken(w) then
			Doors.push(w.id, 1, 3, power)
			Haptics.play("clang", 0.8)
			Body.jolt(-0.5, 0, 0.3)
		end
	end)
end

-- What can be done about a door or a gap, each of them one press of the small button
-- The boards you could take down from where you're standing, the easiest to get at first: the ones on your side, and with
-- something in your bag to get behind them with, the ones on the other. Also how good a lever it is
local function pullable(w: Doors.Way): ({ Doors.Board }, number)
	local mine, lever = Doors.side(w, Body.feet), 0
	for i = 1, #Interact.bag.tools do
		local t = Interact.bag.tools[i]
		local item = t and Items.all[t.name]
		lever = math.max(lever, if item then item.pry or 0 else 0)
	end
	local out: { Doors.Board } = {}
	for p, b in w.boards do
		local near = p:GetAttribute("Side") == mine
		if p.Parent and p:GetAttribute("Nails") ~= 0 and (near or lever > 0) then
			table.insert(out, b)
		end
	end
	local order = { [5] = 1, [1] = 2, [4] = 3, [2] = 4, [3] = 5 }
	table.sort(out, function(a: Doors.Board, b: Doors.Board)
		local x, y = a.part:GetAttribute("Side") == mine, b.part:GetAttribute("Side") == mine
		if x ~= y then
			return x
		end
		return (order[a.slot] or 9) < (order[b.slot] or 9)
	end)
	return out, lever
end

-- Taking them down again, one after another for as long as you hold it. You keep the plank and the nails
local function takeDown(w: Doors.Way, at: Vector3, score: number): Choice?
	local boards, lever = pullable(w)
	if #boards == 0 then
		return nil
	end
	local secs = if lever >= 0.9 then 0.85 elseif lever > 0 then 1.15 else 2.3
	local gone: { [Doors.Board]: boolean } = {}
	local function nextOne(): Doors.Board?
		for _, b in boards do
			if not gone[b] and b.part.Parent then
				return b
			end
		end
		return nil
	end
	local on: Doors.Board? = nil
	local tugIn = 0
	local function begin()
		on = nextOne()
		local b = on
		if not b then
			return
		end
		tugIn = 0
		Ear.play("Groan", b.part.Position, { vol = 0.25, pitch = 1.1 })
		local bare = Hands.name == ""
		for _, side in { "L", "R" } do
			if side == "L" or bare then
				local s = if side == "L" then -1 else 1
				Hands.reach(side, "pry", function()
					-- fingers over the top edge, near enough to the middle to reach
					local p = b.part
					local out = if p.Parent then p.CFrame.LookVector else -Body.cf.LookVector
					local mid = if p.Parent then p.Position else at
					local spot = mid + Body.cf.RightVector * (0.9 * s) + UP * 0.35 + out * (0.12 + 0.1 * math.sin(clock * 9))
					return Hands.palm(side, spot, out, -UP + Body.cf.RightVector * (-0.2 * s))
				end, "hook", 0.16, 999)
			end
		end
	end
	return {
		key = "pry" .. w.id, verb = "TAKE DOWN", label = if #boards > 1 then #boards .. " BOARDS" else "THE BOARD", at = at, score = score, hold = secs,
		start = begin,
		keep = function(dt: number)
			Body.effort = math.min(1.1, Body.effort + dt * (if lever > 0 then 0.03 else 0.06))
			tugIn -= dt
			local b = on
			if tugIn <= 0 and b then
				tugIn = 0.34
				b.xv += 1.6
				w.moving = true
				Haptics.play("creak", 0.5, 0.25)
			end
			return b ~= nil and (Body.feet - w.at.Position).Magnitude < 8 and not Herd.facing and not (Interact.alone and Input.move.Magnitude > 0.5)
		end,
		done = function()
			local b = on
			if b then
				gone[b] = true
				Net.Act:FireServer("pry", w.id)
				Body.jolt(0.35, 0, 0.25)
				Haptics.play("tap", 0.8)
			end
			Hands.letGo("pry")
		end,
		again = function(): boolean
			return nextOne() ~= nil and not threat(w)
		end,
		stop = function()
			Hands.letGo("pry")
		end,
	}
end

local function openIt(w: Doors.Way, at: Vector3, score: number): Choice
	return {
		key = "door" .. w.id, verb = "OPEN", label = "DOOR", at = at, score = score,
		start = function()
			Hands.reach("L", "door", function()
				return handle(w)
			end, "hook", 0.12, 0.4)
		end,
		keep = function(_dt: number)
			if heldFor > 0.38 then
				brace(w)
			end
			return Interact.bracing == nil and (Body.feet - w.at.Position).Magnitude < 7 and w.leaf ~= nil
		end,
		tap = function()
			if threat(w) and not (leftOff == w and clock - leftAt < 3) then
				-- something hit it while your thumb was on its way down
				brace(w)
				return
			end
			Hands.reach("L", "door", function()
				return handle(w)
			end, "hook", 0.12, 0.34)
			Doors.push(w.id, 1, if Body.crouched then 0 elseif Body.speed > 10 then 2 else 1)
		end,
		stop = function()
			Hands.letGo("door")
		end,
	}
end

local function shutIt(w: Doors.Way, at: Vector3, score: number): Choice
	return {
		key = "shut" .. w.id, verb = "CLOSE", label = "DOOR", at = at, score = score,
		start = function()
			Hands.reach("L", "door", function()
				return handle(w)
			end, "hook", 0.14, 0.4)
			Doors.push(w.id, 0, if Body.crouched then 0 elseif Input.run or Body.fear > 0.6 then 2 else 1)
		end,
	}
end

local function middle(w: Doors.Way): Vector3
	return w.at * Vector3.new(0, math.clamp((w.sill + w.head) / 2, 3.2, 5), 0)
end

local function atWay(w: Doors.Way, score: number): Choice?
	local boards, at = Doors.count(w), middle(w)
	local shut = Doors.open(w) < 0.3
	local leaf = w.kind == "door" and not Doors.broken(w)
	local held = Interact.bracing == w
	local wanted = not held and threat(w)
	local loose = boardable(w, boards, not leaf or shut)
	if held then
		return nil -- you're on it already
	elseif w.kind == "window" and not wanted and count("tripline") > 0 and not w.model:GetAttribute("TinSide")
		and Acoustics.houseAt(Body.feet + UP) and (Body.feet + UP*3 - at).Magnitude < 8
		and ((want ~= w and boards == 0) or Body.cf:PointToObjectSpace(w.at * Vector3.new(0,w.sill,0)).Y > -.45) then
		local job = Fieldwork.action("hang", "tripline", at, 1.6, function()
			Net.Act:FireServer("hangLine", w.id)
		end)
		job.verb, job.label, job.score = "HANG", "TIN WARNING LINE", score + .04
		return job
	elseif want == w and not leaf then
		-- (at a door that's shut there's nothing to hit but the door, so there it's the big button's)
		return {
			key = "board" .. w.id, verb = "BOARD", label = if loose then "ONE MORE NAIL" elseif boards > 0 then "ANOTHER BOARD" else "BOARD IT UP", at = at, score = score + 0.04,
			start = function()
				lift(w)
			end,
		}
	elseif boards > 0 and not wanted then
		local c = takeDown(w, at, score + 0.1)
		if c then
			return c
		end
	end
	local lately = leftOff == w and clock - leftAt < 3 and Doors.since(w) > 2.5
	if (boards > 0 and (wanted or Acoustics.houseAt(Body.feet + UP) ~= nil)) or (leaf and shut and wanted and not lately) then
		-- one press, and you're holding it
		return {
			key = "brace" .. w.id, verb = "BRACE", label = if boards > 0 then "HOLD THE BOARDS" else "HOLD THE DOOR", at = at, score = if wanted then score - 0.2 else score + 0.1,
			start = function()
				brace(w)
			end,
		}
	elseif leaf and shut and boards == 0 then
		return openIt(w, at, score)
	elseif leaf and not shut then
		return shutIt(w, at, score)
	end
	return nil
end

-- You're on a door already. While it's being hit, no amount of hammering at the button lets go of it: you have to step away
local function holdingIt(w: Doors.Way): Choice
	local k, hit = weight(), Doors.since(w) < 2.5 or clock - bracedAt < 0.8
	local how = if k > 0.82 then "HOLDING" elseif k > 0.6 then "TIRING" else "SLIPPING"
	return {
		key = "brace", verb = if hit then how else "LET GO", label = if hit then "" else how, at = middle(w), score = 0.3,
		start = function()
			if not hit then
				leftOff, leftAt = w, clock
				Interact.unbrace()
			end
		end,
	}
end

local function sealIt(at: Vector3): Choice
	return {
		key = "seal", verb = "SEAL IT", label = "PACK THE CRACK", at = at, score = 0.2, hold = 2.6,
		start = function()
			Ear.play("Cloth", nil, { vol = 1 })
			for _, side in { "L", "R" } do
				local s = if side == "L" then -1 else 1
				Hands.reach(side, "seal", function()
					local c = Body.cf
					return Hands.palm(side, c * Vector3.new(0.4 * s + 0.1 * math.sin(clock * 5 + s), -0.7 + 0.12 * math.cos(clock * 5 + s), -1.7), -c.LookVector, UP)
				end, "splay", 0.25, 3)
			end
		end,
		keep = function(_dt: number)
			Haptics.play("drag", 0.4, 0.45)
			return Body.speed < 3
		end,
		done = function()
			Hands.letGo("seal")
			Net.Act:FireServer("seal")
		end,
		stop = function()
			Hands.letGo("seal")
		end,
	}
end

-- The rope in the church porch
local function ringIt(p: BasePart, score: number): Choice
	local t = 0
	return {
		key = "ring", verb = "RING IT", label = "THE CHURCH BELL", at = Vector3.new(p.Position.X, Body.cf.Position.Y, p.Position.Z), score = score, hold = 1.5,
		start = function()
			t = 0
			Ear.play("RopePull", p.Position, { vol = 1 })
			for _, side in { "L", "R" } do
				local s = if side == "L" then 0 else 1
				Hands.reach(side, "ring", function()
					-- up, take the weight, and down with all of yours
					local y = 1.3 - 2.5 * math.clamp(t / 1.3, 0, 1) ^ 2
					local at = Vector3.new(p.Position.X, Body.cf.Position.Y + y + s * 0.42, p.Position.Z)
					local out = (Body.cf.Position - at) * FLAT
					out = if out.Magnitude > 0.05 then out.Unit else -Body.cf.LookVector
					return Hands.palm(side, at, UP:Cross(out) * (if side == "L" then 1 else -1), UP)
				end, "fist", 0.25, 2)
			end
		end,
		keep = function(dt: number)
			t += dt
			if t > 0.4 then
				Haptics.play("drag", 0.5, 0.3)
			end
			return Body.speed < 3
		end,
		done = function()
			Hands.letGo("ring")
			Body.jolt(0.5, 0, 0)
			Net.Act:FireServer("ring", p)
		end,
		stop = function()
			Hands.letGo("ring")
		end,
	}
end

-- The one the Bellwether left. Both hands on it, and get it going
local function rockIt(p: BasePart, at: Vector3, score: number): Choice
	local t = 0
	return {
		key = "rock", verb = "RING IT", label = "HIS BELL", at = at, score = score, hold = 0.9,
		start = function()
			t = 0
			for _, side in { "L", "R" } do
				local s = if side == "L" then -1 else 1
				Hands.reach(side, "rock", function()
					local cf = Body.cf
					local out = (cf.Position - p.Position) * FLAT
					out = if out.Magnitude > 0.05 then out.Unit else -cf.LookVector
					local on = p.Position + out * (1.95 - 0.35 * math.sin(math.min(t / 0.9, 1) * math.pi * 1.5)) + UP * (cf.Position.Y - p.Position.Y - 0.9) + cf.RightVector * (0.6 * s)
					return Hands.palm(side, on, out, UP)
				end, "flat", 0.2, 1.4)
			end
		end,
		keep = function(dt: number)
			t += dt
			Haptics.play("drag", 0.4, 0.3)
			return Body.speed < 3
		end,
		done = function()
			Hands.letGo("rock")
			Body.jolt(0.4, 0, 0)
			Net.Act:FireServer("ring", p)
		end,
		stop = function()
			Hands.letGo("rock")
		end,
	}
end

-- The chain in the foreman's office
local function pullIt(p: BasePart, score: number): Choice
	local ready = p:GetAttribute("Ready") == true
	local home: CFrame = (p:GetAttribute("Home") or p.CFrame) :: CFrame
	p:SetAttribute("Home", home)
	local t = 0
	return {
		key = "pull", verb = "PULL IT", label = if ready then "THE SHIFT WHISTLE" else "NO PRESSURE YET", at = home.Position, score = score, hold = if ready then 1.1 else 0.4,
		start = function()
			t = 0
			Ear.play("Chain", home.Position, { vol = 0.8, pitch = 1.3 })
			Hands.reach("R", "pull", function()
				local out = (home.Position - Body.cf.Position) * FLAT
				out = if out.Magnitude > 0.05 then out.Unit else Body.cf.LookVector * FLAT
				return Hands.grasp("R", p.Position, UP:Cross(out), UP * 0.75 + out * 0.65, 0.1)
			end, "grip", 0.25, 2)
		end,
		keep = function(dt: number)
			t += dt
			p.CFrame = home * CFrame.new(0, -0.42 * math.clamp((t - 0.3) / 0.35, 0, 1), 0)
			return Body.speed < 3
		end,
		done = function()
			Hands.letGo("pull")
			p.CFrame = home
			Body.jolt(0.3, 0, 0)
			if p:GetAttribute("Ready") then
				Net.Act:FireServer("pull", p)
			end
		end,
		stop = function()
			Hands.letGo("pull")
			p.CFrame = home
		end,
	}
end

-- Seeing to yourself: a bandage, a drink, a strap, or just pressing on it
local remedies: {[string]: string} = {
	["PLANT BANDAGE"]="plantbandage", SPLINT="splint", ["MOSS POULTICE"]="poultice",
	BANDAGE="rags", PRESS="press", ["PATCH UP"]="medbox", ["STRAP IT"]="tape",
	["CLEAN IT"]="vinegar", VINEGAR="vinegar",
	DRINK="water", ["TINNED FOOD"]="food", ["RAW MEAT"]="meat", ["COOKED MEAT"]="cooked",
}
-- Same selection for touch and the quick-use key. Nearby supplies can
-- change while the animation runs, so carry this exact choice to the server.
local function medicine(quick: boolean): (string?,string)
	if Body.bleed > (if quick then .02 else .05) then
		if count("rags") > 0 then return "BANDAGE","STOP THE BLEEDING" end
		if count("plantbandage") > 0 then return "PLANT BANDAGE","SLOW THE BLEEDING" end
		return "PRESS","HOLD IT SHUT"
	end
	if Body.hp < (if quick or count("poultice")>0 then 65 else 45) and count("medbox")>0 then
		return "PATCH UP","FIRST AID TIN"
	end
	if math.max(Body.ankle,Body.arm) > (if quick then .2 else .35) then
		local where = if Body.ankle > Body.arm then "ANKLE" else "ARM"
		if count("tape")>0 then return "STRAP IT","TAPE · "..where end
		if count("splint")>0 then return "SPLINT",where end
	end
	if Body.raw and count("vinegar")>0 then return "CLEAN IT","VINEGAR" end
	if Body.hp < 100 and not Body.poultice and count("poultice")>0 then
		if Body.hp < 95 and count("medbox")>0 then return "PATCH UP","FIRST AID TIN" end
		return "MOSS POULTICE","20 HEALTH OVER 20 SECONDS"
	end
	if (Body.hp < (if quick then 88 else 85) or Body.food < (if quick then .72 else .45)) and count("cooked")>0 then return "EAT","COOKED MEAT" end
	if Body.water_ < (if quick then .7 else .4) and count("water")>0 then return "DRINK","WATER" end
	if Body.food < (if quick then .72 else .4) and count("food")>0 then return "EAT","TINNED FOOD" end
	if Body.food < (if quick then .30 else .28) and count("meat")>0 then return "EAT","RAW MEAT" end
	if Body.set >= Rules.FELT and not Body.stayed and count("vinegar")>0 then return "VINEGAR","HOLD IT BACK" end
	return nil,""
end

local dressing: { [string]: string } = {
	["PLANT BANDAGE"] = "Cloth", SPLINT = "TapWood", ["MOSS POULTICE"] = "Plip",
	BANDAGE = "Tear", ["STRAP IT"] = "TapePull", ["PATCH UP"] = "Rattle",
}
local function mending(verb: string, label: string): Choice
	local wrap = dressing[verb]
	local press = verb == "PRESS"
	return {
		key = "mend", verb = verb, label = label, at = Body.cf * Vector3.new(0, -1, -2), score = 2, hold = if press then 2.6 elseif wrap then 1.8 else 1.2, low = true,
		start = function()
			if press then
				-- a palm clamped over the other forearm, bearing down
				Ear.play("Cloth", nil, { vol = 0.7 })
				Hands.reach("L", "mend", function()
					local c = Body.cf * CFrame.new(0.3, -0.72 + 0.02 * math.sin(clock * 9), -1.12)
					return CFrame.new(c.Position) * Body.cf.Rotation * CFrame.fromMatrix(Vector3.zero, Vector3.new(0.1, 0.2, 0.97).Unit, Vector3.new(0.95, 0.1, -0.25).Unit)
				end, "fat", 0.3, 3)
			elseif wrap then
				Ear.play(wrap, nil, { vol = if wrap == "Plip" then 0.39 else 0.8, plain = true })
				Hands.reach("L", "mend", function()
					-- round and round the other arm
					local a = clock * 7
					local c = Body.cf * CFrame.new(0.34 + 0.16 * math.cos(a), -0.72 + 0.14 * math.sin(a), -1.15)
					return CFrame.new(c.Position) * Body.cf.Rotation * CFrame.fromMatrix(Vector3.zero, Vector3.new(0.1, 0.2, 0.97).Unit, Vector3.new(0.95, 0.1, -0.25).Unit)
				end, "pinch", 0.25, 2.4)
			elseif verb == "CLEAN IT" or verb == "VINEGAR" then
				-- held out in front, and tipped over the other hand
				Ear.play("StepWater", nil, { delay = 0.5, vol = 0.6, pitch = 1.3 })
				Ear.play("Pain", nil, { delay = 0.8, vol = 0.3 })
				local t0 = clock
				Held.show("jug", function()
					local tip = 0.2 - 1.05 * math.clamp((clock - t0 - 0.25) / 0.6, 0, 1) + 0.03 * math.sin(clock * 9)
					local x, y = Vector3.new(math.cos(tip), math.sin(tip), 0), Vector3.new(-math.sin(tip), math.cos(tip), 0)
					local cam = Body.cf
					local thing = cam * CFrame.fromMatrix(Vector3.new(-0.12, -0.42, -1.2) - y * 0.3, x, y)
					return thing, Hands.grasp("L", thing * Vector3.new(-0.2, 0.12, 0), thing.YVector, cam.UpVector * 0.8 + cam.LookVector * 0.5, 0.05)
				end, "fat", 0.28, 3)
			elseif verb == "DRINK" then
				Ear.play("Drink", nil, { delay = 0.4 })
				-- by the handle, with the neck of it to your mouth and the rest of it tipping up
				local t0 = clock
				Held.show("jug", function()
					local tip = 0.42 - 0.5 * math.clamp((clock - t0 - 0.3) / 1.2, 0, 1) + 0.03 * math.sin(clock * 11)
					local y, x = Vector3.new(0, math.sin(tip), math.cos(tip)), Vector3.new(0, math.cos(tip), -math.sin(tip))
					local cam = Body.cf
					local thing = cam * CFrame.fromMatrix(Vector3.new(0.02, -0.44, -0.52) + x * 0.2 - y * 0.45, x, y)
					return thing, Hands.grasp("L", thing * Vector3.new(0.2, 0.12, 0), thing.YVector, cam.UpVector * 0.8 - cam.RightVector * 0.6, 0.05)
				end, "fat", 0.28, 3)
			else
				Ear.play("Eat", nil, { delay = 0.3 })
				local t0 = clock
				Held.show("can_old", function()
					-- a look at what's in it, and then up, twice
					local u = math.clamp((clock - t0 - 0.3) / 0.45, 0, 1)
					u = u * u * (3 - 2 * u) - 0.35 * math.max(0, math.sin((clock - t0 - 0.75) * 9)) * (if clock - t0 > 0.75 then 1 else 0)
					local cam = Body.cf
					local thing = cam * CFrame.new(-0.16 + 0.14 * u, -0.52 + 0.06 * u, -0.98 + 0.4 * u) * CFrame.Angles(0.42 + 0.75 * u, 0, 0.12)
					return thing, Hands.grasp("L", thing * Vector3.new(0, 0.03, 0), thing.YVector, cam.LookVector + cam.RightVector * 0.3, 0.13)
				end, "fat", 0.28, 3)
			end
			Body.noise("item", 40, 0)
		end,
		keep = function(_dt: number)
			return Body.speed < 9
		end,
		done = function()
			Hands.letGo("mend")
			Held.hide()
			Net.Act:FireServer("mend", remedies[verb] or remedies[label])
			if press then
				Fx.wet = math.min(1, Fx.wet + 0.25)
			end
		end,
		stop = function()
			Hands.letGo("mend")
			Held.hide()
		end,
	}
end

-- One particular thing out of the pack: what you'd do with it, and what's written under that; or why you wouldn't, if it's for
-- that sort of thing at all. It's never more than the server would let you
function Interact.tend(name: string): (string?, string, string)
	local lame = math.max(Body.ankle, Body.arm) > 0.2
	if name == "rags" or name == "plantbandage" or name == "press" then
		if Body.bleed <= 0.02 then
			return nil, "", "You aren't bleeding."
		elseif name == "rags" then
			return "BANDAGE", "STOP THE BLEEDING", ""
		end
		return if name == "press" then "PRESS" else "PLANT BANDAGE", if name == "press" then "HOLD IT SHUT" else "SLOW THE BLEEDING", ""
	elseif name == "medbox" then
		if Body.hp < 95 then
			return "PATCH UP", "FIRST AID TIN", ""
		end
		return nil, "", "You aren't hurt enough to open it."
	elseif name == "tape" or name == "splint" then
		if lame then
			local where = if Body.ankle > Body.arm then "ANKLE" else "ARM"
			return if name == "tape" then "STRAP IT" else "SPLINT", if name == "tape" then "TAPE · " .. where else where, ""
		end
		return nil, "", if name == "splint" then "Nothing's sprained." else ""
	elseif name == "poultice" then
		if Body.poultice or Body.hp >= 100 then
			return nil, "", if Body.poultice then "There's one on you already." else "You aren't hurt."
		end
		return "MOSS POULTICE", "20 HEALTH OVER 20 SECONDS", ""
	elseif name == "vinegar" then
		if Body.raw then
			return "CLEAN IT", "VINEGAR", ""
		elseif Body.set >= Rules.FELT and not Body.stayed then
			return "VINEGAR", "HOLD IT BACK", ""
		end
		return nil, "", if Body.stayed then "It's held back for now. Keep the rest." elseif Body.bleed > 0.05 then "Stop the bleeding first. Then wash it." else "Washes out a claw wound, before the Set gets in."
	elseif name == "cooked" then
		if Body.hp < 88 or Body.food < 0.72 then
			return "EAT", "COOKED MEAT", ""
		end
		return nil, "", "You aren't hungry."
	elseif name == "food" then
		if Body.food < 0.72 then
			return "EAT", "TINNED FOOD", ""
		end
		return nil, "", "You aren't hungry."
	elseif name == "meat" then
		if Body.food < 0.3 then
			return "EAT", "RAW MEAT", ""
		end
		return nil, "", "Cook it first. You aren't that hungry."
	elseif name == "water" then
		if Body.water_ < 0.7 then
			return "DRINK", "WATER", ""
		end
		return nil, "", "You aren't thirsty."
	end
	return nil, "", ""
end
function Interact.treat(name: string)
	local verb, label = Interact.tend(name)
	if verb and not Interact.active then
		Interact.busy(mending(verb, label))
	end
end

-- With a plank held up both hands are full, and all the small button can do is put it down again
local function putDown(w: Doors.Way): Choice
	return {
		key = "plank", verb = "LET GO", label = "PLANK", at = w.at * Vector3.new(0, 4, 0), score = 0,
		start = function()
			endBoarding(true)
		end,
	}
end

-- Nobody's coming, or not in time
local function yielding(): Choice
	return {
		key = "yield", verb = "GIVE UP", label = "", at = Body.cf.Position, score = 0, hold = 2.2, low = true,
		done = function()
			Net.Act:FireServer("yield")
		end,
	}
end

-- A friend on the floor: both hands under the arms, and up. It takes a few seconds, and anything can get at you while it does
local function lifting(m: Others.Mate): Choice
	local LIFT = 3.2 * Learned.sum.lift
	local lap, far, was, heave = 0, 0, Body.crouched, 1
	local function over(done: boolean)
		Hands.letGo("lift")
		Hands.bend = nil
		local t = Interact.bag.tools[Interact.bag.hand]
		Hands.equip(if t then t.name else "", if t then t.kit else nil)
		if not was then
			Body.crouched = false
		end
		Net.Act:FireServer("lift", m.seat, if done then "done" else "off")
	end
	return {
		key = "lift", verb = "HELP UP", label = "", at = m.pos + UP * 1.2, score = -1, hold = LIFT,
		start = function()
			lap, far, was = 0.55, 0, Body.crouched
			Body.crouched = true
			Net.Act:FireServer("lift", m.seat, "on")
			Hands.equip("")
			local by = Others.holds(m)
			for _, side in { "L", "R" } do
				Hands.reach(side, "lift", function()
					return Others.hold(m, side, by[side])
				end, "hook", 0.35, LIFT + 1)
			end
			Ear.play("Cloth", m.pos + UP, { vol = 0.9 })
		end,
		keep = function(dt: number)
			far += dt / LIFT
			lap += dt
			local ix, bones = m.w.rig.index, m.w.rig.world
			Hands.bend = { deep = 1.5 * (1 - far * far), at = bones[ix.Chest].Position }
			-- in close enough to get your arms round them
			local off = (bones[ix.Chest].Position:Lerp(bones[ix.Pelvis].Position, 0.35) - Body.feet) * FLAT
			if off.Magnitude > 2.3 then
				Body.push = off.Unit * math.min(7, (off.Magnitude - 2.3) * 6)
			end
			if lap > 0.8 then
				lap, heave = 0, -heave
				Body.jolt(-0.35, 0, 0.4 * heave)
				Ear.play("Cloth", m.pos + UP, { vol = 0.8 })
				Ear.play("Grunt", nil, { vol = 0.25 + 0.2 * far })
				Haptics.play("drag", 0.7)
				Body.noise("body", 46, 0.3)
				Body.effort = math.min(1.2, Body.effort + 0.03)
			end
			return m.down and m.root.Parent ~= nil and ((m.pos - Body.feet) * FLAT).Magnitude < 7.5 and Input.move.Magnitude < 0.6
		end,
		done = function()
			over(true)
			Ear.play("Out2", nil, { vol = 0.6 })
		end,
		stop = function()
			over(false)
		end,
	}
end

-- Somewhere to lie down, in a house you've kept
local function bedIt(p: BasePart, at: Vector3, score: number): Choice
	return {
		key = "bed", verb = "LIE DOWN", label = Abed.NAMES[p.Name] or "", at = at, score = score,
		start = function()
			Interact.unbrace()
			Net.Act:FireServer("bed", p)
		end,
	}
end

-- The other thing you might want to do about whatever's in front of you. There's a button for shoving people, and when there
-- aren't any it may as well say something useful
local function other(c: Choice?): Second?
	local w = Interact.bracing or (if c then c.way else nil)
	if not w or Herd.facing then
		return nil
	end
	local way = w :: Doors.Way
	local boards = Doors.count(way)
	if way.kind == "door" and not Doors.broken(way) and Doors.open(way) < 0.3 and boards == 0 then
		if Interact.bracing or threat(way) then
			return { verb = "OPEN", act = function()
				throwOpen(way)
			end }
		end
	elseif Interact.bracing then
		boardable(way, boards, true)
		if want == way then
			return { verb = "BOARD", act = function()
				lift(way)
			end }
		end
	elseif c and c.verb == "BOARD" then
		if boards > 0 and threat(way) then
			return { verb = "BRACE", act = function()
				brace(way)
			end }
		end
		local down = if boards > 0 then takeDown(way, middle(way), 0) else nil
		if down then
			-- (the small button's for putting another up, so this one sees to them by itself till you walk off)
			return { verb = "TAKE DOWN", act = function()
				Interact.busy(down)
			end }
		end
	end
	return nil
end

-- Do that, if that's what the shove button says it's for. There may be somebody there by now
function Interact.also(): boolean
	local s = Interact.second
	if not s or Interact.active or #Herd.front(Body.cf.Position, Body.cf.LookVector, 5.8) > 0 then
		return false
	end
	Interact.second = nil
	lookIn = 0.2
	s.act()
	return true
end

-- Tape, round whatever's in your hand and coming to bits
local function taping(): Choice
	local from, pulled = 0, 0
	return {
		key = "tape", verb = "TAPE IT", label = Hands.item.label, at = Body.cf * Vector3.new(0, -1, -2), score = 2, hold = 2, low = true,
		start = function()
			from, pulled = clock, 0
			Hands.reach("L", "mend", function()
				local a = clock * 8
				local shaft = Hands.frame
				local up = Hands.item.head * 0.62
				return Hands.palm("L", shaft * Vector3.new(0.2 * math.cos(a), math.min(up, 1.2), 0.2 * math.sin(a)), shaft.RightVector * -0.8 + UP * 0.3, shaft.YVector)
			end, "pinch", 0.25, 2.6)
		end,
		keep = function(_dt: number)
			if clock - from > pulled * 0.62 then
				pulled += 1
				Ear.play("TapePull", nil, { vol = 0.8 })
				Body.noise("item", 42, 0)
			end
			return Body.speed < 9 and not Hands.swing
		end,
		done = function()
			Hands.letGo("mend")
			Net.Act:FireServer("tape")
		end,
		stop = function()
			Hands.letGo("mend")
		end,
	}
end

-- Trees and outcrops take a real swing, never a context-button tap.
function Interact.resource(): (Vector3?, string?, string?)
	if Craft.yieldFor("wood",Hands.name)==0 and Craft.yieldFor("stone",Hands.name)==0 then return nil,nil,nil end
	local hit = Body.cast(Body.cf.Position, Body.cf.LookVector * 5.4)
	if not hit then return nil, nil, nil end
	local kind = hit.Instance:GetAttribute("Resource")
	if type(kind) ~= "string" or Craft.yieldFor(kind,Hands.name) == 0 then return nil,nil,nil end
	local left = hit.Instance:GetAttribute("Remaining")
	if hit.Instance:GetAttribute("Split") then return hit.Position,"SPLIT","WOOD  ×"..tostring(left) end
	local cuts, cut = hit.Instance:GetAttribute("Cuts"), hit.Instance:GetAttribute("Notch") or 0
	if type(cuts) == "number" then
		-- a tree. It goes away from you, so the only thing to know is how near it is
		return hit.Position, "CHOP", if cut <= 0 then "WOOD" elseif cuts - cut <= 2 then "NEARLY THROUGH" else string.format("%d%% THROUGH", cut / cuts * 100)
	end
	local verb = if kind == "wood" then "CHOP" else "MINE"
	local label = if left == 0 then "PICKED CLEAN" else Items.all[kind].label .. (if left then "  ×"..left else "")
	return hit.Position, verb, label
end

local resourceVerb: string? = nil
local function choose()
	Interact.second = nil
	Interact.vault = nil
	local eye, look = Body.cf.Position, Body.cf.LookVector
	Interact.lack = nil
	if Body.bed then
		want = nil
		Interact.choice = Rest.offer()
		return
	end
	if Body.fallen then
		want = nil
		Interact.choice = yielding()
		return
	end
	if Caught.by then
		-- there's only the one thing on your mind
		want = nil
		Interact.choice = {
			key = "caught", verb = "PULL FREE", label = Caught.how.label, at = eye + look * 2, score = 0,
			keep = function(): boolean
				Caught.tug = true
				return Caught.by ~= nil
			end,
		}
		return
	end
	if Body.ladder or Body.climb then
		-- both hands are taken
		want = nil
		Interact.choice = if Body.ladder then { key = "ladder", verb = "LET GO", label = "", at = eye + look * 2, score = 0, start = Body.letGo } else nil
		return
	end
	local best: Choice? = nil
	local function offer(c: Choice)
		if not best or c.score < (best :: Choice).score then
			best = c
		end
	end
	want = nil
	if Interact.boarding then
		Interact.choice = putDown((Interact.boarding :: Boarding).way)
		return
	end

	-- somebody who needs you, before anything else
	local mate = Others.down()
	if mate then
		local d = mate.pos + UP - eye
		if (d * FLAT).Magnitude < 6 and math.abs(mate.pos.Y - Body.feet.Y) < 4 and ((d * FLAT).Magnitude < 2.5 or (d * FLAT).Unit:Dot(Body.heading(Body.yaw)) > 0.4) then
			Interact.choice = lifting(mate)
			return
		end
	end

	-- things to take and places to look
	local near: BasePart?, nearScore = nil, 0.62
	local pet: BasePart? = nil
	local nearAt, nearKind = Vector3.zero, ""
	for p in nearby do
		local kind = p:GetAttribute("Use")
		local spent = p:GetAttribute("Searched")
		if p:GetAttribute("Bed") and (spent or not kind or kind == "") then
			kind, spent = "bed", nil
		end
		if p.Parent and kind and kind ~= "" and not spent and p.LocalTransparencyModifier < 0.5 then
			local d = p.Position - eye
			local far = d.Magnitude
			local reach = if kind == "gather" or kind=="campfire" then 9 elseif kind == "take" or kind == "loot" then 8.2 elseif kind == "ladder" then 16 else 6 + p.Size.Magnitude * 0.3
			if far < reach then
				-- Keep PET out of the main contest altogether. The invisible
				-- bounds are generous enough to cover a whole drawer or bed.
				if kind == "dog" and not p:GetAttribute("Wild") then
					if p:GetAttribute("OwnerId") ~= Players.LocalPlayer.UserId then continue end
					local remedy = count("meat")+count("cooked")+count("rags")+count("plantbandage") > 0
					if not p:GetAttribute("Wounded") or not remedy then
						if d.Unit:Dot(look) > .975 then pet = p end
						continue
					end
				end
				local at = p.Position
				if kind == "search" or kind == "ring" or kind == "chest" or kind == "drink" or kind == "bed" or kind == "bench" or kind == "stove" or kind == "butcher" or kind == "dog" then
					-- big things and long ones: the nearest point of them you're looking at
					local l = p.CFrame:PointToObjectSpace(eye + look * math.min(far, 4))
					local h = p.Size / 2
					at = p.CFrame * Vector3.new(math.clamp(l.X, -h.X, h.X), math.clamp(l.Y, -h.Y, h.Y), math.clamp(l.Z, -h.Z, h.Z))
					d = at - eye
				elseif kind == "ladder" then
					local above
					at, above = ladderAt(p, eye)
					d = at - eye
					if (d * FLAT).Magnitude > (if above then 4.6 else 5.2) then
						continue
					end
				end
				local a = math.acos(math.clamp(d.Unit:Dot(look), -1, 1))
				if kind=="salvage" and a>.33 then continue end
				local score = a + far * 0.02 + (if kind == "search" or kind == "bed" then 0.14 else -0.05)
				if score < nearScore then
					near, nearScore, nearAt, nearKind = p, score, at, kind :: string
				end
			end
		end
	end
	if near and sees(eye, if nearKind == "take" or nearKind == "loot" or nearKind == "pull" or nearKind == "horn" then near.Position else nearAt, near) then
		local p = near :: BasePart
		if nearKind=="campfire" then
			local secs=p:GetAttribute("Seconds") or 0
			offer({key="fire",verb="TEND FIRE",at=nearAt,score=nearScore,
				label=if secs>0 then string.format("%d:%02d LEFT",secs//60,secs%60) else "COLD STONES",
				start=function() if Interact.fire then Interact.fire(p) end end})
		elseif nearKind=="salvage" then
			local wrench=Hands.name=="wrench"
			local job=Fieldwork.action("salvage","metal",nearAt,if wrench then 2.3 else 1.7,function()
				Net.Act:FireServer("salvage",p)
			end,p)
			job.score,job.verb,job.label=nearScore,"PRY PANEL",if wrench then "3 METAL  ·  LOUD" else "1 METAL  ·  QUIET"
			offer(job)
		elseif nearKind == "bed" then
			offer(bedIt(p, nearAt, nearScore))
		elseif p:GetAttribute("Use") == "ring" then
			offer(if p:GetAttribute("Fallen") then rockIt(p, nearAt, nearScore) else ringIt(p, nearScore))
		elseif p:GetAttribute("Use") == "pull" then
			offer(pullIt(p, nearScore))
		elseif p:GetAttribute("Use") == "horn" then
			offer(Horn.choice(p, nearScore, count("fuel")))
		elseif p:GetAttribute("Use") == "ladder" then
			local _, above = ladderAt(p, eye)
			offer({
				key = "ladder", verb = if above then "CLIMB DOWN" else "CLIMB UP", label = "", at = nearAt, score = nearScore,
				start = function()
					Interact.unbrace()
					Body.grab(p)
				end,
			})
		elseif p:GetAttribute("Use") == "chest" then
			offer(chestIt(p, nearScore))
		elseif p:GetAttribute("Use") == "bench" then
			offer({
				key = "bench", verb = "WORK", label = "THE BENCH", at = nearAt, score = nearScore,
				start = function()
					if Interact.bench then
						Ear.play("Cabinet", nearAt, { vol = 0.6, pitch = 1.2 })
						Haptics.play("press", 1)
						Interact.bench(p)
					end
				end,
			})
		elseif p:GetAttribute("Use") == "stove" then
			local gas = (p:GetAttribute("Gas") or 0) :: number
			local goods = Interact.bag.counts
			local meat = Items.have(goods, "meat")
			local smelt=meat==0 and Items.have(goods, "ore")>=3
			local hiss: Ear.Loop? = nil
			if meat > 0 or smelt then
				if gas > 0 then
					offer({
						key = "stove", verb = if smelt then "SMELT IRON" else "SEAR GOAT MEAT", label = if smelt then "3 ORE + 1 WOOD" else "GAS  " .. gas .. " / 12", at = nearAt, score = nearScore, hold = if smelt then 6.12 else 5.0,
						start = function()
							Interact.unbrace()
							Net.Act:FireServer("stove", p, true,smelt)
							Ear.play("Switch", nearAt, { vol = 0.6, pitch = 1.2 })
							hiss = Fieldwork.heat(nearAt, smelt)
						end,
						keep = function(_dt: number)
							return p.Parent ~= nil and (p.Position - Body.cf.Position).Magnitude < 10 and Input.move.Magnitude < 0.7
						end,
						done = function()
							Net.Act:FireServer("cook", p)
							if hiss then hiss:stop(0.35) hiss = nil end
							Ear.play(if smelt then "Rattle" else "Pickup", nearAt, { vol = 0.7 })
						end,
						stop = function()
							if hiss then hiss:stop(0.35) hiss = nil end
							Net.Act:FireServer("stove", p, false)
						end,
					})
				else
					offer({
						key = "stove", verb = "TRY STOVE", label = "NO GAS", at = nearAt, score = nearScore,
						start = function()
							Ear.play("Switch", nearAt, { vol = 0.5, pitch = 0.85 })
							Net.Act:FireServer("stove", p, true,smelt)
						end,
					})
				end
			end
		elseif p:GetAttribute("Use") == "butcher" then
			local blade = Hands.item.blade > 15 or count("knife") > 0
			local job = Fieldwork.action("butcher","meat",nearAt,if blade then 2 else 3.8,function()
				Net.Act:FireServer("butcher", p)
			end, p, blade)
			job.verb = "BUTCHER"
			job.label = if p:GetAttribute("Tainted") then "TAINTED GOAT" else "GOAT"
			job.score = nearScore
			offer(job)
		elseif p:GetAttribute("Use") == "gather" then
			local name = p:GetAttribute("Item") :: string
			local job = Fieldwork.action("gather",name,nearAt,if name=="fibre" then 1.4 else 1.1,function()
				Net.Act:FireServer("gather", p)
			end, p)
			job.verb = if p.Name == "fern" then "STRIP" else "GATHER"
			job.label = Items.all[name].label .. "  ×" .. tostring(p:GetAttribute("Count") or 1)
			job.score = nearScore
			offer(job)
		elseif p:GetAttribute("Use") == "dog" then
			local dogId = (p:GetAttribute("DogId") or 0) :: number
			local wild = p:GetAttribute("Wild") == true
			local dName = (p:GetAttribute("DogName") or "DOG") :: string
			local hasMeat = count("cooked") > 0 or count("meat") > 0
			local hasRags = count("rags") + count("plantbandage") > 0
			if wild then
				if hasMeat then
					offer({
						key = "dog", verb = if count("cooked") > 0 then "OFFER COOKED MEAT" else "OFFER RAW MEAT", label = dName .. "  /  " .. (if (p:GetAttribute("Tame") or 0) > 0 then "WARMING UP" else "CROUCH"), at = nearAt, score = nearScore, hold = 0.8,
						start = function()
							Ear.play("Cloth", nearAt, { vol = 0.45 })
						end,
						keep = function(_dt: number)
							return p.Parent ~= nil and (p.Position - Body.cf.Position).Magnitude < 10
						end,
						done = function()
							Net.Act:FireServer("dogOffer", dogId)
							Ear.play("Eat", nearAt, { vol = 0.5 })
						end,
					})
				end
			else
				local v = if count("cooked") > 0 then "FEED" elseif count("rags") > 0 then "BANDAGE" elseif hasRags then "PLANT BANDAGE" else "FEED"
				offer({
					key = "dog", verb = v, label = dName, at = nearAt, score = nearScore, hold = 0.9,
					start = function()
						Ear.play("Cloth", nearAt, { vol = 0.5 })
					end,
					keep = function(_dt: number)
						return p.Parent ~= nil and (p.Position - Body.cf.Position).Magnitude < 10
					end,
					done = function()
						Net.Act:FireServer("dogHeal", dogId)
						Ear.play(if v == "FEED" then "Eat" else "Cloth", nearAt, { vol = 0.55 })
					end,
				})
			end
		elseif p:GetAttribute("Use") == "drink" then
			local c = Barrels.offer(p, nearAt, nearScore, count("water"), Interact.bag.counts)
			if c then
				offer(c)
			end
		elseif p:GetAttribute("Use")=="take" and p:GetAttribute("Clothes") then
			local job=Fieldwork.action("gather","rags",nearAt,1.2,function()
				Net.Act:FireServer("take",p)
			end,p)
			job.score,job.verb,job.label=nearScore,"TEAR CLOTH","OLD CLOTHES"
			offer(job)
		elseif p:GetAttribute("Use") == "loot" then
			-- what somebody had on them, all of it at once. Nothing but tools, and nowhere to put one: it's one for one
			local mine = p:GetAttribute("Owner") == Players.LocalPlayer.UserId
			local box = p:GetAttribute("Box") == true
			local top = Items.all[tostring(p:GetAttribute("Top"))]
			local n = 0
			for _, t in Interact.bag.tools do
				n += if t.name ~= "" then 1 else 0
			end
			offer({
				key = "take", verb = if top and n >= 4 then "SWAP" else "TAKE IT ALL",
				label = if top and n >= 4 then "FOR THE " .. top.label else if mine then (if box then "THE BOX ON THE STEP" else "YOUR PACK") else string.upper(tostring(p:GetAttribute("Whose"))) .. (if box then "'S BOX" else "'S PACK"), at = p.Position, score = nearScore - 0.1,
				start = function()
					lootIt(p)
				end,
			})
		elseif p:GetAttribute("Use") == "take" then
			local name = p:GetAttribute("Item") :: string
			local item = Items.all[name]
			local n = (p:GetAttribute("Count") or 1) :: number
			local called, does = (if item then Grades.label(name, p:GetAttribute("Kit")) else string.upper(name)) .. (if n > 1 then " ×" .. n else ""), "TAKE"
			local x = Outfit.all[name]
			if x then
				-- something to wear goes straight on, if there's nothing there; or in your pack; or it's one for the other
				local counts = Interact.bag.counts
				local on = Worn.on[x.place]
				local bare = not on and not (x.place == "back" and count("wovenpack") > 0)
				does = if bare then "WEAR" elseif Items.used(counts) < Items.room(counts) then "TAKE" else "SWAP"
				called ..= (if Input.device == "touch" then "\n" else "  ·  ") .. Outfit.compare(name, on)
			end
			offer({
				key = "take", verb = does, label = called, at = p.Position, score = nearScore,
				start = function()
					takeIt(p)
				end,
			})
		else
			local c = searchIt(p)
			c.score = nearScore
			offer(c)
		end
	end

	-- doors, and gaps that could be boarded
	local at, score = aimedAt(eye, look)
	if at and (not Interact.bracing or Interact.bracing == at) then
		local c = atWay(at, score)
		if c then
			c.way = at
			offer(c)
		end
	end
	if Interact.bracing then
		offer(holdingIt(Interact.bracing :: Doors.Way))
	end

	-- what's left of a knot, once it's broken and the house has been held
	local k, whose = Interact.knotBy(eye, 9)
	if k and Interact.house[whose] == "open" then
		offer(sealIt(k.Position))
	end

	-- up and over (its own button, never in the way of searching or boarding)
	local l = ledge
	if l and Body.grounded then
		Interact.vault = { verb = if l.over then "VAULT" else "CLIMB", at = l.edge }
	end

	-- the boat: what she wants, or what there is to do in her
	if Body.bleed < 0.05 and Herd.near > 3.5 or Body.seat then
		local c = Boat.offer(eye, look, function(): any
			return Interact.bag
		end)
		if c then
			offer(c)
		end
	end
	if Body.seat then
		Interact.vault = Boat.way()
	end

	-- water, at your feet
	if not best and not Body.seat and Body.bleed < 0.05 then
		local c = Barrels.creek(look, count("water"), Interact.bag.counts)
		if c then
			offer(c)
		end
	end

	-- something that'd come apart, with what you're holding
	Strip.lack = false
	if not best and Body.bleed < 0.05 and not Interact.bracing and not Interact.boarding and Herd.near > 4.5 and not Body.climb and not Body.ladder then
		local c = Strip.offer(eye, look)
		if c then
			offer(c)
		end
	end

	-- a wall worth listening to
	if not best and Body.speed < 1.5 then
		local hit = Body.cast(eye, look * 3.6)
		if hit and math.abs(hit.Normal.Y) < 0.3 and hit.Instance:IsDescendantOf(workspace) then
			local shell = hit.Instance:FindFirstAncestor("Shell") or hit.Instance:FindFirstAncestor("Openings")
			if shell then
				local at, n = hit.Position, hit.Normal
				offer({
					key = "listen", verb = "LISTEN", label = "HOLD", at = at, score = 0.9, hold = 1e9, low = true,
					start = function()
						Body.lean = { at = at, normal = n }
						Ear.play("HandOnWood", at, { vol = 0.6 })
						for _, side in { "L", "R" } do
							local s = if side == "L" then -1 else 1
							Hands.reach(side, "listen", function()
								local right = Vector3.new(n.Z, 0, -n.X)
								-- both palms on it, one a little above the other
								local r = -right
								return Hands.palm(side, at + r * (0.85 * s) + UP * (-0.35 + 0.12 * s), n, UP + r * (0.35 * s))
							end, "flat", 0.35, 999)
						end
					end,
					keep = function(_dt: number)
						return Input.move.Magnitude < 0.5 and Herd.near > 3
					end,
					stop = function()
						Body.lean = nil
						Hands.letGo("listen")
					end,
				})
			end
		end
	end

	-- and your own troubles
	if not best then
		local verb, label = medicine(false)
		-- (a thumb's got no key for this, so it's always there. Anybody else only wants telling once they've heard it click)
		local need = Gun.need()
		if need == "jam" or (need and (Input.device == "touch" or (need == "empty" and Gun.known))) then
			if not verb or (Herd.near < 40 and Body.bleed <= 0.05) then
				offer({
					key = "load", verb = if need == "jam" then "CLEAR" else "LOAD", label = "", at = Body.cf * Vector3.new(0, -1, -2), score = 2, low = true, button = if Input.device == "keys" then "R" else nil,
					start = function()
						Gun.see()
					end,
				})
				verb = nil
			end
		end
		if verb then
			offer(mending(verb, label))
		elseif not best and count("tape") > 0 and Herd.near > 14 then
			local t = Interact.bag.tools[Interact.bag.hand]
			if t and t.name ~= "" and Craft.tape(t) then
				offer(taping())
			end
		end

	end
	if not best and pet and sees(eye,pet.Position,pet) then
		local id, at = pet:GetAttribute("DogId"), pet.Position
		offer({
			key="dog", verb="PET", label=pet:GetAttribute("DogName") or "DOG", at=at, score=2,
			start=function()
				Net.Act:FireServer("dogPet",id)
				Ear.play("Cloth",at,{vol=.4})
			end,
		})
	end
	Interact.choice = best
	Interact.second = if Body.seat then Boat.second(eye, look) else other(best)
end

-- See to yourself with one press, whatever's in front of you
function Interact.see()
	if Interact.active then
		return
	end
	-- what's in your hands comes first, if it's no good to you as it is. If it'll still go off, it can wait till you've stopped dripping
	local need = Gun.need()
	if need and (need ~= "short" or Body.bleed <= 0.02) and Gun.see() then
		return
	elseif Gun.busy == "load" then
		return
	end
	if Interact.choice and Interact.choice.key == "mend" then
		Interact.busy(Interact.choice)
		return
	end
	local verb, label = medicine(true)
	if not verb then return end
	Interact.busy(mending(verb, label))
end

local YIELD: {[string]: boolean} = {search=true, bed=true, chest=true, bench=true, stove=true, take=true}
local function startAction(c: Choice)
	if YIELD[c.key] then Net.Act:FireServer("dogAside",c.at) end
	if c.start then c.start() end
end

-- Start on this, and see it through without anybody holding the button down
function Interact.busy(c: Choice)
	Interact.cancel()
	Interact.unbrace()
	Interact.active, Interact.alone = c, true
	heldFor = 0
	startAction(c)
end

-- Your legs have gone: whatever your hands were doing, they aren't now
function Interact.fall()
	Interact.cancel()
	Interact.unbrace()
	endBoarding(false)
	Interact.choice, Interact.lack, Interact.second, Interact.vault = nil, nil, nil, nil
end

function Interact.climb(): boolean
	local c = Interact.choice
	if c and c.key == "ladder" and c.start then
		Interact.cancel()
		c.start()
		return true
	end
	if Body.seat then
		if Boat.way() then
			Interact.cancel()
			Boat.leave()
		end
		return true
	end
	local l = Body.ledge()
	if l and Body.alive and not Body.fallen and not Body.bed then
		Interact.cancel()
		Interact.unbrace()
		endBoarding(true)
		Body.startClimb(l)
		local into = -l.normal
		local right = into:Cross(UP)
		for _, side in { "L", "R" } do
			local s = if side == "L" then -1 else 1
			local at = l.edge + right * (0.75 * s) + into * 0.25
			Hands.reach(side, "climb", function()
				return Hands.palm(side, at + UP * 0.03, UP, into + right * (0.2 * s))
			end, "flat", 0.1, 0.42 + l.height * 0.05)
		end
		return true
	end
	return false
end

-- Boarding up ---------------------------------------------------------------------------------------------------------

local function boardOf(b: Boarding): Doors.Board?
	for _, x in b.way.boards do
		if x.slot == b.slot and x.part.Parent then
			return x
		end
	end
	return nil
end

-- Is there one on your side of that? Then it isn't carpentry you want the big button for
local function visited(w: Doors.Way, far: number): boolean
	return Herd.inside(w.at, Doors.side(w, Body.feet), far)
end

-- The big button, when there's a hammer in your hand and a board up, or a shut door in front of you. Returns true if that
-- used it up. Anywhere else, and whenever there's somebody to hit, it's for hitting them
function Interact.useIt(): boolean
	local b = Interact.boarding
	if b then
		if visited(b.way, 8.5) then
			endBoarding(true) -- never mind the board
			return false
		end
		b.queued = clock
		return true
	end
	if want and Interact.use == "BOARD" and not visited(want, 14) then
		lift(want)
		return true
	end
	return false
end

function Interact.holding(id: number, slot: number)
	local w = Doors.by[id]
	if w then
		local which = 1
		for p, x in w.boards do
			if x.slot == slot and p:GetAttribute("Nails") == 1 then
				-- somebody's done the one end already
				which = 2
				x.ends = if slot % 2 == 0 then { 1, -1 } else { -1, 1 }
			end
		end
		Interact.boarding = { way = w, slot = slot, since = clock, which = which, blows = 0, sunk = 0, queued = -1, waiting = false, near = 0 }
		Haptics.play("press", 1)
		Body.noise("item", 52, 0.8)
	end
end

function Interact.nailed(id: number, slot: number, how: string)
	local b = Interact.boarding
	if not b or b.way.id ~= id or b.slot ~= slot then
		return
	end
	b.waiting = false
	local board = boardOf(b)
	if how == "in" then
		if board then
			Doors.nail(board, b.which, 0.02)
			local at = Doors.nailAt(board, b.which)
			Ear.play("Nail2", at, { vol = 0.25 })
		end
		b.which += 1
		b.blows, b.sunk = 0, 0
		if b.which > 2 then
			endBoarding(false)
			Ear.play("Groan", b.way.at.Position, { vol = 0.25 })
		end
	end
end

local function boardingStep(_dt: number)
	local b = Interact.boarding
	if not b then
		return
	end
	local board = boardOf(b)
	if not board then
		if clock - b.since > 1.2 then
			endBoarding(true) -- (it may be up all the same, and only slow to arrive: nobody else could take it down)
		end
		return
	end
	local p = board.part
	local d = (Body.cf.Position - p.Position)
	if d.Magnitude > 9 or not Hands.item.nails or not Body.alive then
		endBoarding(true)
		return
	end
	local at, out = Doors.nailAt(board, b.which)
	if b.blows == 0 and not board.nails[b.which] then
		-- start at whichever end you're facing
		if b.which == 1 then
			local e1 = p.CFrame * Vector3.new(p.Size.X / 2 - 0.5, 0, 0)
			local e2 = p.CFrame * Vector3.new(-p.Size.X / 2 + 0.5, 0, 0)
			local look, eye = Body.cf.LookVector, Body.cf.Position
			board.ends = if (e1 - eye).Unit:Dot(look) > (e2 - eye).Unit:Dot(look) then { 1, -1 } else { -1, 1 }
			at, out = Doors.nailAt(board, b.which)
		end
		Doors.nail(board, b.which, 0.27)
		b.way.moving = true
	end
	-- the other hand keeps it up
	do
		local side = if (at - p.Position):Dot(Body.cf.RightVector) > 0 then -1 else 1
		local spot = p.Position + Body.cf.RightVector * (side * 0.8)
		if (spot - Body.cf.Position).Magnitude > 3.4 then
			spot = at - Body.cf.RightVector * 1.1
		end
		Hands.reach("L", "plank", function()
			return Hands.palm("L", spot + out * 0.12, out, UP + Body.cf.RightVector * -0.3)
		end, "splay", 0.2, 0.4)
	end
	b.near = (at - Body.cf.Position).Magnitude
	if b.queued > 0 and clock - b.queued < 0.4 and not b.waiting then
		if b.near < 5.4 then
			local power = if Body.crouched then 0.45 else 1 - 0.3 * math.min(1, Body.effort)
			local which = b.which
			local good = Hands.item.nails or 0.5
			local gun = Hands.item.gun ~= nil
			local function done()
				b.blows += 1
				b.sunk += power * good
				b.waiting = true
				local left = math.max(0.05, 0.27 - 0.13 * b.sunk)
				Doors.nail(board, which, left)
				board.xv += 2.2 * power
				b.way.moving = true
				local pitch = 1 + 0.05 * b.blows
				if gun then
					Ear.play("ShotNail", nil, { vol = 0.8 })
				else
					Ear.play("Nail" .. math.min(2, b.blows - 1), at, { vol = 0.35 + 0.65 * power, pitch = pitch * (0.88 + 0.12 * good) })
				end
				Fx.dust(at, out, Color3.fromRGB(150, 132, 106), 0.12, 0.25)
				Net.Act:FireServer("blow", b.way.id, b.slot, power)
				task.delay(0.6, function()
					b.waiting = false
				end)
			end
			if gun and Gun.nail(at, out, done) or not gun and Hands.tap(at, out, power, done) then
				b.queued = -1
			end
		else
			b.queued = -1;
			(Interact.hint :: BindableEvent):Fire("Step along to the other end")
		end
	end
end

-- -----------------------------------------------------------------------------------------------------------------

function Interact.cancel()
	local a = Interact.active
	if a then
		Interact.active, Interact.alone = nil, false
		Interact.progress = 0
		if a.stop then
			a.stop()
		end
	end
end

function Interact.step(dt: number)
	clock += dt
	if not Body.alive then
		Interact.cancel()
		Interact.unbrace()
		endBoarding(false)
		Interact.choice, Interact.use, Interact.lack, Interact.second, Interact.vault = nil, nil, nil, nil, nil
		Touch.context, Touch.climb, Touch.useLabel, Touch.held = nil, nil, "", false
		return
	end
	-- something to climb? Only worth asking a few times a second
	ledgeIn -= dt
	if ledgeIn <= 0 then
		ledgeIn = 0.14
		ledge = if Body.climb or Body.ladder or Body.seat or Body.fallen or Body.bed or Caught.by or Body.speed > 12 then nil else Body.ledge()
	end
	-- hands on the rungs, one after the other
	local ladder = Body.ladder or (Body.climb and Body.climb.ladder)
	if ladder and not Hands.reaching("ladder") then
		for _, side in { "L", "R" } do
			local s = if side == "L" then -1 else 1
			Hands.reach(side, "ladder", function()
				local at, clear, rail = Body.rungAt(ladder, if side == "L" then 0 else 1, 5.1)
				local right = Vector3.new(ladder.out.Z, 0, -ladder.out.X)
				local rung = Hands.grasp(side, at + right * (0.42 * s) + (ladder.out * 0.25 + UP * 0.1) * clear, right * -s, UP * 0.9 + ladder.out * 0.4, 0.07)
				if rail <= 0 then
					return rung
				end
				return rung:Lerp(Hands.grasp(side, at + right * (0.78 * s) + (right * s + ladder.out) * (0.16 * clear), UP, right * (0.65 * s) - ladder.out * 0.75, 0.08), rail)
			end, "grip", 0.25, 999)
		end
	elseif not ladder and Hands.reaching("ladder") then
		Hands.letGo("ladder")
	end
	local a = Interact.active
	if Caught.by and (not a or a.key ~= "caught") and (a or Interact.boarding or Interact.bracing or not Interact.choice or Interact.choice.key ~= "caught") then
		-- never mind whatever you were doing
		Interact.cancel()
		Interact.unbrace()
		endBoarding(true)
		a, lookIn = nil, 0
	end
	handy(Body.cf.Position, dt)
	lookIn -= dt
	if lookIn <= 0 and not a then
		lookIn = 0.09
		choose()
	end

	-- the one button that does what's in front of you
	if Input.pressed.context and not a and Input.enabled then
		local c = Interact.choice
		if c then
			Interact.active, a = c, c
			heldFor = 0
			if c.key ~= "load" then
				Gun.lower()
				Gun.shaken()
			end
			if c.hold then
				Interact.unbrace() -- it wants both hands
			end
			startAction(c)
			if not c.hold and not c.keep and not c.tap then
				Interact.active, a = nil, nil
				lookIn = 0.25
			end
		end
	end
	if a then
		if Interact.alone or (Input.down.context and not Input.released.context) then
			heldFor += dt * (if a.hold and a.key ~= "yield" then Body.deft else 1) -- (it all takes longer with bad hands)
			if a.keep and not a.keep(dt) then
				Interact.cancel()
				Touch.letGo("context")
			elseif a.hold then
				Interact.progress = math.clamp(heldFor / a.hold, 0, 1)
				if heldFor >= a.hold then
					local alone = Interact.alone
					Interact.active, Interact.alone = nil, false
					Interact.progress = 0
					lookIn = 0.2
					if a.done then
						a.done()
					end
					if a.again and a.again() then
						Interact.active, Interact.alone = a, alone
						heldFor = 0
						if a.start then
							a.start()
						end
					end
				end
			end
		else
			-- let go
			Interact.active = nil
			Interact.progress = 0
			lookIn = 0.12
			if a.tap and heldFor < 0.38 then
				a.tap()
			end
			if a.stop then
				a.stop()
			end
		end
	end

	holding(dt)
	boardingStep(dt)
	local wrist = Caught.how.wrist
	if Caught.by then
		Interact.progress = Caught.progress
		if wrist and not Hands.reaching("wrists") then
			-- both of yours, round both of its
			for _, side in { "L", "R" } do
				Hands.reach(side, "wrists", function(): CFrame
					local at, along = wrist(side)
					return Hands.grasp(side, at - along * 0.16, along * (if side == "L" then 1 else -1), Body.cf.LookVector + UP * 0.3, 0.08)
				end, "grip", 0.28, 999)
			end
		end
	elseif Hands.reaching("wrists") then
		Hands.letGo("wrists")
	end

	-- what the big button says
	local b = Interact.boarding
	local close = Herd.near < 7.5
	usedIn -= dt
	if usedIn <= 0 then
		usedIn = 0.1
		local _, action = Interact.resource()
		resourceVerb = action
		if b then
			Interact.use = if visited(b.way, 8.5) then nil else "NAIL"
		elseif want and want.kind == "door" and not Doors.broken(want) and not visited(want, 14) then -- one on the far side of the wall is no reason not to
			Interact.use = "BOARD"
		else
			Interact.use = nil
		end
	end
	local c = Interact.active or Interact.choice
	Touch.context = if c then c.verb else nil
	if c and c.key == "mend" then
		local item = Items.all[remedies[c.verb] or remedies[c.label]]
		if item then Touch.context = item.label end
	end
	if Body.bed then
		Interact.use, Interact.stomp = nil, false
		Touch.climb, Touch.useLabel, Touch.held, Touch.danger = nil, "", false, 0
		return
	elseif Body.fallen then
		Interact.use, Interact.stomp = "SHOUT", false
		Touch.climb, Touch.useLabel, Touch.held, Touch.danger = nil, "SHOUT", true, 0
		return
	end
	Touch.climb = if Interact.vault and not Interact.active and not Caught.by and not Body.climb and not Body.ladder then Interact.vault.verb else nil
	-- one of them on the floor at your feet, and nobody else in your face
	Interact.stomp = Herd.prone ~= nil and (not Herd.facing or Body.cf.LookVector.Y < -0.62)
	local second = if Interact.stomp or Caught.by then nil else Interact.second
	Touch.shoveLabel = if Interact.stomp then "STOMP" elseif second then second.verb elseif Gun.small() and not Caught.by and Body.gripped <= 0 then "BLOCK" else "SHOVE"
	Touch.watchLabel = if Gun.up then "LOWER" else "WATCH"
	Touch.useLabel = Interact.use or Gun.word() or (if not close then resourceVerb else nil) or (if Hands.name == "" then (if Interact.stomp then "STOMP" else "PUNCH") elseif Herd.near > 9 and Weed.reach(Body.cf, Hands.long() + 0.5) then "PROBE" elseif Hands.item.thrust then "THRUST" else "SWING")
	if Hands.item.bow then
		Touch.useLabel = if not Hands.bowGrip then "DRAW" elseif Hands.bowPull >= 1 then "RELEASE" else "DRAWING"
	end
	if Hands.item.bell and not Interact.use then
		Touch.useLabel = "RING"
	end
	if Interact.active and Interact.active.key == "lift" then
		Touch.useLabel = "" -- your hands are full of them
	end
	Touch.held = Hands.name ~= "" or close or Interact.use ~= nil
	Touch.danger = if Caught.by or second then 1 elseif Gun.two and not Interact.stomp and Body.gripped <= 0 then 0 else math.clamp((13 - Herd.near) / 6, 0, 1)
end

return Interact
