--!strict
-- Local ink, paper and button feedback. Only the painted faces move, never
-- the input rectangles. A new gesture finishes the old one synchronously.
local Ear = require(script.Parent.Ear)
local Settings = require(script.Parent.Settings)
local Haptics = require(script.Parent.Haptics)
local Motion = {}
type Stroke = { age:number, seconds:number, draw:(number)->() }
local active: {[Instance]: Stroke} = {}

function Motion.stop(owner: Instance)
	local old=active[owner]
	if old then
		active[owner]=nil
		if owner.Parent then old.draw(1) end
	end
end

function Motion.play(owner: Instance, seconds: number, draw: (number)->())
	Motion.stop(owner)
	if not owner.Parent then return end
	active[owner]={age=0,seconds=seconds,draw=draw}
	draw(0)
end

function Motion.step(dt: number)
	for owner,a in active do
		if not owner.Parent then active[owner]=nil continue end
		a.age+=dt
		if a.age>=a.seconds then Motion.stop(owner) else a.draw(a.age/a.seconds) end
	end
end

local amber=Color3.fromRGB(252,219,152)
local rust=Color3.fromRGB(226,122,78)
function Motion.flash(label: TextLabel, good: boolean)
	Motion.stop(label)
	local ink=label.TextColor3
	Motion.play(label,.34,function(t)
		label.TextColor3=ink:Lerp(if good then amber else rust,1-t)
	end)
end

-- Use an inert face inside the live control. Text and selection stay on
-- the button itself for accessibility and for controller navigation.
function Motion.face(b: TextButton, mode: string, dx: number?, dy: number?, delay: number?)
	Motion.stop(b)
	if not b.Parent then return end
	local moving=Settings.motion>0
	if not moving and (mode=="row" or mode=="spread") then return end
	local tint,alpha,ink=b.BackgroundColor3,b.BackgroundTransparency,b.TextTransparency
	local clipped=b.ClipsDescendants
	if mode=="spread" then b.ClipsDescendants=false end
	local face=Instance.new("TextLabel")
	face.Name="Impression"
	face.BorderSizePixel=0
	face.AnchorPoint=Vector2.new(.5,.5)
	face.ZIndex=b.ZIndex+1
	face.FontFace,face.TextSize,face.TextScaled=b.FontFace,b.TextSize,b.TextScaled
	face.TextXAlignment,face.TextYAlignment=b.TextXAlignment,b.TextYAlignment
	face.TextWrapped=b.TextWrapped
	for _,x in b:GetChildren() do
		if x:IsA("UICorner") or x:IsA("UITextSizeConstraint") then x:Clone().Parent=face end
	end
	b.TextTransparency,b.BackgroundTransparency=1,1
	face.Parent=b
	local time=if mode=="glow" then .35 elseif mode=="row" or mode=="spread" then .19 else .135
	Motion.play(b,time,function(t)
		if t>=1 then
			if b.TextTransparency==1 then b.TextTransparency=ink end
			if b.BackgroundTransparency==1 then b.BackgroundTransparency=alpha end
			b.ClipsDescendants=clipped
			face:Destroy()
			return
		end
		local u=math.clamp((t-(delay or 0))/(1-(delay or 0)),0,1)
		local x,y,scale,shine=0,0,1,0
		local fade=0
		if mode=="row" or mode=="spread" then
			fade=(1-u)^3
			x,y=(dx or 0)*fade,(dy or 0)*fade
		elseif mode=="deny" then
			x=math.sin(t*math.pi*5)*6*(1-t)
			shine=.6*(1-t)
		elseif mode=="glow" then
			shine=.5*math.sin(math.pi*t)
		else
			scale=1-.05*math.sin(math.pi*math.min(1,t*1.25))+.012*math.sin(math.pi*math.max(0,t-.8)*5)
			shine=.27*(1-t)
		end
		if not moving then x,y,scale=0,0,1 end
		face.Position=UDim2.new(.5,x,.5,y)
		face.Size=UDim2.fromScale(scale,scale)
		face.Text,face.TextColor3=b.Text,b.TextColor3
		face.BackgroundColor3=tint:Lerp(if mode=="deny" then rust else amber,shine)
		face.BackgroundTransparency=alpha+(1-alpha)*fade
		face.TextTransparency=ink+(1-ink)*fade
	end)
end

function Motion.button(b: TextButton)
	b.Activated:Connect(function()
		if not b.Visible then return end
		Ear.play("Click",nil,{vol=.24,dry=true})
		Haptics.play("press",.65)
		Motion.face(b,"tap")
	end)
end

function Motion.deny(b: TextButton)
	Ear.play("Click",nil,{vol=.46,pitch=.58,dry=true})
	Motion.face(b,"deny")
end

return Motion
