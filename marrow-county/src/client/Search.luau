--!strict
-- One of the search party (see Searchers, on the server): the torch it's still carrying, where that's pointing, and what
-- there is to hear of it. The torch is the same as your friends' torches, and so is the light. That's the whole trouble.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Hash = require(Shared:WaitForChild("Hash"))
local Items = require(Shared:WaitForChild("Items"))
local Rig = require(Shared:WaitForChild("Rig"))
local Surfaces = require(Shared:WaitForChild("Surfaces"))
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Glare = require(script.Parent.Glare)

export type Torch = {
	part: BasePart?, lamp: Part, beam: SpotLight, spill: PointLight, glare: Glare.Glare,
	on: boolean?, bright: number, glow: number, broke: boolean, -- on: nil till it's been told
	aim: Vector3, much: { number }, call: number, was: Vector3?,
}

local Search = {}

local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis
local min, max, exp = math.min, math.max, math.exp
-- (as in Others)
local TORCH = Rig.grasp("L", Vector3.zero, UP, -Vector3.zAxis, 0.07):Inverse()
local CURL = { 1.25, 0.6 }
local noticed: { [string]: number } = {}
local clock = 0

function Search.new(folder: Folder, face: Vector3): Torch
	local lamp = Instance.new("Part")
	lamp.Name = "Lamp"
	lamp.Size = Vector3.one * 0.1
	lamp.Transparency = 1
	lamp.Anchored = true
	lamp.CanCollide, lamp.CanQuery, lamp.CanTouch, lamp.AudioCanCollide, lamp.CastShadow = false, false, false, false, false
	local beam = Instance.new("SpotLight")
	beam.Angle, beam.Range, beam.Brightness, beam.Color, beam.Face, beam.Shadows = 50, 55, 0, Color3.fromRGB(255, 226, 176), Enum.NormalId.Front, false
	beam.Parent = lamp
	local spill = Instance.new("PointLight")
	spill.Range, spill.Brightness, spill.Color, spill.Shadows = 9, 0, Color3.fromRGB(255, 226, 186), false
	spill.Parent = lamp
	lamp.Parent = folder
	local part: BasePart? = nil
	local from = (ReplicatedStorage :: any).Kit.Props:FindFirstChild("torch")
	if from then
		local p = from:Clone() :: BasePart
		p.Name = "carried"
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.AudioCanCollide, p.CastShadow = false, false, false, false, false
		p.Parent = folder
		part = p
	end
	return { part = part, lamp = lamp, beam = beam, spill = spill, glare = Glare.new(lamp), on = nil, bright = 0, glow = 1, broke = false, aim = face, much = { 1, 0 }, call = 4 + math.random() * 10, was = nil }
end

-- Which way it's holding it, and how. Before it's posed. look: what it's looking at, if anything
function Search.grip(s: Torch, o: any, dt: number, look: Vector3?): ({ CFrame }?, { number }?, { number }?)
	local chest = o.w.pose.Chest
	local face = Vector3.new(math.sin(o.yaw), 0, math.cos(o.yaw))
	local lit = s.on ~= false
	-- it hasn't a hand to spare for it when it's running at you blind, or hitting you
	local up = lit and not o.down and not s.broke and o.mood ~= "attack" and o.mood ~= "bash"
	s.much[1] = if up then min(1, s.much[1] + dt * 3.5) else max(0, s.much[1] - dt * 5)
	if not chest then
		return nil, nil, nil
	end
	local a, b = Hash.wander(clock * 0.55, o.seed), Hash.wander(clock * 0.75, o.seed + 7)
	local want
	if look then
		want = (look - chest.Position).Unit
	else
		-- along the ground in front of it, one side and then the other
		local side = face:Cross(UP)
		local way = if o.stare then Vector3.new(math.sin(o.stare), 0, math.cos(o.stare)) else (face + side * (0.42 * a))
		want = (way.Unit - UP * (0.17 + 0.09 * b)).Unit
	end
	-- round to it, the short way, and quicker if it's you
	local k = 1 - exp(-dt * (if look then 11 else 4.5))
	local yaw = math.atan2(s.aim.X, s.aim.Z)
	yaw += ((math.atan2(want.X, want.Z) - yaw + math.pi) % (2 * math.pi) - math.pi) * k
	local up_ = s.aim.Y + (want.Y - s.aim.Y) * k
	local out = math.sqrt(max(0, 1 - up_ * up_))
	s.aim = Vector3.new(math.sin(yaw) * out, up_, math.cos(yaw) * out)
	if s.much[1] <= 0 then
		return nil, nil, CURL
	end
	local flat = s.aim * FLAT
	flat = if flat.Magnitude > 0.05 then flat.Unit else face
	local right = flat:Cross(UP)
	local at = chest.Position + flat * 1.22 - right * 0.5 + UP * (0.02 + 0.05 * b)
	local hand = Rig.grasp("L", at, s.aim, flat * 0.3 - right * 0.9 - UP * 0.15, 0.07)
	return { hand, hand }, s.much, CURL
end

local function lights(s: Torch, o: any, dt: number)
	local on = s.on ~= false and not s.broke
	if not on and not s.broke and not o.dead and o.dist < 90 and (o.mood == "curious" or o.mood == "hunt") then
		noticed.snuffed = clock -- (and not when it's only doing what your own light did)
	end
	if o.dead and s.glow > 0 then
		s.glow = max(0, s.glow - dt / 7) -- the battery goes with it
	end
	local want = if not on then 0 elseif o.dead and math.noise(clock * 9, o.seed * 0.37) > 0.12 then 0.25 * s.glow else s.glow
	-- (a filament takes a moment to go out)
	s.bright = if want > s.bright then min(want, s.bright + dt * 14) else max(want, s.bright - dt * 9)
	s.beam.Brightness, s.spill.Brightness = 3 * s.bright, 0.3 * s.bright
	Glare.step(s.glare, s.lamp, s.bright, Ear.pos)
end

-- Once it's posed: the torch goes where its hand's gone
function Search.hold(s: Torch, o: any, dt: number)
	local ix = o.w.rig.index
	local torch = o.w.rig.world[ix.HandL] * TORCH
	if s.part then
		s.part.CFrame = torch * Items.offset(Items.all.torch, s.part.Size.Y)
	end
	s.lamp.CFrame = CFrame.lookAlong((torch * CFrame.new(0, 0.66, 0)).Position, torch.YVector)
	lights(s, o, dt)
end

-- Too far off to be worth drawing. Its light isn't
function Search.far(s: Torch, o: any, dt: number)
	local face = Vector3.new(math.sin(o.yaw), 0, math.cos(o.yaw))
	local _ = Search.grip(s, { w = { pose = { Chest = CFrame.new(o.pos + UP * 4.6) } }, yaw = o.yaw, seed = o.seed, stare = o.stare, mood = o.mood, down = o.down }, dt, nil)
	s.lamp.CFrame = CFrame.lookAlong(o.pos + UP * 4.6 + face * 1.6, s.aim)
	lights(s, o, dt)
end

function Search.show(s: Torch, shown: boolean)
	if s.part then
		s.part.Transparency = if shown then 0 else 1
	end
end

-- Whether its light's on, as of now. You're told every time: it's the only warning there is
function Search.lit(s: Torch, o: any, on: boolean)
	local was = s.on
	if was == on then
		return
	end
	s.on = on
	if was == nil or s.broke or o.dead then
		return
	end
	Ear.play(if on then "TorchOn" else "TorchOff", s.lamp.Position)

end

function Search.smash(s: Torch)
	if s.broke then
		return
	end
	s.broke = true
	Ear.play("HitGlass", s.lamp.Position, { vol = 0.5, pitch = 1.5 })
	Fx.sparks(s.lamp.Position, s.lamp.CFrame.LookVector, 0.7)
	Fx.impact(s.lamp.Position, s.lamp.CFrame.LookVector, Surfaces.all.glass, 0.4)
	noticed.blinded = clock
end

function Search.step(dt: number)
	clock += dt
end

-- What it says while it's looking. Not when it's close: it'd be no good to it if you could see who'd said it
function Search.call(s: Torch, o: any, dt: number)
	s.call -= dt
	if s.call > 0 then
		return
	end
	s.call = 16 + math.random() * 20
	if o.dead or o.down or s.on == false or s.broke or o.mood ~= "idle" or o.dist < 24 or o.dist > 210 then
		return
	end
	Ear.play("SearcherCall", o.pos + UP * 5.4, { pitch = 0.97 + 0.06 * (o.seed % 13) / 13 })
end


function Search.gone(s: Torch)
	if s.part then
		s.part:Destroy()
	end
	s.lamp:Destroy()
	Glare.gone(s.glare)
end

function Search.tips(): { string }
	local list = {}
	for name, at in noticed do
		if clock - at < 1.5 then
			table.insert(list, name)
		end
	end
	return list
end

return Search
