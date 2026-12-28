--!strict
-- Fittings are part of the county. Only the person doing a job pays for it.
local CollectionService = game:GetService("CollectionService")
local Shared = game:GetService("ReplicatedStorage").Shared
local BenchModels = require(Shared.BenchModels)
local Fittings = require(Shared.Fittings)
local Net = require(Shared.Net)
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
		if type(mask) ~= "number" or mask < 1 or mask > 7 or mask%1 ~= 0 then continue end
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

type Work = {
	person: People.Person, bench: BasePart, f: Fittings.Fitting, fitting: boolean, ticket: number,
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
	if Fittings.has(w.bench, w.f) == w.fitting then
		return if w.fitting then "Already fitted here" else "Fit this bench first"
	end
	local _, why = Fittings.maximum(w.f, w.fitting, w.person.counts)
	return why
end

local function receipt(w: Work, why: string?)
	local player = w.person.player
	if People.all[player] == w.person then
		Net.Tell:FireClient(player, "workshop", w.ticket, why)
	end
end

local function complete(w: Work)
	-- Nothing yields between the last check and the change. Two crew members
	-- can try to bolt on the same guide, but only one spends their nails.
	local why = blocked(w)
	if why then receipt(w, why) return end
	local p, f = w.person, w.f
	local j = if w.fitting then f.fit else f.make
	if w.fitting then install(w.bench, f) end
	for _, c in j.cost do p.counts[c.name] -= c.count end
	if not w.fitting then p.counts[j.gives] = (p.counts[j.gives] or 0) + f.make.count end
	People.sendBag(p)
	if w.fitting then
		Net.Tell:FireClient(p.player, "note", f.name.." fitted")
		Save.soon()
	else
		Net.Tell:FireClient(p.player, "made", j.gives, "bench", f.make.count)
	end
	receipt(w, nil)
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
	local w: Work = {
		person=p, bench=bench, f=f, fitting=fitting, ticket=ticket, from=p.pos, hurtAt=p.hurtAt,
		due=os.clock() + (if fitting then f.fit else f.make).secs, finished=false,
	}
	if current then receipt(w, "Hands full") return end
	local why = blocked(w)
	if why then receipt(w, why) return end
	working[p.player] = w
end

function Workshop.step(_dt: number)
	local now = os.clock()
	for player, w in working do
		if not able(w) or now > w.due + 5 then
			working[player] = nil
			receipt(w, "Work stopped")
		elseif w.finished and now >= w.due then
			working[player] = nil
			complete(w)
		end
	end
end

return Workshop
