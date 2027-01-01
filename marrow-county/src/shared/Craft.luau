--!strict
-- Things made out of other things. A handle's a tool already, if not much of one; put a head on it, tie that on with
-- whatever you've got, and it's a better one until the tie works loose. How well it's tied is what "wear" means on one of
-- these, and it says how it was tied where a gun says what's in it.
local Items = require(script.Parent.Items)
local Guns = require(script.Parent.Guns)

export type Bag = { [string]: number }
export type Tool = { name: string, wear: number, load: number?, suppressed: boolean?, kit: string? } -- (kit: how well made it is, and what's on it. Grades)
export type Job = {
	id: string, verb: string, label: string, -- what it's called, and what you'd have at the end of it
	cost: { { name: string, count: number } }, -- what it uses up
	ok: boolean, why: string?, -- could you do it now, and if not, why not
	secs: number, how: string, -- how long at the bench, and what you'd be doing: tie, nail, saw, grind, clean
	gives: string, wear: number, load: number?, -- what's in your hand afterwards
	tray: boolean?, salvage: boolean?, -- jobs carried out on the repair tray
	back: { name: string, count: number }?, -- and what goes back in your pocket
	kit: string?, off: boolean?, says: string?, -- how well made it'll be and what'll be on it; that it's to come off; and what it'd do for you (Grades)
}

local Craft = {}
-- On a backed bow, load records remaining sling use plus one. Nil or
-- zero is the plain old bow, one is a frayed strap still worth mending.
Craft.SLING = 30
local MM = 1.1 / 300

-- What will hold a head on: how good a job it makes of it, and what it's made from
Craft.TIES = {
	{ name = "rags", label = "BANDAGE", hold = 0.4, mesh = "lash_rags" },
	{ name = "tape", label = "TAPE", hold = 0.7, mesh = "lash_tape" },
	{ name = "wire", label = "WIRE", hold = 1, mesh = "lash_wire" },
	{ name = "cord", label = "CORD", hold = 0.62, mesh = "lash_cord" },
}
Craft.LOOSE = 0.35 -- below this you can see it move, and hear it
Craft.TAPED = 0.7 -- as good as tape will ever make it

-- What you can make in your hands out in the woods, with no bench at all
export type HandJob = {
	id: string, verb: string, label: string,
	cost: { { name: string, count: number } },
	gives: string, count: number, tool: boolean, wear: number?, secs: number,
	bench: boolean?, -- not without a workbench
}
Craft.HAND = {
	{ id = "bow", verb = "STRING BOW", label = "2 STICKS, 2 CORD", cost = { { name = "stick", count = 2 }, { name = "cord", count = 2 } }, gives = "bow", count = 1, tool = true, wear = 0.72, secs = 4.5 },
	{ id = "arrows", verb = "FLETCH ARROWS", label = "STICK + FIBRE", cost = { { name = "stick", count = 1 }, { name = "fibre", count = 1 } }, gives = "arrows", count = 3, tool = false, secs = 2.8 },
	{ id = "cord", verb = "TWIST CORD", label = "3 FIBRE", cost = { { name = "fibre", count = 3 } }, gives = "cord", count = 1, tool = false, secs = 2.2 },
	{ id = "stoneaxe", verb = "BIND AXE", label = "STONE AXE", cost = { { name = "stick", count = 1 }, { name = "stone", count = 2 }, { name = "fibre", count = 2 } }, gives = "stoneaxe", count = 1, tool = true, wear = 1, secs = 3.2 },
	{ id = "pickaxe", verb = "BIND PICK", label = "STONE PICKAXE", cost = { { name = "wood", count = 1 }, { name = "stone", count = 2 }, { name = "cord", count = 1 } }, gives = "pickaxe", count = 1, tool = true, wear = 1, secs = 4 },
	{ id = "haft", verb = "SHAPE HANDLE", label = "AXE HANDLE", cost = { { name = "wood", count = 2 } }, gives = "haft", count = 1, tool = true, wear = .85, secs = 3.4 },
	{ id = "plank", verb = "SPLIT WOOD", label = "PLANKS", cost = { { name = "wood", count = 2 } }, gives = "plank", count = 2, tool = false, secs = 3.6 },
	{ id = "sticks", verb = "SPLIT STICKS", label = "STICKS", cost = { { name = "wood", count = 1 } }, gives = "stick", count = 3, tool = false, secs = 1.8 },
	{ id = "spear", verb = "LASH SPEAR", label = "SPEAR", cost = { { name = "wood", count = 2 }, { name = "knife", count = 1 }, { name = "cord", count = 1 } }, gives = "pole_knife", count = 1, tool = true, wear = .62, secs = 4 },
	{ id = "stonespear", verb = "BIND POINT", label = "STONE SPEAR", cost = { { name = "stick", count = 2 }, { name = "stone", count = 2 }, { name = "cord", count = 1 } }, gives = "stonespear", count = 1, tool = true, wear = 1, secs = 4.2 },
	{ id = "mallet", verb = "LASH HEAD", label = "STONE MALLET", cost = { { name = "stick", count = 1 }, { name = "stone", count = 2 }, { name = "cord", count = 1 } }, gives = "mallet", count = 1, tool = true, wear = 1, secs = 3.6 },
	{ id = "pebbles", verb = "CHIP STONE", label = "PEBBLES", cost = { { name = "stone", count = 1 } }, gives = "pebbles", count = 3, tool = false, secs = 1.8 },
	{ id = "firejar", verb = "STUFF THE RAG", label = "JAR OF FIRE", cost = { { name = "bottle", count = 1 }, { name = "lampoil", count = 1 }, { name = "rags", count = 1 } }, gives = "firejar", count = 1, tool = false, secs = 2.6 },
	{ id = "nailbomb", verb = "PACK THE TIN", label = "NAIL BOMB", cost = { { name = "emptytin", count = 1 }, { name = "crackers", count = 1 }, { name = "nails", count = 10 } }, gives = "nailbomb", count = 1, tool = false, secs = 4 },
	{ id = "echotin", verb = "WIRE THE REED", label = "ECHO TIN", cost = { { name = "reed", count = 1 }, { name = "emptytin", count = 1 }, { name = "wire", count = 1 } }, gives = "echotin", count = 1, tool = false, secs = 4 },
	{ id = "handbell", verb = "HANG THE CLAPPER", label = "HAND BELL", cost = { { name = "clapper", count = 1 }, { name = "metal", count = 1 }, { name = "stick", count = 1 } }, gives = "handbell", count = 1, tool = true, wear = 1, secs = 5 },
	{ id = "tripline", verb = "STRING TIN", label = "TIN WARNING LINE", cost = { { name = "emptytin", count = 1 }, { name = "pebbles", count = 3 }, { name = "cord", count = 1 } }, gives = "tripline", count = 1, tool = false, secs = 3.1 },
	{ id = "plantbandage", verb = "WEAVE BANDAGE", label = "PLANT BANDAGE", cost = { { name = "fibre", count = 4 } }, gives = "plantbandage", count = 1, tool = false, secs = 2.6 },
	{ id = "splint", verb = "TIE SPLINT", label = "SPLINT", cost = { { name = "stick", count = 2 }, { name = "cord", count = 1 } }, gives = "splint", count = 1, tool = false, secs = 3 },
	{ id = "poultice", verb = "BIND MOSS", label = "MOSS POULTICE", cost = { { name = "moss", count = 3 }, { name = "fibre", count = 1 } }, gives = "poultice", count = 1, tool = false, secs = 2.5 },
	{ id = "ore", verb = "MINE", label = "IRON ORE", cost = {}, gives = "ore", count = 1, tool = false, secs = 0 },
	{ id = "metal", verb = "SMELT", label = "SCRAP METAL", cost = {{name="ore",count=3},{name="wood",count=1}}, gives = "metal", count = 1, tool = false, secs = 6 },
	{ id = "nails", verb = "HAMMER NAILS", label = "NAILS", cost = {{name="metal",count=1}}, gives = "nails", count = 8, tool = false, secs = 3.2 },
	{ id = "campfire", verb = "LAY A FIRE", label = "CAMPFIRE", cost = {{name="stone",count=4},{name="wood",count=3}}, gives = "campfire", count = 1, tool = false, secs = 5 },
	{ id="blunts", verb="PAD ARROWS", label="BLUNT ARROWS", cost={{name="arrows",count=3},{name="wood",count=1}}, gives="blunts", count=3, tool=false, secs=2.8 },
	{ id = "wovenpack", verb = "WEAVE PACK", label = "WOVEN PACK", cost = { { name = "stick", count = 2 }, { name = "cord", count = 4 } }, gives = "wovenpack", count = 1, tool = false, secs = 6 },
	-- and to wear (Outfit)
	{ id = "wraps", verb = "BIND WRAPS", label = "PADDED WRAPS", cost = { { name = "cloth", count = 2 }, { name = "cord", count = 1 } }, gives = "wraps", count = 1, tool = false, secs = 4 },
	{ id = "hidecoat", verb = "STITCH COAT", label = "HIDE COAT", cost = { { name = "hide", count = 4 }, { name = "cord", count = 3 } }, gives = "hidecoat", count = 1, tool = false, secs = 7 },
	{ id = "hideleggings", verb = "STITCH LEGGINGS", label = "HIDE LEGGINGS", cost = { { name = "hide", count = 2 }, { name = "cord", count = 2 } }, gives = "hideleggings", count = 1, tool = false, secs = 5 },
	{ id = "bracers", verb = "BEND TIN", label = "TIN BRACERS", cost = { { name = "metal", count = 2 }, { name = "cloth", count = 1 } }, gives = "bracers", count = 1, tool = false, secs = 5, bench = true },
	{ id = "platevest", verb = "RIVET PLATES", label = "PLATE VEST", cost = { { name = "metal", count = 6 }, { name = "cloth", count = 2 }, { name = "wire", count = 1 } }, gives = "platevest", count = 1, tool = false, secs = 9, bench = true },
	{ id = "headlamp", verb = "WIRE UP A LAMP", label = "HEADLAMP", cost = { { name = "metal", count = 1 }, { name = "wire", count = 1 }, { name = "cloth", count = 1 } }, gives = "headlamp", count = 1, tool = false, secs = 5, bench = true },
	{ id = "rucksack", verb = "STITCH RUCKSACK", label = "RUCKSACK", cost = { { name = "cloth", count = 6 }, { name = "cord", count = 3 }, { name = "wire", count = 1 } }, gives = "rucksack", count = 1, tool = false, secs = 8 },
	{ id = "toolbelt", verb = "STITCH BELT", label = "TOOL BELT", cost = { { name = "hide", count = 2 }, { name = "cord", count = 2 }, { name = "wire", count = 1 } }, gives = "toolbelt", count = 1, tool = false, secs = 6 },
	-- for the boat in the shed on the Slip
	{ id = "pole", verb = "SHAPE A POLE", label = "LONG POLE", cost = { { name = "wood", count = 2 } }, gives = "pole", count = 1, tool = true, wear = 0.9, secs = 4 },
	{ id = "oar", verb = "SHAPE AN OAR", label = "OAR", cost = { { name = "plank", count = 2 }, { name = "cord", count = 1 } }, gives = "oar", count = 1, tool = false, secs = 6, bench = true },
	{ id = "tar", verb = "COOK TAR", label = "TIN OF TAR", cost = { { name = "wood", count = 4 } }, gives = "tar", count = 1, tool = false, secs = 6 },
	{ id = "sailcloth", verb = "STITCH A SAIL", label = "SAILCLOTH", cost = { { name = "cloth", count = 8 }, { name = "cord", count = 2 } }, gives = "sailcloth", count = 1, tool = false, secs = 10 },
	{ id = "sling", verb = "TIE SLING", label = "SLING", cost = { { name = "cloth", count = 2 }, { name = "cord", count = 2 } }, gives = "sling", count = 1, tool = false, secs = 4 },
} :: { HandJob }

Craft.HOT = { metal = true, tar = true } :: { [string]: boolean } -- what wants a stove, or a fire, and takes up the burner

-- A list in the notebook is also a recipe. The server works out the
-- ingredients independently, using existing cord before twisting fresh fibre.
function Craft.plan(id: string, bag: Bag): HandJob?
	for _, j in Craft.HAND do
		if j.id ~= id then continue end
		for i, c in j.cost do
			if c.name ~= "cord" then continue end
			local have = math.min(Items.have(bag, "cord"), c.count)
			if have == c.count then return j end
			local job = table.clone(j)
			job.cost = table.clone(j.cost)
			job.cost[i] = { name = "fibre", count = 3 * (c.count - have) }
			if have > 0 then table.insert(job.cost, { name = "cord", count = have }) end
			job.secs += (c.count - have) * 1.2
			return job
		end
		return j
	end
	return nil
end

-- The notebook and server consult this same requirement before a job.
-- Ore is a field guide entry. Only a strike on a live seam produces it.
function Craft.requirement(id:string, tools:{Tool}?, heat:boolean?):string?
	if id=="ore" then return "MINE WITH A PICK" end
	if Craft.HOT[id] and not heat then return "NEED A STOVE OR FIRE" end
	if id=="nails" then
		for _,t in tools or {} do
			if t.name=="hammer" or t.name=="mallet" then return nil end
		end
		return "NEED HAMMER OR MALLET"
	end
	return nil
end

function Craft.blocked(j: HandJob, bag: Bag, hasSlot: boolean, tools:{Tool}?, heat:boolean?, bench:boolean?): string?
	local why=Craft.requirement(j.id,tools,heat)
	if why then return why end
	if j.bench and not bench then return "NEED A WORKBENCH" end
	if j.tool and not hasSlot then return "FREE A TOOL SLOT" end
	if not j.tool and (bag[j.gives] or 0) + j.count > Items.limit(j.gives,bag,j.cost) then
		return if (bag[j.gives] or 0) > 0 then "POCKET FULL" else "NO ROOM IN YOUR PACK"
	end
	for _, c in j.cost do
		if Items.have(bag, c.name) < c.count then return "MISSING MATERIALS" end
	end
	return nil
end

-- Yield from a solid swing. Existing scavenged tools still have an edge.
function Craft.axe(tool: string): boolean
	return tool=="axe" or tool=="hatchet" or tool=="stoneaxe" or tool=="haft_saw" or tool=="pipe_saw"
end

function Craft.yieldFor(resource: string, tool: string): number
	if resource == "wood" then
		if tool == "axe" then return 3 end
		if tool == "hatchet" or tool == "stoneaxe" or tool == "haft_saw" or tool == "pipe_saw" then return 2 end
		if tool == "machete" then return 1 end
	elseif resource == "ore" then
		if tool=="ironpick" then return 3 end
		if tool=="pickaxe" then return 1 end
	elseif resource == "stone" then
		if tool == "pickaxe" or tool=="ironpick" then return 3 end
		if tool == "sledge" then return 1 end
	end
	return 0
end

-- Going begging at the top of each handle: how far down from the top of the model the head goes on, and how thick it is there
local TOP: { [string]: { down: number, x: number, z: number } } = {
	leg = { down = 0.13, x = 25, z = 25 }, pipe = { down = 0, x = 17, z = 17 }, haft = { down = 0, x = 14, z = 29 },
	pole = { down = 0, x = 15, z = 15 }, bat = { down = 0.12, x = 30, z = 30 },
}
-- Where the middle of each is from there; what has to go round it to hold it on: how wide, how deep, how far up and how tall
local HEAD: { [string]: { at: Vector3, side: boolean, lash: { x: number, z: number, y: number, h: number }? } } = {
	weight = { at = Vector3.new(0.154, -0.1247, -0.11), side = true, lash = { x = 52, z = 27, y = -34, h = 96 } },
	saw = { at = Vector3.new(0, 0.1247, -0.1907), side = false, lash = { x = 0, z = 0, y = -62, h = 76 } },
	knife = { at = Vector3.new(0.088, 0.1797, -0.0293), side = true, lash = { x = 17, z = 22, y = -62, h = 96 } },
	spikes = { at = Vector3.new(0, -0.3, 0), side = false },
}

-- What's this one made of?
function Craft.of(name: string): (string?, string?)
	local item = Items.all[name]
	local m = item and item.made
	if m then
		return m.handle, m.head
	end
	return nil, nil
end

-- Its other parts, and where each of them goes from the middle of the handle, which stands this high. The first is the head
function Craft.parts(name: string, tie: number?, height: number): { { mesh: string, at: CFrame, size: Vector3?, loose: boolean } }
	local handle, head = Craft.of(name)
	if not handle or not head then
		return {}
	end
	local top, h = TOP[handle], HEAD[head]
	local nought = CFrame.new(0, height / 2 - top.down, 0)
	local out = if h.side then (top.x - 17) * MM else 0
	local parts: { { mesh: string, at: CFrame, size: Vector3?, loose: boolean } } = { { mesh = head, at = nought * CFrame.new(h.at + Vector3.new(out, 0, 0)), loose = true } }
	local l = h.lash
	if l then
		local x0, x1 = -top.x - 5, math.max(top.x, l.x + top.x - 1) + 5
		local size = Vector3.new(x1 - x0, l.h, (math.max(top.z, l.z) + 5) * 2) * MM
		table.insert(parts, { mesh = (Craft.TIES[tie or 2] or Craft.TIES[2]).mesh, at = nought * CFrame.new(Vector3.new((x0 + x1) / 2, l.y, 0) * MM), size = size, loose = false })
	end
	return parts
end

-- The pin it turns on when it's working loose: just under the head
function Craft.pin(name: string, height: number): CFrame
	local handle, head = Craft.of(name)
	local l = head and HEAD[head].lash
	return CFrame.new(0, height / 2 - (if handle then TOP[handle].down else 0) + (if l then l.y * MM else -0.3), 0)
end

-- How far it's got round, being this well tied: always a little over, and a good deal more when it's swung
function Craft.lean(wear: number, shake: number): CFrame
	local k = math.clamp((0.5 - wear) / 0.5, 0, 1)
	return CFrame.Angles(-(0.02 + 0.26 * k * k + 0.3 * k * shake), 0.14 * k * shake, 0.2 * k * k + 0.2 * k * shake)
end

-- Put the rest of it on a handle that's lying about or in somebody's hand, as copies out of the kit. They're anchored, and
-- go nowhere until they're put there
function Craft.dress(on: BasePart, name: string, tie: number?, props: Instance): { { part: BasePart, at: CFrame, loose: boolean } }
	local out: { { part: BasePart, at: CFrame, loose: boolean } } = {}
	for _, x in Craft.parts(name, tie, on.Size.Y) do
		local from = props:FindFirstChild(x.mesh)
		if from and from:IsA("BasePart") then
			local p = from:Clone()
			p.Size = x.size or p.Size
			p.Anchored = true
			p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
			p.CastShadow = on.CastShadow
			p.CFrame = on.CFrame * x.at
			p.Parent = on
			table.insert(out, { part = p, at = x.at, loose = x.loose })
		end
	end
	return out
end

-- Doing it --------------------------------------------------------------------------------------------------------------------

local HEADS = { "weight", "saw", "knife", "spikes" }
local NAILS = 12 -- in a set of spikes

-- how a thing's put right, if it isn't one of these: a stone for what has an edge, a hammer for what's only bent, and nails
-- and glue for what's split
local GRIND: { [string]: boolean } = { stonespear = true, stoneaxe = true, pickaxe = true, ironpick = true, machete = true, hatchet = true, axe = true }
local BEAT: { [string]: boolean } = { crowbar = true, wrench = true, pipe = true, sledge = true }

local function short(bag: Bag, name: string, count: number): boolean
	return Items.have(bag, name) < count
end

local function lacks(cost: { { name: string, count: number } }, bag: Bag): string?
	for _, c in cost do
		if short(bag, c.name, c.count) then
			local item = Items.all[c.name]
			return "NO " .. (if item then item.label else c.name)
		end
	end
	return nil
end

function Craft.timed(j: Job): boolean
	return j.tray==true or j.id=="sling" or j.id=="quiver"
end

local function job(j: any, bag: Bag): Job
	j.why = j.why or lacks(j.cost, bag)
	j.ok = j.why == nil
	return j
end

-- Which tie you'd use, if it's up to somebody else: the strongest you've got
function Craft.best(bag: Bag): number
	local best, bestHold = 2, -1
	for i, t in Craft.TIES do
		if Items.have(bag, t.name) > 0 and t.hold > bestHold then
			best, bestHold = i, t.hold
		end
	end
	return best
end

-- Everything that could be done at a bench about what's in one pocket. tool: nil if there's nothing in it. tie: which of the
-- ties to use
function Craft.jobs(tool: Tool?, bag: Bag, tie: number): { Job }
	local out: { Job } = {}
	local t = Craft.TIES[tie] or Craft.TIES[2]
	if not tool then
		table.insert(out, job({ id = "haft", verb = "SHAPE", label = "AN AXE HANDLE", cost = { { name = "plank", count = 1 } }, secs = 4, how = "saw", gives = "haft", wear = 1 }, bag))
		table.insert(out, job({ id = "bow", verb = "STRING", label = "A STURDY BOW", cost = { { name = "stick", count = 2 }, { name = "cord", count = 2 } }, secs = 5, how = "tie", gives = "bow", wear = 1 }, bag))
		table.insert(out, job({ id = "pipe38", verb = "PUT TOGETHER", label = "A PIPE PISTOL", cost = { { name = "metal", count = 1 }, { name = "plank", count = 1 }, { name = "wire", count = 1 } }, secs = 6, how = "nail", gives = "pipe38", wear = 1 }, bag))
		table.insert(out, job({ id = "crossbow", verb = "PUT TOGETHER", label = "A CROSSBOW", cost = { { name = "metal", count = 3 }, { name = "plank", count = 2 }, { name = "wire", count = 2 } }, secs = 9, how = "nail", gives = "crossbow", wear = 1 }, bag))
		return out
	end
	local item = Items.all[tool.name]
	if not item then
		return out
	end
	if tool.name=="pickaxe" then
		table.insert(out,job({id="ironpick",verb="FIT IRON HEAD",label="IRON PICK",cost={{name="metal",count=2},{name="cord",count=1}},
			secs=6,how="grind",gives="ironpick",wear=1,why=Craft.requirement("ironpick")},bag))
	end
	local handle, head = Craft.of(tool.name)
	if handle and head then
		if head == "spikes" then
			table.insert(out, job({ id = "again", verb = "DRIVE THEM", label = "BACK IN", cost = { { name = "nails", count = 4 } }, secs = 3, how = "nail", gives = tool.name, wear = 1, why = if tool.wear > 0.9 then "AS GOOD AS IT GETS" else nil }, bag))
		else
			table.insert(out, job({ id = "again", verb = "TIE IT AGAIN", label = "WITH " .. t.label, cost = { { name = t.name, count = 1 } }, secs = 3, how = "tie", gives = tool.name, wear = t.hold, load = tie, why = if tool.wear > t.hold - 0.08 then "IT'S TIGHTER THAN THAT" else nil }, bag))
		end
		table.insert(out, job({ id = "apart", verb = "TAKE IT APART", label = "", cost = {}, secs = 2, how = "tie", gives = handle, wear = 0.6, back = if head == "spikes" then { name = "nails", count = 6 } else { name = head, count = 1 } }, bag))
		return out
	end
	if item.gun then
		local gun = item.gun
		if gun.fault then
			local live = Guns.read(tool.load)
			if gun.fault=="worn" then
				table.insert(out,job({id="restore",verb="RESTORE",label="65% · KEEP "..live.." LOADED",
					cost={{name="metal",count=2},{name="wire",count=1}},secs=7,how="grind",gives=gun.pattern,
					load=tool.load,wear=.65,tray=true},bag))
			end
			table.insert(out,job({id="salvage",verb="SALVAGE",label="1 MECHANISM",
				cost={},secs=4,how="clean",gives="mechanism",wear=1,tray=true,salvage=true,
				back=if live>0 then {name=gun.ammo,count=live} else nil},bag))
			return out
		end
		if tool.name == "gun38" then
			table.insert(out, job({ id = "suppress", verb = "FIT SUPPRESSOR", label = "QUIETER REPORT",
				cost = { { name = "emptytin", count = 2 }, { name = "wire", count = 1 } },
				secs = 6, how = "clean", gives = tool.name, wear = tool.wear,
				why = if tool.suppressed then "ALREADY FITTED" else nil }, bag))
		end
		if gun.breaks then
			table.insert(out, job({ id = "mend", verb = "WIRE IT UP AGAIN", label = "", cost = { { name = "wire", count = 1 } }, secs = 4, how = "tie", gives = tool.name, wear = 1, load = tool.load, why = if tool.wear > 0.85 then "SOUND ENOUGH ALREADY" else nil }, bag))
			return out
		end
		table.insert(out, job({ id = "clean", verb = "STRIP AND CLEAN IT", label = "", cost = { { name = "rags", count = 1 } }, secs = 5, how = "clean", gives = tool.name, wear = math.min(0.95, tool.wear + 0.4), load = tool.load, why = if tool.wear > 0.85 then "CLEAN ALREADY" else nil }, bag))
		return out
	end
	if item.bow then
		if tool.name == "bow" then
			table.insert(out, job({ id = "back", verb = "BACK THE BOW", label = "", cost = { { name = "plank", count = 1 }, { name = "cord", count = 1 } }, secs = 5, how = "tie", gives = "backedbow", wear = 1 }, bag))
		end
		if tool.name=="backedbow" then
			local uses = tool.load or 0
			local cost = {{name="cloth",count=1},{name="cord",count=1}}
			if uses==0 then table.insert(cost,{name="metal",count=1}) end
			table.insert(out,job({id="sling",verb=if uses==0 then "FIT SLING" else "MEND SLING",label="QUICK READY",
				cost=cost,secs=4,how="clean",gives=tool.name,wear=tool.wear,load=Craft.SLING+1,
				why=if uses>=Craft.SLING+1 then "SLING IS SOUND" else nil},bag))
		end
		table.insert(out,job({id="quiver",verb="SEW",label="SOFT QUIVER",cost={{name="cloth",count=2},{name="cord",count=1}},
			secs=4,how="clean",gives="quiver",wear=1,why=if (bag.quiver or 0)>0 then "ALREADY CARRIED" else nil},bag))
		table.insert(out, job({ id = "restring", verb = "RESTRING IT", label = "", cost = { { name = "cord", count = 1 } }, secs = 3.5, how = "tie", gives = tool.name, wear = 1, why = if tool.wear > 0.9 then "STRING IS SOUND" else nil }, bag))
		return out
	end
	for _, h in HEADS do
		local made = Items.all[tool.name .. "_" .. h]
		if made then
			if h == "spikes" then
				table.insert(out, job({ id = h, verb = made.label, label = "NAILS THROUGH THE END", cost = { { name = "nails", count = NAILS } }, secs = 4, how = "nail", gives = made.name, wear = 1 }, bag))
			else
				table.insert(out, job({ id = h, verb = made.label, label = "", cost = { { name = h, count = 1 }, { name = t.name, count = 1 } }, secs = 4, how = "tie", gives = made.name, wear = t.hold, load = tie }, bag))
			end
		end
	end
	if item.break_ then
		local how = if GRIND[tool.name] then "grind" elseif BEAT[tool.name] then "nail" else "tie"
		table.insert(out, job({
			id = "mend", verb = if how == "grind" then "SHARPEN IT" elseif how == "nail" then "BEAT IT STRAIGHT" else "MEND THE HANDLE", label = "",
			cost = if how == "tie" then { { name = "nails", count = 4 } } else {}, secs = if how == "tie" then 3 else 4, how = if how == "tie" then "nail" else how, gives = tool.name, wear = 1,
			why = if tool.wear > 0.9 then "NOTHING WRONG WITH IT" else nil,
		}, bag))
	end
	return out
end

-- Tape, wherever you are: it won't make anything new, but it'll last you home. How good it'd be afterwards, or nothing if
-- there's no point
function Craft.tape(tool: Tool): number?
	local item = Items.all[tool.name]
	if not item or item.gun or item.bow or not item.break_ then
		return nil
	end
	local head = select(2, Craft.of(tool.name))
	if head and tool.wear < 0.45 then
		return math.min(Craft.TAPED, tool.wear + 0.45)
	elseif not head and tool.wear < 0.3 then
		return tool.wear + 0.25
	end
	return nil
end

return Craft
