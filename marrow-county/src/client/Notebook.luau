--!strict
-- A seven-way field index, a four-row recipe list and a single live shopping note.
local RS = game:GetService("ReplicatedStorage")
local Fittings = require(RS.Shared.Fittings)
local Look = require(RS.Shared.EquipmentLook)
local Craft = require(RS.Shared.Craft)
local Items = require(RS.Shared.Items)
local Net = require(RS.Shared.Net)
local Learned = require(script.Parent.Learned)
local Body = require(script.Parent.Body)
local Caught = require(script.Parent.Caught)
local Fieldwork = require(script.Parent.Fieldwork)
local Hands = require(script.Parent.Hands)
local Input = require(script.Parent.Input)
local Interact = require(script.Parent.Interact)
local Hud = require(script.Parent.Hud)
local Gun = require(script.Parent.Gun)
local Bow = require(script.Parent.Bow)

local Settings = require(script.Parent.Settings)
local Motion = require(script.Parent.MenuMotion)
local Ear = require(script.Parent.Ear)
local Notebook = {
	tabs = nil :: ((p: Frame) -> ())?, -- what goes along the top, so that it's a page of the same thing as the pack is. Pack says
}
local turnPreview: (() -> ())?
local kit = Hud.kit
local Recipes = require(RS.Shared.Recipes)
local Gui = game:GetService("GuiService")
local pin: string?
local favorites: {[string]:boolean} = {}
local quietUntil = 0
local hints: {[string]:string} = {
	cloth="Tear cloth from the discarded clothes on bedroom furniture.",
	mechanism="Look inside Dunmore’s Garage or salvage a damaged gun at a repair tray.",
	ore="Find rusty stone on the creek banks or in the mine north of Tallow.",
	metal="Smelt three ore with wood at a stove or fire, or pry a bent panel off a wreck.",
	nails="Carry a hammer or stone mallet. One scrap makes eight nails.",
	stick="Gather fallen sticks under the pines, or split wood in Timber.",
	fibre="Strip a fern or gather loose stalks. Three fibres make a cord.",
	wood="Chop at any tree till it comes down. A stone axe will do.",
	stone="Look by the road slide, or mine a boulder with a pickaxe.",
	emptytin="Eat tinned food when hungry. Keep the empty tin.",
	reed="Out of the throat of a Repeater. From the third night there's one about, some nights.",
	clapper="Out of the bell the Bellwether carries. He walks the roads from the fourth day on.",
	bottle="Look on shelves, in kitchens and under counters for an empty one.",
	lampoil="Hardware stores, garages and larders keep a can of it.",
	fuel="Garages, toolsheds, boats and the boots of cars. There's one at the back of Dunmore's, and one in the cottage on the Point.",
	crackers="Somebody was saving them: bedrooms, tills, cars and lockers.",
	pebbles="Chip a loose stone into three pebbles under Shelter.",
	cord="Make plant cord from three fibres under Timber.",
	hide="Butcher a goat, and the hide comes off with the meat.",
	wire="Hardware shelves, workshops and toolboxes.",
	knife="Search kitchen drawers for a gutting knife.",
	moss="Check damp rocks and fallen timber for moss.",
	plank="Split wood into planks under Timber.",
	tar="Cook four wood down at a stove or a fire. There's some about on the Slip, too: the chandler sold it.",
	oar="Shape one at a workbench. It's under BOAT.",
	sailcloth="Stitch eight cloth together, or find something big enough already. There's a cinema in Tallow.",
}
local tips: { [string]: string } = {
	blunts="Choose arrows in Pack. Blunts are easier to recover but weak against armour.",
	campfire="Face level ground off the road. Four minutes of warmth. Rain burns it twice as fast. At night they see the light.",
	ore=hints.ore.." Swing a pick hard.",
	metal=hints.metal,
	nails=hints.nails,
	stonespear = "Reach past a claw. This flint point wears faster than a knife spear.",
	wovenpack = "Five more slots, and each holds half as much again. It goes on your back, so it's this or a rucksack.",
	rucksack = "Ten more slots, and room for two more tools. The cloth comes from old clothes: tear them up, or search a dresser.",
	toolbelt = "Room for two more tools. Hide comes off a goat. The more you hang on yourself, the louder you are.",
	sling = "Carries one long thing across your back: a rifle, an axe, a bow.",
	wraps = "Take a little off every blow you block. Old clothes and plant cord will do.",
	hidecoat = "Warm, and claws don't often get through it. Hide comes off a goat. It creaks when you move.",
	hideleggings = "Warm, and quiet. Hide comes off a goat.",
	bracers = "Claws can't get through tin. They ring a little. Made at a workbench.",
	headlamp = "Straps on to any hat, and leaves both your hands free. Doesn't reach as far as a flashlight, and they see it sooner. Made at a workbench.",
	platevest = "Nothing with claws gets through it. It's loud and it's heavy: for holding a house, not for creeping. Made at a workbench.",
	mallet = "Drives nails with more blows than a hammer. Bring planks and nails.",
	firejar = "Hold the light button to take it out. It burns for nine seconds, and it doesn't care who's stood in it.",
	echotin = "Do something loud, then throw it. It says it again three times, and they go to it. Pick it up after.",
	handbell = "Ring it, and any that haven't seen you fall in behind you, for eight seconds a ring. Walk, don't run. Have a door ready for when you stop.",
	nailbomb = "Goes off just after it lands. Be behind something. Everything for a mile will hear.",
	pebbles = "One stone makes three pebbles. A sharp sound carries.",
	tripline = "Aim low at a window from inside. The first climber sets it off.",
	plantbandage = "Slows bleeding. Won't restore your health. Wrap a dog's wound to give it 12 health.",
	splint = "Halves an arm or ankle injury. Spare fibre becomes cord as you work.",
	poultice = "Gather moss by rocks and fallen timber. Restores 20 health in 20 seconds. A hit spoils it.",
	oar = "For the boat in the shed on the Slip. She wants two. Made at a workbench.",
	tar = "For the boat in the shed on the Slip. She wants three. Stand at a stove or a fire.",
	sailcloth = "For the boat in the shed on the Slip. Or cut down the screen in the cinema in Tallow, if you don't mind the noise.",
	bow = "Gather sticks and strip ferns. Missing cord is twisted for you. Back the bow at a bench for a quicker draw.",
	arrows = "One straight stick makes three shafts. Bind the ends with fibre stripped from ferns.",
	spear = "Look for a gutting knife in town. Tie it to a long split branch with plant cord.",
	stoneaxe = "Pick up loose stones and a fallen stick. Strip a fern for the binding. Swing at a trunk for wood.",
	pickaxe = "Bind the head with cord or fresh fibre. Mine the rocks by the wreck on the road, or out in the fields.",
	haft = "Cut wood from a trunk. Take the handle to a bench to fit a heavier head.",
	cord = "Strip ferns or gather loose stalks. Two lengths of cord will string a bow.",
	plank = "Swing an axe into a tree for wood. Keep the boards for windows, doors and bench work.",
	sticks = "Split a piece of wood, or look for fallen sticks underneath the pines.",
}
local book: Frame? = nil
local redraw: (() -> ())? = nil
local lastBag: any = nil
local button: TextButton? = nil

local function fit(t: any, cap: number)
	t.TextScaled = true
	t.ClipsDescendants = true
	kit.make("UITextSizeConstraint",t,{MinTextSize=7,MaxTextSize=cap})
	return t
end

-- One server receipt per finished job. The next job always uses the
-- returned bag, so running out, walking away or a hit cannot prepay it.
local batch: {entry: Recipes.Entry, left: number, waiting: number?}?
local function start(card: Recipes.Card, count: number)
	if card.entry.source then return end
	local job = card.job :: Craft.HandJob
	local why = card.why
	if why == "FREE A TOOL SLOT" and Input.device == "touch" then
		Hud.shut("Craft")
		Hud.showBag(5)
		Hud.note("Hold a tool below, then let go to drop it.",4)
		return
	end
	if why then return end
	batch = {entry=card.entry,left=count}
	Hud.shut("Craft")
	local stove=if Craft.HOT[job.id] then Interact.heat() else nil
	if Craft.HOT[job.id] and not stove then batch=nil Hud.note("Stand beside a stove or fire.") return end
	local work = Fieldwork.action("hand",job.id,if stove then stove.Position else Body.cf * Vector3.new(0,-1,-2),
		math.max(1.2,job.secs*Learned.sum.secs)+(if stove then .12 else 0),function()
		if batch then batch.waiting = os.clock() end
		if stove then Net.Act:FireServer("cook",stove)
		else Net.Act:FireServer("hand",job.id) end
	end,stove)
	if stove then Net.Act:FireServer("stove",stove,true,job.id) end
	local stop = work.stop
	work.stop = function()
		if stove then Net.Act:FireServer("stove",stove,false) end
		batch = nil
		stop()
	end
	work.verb, work.label = job.verb, Items.all[job.gives].label
	Interact.busy(work)
end

-- Show the actual kit piece, including the lashing on a made weapon.
local function display(view: ViewportFrame, camera: Camera, job: Craft.HandJob | Craft.Job)
	local old = view:FindFirstChild("Sample")
	if old then old:Destroy() end
	local item = Items.all[job.gives]
	local props = (RS :: any).Kit.Props
	local part = props[item.mesh :: string]:Clone() :: BasePart
	part.Name = "Sample"
	part.CFrame = CFrame.Angles(.08,.32,if part.Size.Y > part.Size.X then -1.44 else .1)
	if item.made then Craft.dress(part,item.name,(job :: Craft.Job).load or 4,props) end
	Look.finish(part,item.name)
	if item.gun then Look.trim(part,item.name,item.gun.whole) end
	part.Parent = view
	-- Fit the whole silhouette, including any head that sticks past the shaft.
	local lo,hi = Vector3.zero,Vector3.zero
	local function include(p: BasePart)
		local cf,size = p.CFrame,p.Size
		local r = (cf.RightVector:Abs()*size.X + cf.UpVector:Abs()*size.Y + cf.LookVector:Abs()*size.Z)*.5
		lo,hi = lo:Min(cf.Position-r),hi:Max(cf.Position+r)
	end
	include(part)
	for _,p in part:GetChildren() do if p:IsA("BasePart") then include(p) end end
	local span = hi-lo
	local distance = span.Z*.5 + math.max(span.X*view.Size.Y.Offset/view.Size.X.Offset,span.Y)*1.9
	camera.CFrame = CFrame.new((lo+hi)*.5 + Vector3.zAxis*distance)
end

local function available(): boolean
	return Body.alive and not Body.fallen and not Body.bed and not Body.climb and not Body.ladder
		and not Caught.by and not Hands.swing and not Interact.active and not Interact.boarding and not Bow.drawing
end

function Notebook.finished(name: string)
	local run = batch
	batch = nil
	if not run or not run.waiting or run.left<=1 or name=="" or not available() or Input.move.Magnitude>.1 then return end
	-- A new bag contains only inventory. Check the burner again for each pour.
	if Craft.HOT[run.entry.id] then Interact.bag.heat=Interact.heat()~=nil end
	Interact.bag.bench=Interact.atBench()
	local card=Recipes.card(run.entry,Interact.bag)
	if not card.why and card.job.gives==name then start(card,run.left-1) end
end

local function key(parent: Instance, label: string, x: number,y: number,w: number,h: number)
	return fit(kit.button(parent,label,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h)}),17)
end

local function words(parent: Instance, x: number,y: number,w: number,h: number,cap: number)
	return fit(kit.text(parent,cap,kit.ROAD,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),
		TextXAlignment=Enum.TextXAlignment.Left}),cap)
end

local function light(b: TextButton, on: boolean)
	b.BackgroundColor3 = if on then kit.SIGN else Color3.fromRGB(30,32,32)
	b.TextColor3 = if on then kit.PAINT else kit.INK
end

local function focus(b: TextButton)
	if Input.device=="pad" then Gui.SelectedObject = b end
end

local function shortage(card: Recipes.Card): (string?, number)
	for _, c in card.needs do
		local n = c.count-Recipes.have(c.name,Interact.bag)
		if n>0 then return c.name,n end
	end
	return nil,0
end

local function advice(card: Recipes.Card): string
	local id=card.entry.id
	if id=="tray" then return "Fit a repair tray. Find a mechanism at Dunmore’s. One shell at a time, 80% condition." end
	if id=="quiver" then return "Select either bow at a bench. Carry arrows for quieter steps." end
	if id=="sling" then return "Select a backed bow at the bench. A sling readies it faster. Mend with cloth and cord." end
	if id=="pipe38" and not shortage(card) then return "At a workbench, select an empty slot. One round at a time and very loud. Make two for a pair." end
	if id=="crossbow" and not shortage(card) then return "At a workbench, select an empty slot. It throws your arrows harder than a bow, and it's as quiet." end
	if id=="restore" then return "Repair tray · restore to 65%. Loaded rounds stay in the gun." end
	if id=="salvage" then return "Repair tray · give up the gun for one mechanism and all live rounds." end
	if card.entry.source=="workshop" then
		local f = Fittings.by[card.entry.id]
		local need = {}
		for _, c in f.fit.cost do table.insert(need,c.count.." "..string.lower(Items.all[c.name].label)) end
		return "Bench upgrades · Fit a "..string.lower(f.name).." with "..table.concat(need,", ").."."
	end
	local name = shortage(card)
	if name and hints[name] then return hints[name] end
	local e = card.entry
	if e.source == nil then return tips[e.id] end
	if e.id=="back" then return "Upgrade a field bow at the workbench for a quicker draw." end
	local slot = if e.source=="" then "an empty slot" else "the "..string.lower(Items.all[e.source].label)
	local tail = if card.job.how=="tie" and (card.job :: Craft.Job).load then " Choose the binding there." else ""
	return "At a workbench, select "..slot.." and "..string.lower(card.job.verb).."."..tail
end

-- A mark refers to the recipe, never its temporary position on a filtered page.
function Notebook.remember(saved: {[string]:boolean}?, id: string?)
	favorites = table.clone(saved or {})
	pin = if id and Recipes.by[id] then id else nil
end

function Notebook.interrupt()
	batch=nil
	quietUntil = os.clock()+6
end

local last: {group:string, bench:boolean, query:string, key:string?}?
local function inside(list: Frame, wheel: Frame, size: number)
	local extra=(size-4)*48
	local bench,maximum=false,false
	local group, page, query = "ALL", 1, ""
	local entries: {Recipes.Entry} = {}
	local selected: Recipes.Entry? = nil
	local home = key(list,"WHEEL",18,56,90,44)
	local search = kit.make("TextBox",list,{Position=UDim2.fromOffset(116,56),Size=UDim2.fromOffset(209,44),
		Text="",PlaceholderText="Find any recipe",FontFace=kit.ROAD,TextColor3=kit.INK,TextSize=17,
		BackgroundColor3=kit.SIGN,BorderSizePixel=0,ClearTextOnFocus=false})
	local before, after = key(list,"<",333,56,46,44),key(list,">",436,56,46,44)
	local pages = words(list,383,62,50,30,14)
	pages.TextXAlignment = Enum.TextXAlignment.Center
	local hands=key(list,"HANDS",18,106,87,36)
	local benchKey=key(list,"BENCH",111,106,87,36)
	local section = words(list,19,110,182,26,14)
	local station = words(list,213,104,267,21,14)
	section.TextColor3, station.TextColor3 = kit.PAINT, kit.PAINT
	local rows = {}
	local marks={}
	for i=1,size do
		local row=key(list,"",18,148+48*(i-1),180,42)
		rows[i]=row
		kit.make("UIPadding",row,{PaddingLeft=UDim.new(0,13),PaddingRight=UDim.new(0,8)})
		marks[i]=kit.make("Frame",row,{Position=UDim2.new(0,-8,.5,-4),Size=UDim2.fromOffset(5,8),BorderSizePixel=0,BackgroundColor3=kit.PAINT})
	end
	local view = kit.make("ViewportFrame",list,{Position=UDim2.fromOffset(209,125),Size=UDim2.fromOffset(268,66+extra),BackgroundTransparency=1,
		Ambient=Color3.fromRGB(185,177,160),LightColor=Color3.fromRGB(239,222,196),LightDirection=Vector3.new(.4,-1,-.6)})
	local cam = kit.make("Camera",view,{FieldOfView=34})
	view.CurrentCamera = cam
	local cost = {}
	for i=1,3 do
		local y=190+extra+(i-1)*24
		cost[i] = { words(list,213,y,169,22,16), words(list,388,y,86,22,16) }
	end
	local tip = words(list,213,264+extra,267,66,16)
	tip.TextWrapped = true
	local mark, save = key(list,"PIN",18,344+extra,70,48),key(list,"FAVORITE",95,344+extra,103,48)
	local qty = key(list,"1 / MAX",208,344+extra,76,48)
	local make = key(list,"",290,344+extra,192,48)
	local empty = words(list,30,136,430,95,19)
	empty.TextWrapped = true

	local previewKey: string?
	local blocked = false
	local had: {[string]:boolean} = {}
	local function enterRows()
		for i,row in rows do
			if row.Visible then Motion.face(row,"row",-14,0,(i-1)*.08) end
		end
	end
	local function draw()
		local entry = selected
		last = {group=group,bench=bench,query=query,key=if entry then entry.key else nil}
		local pagesCount = math.max(1,math.ceil(#entries/size))
		pages.Text = page.."/"..pagesCount
		local mixed = query~="" or group=="FAVORITES"
		section.Visible = mixed or group=="REPAIRS" or group=="MAKE NOW"
		hands.Visible,benchKey.Visible=not section.Visible,not section.Visible
		light(hands,not bench)
		light(benchKey,bench)
		section.Text = (if query~="" then "RESULTS" else group).."   /   "..#entries
		before.Active,after.Active = page>1,page<pagesCount
		before.TextTransparency = if before.Active then 0 else .65
		after.TextTransparency = if after.Active then 0 else .65
		for i,row in rows do
			local e = entries[(page-1)*size+i]
			row.Visible = e ~= nil
			row.Text = if e then (if mixed then (if e.source then "BENCH · " else "HANDS · ") else "")..e.title else ""
			local ready=e~=nil and not Recipes.card(e,Interact.bag).why
			marks[i].Visible=ready
			row.TextTransparency=if ready then 0 else .32
			light(row, e==entry)
		end
		empty.Visible = not entry
		empty.Text = if group=="REPAIRS" then "Nothing to fix."
			elseif group=="FAVORITES" then "Select a recipe and press FAVORITE to keep it here."
			elseif group=="MAKE NOW" then "Nothing ready yet. Look for sticks beneath the pines and fibre in the ferns."
			elseif query=="" then "Nothing here on this side. Try "..(if bench then "HANDS." else "BENCH.")
			else "No matching recipes. Try a shorter name."
		qty.Visible = entry~=nil and not entry.source
		for _,b in {mark,save,make,view,tip,station} do b.Visible = entry~=nil end
		for _,pair in cost do pair[1].Visible, pair[2].Visible = entry~=nil,entry~=nil end
		if not entry then previewKey,turnPreview=nil,nil return end
		local card = Recipes.card(entry,Interact.bag)
		local why = card.why
		local same = previewKey==entry.key
		local arrived = same and blocked and not why
		blocked=why~=nil
		if not same then table.clear(had) end
		station.Text = (if entry.source then "BENCH" else "HANDS").."    /    HAVE"..(if Items.chests[Interact.bag.counts] then ", WITH YOUR CHEST" else "").."   ·   NEED"
		for i,pair in cost do
			local c = card.needs[i]
			local n = if c then Recipes.have(c.name,Interact.bag) else 0
			pair[1].Text = if not c then "" elseif c.name==card.binding then "ANY BINDING" else Items.all[c.name].label
			pair[2].Text = if c then n.." / "..c.count else ""
			Motion.stop(pair[2])
			pair[2].TextColor3 = if c and n<c.count then Color3.fromRGB(234,149,105) else kit.PAINT
			if c then
				if same and n>=c.count and had[c.name]==false then Motion.flash(pair[2],true) end
				had[c.name]=n>=c.count
			end
		end
		tip.Text = advice(card)
		mark.Text = if entry.key==pin then "UNPIN" else "PIN"
		save.Text = if favorites[entry.key] then "REMOVE" else "FAVORITE"
		light(mark,entry.key==pin)
		light(save,favorites[entry.key]==true)
		local total=if maximum then math.max(1, Recipes.maximum(entry,Interact.bag)) else 1
		qty.Text=if maximum then "MAX ×"..total else "1 / MAX"
		light(qty,maximum)
		make.Position=UDim2.fromOffset(if entry.source then 208 else 290,344+extra)
		make.Size=UDim2.fromOffset(if entry.source then 274 else 192,48)
		make.Text = if entry.source then why or "USE A WORKBENCH"
			elseif why=="FREE A TOOL SLOT" and Input.device=="touch" then "SHOW TOOLS TO FREE A SLOT"
			else why or string.format("MAKE %s  ·  %.1fs",Items.all[card.job.gives].label,math.max(1.2,card.job.secs*Learned.sum.secs))
		make.AutoButtonColor = not entry.source and not why
		light(make,make.AutoButtonColor)
		if arrived then Motion.face(make,"glow") end
		if not same then
			previewKey=entry.key
			display(view,cam,card.job)
			local base,when=cam.CFrame,os.clock()
			turnPreview=function()
				if not list.Visible then return end
				local age=if Settings.motion>0 then os.clock()-when else 0
				local pop=if age<.17 then math.sin(age*math.pi/.17)*.065 else 0
				cam.FieldOfView=34*(1-pop)
				cam.CFrame=CFrame.Angles(0,.34*math.sin(age*.85),0)*base
			end
		end
	end

	local function refresh()
		lastBag = Interact.bag
		entries = Recipes.list(group,bench,query,Interact.bag,favorites)
		local at = if selected then table.find(entries,selected) else nil
		page = if at then math.ceil(at/size) else math.min(page, math.max(1,math.ceil(#entries/size)))
		selected = entries[at or (page-1)*size+1]
		draw()
	end
	local function show(which: string, target: Recipes.Entry?, side: boolean?, term: string?)
		bench = if target then target.source~=nil else side==true
		maximum=false
		group, page, query, selected = which, 1, term or "", target
		search.Text = query
		wheel.Visible, list.Visible = false,true
		refresh()
		if target and selected~=target and target.section=="REPAIRS" then
			entries,selected,page={target},target,1
			draw()
		end
		enterRows()
		focus(if selected then rows[((table.find(entries,selected) or 1)-1)%size+1] else home)
	end
	hands.Activated:Connect(function() show(group,nil,false) end)
	benchKey.Activated:Connect(function() show(group,nil,true) end)
	qty.Activated:Connect(function() maximum=not maximum draw() end)
	search:GetPropertyChangedSignal("Text"):Connect(function()
		if not list.Visible or string.upper(search.Text)==query then return end
		query = string.upper(search.Text)
		group, page, selected, maximum = "ALL",1,nil,false
		refresh()
	end)
	for i,row in rows do
		row.Activated:Connect(function()
			maximum=false
			selected = entries[(page-1)*size+i]
			draw()
		end)
	end
	local function turn(d: number)
		local first = entries[(page-1+d)*size+1]
		if first then maximum=false page+=d selected=first draw() enterRows() Ear.play("Paper",nil,{vol=.54,dry=true}) end
	end
	before.Activated:Connect(function() turn(-1) end)
	after.Activated:Connect(function() turn(1) end)
	mark.Activated:Connect(function()
		if not selected then return end
		local id = selected.key
		pin = if pin==id then nil else id
		Net.Report:FireServer("notebook",{key=id,pin=true,on=pin==id})
		draw()
	end)
	save.Activated:Connect(function()
		if not selected then return end
		local id = selected.key
		favorites[id] = if favorites[id] then nil else true
		Net.Report:FireServer("notebook",{key=id,on=favorites[id]==true})
		refresh()
		if not selected then focus(home) end
	end)
	make.Activated:Connect(function()
		if not selected then return end
		local card=Recipes.card(selected,Interact.bag)
		if selected.source or (card.why and not (card.why=="FREE A TOOL SLOT" and Input.device=="touch")) then
			Motion.deny(make)
			for i,c in card.needs do
				if Recipes.have(c.name,Interact.bag)<c.count then Motion.flash(cost[i][2],false) end
			end
			if selected.source and not card.why then Motion.flash(station,false) end
			return
		end
		start(card, if maximum then Recipes.maximum(selected,Interact.bag) else 1)
	end)
	return show, home, draw
end
local function open(target: Recipes.Entry?)
	if Hud.menu then Hud.shut("Craft") return end
	if not available() then return end
	Gun.lower()
	Interact.unbrace()
	Interact.bag.heat,Interact.bag.bench=Interact.heat()~=nil,Interact.atBench()
	local viewport=Hud.paper().AbsoluteSize
	local size=if Settings.coverScreen and viewport.Y>=viewport.X*.85 then 7 else 4
	local p,close = kit.sheet("Craft",if Notebook.tabs then "" else "Fieldcraft",405+(size-4)*48)
	book = p
	if Notebook.tabs then
		close.Position,close.Size=UDim2.new(1,-12,0,8),UDim2.fromOffset(100,36)
		Notebook.tabs(p)
	end
	local at=p.Position
	Motion.play(p,.14,function(t)
		local f=(1-t)^3
		p.BackgroundTransparency=.08+.78*f
		if Settings.motion>0 then p.Position=at+UDim2.fromOffset(0,10*f) end
	end)
	local function layer(name: string)
		return kit.make("Frame",p,{Name=name,Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
	end
	local wheel,list = layer("Wheel"),layer("Recipes")
	list.Visible = false
	wheel.Position=UDim2.fromOffset(0,(size-4)*24)
	local show,home,draw = inside(list,wheel,size)
	local counts = {}
	-- Compass marks on a dark enamel face. The labels have their own
	-- generous rectangular hit areas, including the spaces between marks.
	local function disc(radius: number, color: Color3)
		local disc = kit.make("Frame",wheel,{Position=UDim2.fromOffset(171-radius,221-radius),
			Size=UDim2.fromOffset(radius*2,radius*2),BackgroundColor3=color,BorderSizePixel=0})
		kit.make("UICorner",disc,{CornerRadius=UDim.new(.5,0)})
	end
	disc(156,kit.DIM)
	disc(154,Color3.fromRGB(26,34,30))
	for i=1,36 do
		local angle = math.rad(i*10)
		kit.make("Frame",wheel,{AnchorPoint=Vector2.new(.5,.5),Rotation=i*10,
			Position=UDim2.fromOffset(171+147*math.sin(angle),221-147*math.cos(angle)),
			Size=UDim2.fromOffset(2,if i%3==0 then 12 else 5),BorderSizePixel=0,
			BackgroundColor3=if i%3==0 then kit.PAINT else kit.DIM})
	end
	local first
	local needle=kit.make("Frame",p,{Name="Bearing",AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromOffset(333,29),
		Size=UDim2.fromOffset(2,24),BorderSizePixel=0,BackgroundColor3=kit.DIM})
	kit.make("Frame",needle,{Size=UDim2.new(2,0,.5,0),Position=UDim2.fromOffset(-1,0),BorderSizePixel=0,BackgroundColor3=kit.RUST})
	local petals={}
	local TURN=360/#Recipes.sections
	local RING,ACROSS=109,82
	if #Recipes.sections>7 then RING,ACROSS=117,73 end -- (any nearer or wider, with eight of them, and they're on top of each other)
	for i,title in Recipes.sections do
		local angle = math.rad((i-1)*TURN)
		local b = key(wheel,title,171-ACROSS/2+RING*math.sin(angle),198-RING*math.cos(angle),ACROSS,44)
		light(b,true)
		counts[title]=words(b,6,0,20,16,12)
		petals[i]=b
		b.Activated:Connect(function()
			local start=needle.Rotation
			local delta=((i-1)*TURN-start+180)%360-180
			Motion.play(needle,.19,function(t)
				needle.Rotation=start+delta*(if Settings.motion>0 then 1-(1-t)^3*math.cos(t*4) else 1)
			end)
			Ear.play("Paper",nil,{vol=.5,dry=true})
			show(title,nil)
		end)
		if i==1 then first=b end
	end
	local all = key(wheel,"ALL",136,186,70,70)
	all.BackgroundColor3,all.TextColor3 = Color3.fromRGB(131,61,40),kit.INK
	local corner = all:FindFirstChildOfClass("UICorner")
	if corner then corner.CornerRadius = UDim.new(.5,0) end
	all.Activated:Connect(function() show("ALL",nil) end)
	local right = words(wheel,341,73,139,25,15)
	right.Text,right.TextColor3 = "FIELD INDEX",kit.PAINT
	for i,name in {"MAKE NOW","FAVORITES","FIND RECIPE"} do
		local b = key(wheel,name,340,106+(i-1)*61,142,52)
		b.Activated:Connect(function()
			show(if i==3 then "ALL" else name,nil)
			if i==3 then
				local box = list:FindFirstChildOfClass("TextBox")
				if box then box:CaptureFocus() end
			end
		end)
	end
	local pinned = words(wheel,341,295,139,23,14)
	local jump = key(wheel,"",340,322,142,52)
	redraw=function()
		lastBag=Interact.bag
		if list.Visible then draw() return end
		for section, label in counts do
			local n=0
			for _,e in Recipes.all do
				if e.section==section and not Recipes.card(e,Interact.bag).why then n+=1 end
			end
			label.Text=tostring(n)
		end
	end
	local function front()
		last=nil
		list.Visible,wheel.Visible = false,true
		pinned.Text = if pin then "PINNED" else "FIRST JOB"
		jump.Text = Recipes.by[pin or "bow"].title
		light(jump,true)
		redraw()
		for i,b in petals do
			local angle=math.rad((i-1)*TURN)
			Motion.face(b,"spread",-109*math.sin(angle),109*math.cos(angle))
		end
		focus(first)
	end
	jump.Activated:Connect(function() show("ALL",Recipes.by[pin or "bow"]) end)
	home.Activated:Connect(front)
	local previous=last
	if target then show(if target.section=="REPAIRS" or target.section=="CLOTHING" then target.section else "ALL",target)
	elseif previous then show(previous.group,Recipes.by[previous.key or ""],previous.bench,previous.query)
	else front() end
end

function Notebook.toggle()
	open(nil)
end

-- What there is to make and put on, from the bench
function Notebook.clothes()
	open(Recipes.by.platevest)
end

local short = {fibre="FIBRE", cord="CORD", tripline="TIN LINE", emptytin="TIN", firejar="FIRE", nailbomb="BOMB", echotin="ECHO TIN", handbell="HAND BELL"} :: {[string]:string}
local chip: TextButton?
local cachedPin: string?
local cachedBag: any
function Notebook.start()
	local b = fit(kit.button(Hud.paper(),"CRAFT",{Name="CraftButton",AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-65,0,9),
		Size=UDim2.fromOffset(86,38),TextColor3=kit.INK,BackgroundTransparency=.42,Visible=false}),17)
	button = b
	local label = fit(kit.button(Hud.paper(),"",{Name="CraftPin",AnchorPoint=Vector2.new(1,0),Position=UDim2.new(.5,106,0,55),Size=UDim2.fromOffset(212,36),TextColor3=kit.PAINT,BackgroundTransparency=.28,Visible=false}),15)
	chip = label
	label.Activated:Connect(function() if pin then open(Recipes.by[pin]) end end)
	b.Activated:Connect(Notebook.toggle)
	;(Hud.closed :: BindableEvent).Event:Connect(function(name)
		if name == "Craft" then book,redraw,lastBag,turnPreview = nil,nil,nil,nil end
	end)
end

local checkHeat=0
function Notebook.step()
	if (book or (pin and Craft.HOT[pin])) and (os.clock()>checkHeat or Interact.bag.heat==nil) then
		checkHeat=os.clock()+.35
		local heat,bench=Interact.heat()~=nil,Interact.atBench()
		if Interact.bag.heat~=heat or Interact.bag.bench~=bench then
			Interact.bag.heat,Interact.bag.bench=heat,bench
			lastBag,cachedBag=nil,nil
		end
	end
	if batch and batch.waiting and (not available() or Input.move.Magnitude>.1 or os.clock()-batch.waiting>4) then batch=nil end
	if button then
		button.Visible = not Hud.menu and available()
		-- (on a small screen what you're to do next comes up right under it)
		button.Position = UDim2.new(1,-65,0,if Hud.narrow then 4 else 9)
		button.Size = UDim2.fromOffset(86,if Hud.narrow then 34 else 38)
		button.Text = if Input.device=="keys" then "B   CRAFT" elseif Input.device=="pad" then "HOLD Y   CRAFT" else "CRAFT"
	end
	if chip then
		chip.Visible = pin~=nil and not Hud.menu and available() and os.clock()>=quietUntil and not Body.aiming and not Hud.aside and not Hud.still and not Hud.busy and not Hud.tipVisible()
		if pin and (cachedPin~=pin or cachedBag~=Interact.bag) then
			cachedPin,cachedBag = pin,Interact.bag
			local card = Recipes.card(Recipes.by[pin],Interact.bag)
			local missing,n = shortage(card)
			local need = if missing and Items.all[missing].kind=="tool" then "NEED A "..Items.all[missing].label
				elseif missing and missing==card.binding then "NEED ANY BINDING"
				elseif missing then "NEED "..n.." "..(short[missing] or Items.all[missing].label)
				else card.why or (if card.entry.source then "BENCH" else "READY")
			chip.Text = card.entry.title.."  ·  "..need
		end
	end
	if book and book.Parent then
		if turnPreview then turnPreview() end
		if not available() then Hud.shut("Craft")
		elseif lastBag ~= Interact.bag and redraw then redraw() end
	end
end
return Notebook
