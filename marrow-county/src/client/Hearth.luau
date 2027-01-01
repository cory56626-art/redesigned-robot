--!strict
-- A small fire, and the five things you can do by it before it gets dark.
local Collection=game:GetService("CollectionService")
local Gui=game:GetService("GuiService")
local UIS=game:GetService("UserInputService")
local Items=require(game:GetService("ReplicatedStorage").Shared.Items)
local Net=require(game:GetService("ReplicatedStorage").Shared.Net)
local Body=require(script.Parent.Body)
local Caught=require(script.Parent.Caught)
local Ear=require(script.Parent.Ear)
local Fieldwork=require(script.Parent.Fieldwork)
local Hud=require(script.Parent.Hud)
local Input=require(script.Parent.Input)
local Interact=require(script.Parent.Interact)
local Learned=require(script.Parent.Learned)
local Motion=require(script.Parent.MenuMotion)

local kit=Hud.kit
local Hearth={}
local pits:{[BasePart]:boolean}={}
local sound:{[BasePart]:Ear.Loop}={}
local nextListen=0
local selectAction:((number)->())?
local update:(()->())?
local clock=0
local asked:BasePart?

local function tend(pit:BasePart)
	local panel=kit.sheet("Hearth","By the fire",382)
	local time=kit.text(panel,21,kit.ROAD,{Position=UDim2.fromOffset(24,56),Size=UDim2.fromOffset(452,32),TextColor3=kit.PAINT})
	local buttons:{TextButton}={}
	local function choose(i:number)
		if not panel.Parent or not pit.Parent then return end
		local secs=pit:GetAttribute("Seconds") or 0
		local bag=Interact.bag.counts
		local metal,tar=i==2,i==5
		local hot:string?=if metal then "metal" elseif tar then "tar" else nil
		local reason=if i==3 then (if secs>300 then "Let a log burn down first." elseif Items.have(bag,"wood")<1 then "Need one wood." else nil)
			elseif secs<=0 then "Cold stones. Relight with one wood."
			elseif i==1 and Items.have(bag,"meat")<1 then "Bring raw goat meat."
			elseif metal and (Items.have(bag,"ore")<3 or Items.have(bag,"wood")<1) then "Need three ore and one wood."
			elseif tar and Items.have(bag,"wood")<4 then "Need four wood."
			elseif tar and (bag.tar or 0)>=Items.limit("tar",bag,{{name="wood",count=4}}) then "No room for another tin of it."
			elseif (i<=2 or tar) and pit:GetAttribute("Cooking") then "Someone is tending the fire."
			else nil
		if reason then Motion.deny(buttons[i]) time.Text=reason :: string return end
		Hud.shut("Hearth")
		if i==3 or i==4 then
			Net.Act:FireServer("fire",pit,if i==3 then "feed" else "out")
			local cue = if i==4 then "StepWater" elseif secs==0 then "FlareStrike" else "TapWood"
			Ear.play(cue,pit.Position,{vol=if i==4 then .44 else .5,plain=true,hush=true,far=24})
			return
		end
		local work=Fieldwork.action("hand",if metal then "metal" elseif tar then "tar" else "roast",pit.Position,
			if hot then math.max(1.2,6*Learned.sum.secs)+.12 else 5,function() Net.Act:FireServer("cook",pit) end,pit)
		work.verb,work.label=if metal then "SMELT" elseif tar then "COOK" else "ROAST",if metal then "SCRAP METAL" elseif tar then "TAR" else "GOAT MEAT"
		local stop,keep=work.stop,work.keep
		work.stop=function() Net.Act:FireServer("stove",pit,false) stop() end
		work.keep=function(dt:number) return (pit:GetAttribute("Seconds") or 0)>0 and keep(dt) end
		Net.Act:FireServer("stove",pit,true,hot)
		Interact.busy(work)
	end
	selectAction=choose
	for i=1,5 do
		local b=kit.button(panel,"",{Position=UDim2.fromOffset(24+(i-1)%2*232,101+((i-1)//2)*94),
			Size=UDim2.fromOffset(if i==5 then 452 else 220,if i==5 then 58 else 80),TextScaled=true,TextWrapped=true})
		kit.make("UITextSizeConstraint",b,{MinTextSize=9,MaxTextSize=19})
		b.Activated:Connect(function() choose(i) end)
		buttons[i]=b
	end
	local refresh=0
	local function draw()
		if not pit.Parent or not Body.alive or Body.fallen or Caught.by or (Body.feet-pit.Position).Magnitude>9 then
			Hud.shut("Hearth")
			return
		end
		if clock<refresh then return end
		refresh=clock+1
		local left=pit:GetAttribute("Seconds") or 0
		time.Text=if left>0 then string.format("%d:%02d   /   BURN TIME",left//60,left%60) else "COLD STONES"
		local words={"ROAST MEAT\n1 RAW MEAT","SMELT IRON\n3 ORE + 1 WOOD",
			if left>0 then "ADD WOOD\n+1 MINUTE" else "RELIGHT\n1 WOOD","PUT OUT","COOK TAR   /   4 WOOD"}
		for i,b in buttons do
			b.Text=(if Input.device=="keys" then i.."   " else "")..words[i]
			b.TextColor3=if i==3 or left>0 then kit.PAINT else kit.DIM
		end
	end
	update=draw
	draw()
	if Input.device=="pad" and panel.Parent then Gui.SelectedObject=buttons[if (pit:GetAttribute("Seconds") or 0)>0 then 1 else 3] end
end

function Hearth.start()
	-- Let Main handle the opening press before we give it a sheet to close.
	Interact.fire=function(pit:BasePart) asked=pit end
	local function register(p:Instance)
		if p:IsA("BasePart") then pits[p]=true end
	end
	Collection:GetInstanceAddedSignal("Campfire"):Connect(register)
	Collection:GetInstanceRemovedSignal("Campfire"):Connect(function(p) pits[p :: any]=nil end)
	for _,pit in Collection:GetTagged("Campfire") do register(pit) end
	;(Hud.closed :: BindableEvent).Event:Connect(function(name)
		if name=="Hearth" then selectAction,update=nil,nil end
	end)
	UIS.InputBegan:Connect(function(input,handled)
		local pick=selectAction
		if not pick or handled then return end
		local i=table.find({Enum.KeyCode.One,Enum.KeyCode.Two,Enum.KeyCode.Three,Enum.KeyCode.Four,Enum.KeyCode.Five},input.KeyCode)
		if i then pick(i) end
	end)
end

function Hearth.step(dt:number)
	clock+=dt
	local request=asked
	if request then
		asked=nil
		if request.Parent and Body.alive and not Body.fallen and not Caught.by and not Hud.menu then
			tend(request)
		end
	end
	if update then update() end
	-- A full set of voices in a fight can refuse a quiet fire. Try
	-- again once the fight passes, without retrying on every frame.
	local listen = clock >= nextListen
	if listen then nextListen = clock + 0.4 end
	for pit,hiss in sound do
		if not pits[pit] or not pit.Parent or (pit:GetAttribute("Seconds") or 0)==0 or (pit.Position-Body.feet).Magnitude>60 then
			hiss:stop(.32)
			sound[pit]=nil
		end
	end
	for pit in pits do
		if not pit.Parent or (pit:GetAttribute("Seconds") or 0)==0 or (pit.Position-Body.feet).Magnitude>75 then continue end
		local glow=pit:FindFirstChildOfClass("PointLight")
		if glow then glow.Brightness=1.65+.18*math.sin(clock*13)+.11*math.sin(clock*23) end
		if listen and not sound[pit] and (pit.Position-Body.feet).Magnitude < 55 then
			local hiss=Ear.loop("FlareBurn",pit,{vol=.34,pitch=.69,fade=.55,near=7,far=58,prio=3})
			if hiss.alive then sound[pit]=hiss end
		end
	end
end
return Hearth
