--!strict
-- What can be made on the road. Keep the last page open between jobs.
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
local pages = {
	{ "HUNTING", "bow", "arrows", "spear" },
	{ "TOOLS", "stoneaxe", "pickaxe", "haft" },
	{ "SUPPLIES", "cord", "plank", "sticks" },
	{ "MEDICINE", "plantbandage", "splint", "poultice" },
}
local tips: { [string]: string } = {
	plantbandage = "Slows bleeding. Won't restore your health. Wrap a dog's wound to give it 12 health.",
	splint = "Halves an arm or ankle injury. Twist three fibres into cord on the Supplies page first.",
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
local page, row = 1, 1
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

local function free(): boolean
	for i=1,4 do
		local slot = Interact.bag.tools[i]
		if not slot or slot.name == "" then return true end
	end
	return false
end

local function selected(): Craft.HandJob
	return Craft.plan(pages[page][row+1],Interact.bag.counts) :: Craft.HandJob
end

local function start()
	local job = selected()
	local why = Craft.blocked(job,Interact.bag.counts,free())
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
local function display(view: ViewportFrame, camera: Camera, job: Craft.HandJob)
	local old = view:FindFirstChild("Sample")
	if old then old:Destroy() end
	local item = Items.all[job.gives]
	local props = (RS :: any).Kit.Props
	local part = props[item.mesh :: string]:Clone() :: BasePart
	part.Name = "Sample"
	part.CFrame = CFrame.Angles(.18,.95,if part.Size.Y > part.Size.X then -1.17 else .1)
	if item.made then
		for _, x in Craft.dress(part,item.name,4,props) do x.part.CFrame = part.CFrame*x.at end
	end
	part.Parent = view
	local size = part.Size.Magnitude
	camera.CFrame = CFrame.new(0,0,size * 1.35)
end

local function available(): boolean
	return Body.alive and not Body.fallen and not Body.bed and not Body.climb and not Body.ladder
		and not Caught.by and not Hands.swing and not Interact.active and not Interact.boarding and not Bow.drawing
end

function Notebook.toggle()
	if Hud.menu then Hud.shut("Craft") return end
	if not available() then return end
	Gun.lower()
	Interact.unbrace()
	local p = kit.sheet("Craft","Fieldcraft",406)
	book = p
	local function words(x: number,y: number,w: number,h: number,cap: number)
		return fit(kit.text(p,cap,kit.ROAD,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),TextXAlignment=Enum.TextXAlignment.Left}),cap)
	end
	local function key(label: string,x: number,y: number,w: number,h: number)
		return fit(kit.button(p,label,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h)}),18)
	end
	local tabs, rows = {}, {}
	for i=1,#pages do
		local tab = key(pages[i][1],20+117*(i-1),56,109,42)
		tab.Activated:Connect(function()
			page,row = i,1
			if redraw then redraw() end
		end)
		tabs[i] = tab
	end
	for i=1,3 do
		local b = key("",20,114+61*(i-1),166,51)
		b.Activated:Connect(function()
			row = i
			if redraw then redraw() end
		end)
		rows[i] = b
	end
	local view = kit.make("ViewportFrame",p,{Position=UDim2.fromOffset(203,103),Size=UDim2.fromOffset(274,83),BackgroundTransparency=1,
		Ambient=Color3.fromRGB(185,177,160),LightColor=Color3.fromRGB(239,222,196),LightDirection=Vector3.new(.4,-1,-.6)})
	local cam = kit.make("Camera",view,{FieldOfView=34})
	view.CurrentCamera = cam
	local cost = {}
	for i=1,3 do
		local y=187+(i-1)*26
		cost[i] = { words(207,y,158,23,16), words(388,y,82,23,16) }
	end
	local legend = words(207,266,266,20,13)
	legend.Text, legend.TextColor3 = "IN PACK  /  NEEDED",kit.DIM
	local advice = words(22,293,456,43,16)
	advice.TextWrapped = true
	local make = key("",20,346,460,46)
	make.Activated:Connect(start)
	redraw = function()
		local bag = Interact.bag
		lastBag = bag
		local function light(b: TextButton, on: boolean)
			b.BackgroundColor3 = if on then kit.SIGN else Color3.fromRGB(30,32,32)
			b.TextColor3 = if on then kit.PAINT else kit.INK
		end
		for i,tab in tabs do light(tab,page==i) end
		for i=1,3 do
			light(rows[i],row==i)
			local j = Craft.plan(pages[page][i+1],bag.counts) :: Craft.HandJob
			rows[i].Text = Items.all[j.gives].label .. (if j.count>1 then "  ×"..j.count else "")
		end
		local job = selected()
		local why = Craft.blocked(job,bag.counts,free())
		for i,pair in cost do
			local c = job.cost[i]
			local n = if c then bag.counts[c.name] or 0 else 0
			pair[1].Text = if c then Items.all[c.name].label else ""
			pair[2].Text = if c then n.." / "..c.count else ""
			pair[2].TextColor3 = if c and n<c.count then Color3.fromRGB(234,149,105) else kit.PAINT
		end
		advice.Text = tips[job.id]
		make.Text = if why=="FREE A TOOL SLOT" and Input.device=="touch" then "SHOW TOOLS TO FREE A SLOT" else why or string.format("MAKE   %s     ·     %.1f s",Items.all[job.gives].label,job.secs)
		light(make,not why)
		make.AutoButtonColor = not why
		display(view,cam,job)
	end
	redraw()
	if Input.device=="pad" then game:GetService("GuiService").SelectedObject = rows[row] end
end

function Notebook.start()
	local b = fit(kit.button(Hud.paper(),"CRAFT",{Name="CraftButton",AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-65,0,9),
		Size=UDim2.fromOffset(86,38),TextColor3=kit.INK,BackgroundTransparency=.42,Visible=false}),17)
	button = b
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
	if book and book.Parent then
		if not available() then Hud.shut("Craft")
		elseif lastBag ~= Interact.bag and redraw then redraw() end
	end
end
return Notebook
