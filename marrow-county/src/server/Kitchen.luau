--!strict
-- Gas stoves inside houses that still have a propane line outside. Cooking turns raw goat meat into something that keeps
-- you standing, but the burner hisses and meat spits, and anything listening outside knows a house isn't empty.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Craft = require(ReplicatedStorage.Shared.Craft)
local Items = require(ReplicatedStorage.Shared.Items)
local Net = require(ReplicatedStorage.Shared.Net)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)

type Burner = {
	by: People.Person, hot:string?, origin:Vector3, hp:number,
	light: PointLight?,
	flame: BasePart?,
	at: number,
	noiseAt: number,
}

local Kitchen = {}
local active: { [BasePart]: Burner } = {}
local clock = 0

local function extinguish(stove: BasePart)
	local b = active[stove]
	if not b then
		return
	end
	active[stove] = nil
	stove:SetAttribute("Cooking", nil)
	if b.light then
		b.light:Destroy()
	end
	if b.flame then
		b.flame:Destroy()
	end
end

local function ready(p:People.Person,hot:string?):string?
	if hot then
		local recipe=Craft.plan(hot,p.counts) :: Craft.HandJob
		return Craft.blocked(recipe,p.counts,true,p.slots,true)
	end
	if Items.have(p.counts,"meat")<1 then return "Nothing to cook." end
	if p.counts.cooked>=Items.limit("cooked",p.counts,{{name="meat",count=1}}) then return "Pocket full." end
	return nil
end

local function interrupted(b:Burner,stove:BasePart):boolean
	local p=b.by
	return not stove.Parent or not p.alive or p.down or not not p.caught
		or (p.pos-stove.Position).Magnitude>10
		or (b.hot ~= nil and ((p.pos-b.origin).Magnitude>1.5 or p.hp<b.hp))
end

Kitchen.stop=extinguish

-- Light or kill the burner while holding to cook
-- hot: what's being made on it, if it isn't dinner (Craft.HOT)
function Kitchen.burner(p: People.Person, stove: BasePart, on: boolean, hot:string?)
	if not stove.Parent or (stove:GetAttribute("Use") ~= "stove" and stove:GetAttribute("Use")~="campfire") then
		return
	end
	if not on then
		local b = active[stove]
		if b and b.by == p then
			extinguish(stove)
		end
		return
	end
	if not p.alive or p.down or p.caught or (p.pos - stove.Position).Magnitude > 10 then
		return
	end
	if active[stove] then
		if active[stove].by ~= p then Net.Tell:FireClient(p.player,"note","Somebody’s using that burner.") end
		return
	end
	local gas = (stove:GetAttribute("Gas") or 0) :: number
	if gas <= 0 then
		Net.Tell:FireClient(p.player, "note", "No gas on the line.")
		extinguish(stove)
		return
	end
	local why=ready(p,hot)
	if why then Net.Tell:FireClient(p.player,"note",why) return end
	extinguish(stove)
	if stove:GetAttribute("Use")=="campfire" then
		active[stove]={by=p,hot=hot,origin=p.pos,hp=p.hp,at=clock,noiseAt=math.huge}
		stove:SetAttribute("Cooking",true)
		return
	end
	local flame: BasePart? = nil
	local light: PointLight? = nil
	local ok, made = pcall(function()
		local ring = Instance.new("Part")
		ring.Name = "BurnerFlame"
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.08, 0.52, 0.52)
		ring.Material = Enum.Material.Neon
		ring.Color = Color3.fromRGB(95, 165, 255)
		ring.Transparency = 0.28
		ring.Anchored = true
		ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.CastShadow = false, false, false, false
		ring.CFrame = stove.CFrame * CFrame.new(0.45, stove.Size.Y * 0.5 + 0.04, 0.35) * CFrame.Angles(0, 0, math.pi / 2)
		ring.Parent = stove
		local pl = Instance.new("PointLight")
		pl.Range = 7
		pl.Brightness = 0.85
		pl.Color = Color3.fromRGB(115, 175, 255)
		pl.Parent = ring
		return ring, pl
	end)
	if ok and made then
		flame = made
		light = (made :: Instance):FindFirstChildOfClass("PointLight")
	end
	stove:SetAttribute("Cooking", true)
	active[stove] = { by = p, hot=hot, origin=p.pos, hp=p.hp, flame = flame, light = light, at = clock, noiseAt = clock + 1.4 }
	Noise.emit(stove.Position, 48, 0.2, p.player, "item")
end

-- Both processes reserve a burner, never ingredients. Recheck everything
-- before a single payment and close the session before sending a receipt.
function Kitchen.cook(p: People.Person, stove: BasePart): boolean
	local b=active[stove]
	if not b or b.by~=p or clock-b.at<(if b.hot then math.max(1.2,6*p.sk.secs) else 4.6) then return false end
	local gas=stove:GetAttribute("Gas") or 0
	if interrupted(b,stove) or gas<=0 or ready(p,b.hot) then
		extinguish(stove)
		return false
	end
	extinguish(stove)
	if b.hot then
		local recipe=Craft.plan(b.hot,p.counts) :: Craft.HandJob
		for _,c in recipe.cost do Items.spend(p.counts,c.name,c.count) end
	else
		Items.spend(p.counts,"meat",1)
	end
	local outdoors=stove:GetAttribute("Use")=="campfire"
	if not outdoors then stove:SetAttribute("Gas",gas-1) end
	local product=b.hot or "cooked"
	People.give(p,product,1)
	if not outdoors then Noise.emit(stove.Position,54,.35,p.player,"item") end
	if b.hot then
		People.learn(p,"hands",9)
		Net.Tell:FireClient(p.player,"made",product,"hand",1)
	else Net.Tell:FireClient(p.player,"took","cooked",1) end
	if not outdoors and gas==1 then Net.Tell:FireClient(p.player,"note","The tank outside runs dry.") end
	Recorder.note(p.player,if b.hot=="metal" then "smelt" elseif b.hot then b.hot else "cook",string.format("gas left %d",gas-1))
	return true
end

function Kitchen.step(dt: number)
	clock += dt
	for stove, b in active do
		if interrupted(b,stove) or clock - b.at > 15 then
			extinguish(stove)
		elseif b.light and clock < b.noiseAt then
			if b.flame then
				b.light.Brightness = .72 + .09*math.sin(21*clock)
				b.flame.Transparency = .35 + .08*math.cos(16*clock)
			end
		elseif clock >= b.noiseAt then
			b.noiseAt = clock + 1.6
			Noise.emit(stove.Position, 52, 0.3, b.by.player, "item")
		end
	end
end

return Kitchen
