--!strict
-- A six-way field index, a four-row recipe list and a single live shopping note.
local RS = game:GetService("ReplicatedStorage")
local Craft = require(RS.Shared.Craft)
local Items = require(RS.Shared.Items)
local Net = require(RS.Shared.Net)
local Body = require(script.Parent.Body)
local Caught = require(script.Parent.Caught)
local Fieldwork = require(script.Parent.Fieldwork)
local Hands = require(script.Parent.Hands)
local Input = require(script.Parent.Input)
local Interact = require(script.Parent.Interact)
local Hud = require(script.Parent.Hud)
local Gun = require(script.Parent.Gun)
local Bow = require(script.Parent.Bow)

local Notebook = {}
local kit = Hud.kit
local Recipes = require(RS.Shared.Recipes)
local Gui = game:GetService("GuiService")
local pin: string?
local favorites: {[string]:boolean} = {}
local quietUntil = 0
local hints: {[string]:string} = {
	stick="Gather fallen sticks under the pines, or split wood in Timber.",
	fibre="Strip a fern or gather loose stalks. Three fibres make a cord.",
	wood="Take a limb off a trunk with an axe. A stone axe will do.",
	stone="Look by the road slide, or mine a boulder with a pickaxe.",
	emptytin="Eat tinned food when hungry. Keep the empty tin.",
	pebbles="Chip a loose stone into three pebbles under Shelter.",
	cord="Make plant cord from three fibres under Timber.",
	knife="Search kitchen drawers for a gutting knife.",
	moss="Check damp rocks and fallen timber for moss.",
	plank="Split wood into planks under Timber.",
}
local tips: { [string]: string } = {
	stonespear = "Reach past a claw. This flint point wears faster than a knife spear.",
	mallet = "Drives nails with more blows than a hammer. Bring planks and nails.",
	pebbles = "One stone makes three pebbles. A sharp sound carries.",
	tripline = "Aim low at a window from inside. The first climber sets it off.",
	plantbandage = "Slows bleeding. Won't restore your health. Wrap a dog's wound to give it 12 health.",
	splint = "Halves an arm or ankle injury. Twist three fibres into cord on the Timber page first.",
	poultice = "Gather moss by rocks and fallen timber. Restores 20 health in 20 seconds. A hit spoils it.",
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

local function start(card: Recipes.Card)
	if card.entry.source or not book then return end
	local job = card.job :: Craft.HandJob
	local why = card.why
	if why == "FREE A TOOL SLOT" and Input.device == "touch" then
		Hud.shut("Craft")
		Hud.showBag(5)
		Hud.note("Hold a tool below, then let go to drop it.",4)
		return
	end
	if why then return end
	Hud.shut("Craft")
	local work = Fieldwork.action("hand",job.id,Body.cf * Vector3.new(0,-1,-2),job.secs,function()
		Net.Act:FireServer("hand",job.id)
	end)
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
	local distance = span.Z*.5 + math.max(span.X*66/268,span.Y)*1.9
	camera.CFrame = CFrame.new((lo+hi)*.5 + Vector3.zAxis*distance)
end

local function available(): boolean
	return Body.alive and not Body.fallen and not Body.bed and not Body.climb and not Body.ladder
		and not Caught.by and not Hands.swing and not Interact.active and not Interact.boarding and not Bow.drawing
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
	quietUntil = os.clock()+6
end

local function matches(entry: Recipes.Entry, group: string, query: string): boolean
	if group == "FAVORITES" then return favorites[entry.key] == true end
	if group == "MAKE NOW" then return not entry.source and not Recipes.card(entry, Interact.bag).why end
	if group ~= "ALL" and group ~= entry.section then return false end
	return query=="" or string.find(entry.title,query,1,true)~=nil
end

local function inside(wheel: Frame, list: Frame)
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
	local section = words(list,19,104,182,21,14)
	local station = words(list,213,104,267,21,14)
	section.TextColor3, station.TextColor3 = kit.PAINT, kit.PAINT
	local rows = {}
	for i=1,4 do rows[i]=key(list,"",18,130+52*(i-1),180,46) end
	local view = kit.make("ViewportFrame",list,{Position=UDim2.fromOffset(209,125),Size=UDim2.fromOffset(268,66),BackgroundTransparency=1,
		Ambient=Color3.fromRGB(185,177,160),LightColor=Color3.fromRGB(239,222,196),LightDirection=Vector3.new(.4,-1,-.6)})
	local cam = kit.make("Camera",view,{FieldOfView=34})
	view.CurrentCamera = cam
	local cost = {}
	for i=1,3 do
		local y=190+(i-1)*24
		cost[i] = { words(list,213,y,169,22,16), words(list,388,y,86,22,16) }
	end
	local tip = words(list,213,264,267,66,16)
	tip.TextWrapped = true
	local mark, save = key(list,"PIN",18,344,70,48),key(list,"FAVORITE",95,344,103,48)
	local make = key(list,"",208,344,274,48)
	local empty = words(list,30,136,430,95,19)
	empty.TextWrapped = true

	local function draw()
		local entry = selected
		local last = math.max(1,math.ceil(#entries/4))
		pages.Text = page.."/"..last
		section.Text = group.."   /   "..#entries
		before.Active,after.Active = page>1,page<last
		before.TextTransparency = if before.Active then 0 else .65
		after.TextTransparency = if after.Active then 0 else .65
		for i,row in rows do
			local e = entries[(page-1)*4+i]
			row.Visible = e ~= nil
			row.Text = if e then e.title else ""
			light(row, e==entry)
		end
		empty.Visible = not entry
		empty.Text = if group=="FAVORITES" then "Select a recipe and press FAVORITE to keep it here."
			elseif group=="MAKE NOW" then "Nothing ready yet. Look for sticks beneath the pines and fibre in the ferns."
			else "No matching recipes. Try a shorter name."
		for _,b in {mark,save,make,view,tip,station} do b.Visible = entry~=nil end
		for _,pair in cost do pair[1].Visible, pair[2].Visible = entry~=nil,entry~=nil end
		if not entry then return end
		local card = Recipes.card(entry,Interact.bag)
		local why = card.why
		station.Text = (if entry.source then "BENCH" else "HANDS").."    /    HAVE   ·   NEED"
		for i,pair in cost do
			local c = card.needs[i]
			local n = if c then Recipes.have(c.name,Interact.bag) else 0
			pair[1].Text = if c then Items.all[c.name].label else ""
			pair[2].Text = if c then n.." / "..c.count else ""
			pair[2].TextColor3 = if c and n<c.count then Color3.fromRGB(234,149,105) else kit.PAINT
		end
		tip.Text = advice(card)
		mark.Text = if entry.key==pin then "UNPIN" else "PIN"
		save.Text = if favorites[entry.key] then "REMOVE" else "FAVORITE"
		light(mark,entry.key==pin)
		light(save,favorites[entry.key]==true)
		make.Text = if entry.source then why or "USE A WORKBENCH"
			elseif why=="FREE A TOOL SLOT" and Input.device=="touch" then "SHOW TOOLS TO FREE A SLOT"
			else why or string.format("MAKE   %s     ·     %.1f s",Items.all[card.job.gives].label,card.job.secs)
		make.AutoButtonColor = not entry.source and not why
		light(make,make.AutoButtonColor)
		display(view,cam,card.job)
	end

	local function refresh()
		lastBag = Interact.bag
		table.clear(entries)
		for _,e in Recipes.all do if matches(e,group,query) then table.insert(entries,e) end end
		local at = if selected then table.find(entries,selected) else nil
		page = if at then math.ceil(at/4) else math.min(page, math.max(1,math.ceil(#entries/4)))
		selected = entries[at or (page-1)*4+1]
		draw()
	end
	redraw = refresh
	local function show(which: string, target: Recipes.Entry?)
		group, page, query, selected = which, 1, "", target
		search.Text = ""
		wheel.Visible, list.Visible = false,true
		refresh()
		focus(if selected then rows[((table.find(entries,selected) or 1)-1)%4+1] else home)
	end
	search:GetPropertyChangedSignal("Text"):Connect(function()
		if not list.Visible or (search.Text=="" and query=="") then return end
		query = string.upper(search.Text)
		group, page, selected = "ALL",1,nil
		refresh()
	end)
	for i,row in rows do
		row.Activated:Connect(function()
			selected = entries[(page-1)*4+i]
			draw()
		end)
	end
	local function turn(d: number)
		local first = entries[(page-1+d)*4+1]
		if first then page+=d selected=first draw() end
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
		if selected then start(Recipes.card(selected,Interact.bag)) end
	end)
	return show, home
end
local function open(target: Recipes.Entry?)
	if Hud.menu then Hud.shut("Craft") return end
	if not available() then return end
	Gun.lower()
	Interact.unbrace()
	local p = kit.sheet("Craft","Fieldcraft",405)
	book = p
	local function layer(name: string)
		return kit.make("Frame",p,{Name=name,Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
	end
	local wheel,list = layer("Wheel"),layer("Recipes")
	list.Visible = false
	local show,home = inside(wheel,list)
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
	for i,title in Recipes.sections do
		local angle = math.rad((i-1)*60)
		local b = key(wheel,title,122+106*math.sin(angle),198-106*math.cos(angle),98,46)
		light(b,true)
		b.Activated:Connect(function() show(title,nil) end)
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
	local function front()
		list.Visible,wheel.Visible = false,true
		pinned.Text = if pin then "PINNED" else "FIRST JOB"
		jump.Text = Recipes.by[pin or "bow"].title
		light(jump,true)
		focus(first)
	end
	jump.Activated:Connect(function() show("ALL",Recipes.by[pin or "bow"]) end)
	home.Activated:Connect(front)
	if target then show("ALL",target) else front() end
end

function Notebook.toggle()
	open(nil)
end

local short = {fibre="FIBRE", cord="CORD", tripline="TIN LINE", emptytin="TIN"} :: {[string]:string}
local chip: TextButton?
local cachedPin: string?
local cachedBag: any
function Notebook.start()
	local b = fit(kit.button(Hud.paper(),"CRAFT",{Name="CraftButton",AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-65,0,9),
		Size=UDim2.fromOffset(86,38),TextColor3=kit.INK,BackgroundTransparency=.42,Visible=false}),17)
	button = b
	local label = fit(kit.button(Hud.paper(),"",{Name="CraftPin",AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-12,0,55),Size=UDim2.fromOffset(212,36),TextColor3=kit.PAINT,BackgroundTransparency=.28,Visible=false}),15)
	chip = label
	label.Activated:Connect(function() if pin then open(Recipes.by[pin]) end end)
	b.Activated:Connect(Notebook.toggle)
	;(Hud.closed :: BindableEvent).Event:Connect(function(name)
		if name == "Craft" then book,redraw,lastBag = nil,nil,nil end
	end)
end

function Notebook.step()
	if button then
		button.Visible = not Hud.menu and available()
		button.Text = if Input.device=="keys" then "B   CRAFT" elseif Input.device=="pad" then "HOLD Y   CRAFT" else "CRAFT"
	end
	if chip then
		chip.Visible = pin~=nil and not Hud.menu and available() and os.clock()>=quietUntil and not Body.aiming and not Hud.aside and not Hud.still and not Hud.busy
		if pin and (cachedPin~=pin or cachedBag~=Interact.bag) then
			cachedPin,cachedBag = pin,Interact.bag
			local card = Recipes.card(Recipes.by[pin],Interact.bag)
			local missing,n = shortage(card)
			local need = if missing then n.." "..(short[missing] or Items.all[missing].label).." LEFT"
				else card.why or (if card.entry.source then "BENCH" else "READY")
			chip.Text = card.entry.title.."  ·  "..need
		end
	end
	if book and book.Parent then
		if not available() then Hud.shut("Craft")
		elseif lastBag ~= Interact.bag and redraw then redraw() end
	end
end
return Notebook
