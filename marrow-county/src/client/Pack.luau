--!strict
-- The watch opens a full sheet: what you've got (Kitbag draws that), what can be made of it, and who's with you. The county
-- keeps moving behind it.
local Shared = game:GetService("ReplicatedStorage").Shared
local Bolted = require(Shared.Bolted)
local Grades = require(Shared.Grades)
local Items = require(Shared.Items)
local Net = require(Shared.Net)
local Look = require(Shared.EquipmentLook)
local Guns = require(Shared.Guns)
local Skills = require(Shared.Skills)
local Way = require(Shared.Paths)
local Body = require(script.Parent.Body)
local Caught = require(script.Parent.Caught)
local Hud = require(script.Parent.Hud)
local Input = require(script.Parent.Input)
local Interact = require(script.Parent.Interact)
local Kitbag = require(script.Parent.Kitbag)
local Learned = require(script.Parent.Learned)
local Notebook = require(script.Parent.Notebook)
local PathTree = require(script.Parent.PathTree)
local Paths = require(script.Parent.Paths)
local SkillTree = require(script.Parent.SkillTree)
local Watch = require(script.Parent.Watch)

local Pack = {}
local kit = Hud.kit
local open: TextButton?
local page: Frame?
local draw: ((number) -> ())? -- what keeps the inside of it up to date
local redraw: (() -> ())?
local previous: any

local function key(parent: Instance, label: string, x: number,y: number,w: number,h: number): TextButton
	local b = kit.button(parent,label,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),TextScaled=true})
	kit.make("UITextSizeConstraint",b,{MinTextSize=7,MaxTextSize=18})
	return b
end

local function focus(b: TextButton?)
	if b and Input.device=="pad" then game:GetService("GuiService").SelectedObject=b end
end

local crew: {any} = {}
local crewButton: TextButton?
local packButton: TextButton?
local skillButton: TextButton?
local trades: Frame?
local learn: ((number) -> ())? -- and the same for what you're good at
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

local function lit(this: TextButton?)
	for _,b in {packButton,crewButton,skillButton} :: {any} do
		b.BackgroundColor3=if b==this then kit.SIGN else Color3.fromRGB(32,33,32)
		b.TextColor3=if b==this then kit.PAINT else kit.INK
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
	if trades then trades.Visible=false end
	lit(crewButton)
	scrolling.Visible=true
	paint()
	focus(crewButton)
end

local function showPack()
	if not contents or not packButton or not crewButton then return end
	if scrolling then scrolling.Visible=false end
	if trades then trades.Visible=false end
	contents.Visible=true
	lit(packButton)
	focus(packButton)
end

-- what you're good at. (And if you're on a path: that first, and your trades are one button away from it)
local about="" -- which of the two it is
local function showSkills(which: string?)
	local p=page
	if not p or not contents or not skillButton then return end
	if scrolling then scrolling.Visible=false end;
	(contents :: Frame).Visible=false
	local want=if Paths.on and which~="trades" then "path" else "trades"
	local on=trades
	if on and about~=want then
		on:Destroy()
		on,trades,learn=nil,nil,nil
	end
	local first: TextButton?=nil
	if not on then
		on=kit.make("Frame",p,{Name="Skills",Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
		trades,about=on,want
		if want=="path" then
			learn,first=PathTree.show(on,function() showSkills("trades") end)
		else
			learn=SkillTree.show(on)
			if Paths.on then
				-- (the way back)
				local b=kit.button(on,(Way.by[(Paths.known :: any).id] :: any).label,{Name="ToPath",Position=UDim2.fromOffset(389,56),Size=UDim2.fromOffset(94,26),TextSize=12,ZIndex=6,BackgroundColor3=kit.SIGN})
				b.Activated:Connect(function() showSkills() end)
			end
		end
	end
	(on :: Frame).Visible=true
	lit(skillButton)
	local mark=(skillButton :: TextButton):FindFirstChild("Mark")
	if mark then (mark :: Frame).Visible=false end
	focus(first or skillButton)
end

local function roster(what: string, rows: any)
	if what~="roster" then return end
	crew=rows
	if crewButton then
		crewButton.Visible=#crew>=2
		if #crew>=2 then paint() elseif scrolling and scrolling.Visible then showPack() end
	end
end

local function safe(): boolean
	return Body.alive and not Body.fallen and not Body.bed and not Caught.by and not Body.leash and Body.gripped<=0
end

-- Use the same full-size sheet and interruption rules as the pack. Looking
-- at a find never spends it or starts a job.
function Pack.inspect(slot: number)
	local t=Interact.bag.tools[slot]
	local item=t and Items.all[t.name]
	local g=item and item.gun
	if not g or not safe() or Interact.active then return end
	local p,close=kit.sheet("Pack","Condition",344)
	page=p
	local view=kit.make("ViewportFrame",p,{Name="Inspection",Position=UDim2.fromOffset(20,55),Size=UDim2.fromOffset(460,119),
		BackgroundTransparency=1,Ambient=Color3.fromRGB(166,156,141),LightColor=Color3.fromRGB(250,231,204),
		LightDirection=Vector3.new(.45,-1,-.3)})
	local camera=kit.make("Camera",view,{FieldOfView=34})
	view.CurrentCamera=camera
	local model=(game:GetService("ReplicatedStorage") :: any).Kit.Props[item.mesh]:Clone() :: BasePart
	model.CFrame=CFrame.Angles(.07,1.29,.04)
	model.Parent=view
	Look.finish(model,t.name)
	Look.trim(model,t.name,g.whole)
	Bolted.put(model,t.name,t.kit)
	camera.CFrame=CFrame.new(0,0,math.max(model.Size.Y*2.5,model.Size.Z*.72))
	local function lineAt(y: number,s: string,highlight: boolean)
		local l=kit.text(p,18,kit.ROAD,{Text=s,TextScaled=true,Position=UDim2.fromOffset(22,y),Size=UDim2.fromOffset(456,26),
			TextColor3=if highlight then kit.PAINT else kit.INK})
		kit.make("UITextSizeConstraint",l,{MinTextSize=8,MaxTextSize=if highlight then 19 else 16})
	end
	local live,_,jam=Guns.read(t.load)
	lineAt(181,Grades.label(t.name,t.kit).."    ·    "..math.round(100*t.wear).."%    ·    "..live.." / "..g.holds.." LOADED",true)
	if g.fault then
		lineAt(219,"CANNOT FIRE    /    BENCH UPGRADES   ·   REPAIR TRAY",true)
		lineAt(256,if g.fault=="worn" then "Restore to 65% with 2 scrap and 1 wire. Keep loaded rounds." else "Beyond repair. Only the mechanism can be saved.",false)
		lineAt(293,"Salvage gives 1 mechanism"..(if live>0 then " and "..live.." "..Items.all[g.ammo].label else "")..". Gun lost.",false)
	else
		lineAt(219,(if jam>0 then "JAMMED" elseif live>0 then "READY" else "EMPTY").."    /    "..Items.all[g.ammo].label,true)
		lineAt(256,if t.kit then Grades.says(t.kit) elseif t.name=="hedger" then "Handmade. One shell, then a long reload." elseif t.suppressed then "Suppressor fitted. A shot still carries." else "Factory made. Keep it clean to prevent jams.",false)
		lineAt(293,if t.wear>.85 then "Already clean." else "Strip and clean with one bandage at a workbench.",false)
	end
	previous=Interact.bag
	redraw=function() Hud.shut("Pack") end
	focus(close)
end

-- The same three along the top of this and of the notebook, so that they're one thing to turn the pages of
local function tabs(p: Frame, on: string): {[string]: TextButton}
	local out={}
	for i,name in {"PACK","CRAFT","SKILLS","CREW"} do
		local b=key(p,name,12+(i-1)*81,8,78,36)
		b.Name="Tab"..name
		b.BackgroundColor3=if name==on then kit.SIGN else Color3.fromRGB(32,33,32)
		b.TextColor3=if name==on then kit.PAINT else kit.INK
		out[name]=b
	end
	out.CREW.Visible=#crew>=2
	-- (something to settle on, or nobody's said who they were)
	kit.make("Frame",out.SKILLS,{Name="Mark",AnchorPoint=Vector2.new(.5,.5),Position=UDim2.new(1,-3,0,4),Size=UDim2.fromOffset(9,9),Rotation=45,
		BackgroundColor3=kit.RUST,BorderSizePixel=0,ZIndex=3,Visible=Skills.waiting(Learned.known)>0 or not Learned.known.was})
	return out
end

local function show(which: string?)
	local p,close=kit.sheet("Pack","",Kitbag.HIGH)
	p.BackgroundTransparency=.05
	close.Position,close.Size=UDim2.new(1,-12,0,8),UDim2.fromOffset(100,36)
	page = p
	local t=tabs(p,"PACK")
	packButton,crewButton,skillButton = t.PACK,t.CREW,t.SKILLS
	t.PACK.Activated:Connect(showPack)
	t.CREW.Activated:Connect(showCrew)
	t.CRAFT.Activated:Connect(function()
		Hud.shut("Pack")
		Notebook.toggle()
	end)
	local body = kit.make("Frame",p,{Name="Inventory",Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
	contents = body
	showPack()
	local first: TextButton
	draw,first = Kitbag.show(p,body,Pack.inspect)
	t.SKILLS.Activated:Connect(function() showSkills() end)
	if which=="CREW" then showCrew() elseif which=="SKILLS" then showSkills() else focus(first) end
end

function Pack.toggle()
	if page then Hud.shut("Pack") return end
	if Hud.menu or not Watch.up or not safe() or Interact.active then return end
	Watch.lower()
	show()
end

function Pack.start()
	Net.listen(roster)
	SkillTree.start()
	local b=key(Hud.paper(),"PACK",0,0,100,46)
	b.Name,b.Visible,b.AnchorPoint="PackButton",false,Vector2.new(1,1)
	b.BackgroundColor3,b.TextColor3=kit.SIGN,kit.PAINT
	b.Activated:Connect(Pack.toggle)
	open=b
	-- the notebook's got the same tabs along the top of it
	Notebook.tabs=function(p: Frame)
		local t=tabs(p,"CRAFT")
		for name,x in t do
			x.Activated:Connect(function()
				if name=="CRAFT" or not safe() then return end
				Hud.shut("Craft")
				show(name)
			end)
		end
	end
	;(Hud.closed :: BindableEvent).Event:Connect(function(which)
		if which=="Pack" then
			page,redraw,previous,draw=nil,nil,nil,nil
			crewButton,packButton,scrolling,contents=nil,nil,nil,nil
			skillButton,trades,learn=nil,nil,nil
			table.clear(cells)
		end
	end)
end

function Pack.step(dt: number?)
	if open then
		open.Visible=Watch.up and Watch.k>.5 and not Hud.menu and safe()
		open.Text=if Input.device=="pad" then "X   PACK" elseif Input.device=="keys" then "I   PACK" else "PACK"
		open.Size=UDim2.fromOffset(Hud.pack,if Hud.narrow then 38 else 41) -- (any taller and it's over what's in your pockets)
		open.Position=Hud.front -- (at the front of your tools. On the strap it was over what's in your pockets, and two of the tools)
	end
	if page and not safe() then Hud.shut("Pack") end
	if draw and contents and contents.Visible then draw(dt or .016) end
	if learn and trades and trades.Visible then learn(dt or .016) end
	if redraw and previous~=Interact.bag then redraw() end
end

return Pack
