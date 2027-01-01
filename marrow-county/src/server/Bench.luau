--!strict
-- Making things, and putting them right (what can be made of what is Craft's business). And what happens when one of them
-- comes apart: the head goes wherever you were swinging it, and it's there to be picked up again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Fittings = require(ReplicatedStorage.Shared.Fittings)
local Grades = require(ReplicatedStorage.Shared.Grades)
local Craft = require(ReplicatedStorage.Shared.Craft)
local Items = require(ReplicatedStorage.Shared.Items)
local Net = require(ReplicatedStorage.Shared.Net)
local Outfit = require(ReplicatedStorage.Shared.Outfit)
local Skills = require(ReplicatedStorage.Shared.Skills)
local Workshop = require(script.Parent.Workshop)
local Home = require(script.Parent.Home)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)

local Bench = {}
local last: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

local function soon(p: People.Person): boolean
	local now = os.clock()
	if now - (last[p.player] or 0) < 1 then
		return true
	end
	last[p.player] = now
	return false
end

-- Something back in your pocket, or at your feet if there's no room for it
local function back(p: People.Person, name: string, count: number)
	local took = People.give(p, name, count)
	if took < count then
		Home.lay(name, p.pos + p.root.CFrame.LookVector * 1.4 + Vector3.new(0, 0.05, 0), count - took, nil, nil, nil, p.player)
	end
end

local function pay(p: People.Person, slot: number, j: Craft.Job)
	local tool=p.slots[slot]
	for _, c in j.cost do
		Items.spend(p.counts, c.name, c.count)
	end
	People.saved(p, j.cost)
	if not j.off then -- (nobody learns anything by taking things off again)
		People.learn(p, "hands", 3 + j.secs)
	end
	if j.salvage then
		People.lose(p, slot)
		back(p,j.gives,1)
	elseif j.gives=="quiver" then
		p.counts.quiver=1
	elseif tool and tool.name == j.gives then
		tool.wear = if j.wear > tool.wear then math.min(1, tool.wear + (j.wear - tool.wear) * p.sk.mend) else j.wear
		if j.id == "suppress" then
			tool.kit, tool.suppressed = Grades.with(tool.name, tool.kit, "quiet"), true
		elseif j.kit then
			tool.kit = Grades.sane(tool.name, j.kit)
			tool.rev = if tool.rev then tool.rev + 1 else nil -- (it goes off differently now, and they're to hear about it)
		end
		if j.load then
			tool.load = j.load
		end
	else
		local made = People.tool(j.gives, j.wear, j.load, if tool then tool.kit else nil)
		-- (a good handle's still a good handle with something on the end of it. What won't go on this comes back to you)
		for _, c in if tool then Grades.left(tool.kit, j.gives) else {} do
			back(p, c.name, c.count)
		end
		made.mate = if tool then tool.mate else nil
		p.slots[slot] = made
	end
	if not j.salvage then p.hand = slot end
	People.tuck(p) -- (made where only something long will go, it goes where there's room for it)
	if j.back then
		back(p, j.back.name, j.back.count)
	end
	People.sendBag(p)
	local now = p.slots[slot]
	Net.Tell:FireClient(p.player, "made", j.gives, j.id, nil, if now then now.kit else nil)
	Recorder.note(p.player, "bench", string.format("%s: %s, %.2f", j.id, j.gives, j.wear))
end

function Bench.service(p: People.Person, ticket: any, bench: any, slot: any, id: any, revision: any)
	-- (on your belt or across your back's as good as in your hand)
	if type(ticket)~="number" or ticket%1~=0 or type(slot)~="number" or not Outfit.open(p.outfit,slot) then return end
	local tool = p.slots[slot]
	if tool and revision==p.bagRevision then
		for _,j in Craft.jobs(tool,p.counts,1) do
			if j.id~=id or not j.ok or not Craft.timed(j) then continue end
			Workshop.begin(p,bench,ticket,j.secs*p.sk.secs,function()
				if p.slots[slot]~=tool or p.bagRevision~=revision then return "Check the tool again" end
				if j.tray and not Fittings.has(bench,Fittings.by.tray) then return "Fit a repair tray first" end
				for _,c in j.cost do
					if Items.have(p.counts,c.name)<c.count then return "Short of materials" end
				end
				return nil
			end,function() pay(p,slot,j) end)
			return
		end
	end
	Net.Tell:FireClient(p.player,"workshop",ticket,"Check the tool again")
end

-- on: which bench
function Bench.work(p: People.Person, slot: number, id: string, tie: number, on: BasePart?)
	if not p.alive or p.down or not Outfit.open(p.outfit,slot) or soon(p) then return end
	for _,j in Craft.jobs(p.slots[slot],p.counts,tie) do
		if j.id==id and j.ok and not Craft.timed(j) then
			pay(p,slot,j)
			return
		end
	end
	for _, j in Grades.jobs(p.slots[slot], p.counts, Skills.rank(p.known.xp.hands or 0), on ~= nil and Fittings.has(on, Fittings.by.tray)) do
		if j.id == id and j.ok then
			pay(p, slot, j)
			return
		end
	end
	Net.Tell:FireClient(p.player, "made", "", id)
end

function Bench.tape(p: People.Person)
	local tool = p.slots[p.hand]
	local to = if tool then Craft.tape(tool) else nil
	if not p.alive or not tool or not to or soon(p) or not People.use(p, "tape", 1, true) then
		return
	end
	tool.wear = to
	if Items.all[tool.name].made and select(2, Craft.of(tool.name)) ~= "spikes" then
		tool.load = 2
	end
	People.sendBag(p)
	Net.Tell:FireClient(p.player, "made", tool.name, "tape")
	Recorder.note(p.player, "tape", string.format("%s, %.2f", tool.name, to))
end

-- It's come off. way: which way it was going
function Bench.off(p: People.Person, item: Items.Item, way: Vector3)
	local made = item.made
	if not made then
		return
	end
	local was = p.slots[p.hand]
	p.slots[p.hand] = People.tool(made.handle, 0.6, nil, if was then was.kit else nil)
	local nails = made.head == "spikes"
	local flat = way * Vector3.new(1, 0, 1)
	local from = p.pos + Vector3.new(0, 4.4, 0) + p.root.CFrame.LookVector * 3
	local rng = Random.new()
	local go = CFrame.Angles(0, rng:NextNumber(-0.5, 0.5), 0) * (if flat.Magnitude > 0.2 then flat.Unit else p.root.CFrame.LookVector)
	-- as far as it'll go before there's something in the way, and then down
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { p.model, (workspace :: any).World.Bodies } :: { Instance }
	params.FilterType = Enum.RaycastFilterType.Exclude
	local far = go * (if nails then 3 else rng:NextNumber(5, 9))
	local hit = workspace:Raycast(from, far, params)
	local at = if hit then hit.Position - go * 0.8 else from + far
	local down = workspace:Raycast(at, Vector3.new(0, -24, 0), params)
	local to = if down then down.Position else Vector3.new(at.X, p.pos.Y, at.Z)
	local secs = 0.3 + 0.045 * (to - from).Magnitude
	Net.Tell:FireAllClients("flew", p.player, made.head, to, secs)
	Recorder.note(p.player, "flew", item.name)
	task.delay(secs, function()
		Noise.emit(to, 58, 0.5, nil, "drop")
		Home.lay(if nails then "nails" else made.head, to + Vector3.new(0, 0.05, 0), if nails then 5 else 1)
	end)
end

return Bench
