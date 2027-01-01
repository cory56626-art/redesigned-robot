--!strict
-- Fittings are part of the county. Only the person doing a job pays for it.
local CollectionService = game:GetService("CollectionService")
local Shared = game:GetService("ReplicatedStorage").Shared
local BenchModels = require(Shared.BenchModels)
local Items = require(game:GetService("ReplicatedStorage").Shared.Items)
local Fittings = require(Shared.Fittings)
local Net = require(Shared.Net)
local Outfit = require(Shared.Outfit)
local Brain = require(script.Parent.Brain)
local People = require(script.Parent.People)
local Save = require(script.Parent.Save)

local Workshop = {}
local benches: {[BasePart]: string} = {}

local function install(bench: BasePart, f: Fittings.Fitting)
	local model = BenchModels.build(f, BenchModels.seat(bench, f))
	model.Parent = bench
	bench:SetAttribute("Fittings", bit32.bor(bench:GetAttribute("Fittings") or 0, f.bit))
end

function Workshop.restore(saved: {[string]: number}?)
	for _, part in CollectionService:GetTagged("Use") do
		if not part:IsA("BasePart") or part:GetAttribute("Use") ~= "bench" then continue end
		-- The kits have no house number. Their map positions are fixed, regardless of ground height.
		local key = string.format("%d/%d", math.round(part.Position.X), math.round(part.Position.Z))
		benches[part] = key
		local mask = if saved then saved[key] else nil
		if type(mask) ~= "number" or mask < 1 or mask > 15 or mask%1 ~= 0 then continue end
		for _, f in Fittings.all do
			if bit32.band(mask, f.bit) ~= 0 and not Fittings.has(part, f) then install(part, f) end
		end
	end
end

function Workshop.describe(): {[string]: number}
	local saved = {}
	for bench, key in benches do
		local mask = bench:GetAttribute("Fittings")
		if mask then saved[key] = mask end
	end
	return saved
end

-- Is there one of them in front of you?
function Workshop.near(p: People.Person): boolean
	for bench in benches do
		if bench.Parent and (p.eye - bench.Position).Magnitude < 8 and Brain.clear(p.eye, bench.Position, bench) then
			return true
		end
	end
	return false
end

type Work = {
	person: People.Person, bench: BasePart, ticket: number, check: () -> string?, pay: () -> (),
	from: Vector3, hurtAt: number, due: number, finished: boolean,
}
local working: {[Player]: Work} = {}

local function able(w: Work): boolean
	local p, b = w.person, w.bench
	return People.all[p.player] == p and p.alive and not (p.down or p.caught or p.bed)
		and p.hurtAt == w.hurtAt and (p.pos - w.from).Magnitude < 1.5
		and b.Parent ~= nil and (p.eye - b.Position).Magnitude < 8
end

local function blocked(w: Work): string?
	if not able(w) or not Brain.clear(w.person.eye, w.bench.Position, w.bench) then return "Move closer to the bench" end
	return w.check()
end

local function receipt(w: Work, why: string?)
	local player = w.person.player
	if People.all[player] == w.person then
		Net.Tell:FireClient(player, "workshop", w.ticket, why)
	end
end

-- An order is quoted again at completion, without yielding between the
-- check and payment. A single pair of hands can only have one order open.
function Workshop.begin(p: People.Person, bench: BasePart, ticket: number, seconds: number, check: () -> string?, pay: () -> ())
	if not benches[bench] then return end
	local w: Work = {
		person=p, bench=bench, ticket=ticket, from=p.pos, hurtAt=p.hurtAt, check=check, pay=pay,
		due=os.clock()+seconds, finished=false,
	}
	if working[p.player] then receipt(w, "Hands full") return end
	local why = blocked(w)
	if why then receipt(w, why) return end
	working[p.player] = w
end

local function produce(p: People.Person, bench: BasePart, f: Fittings.Fitting, fitting: boolean)
	local j = if fitting then f.fit else f.make
	if fitting then install(bench, f) end
	for _, c in j.cost do Items.spend(p.counts, c.name, c.count) end
	if not fitting then
		if f.make.tool then
			-- Never replace a carried tool if the last space filled during work.
			local i = People.free(p, j.gives)
			if i then
				p.slots[i] = People.tool(j.gives,f.make.wear,0)
				p.hand = i
			end
		else
			p.counts[j.gives] = (p.counts[j.gives] or 0) + f.make.count
		end
	end
	People.sendBag(p)
	if fitting then
		Net.Tell:FireClient(p.player, "note", f.name.." fitted")
		Save.soon()
	else
		Net.Tell:FireClient(p.player, "made", j.gives, "bench", f.make.count)
	end
end

function Workshop.act(p: People.Person, action: any, ticket: any, bench: any, id: any)
	if type(ticket) ~= "number" or ticket%1 ~= 0 then return end
	local current = working[p.player]
	if action == "stop" or action == "finish" then
		if current and current.ticket == ticket then
			if action == "stop" then working[p.player] = nil else current.finished = true end
		end
		return
	end
	if action ~= "fit" and action ~= "make" then return end
	local f = if type(id) == "string" then Fittings.by[id] else nil
	if not f or not benches[bench] then return end
	local fitting = action == "fit"
	local seconds = (if fitting then f.fit else f.make).secs*p.sk.secs
	Workshop.begin(p,bench,ticket,seconds,function()
		if Fittings.has(bench,f)==fitting then
			return if fitting then "Already fitted here" else "Fit this bench first"
		end
		local _, why = Fittings.maximum(f,fitting,p.counts,p.slots,Outfit.more(p.outfit))
		return why
	end,function() produce(p,bench,f,fitting) end)
end

function Workshop.step(_dt: number)
	local now = os.clock()
	for player, w in working do
		if not able(w) or now > w.due + 5 then
			working[player] = nil
			receipt(w, "Work stopped")
		elseif w.finished and now >= w.due then
			working[player] = nil
			local why=blocked(w)
			if not why then w.pay() end
			receipt(w,why)
		end
	end
end

return Workshop
