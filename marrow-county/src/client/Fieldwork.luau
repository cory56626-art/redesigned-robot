--!strict
-- Two hands on the work. Drive the props from the *solved* wrists, so the
-- bundle stays in the palm as the player leans in or turns to look around.
local RS = game:GetService("ReplicatedStorage")
local Craft = require(RS.Shared.Craft)
local Items = require(RS.Shared.Items)
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Input = require(script.Parent.Input)

local Fieldwork = {}
local A = CFrame.Angles
local function ease(x: number): number
	x = math.clamp(x,0,1)
	return x*x*(3-2*x)
end

type Piece = { part: BasePart, side: string, rel: CFrame, show: boolean, parent: Piece?, offset: CFrame? }
local pieces: { Piece } = {}

local function piece(name: string, side: string): Piece
	local p = (RS :: any).Kit.Props[name]:Clone() :: BasePart
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	local item: Piece = { part = p, side = side, rel = CFrame.identity, show = false }
	table.insert(pieces,item)
	return item
end

function Fieldwork.step()
	for _, x in pieces do
		if x.parent then
			x.part.CFrame = x.parent.part.CFrame * (x.offset :: CFrame)
		elseif x.show and Hands.visible then
			x.part.CFrame = Hands.wrist(x.side) * x.rel
			if not x.part.Parent then x.part.Parent = workspace:FindFirstChild("Fx") or workspace end
		else
			x.part.Parent = nil
		end
	end
end

-- The same lifecycle as the bench. Releasing the button, moving away or
-- being caught all put everything down before the server awards anything.
-- The low rush of the draught and the higher spit of fat on hot iron.
-- Follow the action so the sound ends equally fast on finish or cancel.
function Fieldwork.heat(at: Vector3, smelt: boolean): Ear.Loop
	return Ear.loop("FlareBurn", at, {
		vol = if smelt then 0.37 else 0.32, pitch = if smelt then 0.91 else 1.42,
		near = 6, far = 23, fade = 0.72, prio = 4,
	})
end

local gatherSound: { [string]: string } = {
	rags = "Tear", fibre = "StepLeaves", moss = "StepMud", stick = "TapWood", stone = "TapStone",
}

function Fieldwork.action(kind: string, name: string, at: Vector3, secs: number, finish: () -> (), source: BasePart?, knife: boolean?)
	local gather, cut = kind == "gather", kind == "butcher"
	local chip = name == "pebbles"
	local tin = name == "tripline"
	local split = name=="campfire" or name=="nails" or chip or name == "plank" or name == "sticks" or name == "haft"
	local plant = name == "wovenpack" or name == "fibre" or name == "cord" or name == "plantbandage" or name == "poultice" or name == "moss"
	local hot = kind == "hand" and (name == "roast" or Craft.HOT[name])
	local hiss: Ear.Loop? = nil
	local stroke = if gather then gatherSound[name] or "Pickup"
		elseif cut then "HitFlesh"
		elseif chip or name == "campfire" then "TapStone"
		elseif name == "nails" or kind == "salvage" then "TapMetal"
		elseif tin then "Rattle"
		elseif split then "TapWood"
		elseif plant then "RopePull"
		else "Cloth"
	-- Moss comes away with a wet pull. The soft moss footfall loses
	-- almost all its weight on a phone, while iron carries easily.
	local volume = if cut or stroke == "TapStone" or stroke == "TapMetal" then 0.36
		elseif name == "rags" then 0.83 elseif name == "moss" then 0.7 else 0.52
	local t, beat, last = 0, 0, -1
	local tool = Hands.name
	local hidden: number? = nil
	local strokes = if cut then (if knife then 4 else 3) elseif gather then (if plant then 2 else 1) else math.ceil(secs/.62)
	local function clear()
		if hiss then hiss:stop(0.35) hiss = nil end
		if source and source.Parent and hidden then source.LocalTransparencyModifier = hidden end
		Hands.letGo("field")
		Hands.benched, Hands.bend = false, nil
		for _, x in pieces do x.part:Destroy() end
		table.clear(pieces)
	end
	local function start()
		tool = Hands.name
		Hands.benched = true
		if source then Hands.bend = { deep = if cut then 1.35 else 1.05, at = at } end
		local base = if name=="roast" then "meat_raw" elseif name=="metal" then (if kind=="salvage" then "metal" else "ore") elseif name=="tar" then "wood" elseif name=="nails" then "metal" elseif cut then "meat_raw" elseif name == "moss" then "fibre" elseif gather then name elseif plant then "fibre"
			elseif chip then "stone" elseif tin then (if kind == "hang" then "tripline" else "emptytin")
			elseif split then "wood" elseif name=="arrows" or name=="blunts" then "arrow" else "stick"
		local left = piece(base, "L")
		if name == "moss" or name == "poultice" then left.part.Color = Color3.fromRGB(103,137,60) end
		local blade = if cut and knife then piece(if Hands.item.blade > 15 and not Hands.item.made then Hands.item.mesh or "knife" else "knife", "R") else nil
		local stone = name=="campfire" or chip or name == "mallet" or name == "stonespear" or name == "stoneaxe" or name == "pickaxe"
		local head = if name=="nails" then piece("hammer","R") elseif stone then piece("stone","R") elseif tin then piece("cord","R") else nil
		local job = if kind == "hand" and not source then Craft.plan(name,{}) else nil
		local result = if job then piece(Items.all[job.gives].mesh :: string, "L") else nil
		if result and result.part.Size.Magnitude > 4 then result.part.Size *= 3.6 / result.part.Size.Magnitude end
		if result and job and Items.all[job.gives].made then
			for _, x in Craft.dress(result.part,job.gives,4,(RS :: any).Kit.Props) do
				-- Child parts need their own pose when the handle moves.
				table.insert(pieces,{part=x.part,side="L",rel=x.at,show=false,parent=result,offset=x.at})
			end
		end
		if blade and blade.part.Size.Magnitude > 2.1 then blade.part.Size *= 2.1 / blade.part.Size.Magnitude end
		if head then head.part.Size *= .56 end
		if hot then hiss = Fieldwork.heat(at, name ~= "roast") end
		for _, side in {"L","R"} do
			local l = side == "L"
			Hands.reach(side,"field",function()
				local cam = Body.cf
				local pull = ease((t-.3)/.46)
				local lift = ease((t-.74)/.2)
				local pocket = ease((t-.91)/.09)
				local wave = math.sin(beat*math.pi*2)
				local press = math.sin(beat*math.pi)^2
				local x,y,z,turn
				if cut then
					-- Brace the carcass, draw the edge back through the joint,
					-- lift the cut away with the opposite hand.
					x = if l then -.31-.16*lift-.055*press else .35-.32*press+.26*lift
					y = -.78 + (if l then .45*lift+.065*press else -.11*press+.14*lift)
					z = -1.84 + (if l then .42*lift-.09*wave else .21*wave)
					turn = if l then -.28-.12*wave else .72+.28*wave
				elseif gather then
					x = if l then -.26-.18*pull else .32-.25*press+.3*pull
					y = -.86 + .43*pull + (if l then .04 else -.09*press)
					z = -2.04+.62*pull+(if l then 0 else .13*wave)
					turn = if l then -.46+.3*pull else .45-.24*wave
				else
					-- Anchor one end and twist, bind or split with the right.
					x = if l then -.37+.05*wave else .24+.22*wave
					y = -.59+(if l then .06*press else (if split then .46 else .14)*(1-press))
					z = -1.65+(if l then .1*lift else .14*wave)
					turn = if l then -.18+.12*wave else .28+.38*wave
				end
				local grip = cam * CFrame.new(x,y-.81*pocket,z+.42*pocket) * A(0,.12*wave,turn)
				local wrist = Hands.grasp(side,grip.Position,grip.UpVector,grip.LookVector,.04)
				if l then
					local yaw = if base == "stick" or base == "wood" then .2 else 0
					left.rel = wrist:ToObjectSpace(grip * A(.12,yaw,0))
					left.show = if cut then t>.78 and source and not source:GetAttribute("Tainted") or false
						elseif gather then t>.32 else t<.77
					if result then
						result.show = t>=.77
						local long = result.part.Size.Y > result.part.Size.X
						result.rel = wrist:ToObjectSpace(grip * A(.12,.65,if long then -.65 else .2))
					end
				elseif blade then
					blade.rel = wrist:ToObjectSpace(grip * CFrame.new(-.13,.06,-.08) * A(-.9,0,.52))
					blade.show = t>.09 and t<.86
				elseif head then
					head.rel, head.show = wrist:ToObjectSpace(grip), t<.77
				end
				return wrist
			end, if l or blade or head then "grip" else "pinch", .19, secs+.3)
		end
	end
	local function keep(dt: number): boolean
		if Body.fallen or Body.ladder or Body.climb or Hands.swing or Hands.name ~= tool or Input.move.Magnitude > .55 or not Input.enabled then return false end
		if source and (not source.Parent or source:GetAttribute("Searched") or (source.Position-Body.cf.Position).Magnitude > 10) then return false end
		t = math.min(1,t+dt/secs)
		if gather and source and not hidden and t > .32 then
			hidden = source.LocalTransparencyModifier
			source.LocalTransparencyModifier = 1
		end
		local phase = math.clamp((t-.1)/.68,0,1)*strokes
		beat = phase%1
		if phase%1 >= .45 and math.floor(phase) ~= last then
			last = math.floor(phase)
			if hot then
				if last % 3 == 1 then
					Ear.play(if name == "roast" then "Plip" else "TapMetal", nil, { vol = 0.26, pitch = 1.3, plain = true })
				end
			elseif gather or last % 2 == 0 or (not plant and stroke ~= "Cloth") then
				local pitch = if name == "moss" then 1.16 else 0.9 + 0.08 * (last % 3)
				Ear.play(stroke, nil, { vol = volume, pitch = pitch, plain = true })
			end
			Haptics.play("tap",if split then .56 else .28)
		end
		return true
	end
	return {key=kind,verb="",label="",at=at,score=0,hold=secs,start=start,keep=keep,stop=clear,
		done=function() clear() finish() end}
end
return Fieldwork
