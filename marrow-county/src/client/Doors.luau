--!strict
-- Doors, boards and panes as they move. The server says how far open and how many nails; this swings them, shakes them,
-- lets boards hang from their last nail, and drops what comes off.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Hash = require(Shared:WaitForChild("Hash"))
local Net = require(Shared:WaitForChild("Net"))
local Spring = require(Shared:WaitForChild("Spring"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Haptics = require(script.Parent.Haptics)

type Piece = { part: BasePart, off: CFrame }
export type Board = { part: BasePart, slot: number, base: CFrame, x: number, xv: number, swing: number, swingv: number, hung: number, nails: { [number]: BasePart }, ends: { number }, shook: number }
export type Way = {
	id: number, kind: string, model: Model, at: CFrame, width: number, sill: number, head: number, slots: number, house: number,
	leaf: BasePart?, pieces: { Piece }, shut: CFrame, hinge: CFrame, way: number, angle: number, spin: number, goal: number, freq: number,
	rattle: number, rattlev: number, boards: { [BasePart]: Board }, size: Vector3, colour: Color3, moving: boolean, hitAt: number, clicked: boolean, predicted: number,
	foe: number, -- which side whatever last hit or knocked at it was on: 1 or -1, 0 if nothing has
	splits: number, -- how many cracks are showing
}

local Doors = { by = {} :: { [number]: Way }, list = {} :: { Way } }

-- where the one with this number is standing; the Herd fills this in
Doors.asker = function(_id: number): Vector3?
	return nil
end

local OPEN = 1.72
local UP = Vector3.yAxis
local clock = 0
local NAIL = Color3.fromRGB(92, 88, 84)

local function open(w: Way): number
	return (w.model:GetAttribute("Open") or 0) :: number
end
function Doors.open(w: Way): number
	return if clock - w.predicted < 0.7 then w.goal / OPEN else open(w)
end
function Doors.count(w: Way): number
	return (w.model:GetAttribute("Boards") or 0) :: number
end
function Doors.broken(w: Way): boolean
	return w.model:GetAttribute("Broken") == true
end
function Doors.glass(w: Way): boolean
	return w.model:GetAttribute("Glass") == true
end

-- Something's at it. push: which way the blow went
local function struck(w: Way, push: Vector3)
	w.hitAt = clock
	local z = w.at:VectorToObjectSpace(push).Z
	if math.abs(z) > 0.01 then
		w.foe = if z > 0 then -1 else 1
	end
end

-- Seconds since anything last hit it or knocked at it
function Doors.since(w: Way): number
	return clock - w.hitAt
end

-- Which side of it a place is on
function Doors.side(w: Way, from: Vector3): number
	return if w.at:PointToObjectSpace(from).Z > 0 then 1 else -1
end

-- Has anything on the far side of this been trying to get through to you?
function Doors.threat(w: Way, from: Vector3): boolean
	return clock - w.hitAt < 9 and w.foe ~= 0 and w.foe ~= Doors.side(w, from)
end

-- What it's been through shows: splits that go right through the leaf, more of them the nearer it is to giving way
local function split(w: Way)
	local leaf = w.leaf
	if not leaf or not leaf.Parent then
		return
	end
	local left = ((w.model:GetAttribute("Health") or 100) :: number) / 100
	local want = if left < 0.3 then 5 elseif left < 0.5 then 3 elseif left < 0.75 then 2 elseif left < 0.95 then 1 else 0
	local size = leaf.Size
	while w.splits < want do
		w.splits += 1
		local n = w.splits
		-- a crooked line down the grain
		local x = (Hash.at(w.id, n, 1) - 0.5) * size.X * 0.7
		local y = (Hash.at(w.id, n, 2) - 0.5) * size.Y * 0.35 + size.Y * 0.05
		for k = 1, 3 do
			local long = 0.5 + 0.9 * Hash.at(w.id * 7 + n, k, 3)
			local lean = (Hash.at(w.id * 7 + n, k, 4) - 0.5) * 0.7
			local p = Instance.new("Part")
			p.Name = "Split"
			p.Size = Vector3.new(0.035 + 0.05 * Hash.at(w.id * 7 + n, k, 5), long, size.Z + 0.03)
			p.Color = Color3.fromRGB(14, 11, 9)
			p.Material = Enum.Material.Slate
			p.Anchored = true
			p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.AudioCanCollide = false, false, false, false, false
			local at = leaf.CFrame * CFrame.new(x, y, 0) * CFrame.Angles(0, 0, lean) * CFrame.new(0, -long / 2, 0)
			table.insert(w.pieces, { part = p, off = w.pieces[1].off * leaf.CFrame:ToObjectSpace(at) })
			local foot = leaf.CFrame:PointToObjectSpace((at * CFrame.new(0, -long / 2, 0)).Position)
			x, y = foot.X, foot.Y
			p.Parent = w.model
		end
		w.moving = true
	end
end

local function addBoard(w: Way, p: BasePart)
	local b: Board = { part = p, slot = (p:GetAttribute("Slot") or 1) :: number, base = p.CFrame, x = 0, xv = 0, swing = 0, swingv = 0, hung = (p:GetAttribute("Hung") or 0) :: number, nails = {}, ends = { -1, 1 }, shook = 0 }
	-- somebody already hammered this one in
	w.boards[p] = b
	p:GetAttributeChangedSignal("Shook"):Connect(function()
		b.xv += 5
		w.moving = true
	end)
	p:GetAttributeChangedSignal("Hung"):Connect(function()
		b.hung = (p:GetAttribute("Hung") or 0) :: number
		w.moving = true
	end)
	Ear.play("BoardPlace", p.Position, {})
	w.moving = true
end

local function learn(m: Instance)
	if not m:IsA("Model") then
		return
	end
	local id = m:GetAttribute("Id")
	local at = m:GetAttribute("At")
	if type(id) ~= "number" or typeof(at) ~= "CFrame" then
		return
	end
	local w: Way = {
		id = id, kind = (m:GetAttribute("Kind") or "arch") :: string, model = m, at = at, width = (m:GetAttribute("Width") or 4) :: number, sill = (m:GetAttribute("Sill") or 0) :: number, head = (m:GetAttribute("Head") or 7) :: number,
		slots = (m:GetAttribute("Slots") or 0) :: number, house = (m:GetAttribute("House") or 1) :: number,
		leaf = nil, pieces = {}, shut = at, hinge = at, way = (m:GetAttribute("Swing") or 1) :: number, angle = 0, spin = 0, goal = 0, freq = 1.4,
		rattle = 0, rattlev = 0, boards = {}, size = Vector3.new(4, 7, 0.2), colour = Color3.fromRGB(104, 92, 78), moving = true, hitAt = -99, clicked = true, predicted = -9, foe = 0, splits = 0,
	}
	local leaf = m:FindFirstChild("Leaf")
	if leaf and leaf:IsA("BasePart") then
		w.leaf = leaf
		w.shut = (m:GetAttribute("Shut") or leaf.CFrame) :: CFrame
		w.size, w.colour = leaf.Size, leaf.Color
		w.hinge = w.shut * CFrame.new(-leaf.Size.X / 2, 0, 0)
		local inv = w.hinge:Inverse()
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") and (p.Name == "Leaf" or p.Name == "Panel" or p.Name == "Knob") then
				table.insert(w.pieces, if p == leaf then 1 else #w.pieces + 1, { part = p, off = inv * p.CFrame })
			end
		end
		m:GetAttributeChangedSignal("Health"):Connect(function()
			split(w)
		end)
		task.defer(split, w)
		w.angle = open(w) * OPEN
		w.goal = w.angle
	end
	for _, c in m:GetChildren() do
		if c.Name == "Board" and c:IsA("BasePart") then
			addBoard(w, c)
		end
	end
	m.ChildAdded:Connect(function(c)
		if c.Name == "Board" and c:IsA("BasePart") then
			-- its attributes arrive with it, a moment later
			task.defer(addBoard, w, c)
		end
	end)
	m.ChildRemoved:Connect(function(c)
		local b = w.boards[c :: any]
		if b then
			for _, n in b.nails do
				n:Destroy()
			end
			w.boards[c :: any] = nil
		end
	end)
	m:GetAttributeChangedSignal("Open"):Connect(function()
		if clock - w.predicted > 0.7 then
			w.goal = open(w) * OPEN
			w.moving = true
		end
	end)
	Doors.by[id] = w
	table.insert(Doors.list, w)
end

-- where the leaf is, as a frame at the middle of it
function Doors.leafAt(w: Way): CFrame
	local leaf = w.leaf
	return if leaf and leaf.Parent then leaf.CFrame else w.shut
end

local function swing(w: Way, to: number, how: number)
	local was = w.goal
	w.goal = to * OPEN
	w.freq = if how >= 2 then 3.4 elseif how >= 1 then 1.35 else 0.55
	w.moving = true
	w.clicked = to > 0.05
	if math.abs(was - w.goal) > 0.05 then
		local at = w.shut.Position
		if how >= 2 then
			Ear.play(if to < 0.1 then "DoorSlam" else "DoorOpen", at, { delay = if to < 0.1 then 0.1 else 0 })
		elseif how >= 1 then
			Ear.play("DoorOpen", at, { vol = 0.8 })
		else
			Ear.play("DoorSlow", at, { vol = if how < 0 then 0.2 else 0.5 })
		end
	end
end

-- You've put your hand to it: don't wait to be told
function Doors.push(id: number, to: number, how: number, power: number?)
	local w = Doors.by[id]
	if w then
		w.predicted = clock
		swing(w, to, how)
		if w.leaf then
			w.leaf.CanCollide = to < 0.3
		end
		Net.Act:FireServer("door", id, to, how, power)
	end
end

local function tell(what: string, ...: any)
	if what == "tinAlarm" then
		local at: Vector3 = ...
		Ear.play("TinAlarm", at, { vol = 1 })
		Ear.play("Rattle", at, { vol = .95, delay = .18 })
	elseif what == "door" then
		local kind: string, id: number, v: Vector3 = ...
		local w = Doors.by[id]
		if not w then
			return
		end
		if kind == "swing" then
			if clock - w.predicted > 0.9 then
				swing(w, v.X, v.Y)
			end
		elseif kind == "bash" then
			struck(w, v)
			w.rattlev += 1.6
			w.moving = true
			Ear.play("DoorBash", w.shut.Position)
			-- splinters on your side of it, once it's going
			if w.splits > 1 then
				Fx.bits(w.shut.Position + UP, v, 3 + w.splits, 11, 0.5, Vector3.new(0.07, 0.04, 0.3), Color3.fromRGB(176, 146, 104), Enum.Material.Wood)
			end
			Fx.dust(w.shut.Position + UP * 3, v, Color3.fromRGB(150, 142, 128), 0.7, 0.8)
			if (w.shut.Position - Body.cf.Position).Magnitude < 9 then
				Body.jolt(0.25, 0, (math.random() - 0.5) * 0.3)
			end
		elseif kind == "burst" then
			struck(w, v)
			Ear.play("DoorBreak", w.shut.Position)
			Fx.fall(nil, w.size, Doors.leafAt(w), v * 22, true, w.colour)
			for _, x in w.pieces do
				if x.part.Name == "Split" then
					x.part:Destroy()
				end
			end
			Fx.bits(w.shut.Position, v, 16, 20, 0.6, Vector3.new(0.12, 0.06, 0.5), Color3.fromRGB(176, 146, 104), Enum.Material.Wood)
			Fx.dust(w.shut.Position, v, Color3.fromRGB(150, 142, 128), 1.6, 1.6)
			w.leaf = nil
			table.clear(w.pieces)
			if (w.shut.Position - Body.cf.Position).Magnitude < 14 then
				Body.jolt(1.2, 0, (math.random() - 0.5) * 1.2)
				Haptics.play("slam", 1)
			end
		end
	elseif what == "board" then
		local kind: string, id: number, cf: CFrame, push: Vector3 = ...
		local w = Doors.by[id]
		if kind == "bash" then
			-- push is as long as the blow was hard, 1 being the Doorman
			local k = push.Magnitude
			Ear.play("BoardBash", cf.Position, { vol = 0.6 + 0.5 * k, pitch = 1.08 - 0.16 * k })
			Fx.dust(cf.Position, push, Color3.fromRGB(150, 142, 128), 0.3 + 0.5 * k, 0.5)
			if w then
				struck(w, push)
				w.moving = true
				if (cf.Position - Body.cf.Position).Magnitude < 9 then
					Body.jolt(0.12 + 0.3 * k, 0, (math.random() - 0.5) * 0.3)
				end
			end
			return
		elseif kind == "break" then
			Ear.play("BoardBreak", cf.Position)
			Fx.fall(nil, Vector3.new((if w then w.width else 4) + 1.7, 0.91, 0.23), cf, push * 0.9, true)
			Fx.bits(cf.Position, if push.Magnitude > 0.1 then push else UP, 14, 17, 0.6, Vector3.new(0.1, 0.05, 0.46), Color3.fromRGB(176, 146, 104), Enum.Material.Wood)
			Fx.dust(cf.Position, UP, Color3.fromRGB(150, 142, 128), 1, 1)
		elseif kind == "off" then
			Ear.play("NailSqueal", cf.Position)
			Ear.play("BoardPlace", cf.Position, { delay = 0.35, vol = 1.2 })
			Fx.fall(nil, Vector3.new((if w then w.width else 4) + 1.7, 0.91, 0.23), cf, push, false)
		elseif kind == "eased" then
			-- down it comes, and into somebody's arms
			Ear.play("NailSqueal", cf.Position, { vol = 0.4, pitch = 0.9 })
			Ear.play("BoardPlace", cf.Position, { delay = 0.3, vol = 0.35 })
			Fx.dust(cf.Position, UP, Color3.fromRGB(150, 142, 128), 0.3, 0.5)
		elseif kind == "slip" then
			Ear.play("NailSqueal", cf.Position)
			Ear.play("BoardBash", cf.Position, { vol = 0.7 })
		end
		if w then
			if push.Magnitude > 0.1 then
				struck(w, push)
			end
			w.moving = true
		end
	elseif what == "knock" then
		-- he wants to be let in
		local who: number, id: number = ...
		local w = Doors.by[id]
		if w then
			local at = Doors.asker(who)
			w.hitAt, w.foe = clock, if at then Doors.side(w, at) else 1
		end
	elseif what == "glass" then
		local id: number, cf: CFrame, size: Vector3, push: Vector3 = ...
		Ear.play("HitGlass", cf.Position, { vol = 1.2 })
		Fx.pane(cf, size, push)
		local w = Doors.by[id]
		if w then
			struck(w, push)
		end
	elseif what == "nail" then
		local id: number, slot: number = ...
		local w = Doors.by[id]
		if w then
			for _, b in w.boards do
				if b.slot == slot then
					b.xv += 1.4
					w.moving = true
				end
			end
		end
	end
end

function Doors.start()
	local folder = workspace:WaitForChild("World"):WaitForChild("Openings")
	for _, m in folder:GetChildren() do
		learn(m)
	end
	Net.listen(tell)
end

-- Where a nail goes: which end, seen from the side it's being hammered from
function Doors.nailAt(b: Board, which: number): (Vector3, Vector3)
	local e = b.ends[which] or 1
	local s = b.part.Size
	return b.part.CFrame * Vector3.new(e * (s.X / 2 - 0.5), 0, -s.Z / 2), b.part.CFrame.LookVector
end

-- Shows a nail standing this far out of the wood
function Doors.nail(b: Board, which: number, out: number)
	local n = b.nails[which]
	if not n then
		local p = Instance.new("Part")
		p.Name = "Nail"
		p.Shape = Enum.PartType.Cylinder
		p.Material = Enum.Material.Metal
		p.Color = NAIL
		p.Size = Vector3.new(0.32, 0.06, 0.06)
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Parent = workspace:FindFirstChild("Fx")
		b.nails[which] = p
		n = p
	end
	n:SetAttribute("Out", out)
	n:SetAttribute("Which", which)
end

function Doors.step(dt: number)
	clock += dt
	for _, w in Doors.list do
		if w.predicted > 0 and clock - w.predicted > 1.2 then
			-- in case the server had other ideas
			w.predicted = -9
			w.goal = open(w) * OPEN
			w.moving = true
		end
		if w.moving then
			local still = true
			-- the leaf
			if #w.pieces > 0 and w.leaf and w.leaf.Parent then
				w.angle, w.spin = Spring.num(w.angle, w.spin, w.goal, w.freq, if w.goal < 0.05 then 1 else 0.82, dt)
				if w.angle < 0 then
					w.angle, w.spin = 0, -w.spin * 0.2
				end
				w.rattle, w.rattlev = Spring.num(w.rattle, w.rattlev, 0, 9, 0.22, dt)
				if not w.clicked and w.angle < 0.04 then
					w.clicked = true
					Ear.play("Click", w.shut.Position, { vol = 1.4, pitch = 0.75 })
					w.rattlev += 0.25
				end
				local cf = w.hinge * CFrame.new(0, 0, w.rattle * 0.05) * CFrame.Angles(0, -w.way * (w.angle + math.abs(w.rattle) * 0.05), 0)
				for _, p in w.pieces do
					p.part.CFrame = cf * p.off
				end
				if math.abs(w.angle - w.goal) > 0.002 or math.abs(w.spin) > 0.01 or math.abs(w.rattle) > 0.004 or math.abs(w.rattlev) > 0.05 then
					still = false
				end
			end
			-- the boards
			for _, b in w.boards do
				if b.part.Parent then
					b.x, b.xv = Spring.num(b.x, b.xv, 0, 8, 0.25, dt)
					local cf = b.base * CFrame.new(0, 0, -b.x * 0.06) * CFrame.Angles(b.x * 0.04, 0, b.x * 0.03)
					if b.hung ~= 0 then
						-- swinging on one nail
						local e = b.hung
						local half = b.part.Size.X / 2 - 0.5
						b.swing, b.swingv = Spring.num(b.swing, b.swingv, 1.15, 0.8, 0.16, dt)
						cf = b.base * CFrame.new(e * half, 0, -b.x * 0.06) * CFrame.Angles(0, 0, e * b.swing) * CFrame.new(-e * half, 0, 0)
						if math.abs(b.swing - 1.15) > 0.004 or math.abs(b.swingv) > 0.01 then
							still = false
						end
					end
					b.part.CFrame = cf
					if math.abs(b.x) > 0.004 or math.abs(b.xv) > 0.05 then
						still = false
					end
					for which, n in b.nails do
						local at, out = Doors.nailAt(b, which)
						local far = (n:GetAttribute("Out") or 0) :: number
						n.CFrame = CFrame.lookAt(at + out * (far - 0.16), at + out * 2) * CFrame.Angles(0, math.pi / 2, 0)
					end
				end
			end
			w.moving = not still
		end
	end
end

return Doors
