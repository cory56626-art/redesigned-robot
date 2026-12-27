--!strict
-- The watch opens a full sheet. The county keeps moving behind it.
local Shared = game:GetService("ReplicatedStorage").Shared
local Items = require(Shared.Items)
local Net = require(Shared.Net)
local Guns = require(Shared.Guns)
local Body = require(script.Parent.Body)
local Caught = require(script.Parent.Caught)
local Hud = require(script.Parent.Hud)
local Input = require(script.Parent.Input)
local Interact = require(script.Parent.Interact)
local Watch = require(script.Parent.Watch)

local Pack = {}
local kit = Hud.kit
local open: TextButton?
local page: Frame?
local redraw: (() -> ())?
local previous: any
local supplies: {string} = {}
for name,item in Items.all do
	if item.kind=="supply" or item.kind=="plank" then table.insert(supplies,name) end
end
table.sort(supplies,function(a,b) return Items.all[a].label < Items.all[b].label end)

local function key(parent: Instance, label: string, x: number,y: number,w: number,h: number): TextButton
	local b = kit.button(parent,label,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),TextScaled=true})
	kit.make("UITextSizeConstraint",b,{MinTextSize=7,MaxTextSize=18})
	return b
end

local function focus(b: TextButton)
	if Input.device=="pad" then game:GetService("GuiService").SelectedObject=b end
end

local function inventory(p: Frame)
	local grid = kit.make("ScrollingFrame",p,{Name="Contents",Position=UDim2.fromOffset(18,62),Size=UDim2.fromOffset(464,244),
		BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=7,ScrollingDirection=Enum.ScrollingDirection.Y,
		CanvasSize=UDim2.fromOffset(0,math.ceil((#supplies+4)/2)*54)})
	local caption = kit.text(p,17,kit.ROAD,{Position=UDim2.fromOffset(20,311),Size=UDim2.fromOffset(460,27),TextColor3=kit.PAINT})
	local buttons: {TextButton} = {}
	local drops: {TextButton} = {}
	local selected: number? = nil
	local count = 0
	local function refresh()
		local bag = Interact.bag
		if bag ~= previous then selected = nil end
		previous = bag
		caption.Text = "Choose a tool or supply to drop."
		count = 0
		for i,b in buttons do
			local t = if i<=4 then bag.tools[i] else nil
			local name = if i<=4 then (if t then t.name else "") else supplies[i-4]
			local n = if i<=4 then (if name~="" then 1 else 0) else bag.counts[name] or 0
			local item = Items.all[name]
			local label = if item then item.label else "EMPTY"
			b.Text = if i<=4 then i.."   "..label else label.."   ×"..n
			b.TextColor3 = if n>0 then kit.INK else kit.DIM
			b.BackgroundColor3 = if i==selected then kit.SIGN else Color3.fromRGB(32,33,32)
			b.BackgroundTransparency = if n>0 then 0 else .6
			if selected==i and n>0 then
				count = n
				local status = if t then math.round(t.wear*100).."%  condition" else n.." / "..Items.limit(name,bag.counts).." in pack"
				if t and t.suppressed then status ..= "    Quiet" end
				if t and item.gun then status ..= "    "..Guns.read(t.load).." loaded" end
				caption.Text = label.."    "..status
			end
		end
		for i,b in drops do
			local active = count>0 and (i==1 or count>1)
			b.Active,b.Selectable,b.AutoButtonColor = active,active,active
			b.TextColor3 = if active then kit.PAINT else kit.DIM
			b.BackgroundTransparency = if active then 0 else .6
		end
	end
	for i=1,#supplies+4 do
		local b = key(grid,"",(i-1)%2*229,(i-1)//2*54,221,46)
		b.Name="PackItem"..i
		b.Activated:Connect(function()
			selected = i
			refresh()
			if count>0 then focus(drops[1]) end
		end)
		buttons[i]=b
	end
	for i,label in {"DROP 1","DROP HALF","DROP ALL"} do
		local b = key(p,label,18+(i-1)*157,344,149,49)
		b.Activated:Connect(function()
			local slot = selected
			if not slot or not b.Active or count<1 or previous~=Interact.bag then return end
			local amount = if i==1 then 1 elseif i==2 then count//2 else count
			Net.Act:FireServer("discard",if slot<=4 then slot else supplies[slot-4],amount,previous.revision)
			selected = nil
			refresh()
			focus(buttons[slot])
		end)
		drops[i]=b
	end
	redraw = refresh
	refresh()
	focus(buttons[1])
end

local crew: {any} = {}
local crewButton: TextButton?
local packButton: TextButton?
local contents: Frame?
local scrolling: ScrollingFrame?
local cells: {any} = {}
local orders: {[string]:string} = {heel="FOLLOW",draw="DISTRACT",attack="ATTACK",stay="STAY",defend="DEFEND"}

local function line(parent: Instance,x: number,y: number,w: number,size: number)
	local t=kit.text(parent,size,kit.ROAD,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,21),
		TextXAlignment=Enum.TextXAlignment.Left,TextScaled=true})
	kit.make("UITextSizeConstraint",t,{MinTextSize=8,MaxTextSize=size})
	return t
end

local function meter(parent: Instance,y: number)
	local track=kit.make("Frame",parent,{Position=UDim2.fromOffset(311,y+7),Size=UDim2.fromOffset(84,8),
		BackgroundColor3=Color3.fromRGB(66,63,56),BorderSizePixel=0})
	local fill=kit.make("Frame",track,{BorderSizePixel=0})
	local number=line(parent,403,y,42,17)
	return function(hp: number,maximum: number)
		track.Visible,number.Visible=maximum>0,maximum>0
		local ratio=math.clamp(hp/math.max(1,maximum),0,1)
		fill.Size=UDim2.fromScale(ratio,1)
		fill.BackgroundColor3=if ratio<.4 then kit.RUST else kit.PAINT
		number.Text=tostring(hp)
	end
end

local function paint()
	if not scrolling then return end
	scrolling.CanvasSize=UDim2.fromOffset(0,#crew*85)
	for i,c in cells do
		local row=crew[i]
		c.card.Visible=row~=nil
		if not row then continue end
		c.name.Text,c.status.Text=row.name,row.status
		c.hp(row.hp,100)
		c.dog.Text=if row.dog=="" then "NO DOG" else row.dog.."   /   "..string.upper(row.breed).."   ·   "..(orders[row.order] or "")
		c.health(row.dogHp,row.max)
		c.home.Text=if row.home=="" then "" else "HOME    "..row.home
	end
end

local function showCrew()
	local p=page
	if not p or not contents or not crewButton or not packButton or #crew<2 then return end
	if not scrolling then
		local list=kit.make("ScrollingFrame",p,{Name="CrewList",Position=UDim2.fromOffset(18,62),Size=UDim2.fromOffset(464,340),
			BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=6,ScrollingDirection=Enum.ScrollingDirection.Y})
		scrolling=list
		for i=1,4 do
			local card=kit.make("Frame",list,{Name="Member"..i,Position=UDim2.fromOffset(0,(i-1)*85),
				Size=UDim2.fromOffset(453,80),BackgroundColor3=Color3.fromRGB(32,33,32),BorderSizePixel=0})
			local c={card=card,name=line(card,10,4,160,19),status=line(card,176,4,130,15),hp=meter(card,4),
				dog=line(card,10,30,294,16),health=meter(card,30),home=line(card,10,54,433,15)}
			c.status.TextColor3,c.dog.TextColor3,c.home.TextColor3=kit.RUST,kit.PAINT,kit.DIM
			cells[i]=c
		end
	end
	contents.Visible=false
	crewButton.BackgroundColor3,packButton.BackgroundColor3=kit.SIGN,Color3.fromRGB(32,33,32)
	scrolling.Visible=true
	paint()
	focus(crewButton)
end

local function showPack()
	if not contents or not packButton or not crewButton then return end
	if scrolling then scrolling.Visible=false end
	contents.Visible=true
	packButton.BackgroundColor3,crewButton.BackgroundColor3=kit.SIGN,Color3.fromRGB(32,33,32)
	focus(packButton)
end

local function roster(what: string, rows: any)
	if what~="roster" then return end
	crew=rows
	if crewButton then
		crewButton.Visible=#crew>=2
		if #crew<2 then showPack() else paint() end
	end
end

local function safe(): boolean
	return Body.alive and not Body.fallen and not Body.bed and not Caught.by and not Body.leash and Body.gripped<=0
end

function Pack.toggle()
	if page then Hud.shut("Pack") return end
	if Hud.menu or not Watch.up or not safe() or Interact.active then return end
	Watch.lower()
	local p = kit.sheet("Pack","",410)
	page = p
	local bag = key(p,"PACK",18,9,137,43)
	local team = key(p,"CREW",163,9,137,43)
	team.Visible = #crew>=2
	packButton,crewButton = bag,team
	bag.Activated:Connect(showPack)
	team.Activated:Connect(showCrew)
	local body = kit.make("Frame",p,{Name="Inventory",Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
	contents = body
	showPack()
	inventory(body)
end

function Pack.start()
	Net.listen(roster)
	local b=key(Hud.paper(),"PACK",0,0,115,48)
	b.Name,b.Visible,b.AnchorPoint="PackButton",false,Vector2.new(1,0)
	b.Position=UDim2.new(1,-65,0,56)
	b.BackgroundColor3,b.TextColor3=kit.SIGN,kit.PAINT
	b.Activated:Connect(Pack.toggle)
	open=b
	;(Hud.closed :: BindableEvent).Event:Connect(function(which)
		if which=="Pack" then
			page,redraw,previous=nil,nil,nil
			crewButton,packButton,scrolling,contents=nil,nil,nil,nil
			table.clear(cells)
		end
	end)
end

function Pack.step()
	if open then
		open.Visible=Watch.up and not Hud.menu and safe()
		open.Text=if Input.device=="pad" then "X   PACK" elseif Input.device=="keys" then "I   PACK" else "PACK"
	end
	if page and not safe() then Hud.shut("Pack") end
	if redraw and previous~=Interact.bag then redraw() end
end

return Pack
