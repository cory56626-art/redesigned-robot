--!strict
-- Catalogue only. All costs, substitutions and condition limits come from Craft.
local Craft = require(script.Parent.Craft)
local Items = require(script.Parent.Items)
export type Entry = {
	key: string, section: string, title: string, id: string, source: string?,
}
export type Card = {
	entry: Entry, job: Craft.HandJob | Craft.Job, why: string?, needs: {{name:string,count:number}},
}
local Recipes = {
	sections = {"HUNTING","TOOLS","TIMBER","SHELTER","REPAIRS","MEDICINE"},
	all = {} :: {Entry}, by = {} :: {[string]:Entry},
}

local function add(section: string, id: string, title: string, source: string?)
	local key = if source then source.."/"..id else id
	local entry = {key=key, section=section, title=title, id=id, source=source}
	table.insert(Recipes.all,entry)
	Recipes.by[key] = entry
end

local hand: {[string]:string} = {
	bow="HUNTING", arrows="HUNTING", spear="HUNTING", stonespear="HUNTING",
	stoneaxe="TOOLS", pickaxe="TOOLS", haft="TOOLS", mallet="TOOLS",
	sticks="TIMBER", plank="TIMBER", cord="TIMBER",
	tripline="SHELTER", pebbles="SHELTER",
	plantbandage="MEDICINE", splint="MEDICINE", poultice="MEDICINE",
}
for _,j in Craft.HAND do
	add(hand[j.id], j.id, Items.all[j.gives].label .. (if j.count>1 then "  ×"..j.count else ""))
end

-- A blank slot and a worn sample of each tool reveal even the jobs that
-- aren't possible yet. At display time substitute the player's actual tool.
local function sample(name: string): Craft.Tool?
	return if name == "" then nil else {name=name,wear=.1}
end
local sources = {""}
for name,item in Items.all do
	if item.kind=="tool" then table.insert(sources,name) end
end
table.sort(sources)
local verbs: {[string]:string} = {suppress="FIT SUPPRESSOR",apart="STRIP", clean="CLEAN", again="REFIT", mend="MEND", restring="RESTRING"}
for _,name in sources do
	for _,j in Craft.jobs(sample(name),{},1) do
		local op = verbs[j.id]
		local section = if op then "REPAIRS" elseif Items.all[j.gives].bow then "HUNTING" else "TOOLS"
		local title = if j.id=="suppress" then "FIT SUPPRESSOR" elseif op then op.." "..Items.all[name].label elseif name=="" then j.label else Items.all[j.gives].label
		add(section,j.id,title,name)
	end
end

function Recipes.card(entry: Entry, bag: {tools:{Craft.Tool},counts:Craft.Bag}): Card
	local source = entry.source
	local free, best = false, nil :: Craft.Tool?
	for i=1,4 do
		local tool = bag.tools[i]
		if not tool or tool.name=="" then free = true
		elseif tool.name==source and (not best or tool.wear<best.wear) then best = tool end
	end
	if source == nil then
		local job = Craft.plan(entry.id,bag.counts) :: Craft.HandJob
		return {entry=entry,job=job,needs=job.cost,why=Craft.blocked(job,bag.counts,free)}
	end
	local tie = Craft.best(bag.counts)
	for _,job in Craft.jobs(best or sample(source),bag.counts,tie) do
		if job.id ~= entry.id then continue end
		local needs = table.clone(job.cost)
		if source~="" then table.insert(needs,1,{name=source,count=1}) end
		local why = if source=="" and not free then "FREE A TOOL SLOT"
			elseif source~="" and not best then "NEED "..Items.all[source].label else job.why
		return {entry=entry,job=job,needs=needs,why=why}
	end
	error("Missing bench job "..entry.key)
end

function Recipes.have(name: string, bag: {tools:{Craft.Tool},counts:Craft.Bag}): number
	if Items.all[name].kind=="tool" then
		for _,t in bag.tools do if t.name==name then return 1 end end
	end
	return bag.counts[name] or 0
end

return Recipes
