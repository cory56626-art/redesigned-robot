--!strict
-- Catalogue only. All costs, substitutions and condition limits come from Craft and Fittings.
local Craft = require(script.Parent.Craft)
local Fittings = require(script.Parent.Fittings)
local Items = require(script.Parent.Items)
local Outfit = require(script.Parent.Outfit)
export type Entry = {
	key: string, section: string, title: string, id: string, source: string?,
}
export type Card = {
	entry: Entry, job: Craft.HandJob | Craft.Job, binding: string?, why: string?, needs: {{name:string,count:number}},
}
local Recipes = {
	sections = {"HUNTING","TOOLS","TIMBER","SHELTER","REPAIRS","MEDICINE","CLOTHING","BOAT"},
	all = {} :: {Entry}, by = {} :: {[string]:Entry},
}

local function add(section: string, id: string, title: string, source: string?)
	local key = if source then source.."/"..id else id
	local entry = {key=key, section=section, title=title, id=id, source=source}
	table.insert(Recipes.all,entry)
	Recipes.by[key] = entry
end

local hand: {[string]:string} = {
	bow="HUNTING", blunts="HUNTING", arrows="HUNTING", spear="HUNTING", stonespear="HUNTING", firejar="HUNTING", nailbomb="HUNTING", echotin="HUNTING", handbell="HUNTING",
	ore="TOOLS", metal="TOOLS", nails="TOOLS", stoneaxe="TOOLS", pickaxe="TOOLS", haft="TOOLS", mallet="TOOLS",
	sticks="TIMBER", plank="TIMBER", cord="TIMBER",
	campfire="SHELTER", tripline="SHELTER", pebbles="SHELTER",
	wovenpack="CLOTHING", rucksack="CLOTHING", toolbelt="CLOTHING", sling="CLOTHING", wraps="CLOTHING", hidecoat="CLOTHING", hideleggings="CLOTHING", bracers="CLOTHING", headlamp="CLOTHING", platevest="CLOTHING",
	plantbandage="MEDICINE", splint="MEDICINE", poultice="MEDICINE",
	pole="BOAT", oar="BOAT", tar="BOAT", sailcloth="BOAT",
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
local verbs: {[string]:string} = {restore="RESTORE",salvage="SALVAGE",suppress="FIT SUPPRESSOR",apart="STRIP", clean="CLEAN", again="REFIT", mend="MEND", restring="RESTRING"}
for _,name in sources do
	for _,j in Craft.jobs(sample(name),{},1) do
		if j.id=="quiver" and name=="backedbow" then continue end
		local op = verbs[j.id]
		local section = if op then "REPAIRS" elseif Items.all[j.gives].bow or Items.all[j.gives].gun or j.id=="quiver" then "HUNTING" else "TOOLS"
		local title = if j.id=="sling" then "BOW SLING"
			elseif j.gives=="pole_knife" and not op then "POLE SPEAR"
			elseif j.id=="suppress" then "FIT SUPPRESSOR"
			elseif op then op.." "..Items.all[name].label
			elseif name=="" then j.label
			else Items.all[j.gives].label
		add(section,j.id,title,name)
	end
end

for _, f in Fittings.all do
	add(f.section, f.id, if f.make.tool then f.make.label else f.make.label.."  ×"..f.make.count, "workshop")
end

function Recipes.card(entry: Entry, bag: {tools:{Craft.Tool},counts:Craft.Bag,more:{boolean}?,heat:boolean?,bench:boolean?}): Card
	local source = entry.source
	if source=="workshop" then
		local f = Fittings.by[entry.id]
		local _, why = Fittings.maximum(f,false,bag.counts,bag.tools,bag.more)
		return {entry=entry,job=f.make,needs=f.make.cost,why=why}
	end
	if entry.id=="quiver" then
		for _,t in bag.tools do if t.name=="backedbow" then source=t.name end end
	end
	local best = nil :: Craft.Tool?
	for i=1,Outfit.SLOTS do
		local tool = bag.tools[i]
		if tool and tool.name==source and tool.name~="" and (not best or (if entry.id=="suppress" then best.suppressed and not tool.suppressed else tool.wear<best.wear)) then best = tool end
	end
	if source == nil then
		local job = Craft.plan(entry.id,bag.counts) :: Craft.HandJob
		local free = Outfit.vacant(bag.tools,bag.more,job.gives) ~= nil
		return {entry=entry,job=job,needs=job.cost,why=Craft.blocked(job,bag.counts,free,bag.tools,bag.heat,bag.bench)}
	end
	local tie = Craft.best(bag.counts)
	for _,job in Craft.jobs(best or sample(source),bag.counts,tie) do
		if job.id ~= entry.id then continue end
		local needs = table.clone(job.cost)
		if source~="" and #needs<3 then table.insert(needs,1,{name=source,count=1}) end
		local why = if source=="" and not Outfit.vacant(bag.tools,bag.more,job.gives) then "FREE A TOOL SLOT"
			elseif source~="" and not best then "NEED "..Items.all[source].label else job.why
		local binding = if job.how=="tie" and job.load and job.id~="apart" then Craft.TIES[tie].name else nil
		if binding and why=="NO "..Items.all[binding].label then why="NEED ANY BINDING" end
		return {entry=entry,job=job,needs=needs,why=why,binding=binding}
	end
	error("Missing bench job "..entry.key)
end

function Recipes.have(name: string, bag: {tools:{Craft.Tool},counts:Craft.Bag,heat:boolean?,bench:boolean?}): number
	if Items.all[name].kind=="tool" then
		for _,t in bag.tools do if t.name==name then return 1 end end
	end
	return Items.have(bag.counts, name)
end

-- The index keeps stable keys for old notebooks, including jobs that
-- disappear from the repairs page when the tool is put down.
local function service(e: Entry, bag: any): boolean
	for _, t in bag.tools do
		if t.name ~= e.source then continue end
		if e.id=="salvage" or e.id=="restore" or e.id == "apart" or (e.id == "suppress" and not t.suppressed) then return true end
		for _, j in Craft.jobs(t,bag.counts,Craft.best(bag.counts)) do
			if j.id==e.id and (j.ok or (j.why or ""):sub(1,3)=="NO ") then return true end
		end
	end
	return false
end

local function prefix(s: string, query: string): boolean
	return (" "..s):find(" "..query,1,true) ~= nil
end

local function rank(e: Entry, query: string, bag: any): number?
	if e.title==query then return 1 end
	if prefix(e.title,query) then return 2 end
	if e.source=="workshop" and prefix(Fittings.by[e.id].name,query) then return 2 end
	if e.id=="nails" and (prefix("HAMMER",query) or prefix("STONE MALLET",query)) then return 3 end
	local card=Recipes.card(e,bag)
	for _, c in card.needs do
		if prefix(Items.all[c.name].label,query) then return 3 end
		if not e.source and c.name=="fibre" and prefix("PLANT CORD",query) then
			local original=Craft.plan(e.id,{cord=8}) :: Craft.HandJob
			for _,cost in original.cost do if cost.name=="cord" then return 3 end end
		end
	end
	if card.binding then
		if prefix("ANY BINDING",query) then return 3 end
		for _, tie in Craft.TIES do if prefix(Items.all[tie.name].label,query) then return 3 end end
	end
	return nil
end

function Recipes.list(group: string, bench: boolean, query: string, bag: any, favorites: {[string]:boolean}): {Entry}
	local buckets: {{Entry}}={{},{},{}}
	for _, e in Recipes.all do
		local repair = e.section=="REPAIRS"
		local index = 1
		if query~="" then
			if repair then continue end
			local score = rank(e,query,bag)
			if not score then continue end
			index = score
		elseif group=="FAVORITES" then
			if not favorites[e.key] then continue end
		elseif group=="REPAIRS" then
			if not repair or not service(e,bag) then continue end
		elseif group=="MAKE NOW" then
			if e.source or Recipes.card(e,bag).why then continue end
		elseif repair or (group~="ALL" and e.section~=group) or (e.source~=nil)~=bench then
			continue
		end
		table.insert(buckets[index],e)
	end
	local out=buckets[1]
	for i=2,3 do for _,e in buckets[i] do table.insert(out,e) end end
	return out
end

function Recipes.maximum(entry: Entry, bag: any): number
	if entry.source then return 0 end
	local copy = {heat=bag.heat,counts=table.clone(bag.counts),tools=table.clone(bag.tools),more=bag.more}
	Items.rooms[copy.counts]=Items.rooms[bag.counts]
	local chest=Items.chests[bag.counts]
	if chest then Items.chests[copy.counts]=table.clone(chest) end
	local n=0
	while true do
		local card=Recipes.card(entry,copy)
		if card.why then break end
		local j=card.job :: Craft.HandJob
		for _, cost in j.cost do Items.spend(copy.counts,cost.name,cost.count) end
		if j.tool then
			local to=Outfit.vacant(copy.tools,copy.more,j.gives)
			if to then copy.tools[to]={name=j.gives,wear=1} end
		else
			copy.counts[j.gives]=(copy.counts[j.gives] or 0)+j.count
		end
		n+=1
	end
	return n
end

return Recipes
