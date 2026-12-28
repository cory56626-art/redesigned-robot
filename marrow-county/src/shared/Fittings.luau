--!strict
-- Each fastening belongs to one bench. Keep these bits stable in old counties.
local Craft = require(script.Parent.Craft)
local Items = require(script.Parent.Items)

type Cost = {name: string, count: number}
export type Job = {id: string, verb: string, how: string, secs: number, cost: {Cost}, gives: string}
export type Fitting = {
	id: string, bit: number, name: string, x: number, section: string,
	fit: Job, make: Craft.HandJob & {how: string},
}

local function fit(id: string, verb: string, secs: number, cost: {Cost}): Job
	return {id=id, verb=verb, how="nail", secs=secs, cost=cost, gives=id}
end

local function make(id: string, verb: string, how: string, secs: number, cost: {Cost}, output: string, n: number)
	return {id=id, verb=verb, how=how, secs=secs, cost=cost, gives=output, count=n, tool=output=="hedger", wear=if output=="hedger" then .8 else nil,
		label=if output=="plank" then "PLANKS" else Items.all[output].label}
end

local Fittings = {}
Fittings.all = {
	{
		id="guide", bit=1, name="SAW GUIDE", x=-.46, section="TIMBER",
		fit=fit("guide","FIT GUIDE",4,{{name="plank",count=2},{name="nails",count=4}}),
		make=make("guide","SAW PLANKS","saw",3.6,{{name="wood",count=2}},"plank",3),
	},
	{
		id="header", bit=2, name="NAIL HEADER", x=.40, section="TOOLS",
		fit=fit("header","SET HEADER",5,{{name="metal",count=2},{name="stone",count=4}}),
		make=make("header","HEAD NAILS","nail",3.2,{{name="metal",count=1}},"nails",12),
	},
	{
		id="plate", bit=4, name="DRAWPLATE", x=1.18, section="TOOLS",
		fit=fit("plate","BOLT DOWN",5,{{name="metal",count=2},{name="plank",count=1},{name="nails",count=4}}),
		make=make("plate","DRAW WIRE","draw",4,{{name="metal",count=1}},"wire",2),
	},
	{
		id="tray", bit=8, name="REPAIR TRAY", x=-.2, section="HUNTING",
		fit=fit("tray","SET TRAY",5,{{name="metal",count=2},{name="plank",count=1},{name="wire",count=1}}),
		make=make("tray","BUILD HEDGER","nail",8,{{name="mechanism",count=1},{name="metal",count=2},{name="plank",count=1}},"hedger",1),
	},
} :: {Fitting}
Fittings.by = {} :: {[string]: Fitting}
for _, f in Fittings.all do Fittings.by[f.id] = f end

function Fittings.has(bench: BasePart, f: Fitting): boolean
	return bit32.band(bench:GetAttribute("Fittings") or 0, f.bit) ~= 0
end

-- Only whole lots. Recheck after every one, including the woven pack's extra room.
function Fittings.maximum(f: Fitting, fitting: boolean, counts: Craft.Bag, tools: {Craft.Tool}?): (number, string?)
	local j = if fitting then f.fit else f.make
	if not fitting and f.make.tool then
		local free = false
		for i=1,4 do
			if not tools or not tools[i] or tools[i].name=="" then free=true break end
		end
		if not free then return 0, "FREE A TOOL SLOT" end
	end
	local n = if fitting or f.make.tool then 1 else (Items.limit(j.gives, counts, j.cost) - (counts[j.gives] or 0)) // f.make.count
	if n < 1 then return 0, "NO ROOM FOR "..f.make.label end
	for _, c in j.cost do
		local have = counts[c.name] or 0
		if have < c.count then return 0, "NEED "..(c.count-have).." "..Items.all[c.name].label end
		n = math.min(n, have // c.count)
	end
	return n, nil
end

function Fittings.yieldText(f: Fitting): string
	if f.id=="tray" then return "HEDGER   ·   1 SHELL   ·   80%   ·   EMPTY" end
	local c = f.make.cost[1]
	return c.count.." "..Items.all[c.name].label.."  →  "..f.make.count.." "..f.make.label
end

return Fittings
