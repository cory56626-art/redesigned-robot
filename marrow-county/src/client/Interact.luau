--!strict
-- What's in front of you, and what your hands could do about it. One thing at a time: whatever you're really looking
-- at wins, and the button says what it will do before you press it.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared:WaitForChild("Items"))
local Net = require(Shared:WaitForChild("Net"))
local Body = require(script.Parent.Body)
local Doors = require(script.Parent.Doors)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Herd = require(script.Parent.Herd)
local Input = require(script.Parent.Input)
local Touch = require(script.Parent.Touch)

export type Choice = {
	key: string, verb: string, label: string, at: Vector3, score: number,
	hold: number?, -- seconds to hold it; nil for a tap
	tap: (() -> ())?, done: (() -> ())?, start: (() -> ())?, keep: ((dt: number) -> boolean)?, stop: (() -> ())?,
	low: boolean?, -- your own business: only offered when there's nothing else
}
type Boarding = { way: Doors.Way, slot: number, since: number, which: number, blows: number, queued: number, waiting: boolean, near: number }

local Interact = {
	choice = nil :: Choice?, active = nil :: Choice?, progress = 0, use = nil :: string?, -- what the big button does instead of swinging
	bag = { tools = {}, hand = 1, counts = {}, torch = true } :: any, house = {} :: { [number]: string }, notes = Instance.new("BindableEvent"), hint = Instance.new("BindableEvent"),
	boarding = nil :: Boarding?, bracing = nil :: Doors.Way?, alone = false, -- alone: this one finishes without the button being held
}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local usable: { [BasePart]: boolean } = {}
local lookIn, heldFor = 0, 0
local want: Doors.Way? = nil -- where the big button would put a board
local boardAsk = 0
local clock = 0
local knot: BasePart? = nil
local ledge: Body.Ledge? = nil
local ledgeIn = 0
local lastBrace, sentBrace = 0, -1

local NAMES: { [string]: string } = {
	counter = "KITCHEN DRAWERS", drawers = "CHEST OF DRAWERS", dresser = "DRESSER", nightstand = "BEDSIDE TABLE", fridge = "FRIDGE", metalshelf = "SHELVES", shelves = "BATHROOM SHELF", toolbox = "TOOLBOX",
	crate = "CRATE", crate2 = "CRATE", box = "BOX", trashbag = "RUBBISH", car = "THE CAR", mailbox = "MAILBOX",
}

local function count(name: string): number
	return Interact.bag.counts[name] or 0
end

function Interact.start()
	for _, p in CollectionService:GetTagged("Use") do
		if p:IsA("BasePart") then
			usable[p] = true
		end
	end
	CollectionService:GetInstanceAddedSignal("Use"):Connect(function(p)
		if p:IsA("BasePart") then
			usable[p] = true
		end
	end)
	CollectionService:GetInstanceRemovedSignal("Use"):Connect(function(p)
		usable[p :: any] = nil
	end)
	knot = workspace:WaitForChild("World"):WaitForChild("Dress"):FindFirstChild("knot") :: BasePart?
end

local function sees(eye: Vector3, at: Vector3, on: Instance?): boolean
	local hit = Body.cast(eye, at - eye)
	return hit == nil or hit.Instance == on or (hit.Position - at).Magnitude < 1.1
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

local function searchIt(p: BasePart): Choice
	local kind = p.Name
	local at = p.Position
	local sound = if kind == "fridge" or kind == "counter" or kind == "metalshelf" then "Cabinet" elseif kind == "trashbag" or kind == "box" then "Cloth" else "Drawer"
	local lap = 0
	return {
		key = "search", verb = "SEARCH", label = NAMES[kind] or "SEARCH", at = at, score = 0, hold = 1.25,
		start = function()
			lap = 0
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
				Ear.play(if math.random() < 0.5 then "Pickup" else "Cloth", at, { vol = 0.8 })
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

local function brace(w: Doors.Way)
	Interact.bracing = w
	Body.brace = 1
	lastBrace = clock
	sentBrace = -1
	Ear.play("HandOnWood", w.shut.Position)
	for _, side in { "L", "R" } do
		local s = if side == "L" then -1 else 1
		Hands.reach(side, "brace", function()
			local leaf = Doors.leafAt(w)
			local z = if leaf:PointToObjectSpace(Body.cf.Position).Z > 0 then 1 else -1
			local kick = w.rattle * 0.08
			local at = leaf * Vector3.new(z * s * 0.72, 1.1 + 0.14 * s, z * 0.13)
			return Hands.palm(side, at + leaf.ZVector * (z * kick), leaf.ZVector * z, UP + leaf.XVector * (z * s * 0.25))
		end, "splay", 0.16, 99)
	end
end

function Interact.unbrace()
	local w = Interact.bracing
	if w then
		Interact.bracing = nil
		Body.brace = 0
		Hands.letGo("brace")
		Net.Act:FireServer("brace", w.id, 0)
	end
end

-- something on the other side of the door you're holding
function Interact.slam(force: number)
	local k = math.clamp(force / 60, 0.25, 1.6)
	Body.jolt(-0.6 * k, (math.random() - 0.5) * 0.8 * k, (math.random() - 0.5) * 1.4 * k)
	Body.push -= Body.heading(Body.yaw) * (3.4 * k)
	Body.dip(0.9 * k)
	Body.effort = math.min(1.2, Body.effort + 0.07 * k)
	Haptics.play("slam", math.min(1, 0.5 + 0.5 * k))
	if math.random() < 0.6 then
		Ear.play("Grunt", nil, { vol = 0.6 })
	end
end

local function toolFor(what: string): boolean
	local item = Hands.item
	return if what == "nails" then item.nails == true else (item.pry or 0) > 0
end

local function overWay(w: Doors.Way, eye: Vector3, look: Vector3): (number?, number)
	-- does the view pass through this gap, and how far off?
	local p = w.at:PointToObjectSpace(eye)
	local d = w.at:VectorToObjectSpace(look)
	local flat = Vector3.new(math.max(0, math.abs(p.X) - w.width / 2), 0, p.Z).Magnitude
	if flat > 7.5 or p.Y > w.head + 3 or p.Y < -3 then
		return nil, flat
	end
	if math.abs(d.Z) > 0.08 and p.Z * d.Z < 0 then
		local t = -p.Z / d.Z
		local q = p + d * t
		if t < 11 and math.abs(q.X) < w.width / 2 + 0.7 and q.Y > w.sill - 1.6 and q.Y < w.head + 1.4 then
			return 0.05 + flat * 0.02, flat
		end
	end
	return nil, flat
end

local function choose()
	local eye, look = Body.cf.Position, Body.cf.LookVector
	local best: Choice? = nil
	local function offer(c: Choice)
		if not best or c.score < (best :: Choice).score then
			best = c
		end
	end
	want = nil

	-- things to take and places to look
	local near: BasePart?, nearScore = nil, 0.62
	for p in usable do
		local kind = p:GetAttribute("Use")
		if p.Parent and kind and kind ~= "" and not p:GetAttribute("Searched") and p.LocalTransparencyModifier < 0.5 then
			local d = p.Position - eye
			local far = d.Magnitude
			local reach = if kind == "take" then 8.2 else 6 + p.Size.Magnitude * 0.3
			if far < reach then
				local at = p.Position
				if kind == "search" then
					-- big things: the nearest point of them you're looking at
					local l = p.CFrame:PointToObjectSpace(eye + look * math.min(far, 4))
					local h = p.Size / 2
					at = p.CFrame * Vector3.new(math.clamp(l.X, -h.X, h.X), math.clamp(l.Y, -h.Y, h.Y), math.clamp(l.Z, -h.Z, h.Z))
					d = at - eye
				end
				local a = math.acos(math.clamp(d.Unit:Dot(look), -1, 1))
				local score = a + far * 0.02 + (if kind == "search" then 0.14 else -0.05)
				if score < nearScore then
					near, nearScore = p, score
				end
			end
		end
	end
	if near and sees(eye, near.Position, near) then
		local p = near :: BasePart
		if p:GetAttribute("Use") == "take" then
			local name = p:GetAttribute("Item") :: string
			local item = Items.all[name]
			local n = (p:GetAttribute("Count") or 1) :: number
			offer({
				key = "take", verb = "TAKE", label = (if item then item.label else string.upper(name)) .. (if n > 1 then " ×" .. n else ""), at = p.Position, score = nearScore,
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
	for _, w in Doors.list do
		if w.kind ~= "arch" then
			local score, _far = overWay(w, eye, look)
			if score then
				local boards = Doors.count(w)
				local at = w.at * Vector3.new(0, math.clamp((w.sill + w.head) / 2, 3.2, 5), 0)
				local shut = Doors.open(w) < 0.3
				local solid = w.kind == "door" and not Doors.broken(w)
				if toolFor("nails") and boards < w.slots and (not solid or shut) and count("plank") > 0 and count("nails") >= 2 and w.width > 2 then
					want = w
				end
				if boards > 0 and toolFor("pry") then
					local time = 1.5 / math.max(Hands.item.pry or 0.5, 0.3)
					offer({
						key = "pry" .. w.id, verb = "PRY OFF", label = "BOARD", at = at, score = score + 0.22, hold = time,
						start = function()
							Ear.play("Groan", at, { vol = 0.7 })
						end,
						keep = function(dt: number)
							Body.effort = math.min(1.1, Body.effort + dt * 0.05)
							Haptics.play("creak", 0.5, 0.25)
							return true
						end,
						done = function()
							Net.Act:FireServer("pry", w.id)
							Body.jolt(0.5, 0, 0.4)
						end,
					})
				elseif solid and boards == 0 then
					if shut then
						local bashed = clock - w.hitAt < 6
						offer({
							key = "door" .. w.id, verb = if bashed then "BRACE" else "OPEN", label = if bashed then "HOLD THE DOOR" else "DOOR", at = at, score = score,
							start = function()
								if bashed then
									brace(w)
								else
									Hands.reach("L", "door", function()
										return handle(w)
									end, "hook", 0.12, 0.4)
								end
							end,
							keep = function(_dt: number)
								if not Interact.bracing and heldFor > 0.38 then
									Hands.letGo("door")
									brace(w)
								end
								return (Body.feet - w.at.Position).Magnitude < 7 and w.leaf ~= nil
							end,
							tap = function()
								if not Interact.bracing then
									Hands.reach("L", "door", function()
										return handle(w)
									end, "hook", 0.12, 0.34)
									Doors.push(w.id, 1, if Body.crouched then 0 elseif Body.speed > 10 then 2 else 1)
								end
							end,
							stop = function()
								Interact.unbrace()
								Hands.letGo("door")
							end,
						})
					else
						offer({
							key = "shut" .. w.id, verb = "CLOSE", label = "DOOR", at = at, score = score,
							start = function()
								Hands.reach("L", "door", function()
									return handle(w)
								end, "hook", 0.14, 0.4)
								Doors.push(w.id, 0, if Body.crouched then 0 elseif Input.run or Body.fear > 0.6 then 2 else 1)
							end,
						})
					end
				end
			end
		end
	end

	-- the thing in the bedroom, once it's broken and the house has been held
	local k = knot
	if k and k.Parent and Interact.house[1] == "open" and (k.Position - eye).Magnitude < 9 then
		offer({
			key = "seal", verb = "SEAL IT", label = "PACK THE CRACK", at = k.Position, score = 0.2, hold = 2.6,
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
		})
	end

	-- up and over
	local l = ledge
	if l and Body.grounded then
		offer({
			key = "climb", verb = if l.over then "VAULT" else "CLIMB", label = "", at = l.edge, score = 0.5,
			start = function()
				Interact.climb()
			end,
		})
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
		local verb, label = nil :: string?, ""
		if Body.bleed > 0.05 then
			verb, label = if count("rags") > 0 then "BANDAGE" else "PRESS", if count("rags") > 0 then "STOP THE BLEEDING" else "HOLD IT SHUT"
		elseif Body.hp < 45 and count("medbox") > 0 then
			verb, label = "PATCH UP", "FIRST AID TIN"
		elseif (Body.ankle > 0.35 or Body.arm > 0.35) and count("tape") > 0 then
			verb, label = "STRAP IT", if Body.ankle > Body.arm then "ANKLE" else "ARM"
		elseif Body.water_ < 0.4 and count("water") > 0 then
			verb, label = "DRINK", "WATER"
		elseif Body.food < 0.4 and count("food") > 0 then
			verb, label = "EAT", "TINNED FOOD"
		end
		if verb then
			offer(Interact.mending(verb, label))
		end
	end
	Interact.choice = best
end

function Interact.mending(verb: string, label: string): Choice
	local wrap = verb == "BANDAGE" or verb == "STRAP IT" or verb == "PATCH UP"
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
				Ear.play("Tear")
				Hands.reach("L", "mend", function()
					-- round and round the other arm
					local a = clock * 7
					local c = Body.cf * CFrame.new(0.34 + 0.16 * math.cos(a), -0.72 + 0.14 * math.sin(a), -1.15)
					return CFrame.new(c.Position) * Body.cf.Rotation * CFrame.fromMatrix(Vector3.zero, Vector3.new(0.1, 0.2, 0.97).Unit, Vector3.new(0.95, 0.1, -0.25).Unit)
				end, "pinch", 0.25, 2.4)
			else
				Ear.play(if verb == "DRINK" then "Drink" else "Eat", nil, { delay = 0.25 })
				Hands.reach("L", "mend", function()
					local c = Body.cf * CFrame.new(-0.12, -0.42 + 0.03 * math.sin(clock * 6), -0.72)
					return CFrame.new(c.Position) * Body.cf.Rotation * CFrame.fromMatrix(Vector3.zero, Vector3.new(-0.1, -0.95, 0.25).Unit, Vector3.new(0.75, 0.1, 0.55).Unit)
				end, "fat", 0.3, 2)
			end
			Body.noise("item", 40, 0)
		end,
		keep = function(_dt: number)
			return Body.speed < 9
		end,
		done = function()
			Hands.letGo("mend")
			Net.Act:FireServer("mend")
			if press then
				Fx.wet = math.min(1, Fx.wet + 0.25)
			end
		end,
		stop = function()
			Hands.letGo("mend")
		end,
	}
end

-- See to yourself with one press, whatever's in front of you
function Interact.see()
	if Interact.active then
		return
	end
	local b = Interact.bag.counts
	local verb: string, label: string
	if Body.bleed > 0.02 then
		verb, label = if (b.rags or 0) > 0 then "BANDAGE" else "PRESS", if (b.rags or 0) > 0 then "STOP THE BLEEDING" else "HOLD IT SHUT"
	elseif Body.hp < 65 and (b.medbox or 0) > 0 then
		verb, label = "PATCH UP", "FIRST AID TIN"
	elseif (Body.ankle > 0.2 or Body.arm > 0.2) and (b.tape or 0) > 0 then
		verb, label = "STRAP IT", if Body.ankle > Body.arm then "ANKLE" else "ARM"
	elseif Body.water_ < 0.7 and (b.water or 0) > 0 then
		verb, label = "DRINK", "WATER"
	elseif Body.food < 0.72 and (b.food or 0) > 0 then
		verb, label = "EAT", "TINNED FOOD"
	else
		return
	end
	local c = Interact.mending(verb, label)
	Interact.active, Interact.alone = c, true
	heldFor = 0
	if c.start then
		c.start()
	end
end

function Interact.climb(): boolean
	local l = Body.ledge()
	if l and Body.alive then
		Interact.cancel()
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

local function boardOf(b: Boarding): Doors.Board?
	for _, x in b.way.boards do
		if x.slot == b.slot and x.part.Parent then
			return x
		end
	end
	return nil
end

-- The big button, when there's a hammer in your hand and a gap in front of you. Returns true if that used it up.
function Interact.useIt(): boolean
	local b = Interact.boarding
	if b then
		b.queued = clock
		return true
	end
	if want and Interact.use == "BOARD" and clock - boardAsk > 0.8 then
		boardAsk = clock
		Net.Act:FireServer("board", want.id)
		Hands.reach("L", "plank", function()
			return Hands.palm("L", Body.cf * Vector3.new(-0.5, -0.5, -1.7), -Body.cf.LookVector, UP)
		end, "flat", 0.18, 0.7)
		return true
	end
	return false
end

function Interact.holding(id: number, slot: number)
	local w = Doors.by[id]
	if w then
		Interact.boarding = { way = w, slot = slot, since = clock, which = 1, blows = 0, queued = -1, waiting = false, near = 0 }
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
		b.blows = 0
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
			endBoarding(false)
		end
		return
	end
	local p = board.part
	local d = (Body.cf.Position - p.Position)
	if d.Magnitude > 9 or not Hands.item.nails or not Body.alive then
		endBoarding(b.which == 1)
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
			if Hands.tap(at, out, power, function()
				b.blows += 1
				b.waiting = true
				local left = math.max(0.05, 0.27 - 0.13 * b.blows * (if power < 0.6 then 0.5 else 1))
				Doors.nail(board, which, left)
				board.xv += 2.2 * power
				b.way.moving = true
				local pitch = 1 + 0.05 * b.blows
				Ear.play("Nail" .. math.min(2, b.blows - 1), at, { vol = 0.35 + 0.65 * power, pitch = pitch })
				Fx.dust(at, out, Color3.fromRGB(150, 132, 106), 0.12, 0.25)
				Net.Act:FireServer("blow", b.way.id, b.slot, power)
				task.delay(0.6, function()
					b.waiting = false
				end)
			end) then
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
		endBoarding(false)
		Interact.choice, Interact.use = nil, nil
		Touch.context, Touch.useLabel, Touch.held = nil, "", false
		return
	end
	-- something to climb? Only worth asking a few times a second
	ledgeIn -= dt
	if ledgeIn <= 0 then
		ledgeIn = 0.14
		ledge = if Body.climb or Body.speed > 12 then nil else Body.ledge()
	end
	local a = Interact.active
	lookIn -= dt
	if lookIn <= 0 and not a then
		lookIn = 0.09
		choose()
	end

	-- the one button that does what's in front of you
	if Input.pressed.context and not a then
		local c = Interact.choice
		if c then
			Interact.active, a = c, c
			heldFor = 0
			if c.start then
				c.start()
			end
			if not c.hold and not c.keep and not c.tap then
				Interact.active, a = nil, nil
				lookIn = 0.25
			end
		end
	end
	if a then
		if Interact.alone or (Input.down.context and not Input.released.context) then
			heldFor += dt
			if a.keep and not a.keep(dt) then
				Interact.cancel()
				Touch.letGo("context")
			elseif a.hold then
				Interact.progress = math.clamp(heldFor / a.hold, 0, 1)
				if heldFor >= a.hold then
					Interact.active, Interact.alone = nil, false
					Interact.progress = 0
					lookIn = 0.2
					if a.done then
						a.done()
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

	-- leaning on a door is work
	local w = Interact.bracing
	if w then
		local strength = math.clamp(1.25 - Body.effort * 0.9 - Body.arm * 0.4, 0.15, 1)
		if clock - lastBrace > 0.5 or sentBrace < 0 then
			lastBrace = clock
			if math.abs(strength - sentBrace) > 0.08 then
				sentBrace = strength
				Net.Act:FireServer("brace", w.id, strength)
			end
		end
	end

	boardingStep(dt)

	-- what the big button says
	local b = Interact.boarding
	local close = Herd.near < 7.5
	if b then
		Interact.use = "NAIL"
	elseif want and not close then
		Interact.use = "BOARD"
	else
		Interact.use = nil
	end
	local c = Interact.active or Interact.choice
	Touch.context = if c then c.verb else nil
	Touch.useLabel = Interact.use or (if Hands.name == "" then "PUNCH" else "SWING")
	Touch.held = Hands.name ~= "" or close or Interact.use ~= nil
	Touch.danger = math.clamp((13 - Herd.near) / 6, 0, 1)
end

return Interact
