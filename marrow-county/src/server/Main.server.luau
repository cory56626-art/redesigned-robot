--!strict
-- Raises the county, lets people in, and answers what they do.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Recorder = require(script.Parent.FlightRecorder)
Recorder.start()

local Shared = ReplicatedStorage.Shared
local Crew = require(Shared.Crew)
local Items = require(Shared.Items)
local Net = require(Shared.Net)
local Traits = require(Shared.Traits)
local Brain = require(script.Parent.Brain)
local Build = require(script.Parent.Build)
local Director = require(script.Parent.Director)
local Loot = require(script.Parent.Loot)
local Noise = require(script.Parent.Noise)
local Openings = require(script.Parent.Openings)
local People = require(script.Parent.People)
local World = require(script.Parent.World)

local t0 = os.clock()
local slice = os.clock()
World.raise(function()
	-- never hold the server up for long
	if os.clock() - slice > 0.02 then
		workspace:SetAttribute("Progress", math.min(0.97, (os.clock() - t0) / 9))
		task.wait()
		slice = os.clock()
	end
end)
Recorder.note(nil, "raised", string.format("%.1fs", os.clock() - t0))

Brain.setSight({ Build.folders.Shell, Build.folders.Openings, Build.folders.Trunks, workspace.Terrain } :: { Instance })
Brain.players = function()
	return People.list :: any
end
Brain.hurt = function(player: Player, by: Brain.Infected, damage: number, from: Vector3)
	local p = People.all[player]
	if p then
		People.hurt(p, damage, from, if by.kind == "doorman" then "slab" else "claw")
		Recorder.note(player, "hurt", string.format("by %s, %.0f left, bleed %.2f", by.kind, p.hp, p.bleed))
	end
end

People.clearance = function(at: Vector3): number
	local least = 1e9
	for _, w in Brain.all do
		if not w.dead then
			least = math.min(least, ((w.pos - at) * Vector3.new(1, 0, 1)).Magnitude)
		end
	end
	return least
end

-- a body gets up, wearing what you were wearing
(People.died :: BindableEvent).Event:Connect(function(player: Player, how: string)
	local p = People.all[player]
	if not p then
		return
	end
	Recorder.note(player, "died", string.format("%s at %.0f,%.0f hour %.1f", how, p.pos.X, p.pos.Z, Director.hour))
	local at, face, bag = p.pos, p.root.CFrame.LookVector, { slots = p.slots, counts = p.counts }
	local inHand = p.slots[p.hand]
	p.slots, p.counts = {}, {}
	task.delay(6, function()
		-- still lying where you fell, for a moment
		local w = Brain.spawn("fresh", "survivor_" .. p.look, at, face, "down", if inHand then inHand.name else nil)
		w.burst = 1.6
		w.carrying = bag
	end)
	task.delay(7, function()
		if player.Parent then
			People.spawn(player, true)
		end
	end)
end)

local function isPart(x: any): BasePart?
	if typeof(x) == "Instance" and (x :: Instance):IsA("BasePart") then
		return x :: BasePart
	end
	return nil
end

local function lay(name: string, at: Vector3, count: number, wear: number?): BasePart
	local mesh = Items.all[name].mesh or name
	local p = World.item(mesh, CFrame.new(at), count)
	local tall = p.Size.Y > math.max(p.Size.X, p.Size.Z) * 1.2 and Items.all[name].kind ~= "supply"
	p.CFrame = if tall then CFrame.new(at + Vector3.new(0, p.Size.Z / 2 + 0.03, 0)) * CFrame.Angles(0, math.random() * 6.28, 0) * CFrame.Angles(math.pi / 2, 0, 0) else CFrame.new(at + Vector3.new(0, p.Size.Y / 2, 0)) * CFrame.Angles(0, math.random() * 6.28, 0)
	p:SetAttribute("Item", name)
	p:SetAttribute("Wear", wear or 1)
	return p
end

(Brain.killed :: BindableEvent).Event:Connect(function(id: number)
	local w = Brain.all[id]
	local bag = w and w.carrying
	if w and bag then
		w.carrying = nil
		local k = 0
		for _, t in bag.slots do
			k += 1
			lay(t.name, w.pos + Vector3.new(math.cos(k * 1.7) * 1.6, 0, math.sin(k * 1.7) * 1.6), 1, t.wear)
		end
		for name, n in bag.counts do
			if n > 0 then
				k += 1
				lay(name, w.pos + Vector3.new(math.cos(k * 1.7) * 1.6, 0, math.sin(k * 1.7) * 1.6), n, 1)
			end
		end
	end
end)

People.start()
Director.start()

-- What players tell us ------------------------------------------------------------------------------------
local ACTS: { [string]: (p: People.Person, ...any) -> () } = {}

local function near(p: People.Person, at: Vector3, range: number): boolean
	return (p.pos + Vector3.new(0, 3, 0) - at).Magnitude < range
end
local function num(x: any, lo: number, hi: number): number
	return if type(x) == "number" and x == x then math.clamp(x, lo, hi) else lo
end
local function dir(x: any): Vector3
	if typeof(x) == "Vector3" and x == x and x.Magnitude > 0.01 and x.Magnitude < 1e4 then
		return x.Unit
	end
	return Vector3.new(0, 0, -1)
end

function ACTS.me(p: People.Person, crouch: any, light: any)
	p.crouch, p.light = crouch == true, light == true
end

function ACTS.equip(p: People.Person, slot: any)
	local n = num(slot, 0, 4) // 1
	p.hand = n
	People.sendBag(p)
end

function ACTS.door(p: People.Person, id: any, open: any, how: any)
	local s = Openings.by[id]
	if s and near(p, s.o.pos, 12) then
		Openings.swing(s, num(open, 0, 1), num(how, 0, 2) // 1)
	end
end

function ACTS.search(p: People.Person, what: any)
	local on = isPart(what)
	if not on or on:GetAttribute("Use") ~= "search" or on:GetAttribute("Searched") or not near(p, on.Position, 13) then
		Net.Tell:FireClient(p.player, "loot", {})
		return
	end
	on:SetAttribute("Searched", true)
	Noise.emit(on.Position, 46, 0.35, p.player, "search")
	local at = on.Position
	local got = {}
	for _, f in Loot.roll(on:GetAttribute("Pool") :: string, math.floor(math.abs(at.X * 73 + at.Z * 179 + at.Y * 7)) + 5) do
		local took, out = People.give(p, f.name, f.count)
		if took > 0 then
			table.insert(got, { name = f.name, count = took })
		end
		local left = f.count - took
		if left > 0 then
			lay(f.name, p.pos + dir(at - p.pos) * 0.5 + Vector3.new(0, 0.05, 0), left, 1)
		end
		if out then
			lay(out.name, p.pos + Vector3.new(0.6, 0.05, 0.6), 1, out.wear)
		end
	end
	Net.Tell:FireClient(p.player, "loot", got)
	Recorder.note(p.player, "search", on.Name)
end

function ACTS.take(p: People.Person, what: any)
	local on = isPart(what)
	if not on or on:GetAttribute("Use") ~= "take" or not on.Parent or not near(p, on.Position, 13) then
		return
	end
	local name, count = on:GetAttribute("Item") :: string, (on:GetAttribute("Count") or 1) :: number
	local took, out = People.give(p, name, count, (on:GetAttribute("Wear") or 1) :: number)
	if took <= 0 then
		Net.Tell:FireClient(p.player, "full", name)
		return
	end
	local at = on.Position
	if took >= count then
		CollectionService:RemoveTag(on, "Use")
		on:Destroy()
	else
		on:SetAttribute("Count", count - took)
	end
	if out then
		lay(out.name, Vector3.new(at.X, at.Y - 0.1, at.Z), 1, out.wear)
	end
	Net.Tell:FireClient(p.player, "took", name, took)
	Recorder.note(p.player, "took", name)
end

function ACTS.drop(p: People.Person)
	local t = p.slots[p.hand]
	if t then
		p.slots[p.hand] = nil
		People.sendBag(p)
		lay(t.name, p.pos + p.root.CFrame.LookVector * 1.8 + Vector3.new(0, 0.05, 0), 1, t.wear)
	end
end

function ACTS.mend(p: People.Person)
	local how = People.mend(p)
	Net.Tell:FireClient(p.player, "mended", how)
	Recorder.note(p.player, "mend", how)
end

function ACTS.board(p: People.Person, id: any)
	local s = Openings.by[id]
	if not s or not near(p, s.o.pos, 11) or (p.counts.plank or 0) < 1 or (p.counts.nails or 0) < 2 then
		return
	end
	local slot = Openings.hold(s, p.pos)
	if slot then
		People.use(p, "plank", 1)
		Net.Tell:FireClient(p.player, "holding", id, slot)
	end
end

function ACTS.blow(p: People.Person, id: any, slot: any, power: any)
	local s = Openings.by[id]
	if not s or not near(p, s.o.pos, 12) or (p.counts.nails or 0) < 1 then
		return
	end
	local k = num(slot, 1, 9) // 1
	local r = Openings.blow(s, k, num(power, 0, 1.3))
	if r == "in" then
		People.use(p, "nails", 1)
		Recorder.note(p.player, "nail", tostring(id))
	end
	if r then
		Net.Tell:FireAllClients("nail", id, k, r)
	end
end

-- walked away from a board nobody nailed
function ACTS.unhold(p: People.Person, id: any, slot: any)
	local s = Openings.by[id]
	local k = num(slot, 1, 9) // 1
	local b = s and s.boards[k]
	if s and b and b.nails == 0 then
		Openings.drop(s, k, false)
		People.give(p, "plank", 1)
	end
end

function ACTS.pry(p: People.Person, id: any)
	local s = Openings.by[id]
	if s and near(p, s.o.pos, 11) and Openings.pry(s) then
		local took = People.give(p, "plank", 1)
		if took < 1 then
			lay("plank", p.pos + p.root.CFrame.LookVector, 1)
		end
	end
end

function ACTS.brace(p: People.Person, id: any, strength: any)
	local s = Openings.by[id]
	for _, x in Openings.all do
		if x.brace[p.player] and x ~= s then
			x.brace[p.player] = nil
			Openings.refresh(x)
		end
	end
	if s and near(p, s.o.pos, 9) then
		local k = num(strength, 0, 1)
		s.brace[p.player] = if k > 0 then k else nil
		Openings.refresh(s)
	end
end

local HEAD = { head = 2.2, chest = 1, belly = 0.9, armL = 0.5, armR = 0.5, legL = 0.6, legR = 0.6 } :: { [string]: number }

function ACTS.hit(p: People.Person, id: any, where: any, power: any, way: any)
	local w = Brain.all[id]
	local now = os.clock()
	if not w or w.dead or type(where) ~= "string" or not HEAD[where] or not near(p, w.pos + Vector3.new(0, 3, 0), 11) or now - p.lastHit < 0.2 then
		return
	end
	p.lastHit = now
	local item, tool = People.held(p)
	local k = num(power, 0, 1.25)
	local d = dir(way)
	local dull = if tool then 0.75 + 0.25 * tool.wear else 1
	local damage = (item.blunt + item.blade * w.k.blade * dull) * k * HEAD[where]
	local impact = (item.blunt * 1.3 + item.blade * 0.6) * k * (if where == "head" then 1.35 else 1)
	local fate = Brain.struck(w, where, damage, d * (6 + item.mass * 6.5) * k, impact, p.player)
	Net.Tell:FireAllClients("struck", id, where, d * (6 + item.mass * 6.5) * k, k, fate, item.blade > item.blunt, p.player)
	Recorder.note(p.player, "hit", string.format("%s in the %s with %s: %s", w.kind, where, item.name, fate))
	if tool and item.break_ then
		tool.wear -= k / item.break_ * (if where == "head" and w.kind ~= "fresh" then 2 else 1)
		if tool.wear <= 0 then
			p.slots[p.hand] = nil
			Net.Tell:FireClient(p.player, "broke", tool.name)
		end
		People.sendBag(p)
	end
end

function ACTS.shove(p: People.Person, id: any, way: any)
	local w = Brain.all[id]
	local now = os.clock()
	if not w or w.dead or not near(p, w.pos + Vector3.new(0, 3, 0), 10) or now - p.lastHit < 0.35 then
		return
	end
	p.lastHit = now
	local d = dir(way)
	-- toward its set side it can't save itself
	local t = Traits.of(w.kind, w.seed)
	local right = Vector3.new(-w.face.Z, 0, w.face.X)
	local lean = d:Dot(right) * (if t.bad == 2 then 1 else -1)
	local k = if w.kind == "resident" and lean > 0.25 then 2.4 else 1
	local fate = Brain.struck(w, "chest", 1, d * 17, 27 * k, p.player)
	Net.Tell:FireAllClients("struck", id, "chest", d * 17, 0.5, fate, false, p.player)
	Noise.emit(w.pos, 48, 0.3, p.player, "swing")
end

-- a swing that met the building instead
function ACTS.strike(p: People.Person, what: any, at: any, power: any)
	local on = isPart(what)
	if not on or typeof(at) ~= "Vector3" or not near(p, at, 12) or os.clock() - p.lastHit < 0.2 then
		return
	end
	p.lastHit = os.clock()
	local item = People.held(p)
	local k = num(power, 0, 1.25)
	if on == World.core then
		-- heavy is what it takes; an edge only chips at it
		local power = item.blunt + item.blade * 0.3
		if power >= 15 then
			Director.strike(1, power * k, at)
		end
		return
	end
	local m = on.Parent
	local s = if m and m:IsA("Model") then Openings.by[(m:GetAttribute("Id") or 0) :: number] else nil
	if s then
		if s.glass and on.Name == "Glass" then
			Openings.smash(s, dir(s.o.pos - p.pos))
		elseif item.blunt + item.blade > 12 then
			Openings.bash(s, (item.blunt * 0.6 + item.blade * 0.5) * k, p.pos)
		end
	end
end

function ACTS.seal(p: People.Person)
	if World.knot and near(p, World.knot.Position, 11) then
		Director.seal(1)
	end
end

function ACTS.fall(p: People.Person, v: any)
	local x = num(v, 0, 90)
	if x > 31 then
		p.ankle = math.min(1, p.ankle + (x - 27) * 0.045)
		People.hurt(p, (x - 30) * 1.7, p.pos, "fall")
	end
end

local budget: { [Player]: number } = {}
Net.Act.OnServerEvent:Connect(function(player: Player, act: any, ...: any)
	local p = People.all[player]
	local f = if type(act) == "string" then ACTS[act] else nil
	local b = budget[player] or 30
	if not p or not p.alive or not f or b <= 0 then
		return
	end
	budget[player] = b - 1
	f(p, ...)
end)

-- the sounds a body makes. The device says how loud; the server decides how loud it can possibly have been.
local MOST: { [string]: number } = { step = 74, breath = 58, gasp = 66, cough = 68, voice = 74, swing = 60, hit = 86, glass = 66, thicket = 62, twig = 60, body = 48, door = 60, land = 78, item = 60 }
Net.Noise.OnServerEvent:Connect(function(player: Player, kind: any, at: any, level: any, carry: any)
	local p = People.all[player]
	local most = if type(kind) == "string" then MOST[kind] else nil
	if p and p.alive and most and typeof(at) == "Vector3" and near(p, at, 14) then
		local n = num(level, 0, most)
		Noise.emit(at, n, num(carry, 0, 1), player, kind)
		-- the others hear it too. Steps and breath they work out for themselves, from watching you
		if kind ~= "step" and kind ~= "breath" then
			for _, q in People.list do
				if q ~= p and (q.pos - p.pos).Magnitude < 190 then
					Net.Crew:FireClient(q.player, p.seat, kind, at, n)
				end
			end
		end
	end
end)

-- where everyone's hands are goes straight on to everyone else
local chatter: { [Player]: number } = {}
Net.Crew.OnServerEvent:Connect(function(player: Player, b: any)
	local p = People.all[player]
	if not p or typeof(b) ~= "buffer" or buffer.len(b) ~= Crew.SIZE then
		return
	end
	local left = chatter[player] or 10
	if left < 1 then
		return
	end
	chatter[player] = left - 1
	for _, q in People.list do
		if q ~= p then
			Net.Crew:FireClient(q.player, p.seat, b)
		end
	end
end)

game:GetService("Players").PlayerRemoving:Connect(function(player)
	budget[player] = nil
	chatter[player] = nil
	for _, s in Openings.all do
		s.brace[player] = nil
	end
end)

-- one thing going wrong mustn't stop the others: the clock runs on, and what's coming for you can always be seen
local function run(f: (number) -> (), dt: number)
	local ok, err = (xpcall :: any)(f, debug.traceback, dt)
	if not ok then
		Recorder.fault(tostring(err))
	end
end
Brain.fault = Recorder.fault

RunService.Heartbeat:Connect(function(dt)
	dt = math.min(dt, 0.1)
	for player in budget do
		budget[player] = math.min(40, budget[player] + dt * 24)
	end
	for _, p in People.list do
		if not budget[p.player] then
			budget[p.player] = 30
		end
		chatter[p.player] = math.min(12, (chatter[p.player] or 12) + dt * 26)
	end
	run(People.step, dt)
	run(Brain.step, dt)
	run(Director.step, dt)
end)

-- somebody new: tell them who's already here, then let them in
Net.Report.OnServerEvent:Connect(function(player: Player, kind: any)
	if kind == "ready" and workspace:GetAttribute("Raised") then
		Brain.describe(player)
		Director.open()
		if not People.all[player] then
			People.spawn(player)
		end
		local p = People.all[player]
		if p then
			People.sendBag(p)
			People.sendBody(p, true)
		end
		for id, h in Director.houses do
			Net.Tell:FireClient(player, "house", id, h.state, math.max(0, h.till - os.clock()))
		end
	end
end)
