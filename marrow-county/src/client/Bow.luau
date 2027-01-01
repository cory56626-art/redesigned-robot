--!strict
-- Drawing and loosing a hand-strung bow. Hold to draw back (quiet creak of seasoned wood, arm tremor if you hold too long),
-- let go to loose a near-silent arrow that drops with gravity.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Learned = require(script.Parent.Learned)
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Aim = require(script.Parent.Aim)
local Input = require(script.Parent.Input)
local Caught = require(script.Parent.Caught)
local Items = require(Shared.Items)
local Herd = require(script.Parent.Herd)
local Interact = require(script.Parent.Interact)

type Flying = { part: BasePart, pos: Vector3, vel: Vector3, life: number }

local Quiver = require(script.Parent.Quiver)
local nocked = "arrows"
local Bow = {
	active = false,
	drawing = false,
	draw = 0,
	held = 0,
	said = Instance.new("BindableEvent"),
}

local Flight = require(Shared:WaitForChild("ArrowFlight"))
local drawSecs = .85
local TIRE_SECS = 2.8
local flying: { Flying } = {}
local props: Instance? = nil
local cooldown = 0

local function prop(name: string): BasePart?
	if not props then
		local kit = ReplicatedStorage:FindFirstChild("Kit")
		props = kit and kit:FindFirstChild("Props")
	end
	local src = props and props:FindFirstChild(name)
	if src and src:IsA("BasePart") then
		local p = src:Clone()
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		return p
	end
	return nil
end

-- What one goes past: whatever you do, and what's lying about, the last arrow included (Archery.trace has it the same)
local past = RaycastParams.new()
past.FilterType = Enum.RaycastFilterType.Exclude
past.IgnoreWater = true
local function openWay()
	local list = table.clone(Body.params.FilterDescendantsInstances)
	local items = (workspace :: any).World:FindFirstChild("Items")
	if items then
		table.insert(list, items)
	end
	past.FilterDescendantsInstances = list
end

local function spawnFlight(origin: Vector3, dir: Vector3, draw: number, hit: Vector3?)
	local p = prop("arrow")
	if not p then
		return
	end
	local vel = Flight.launch(dir, draw)
	p.CFrame = CFrame.lookAt(origin, origin + vel)
	p.Parent = workspace:FindFirstChild("Fx") or workspace
	local life = if hit then (hit-origin).Magnitude / vel.Magnitude else Flight.step*Flight.steps
	table.insert(flying, { part = p, pos = origin, vel = vel, life = life })
end

-- Client ballistic check against Herd targets and world geometry so hits feel sharp
local function traceShot(origin: Vector3, dir: Vector3, draw: number): (number?, string?, Vector3?)
	local pos = origin
	local vel = Flight.launch(dir,draw)
	openWay()
	for _ = 1, Flight.steps do
		local move, nextVel = Flight.advance(vel, Flight.step)
		local worldHit = workspace:Raycast(pos, move, past)
		local segEnd = if worldHit then worldHit.Position else pos + move
		local segLen = (segEnd - pos).Magnitude
		if segLen > 0.05 then
			local segDir = (segEnd - pos).Unit
			local hits = Herd.shot(pos, segDir, segLen)
			if hits and hits[1] then
				local h = hits[1]
				return h.id, h.where, h.at
			end
		end
		if worldHit then
			return nil, nil, worldHit.Position
		end
		pos = segEnd
		vel = nextVel
	end
	return nil, nil, nil
end

function Bow.bag(bag: any)
	local t = bag and bag.tools and bag.tools[bag.hand]
	local on = t ~= nil and Items.all[t.name] ~= nil and Items.all[t.name].bow == true
	Hands.slung = on and t.name=="backedbow" and (t.load or 0)>1
	drawSecs = if on and t.name == "backedbow" then .68 else .85
	if Bow.active and not on then
		Bow.cancel()
	end
	Bow.active = on
end

function Bow.cancel()
	if not Bow.drawing then
		return
	end
	Bow.drawing = false
	Bow.draw = 0
	Bow.held = 0
	Hands.bowGrip = nil
	Hands.bowPull = 0
end

function Bow.press()
	if not Bow.active or Bow.drawing or Hands.flare or cooldown > 0 then
		return
	end
	nocked = Quiver.pick(Interact.bag.counts)
	if (Interact.bag.counts[nocked] or 0) <= 0 then
		Bow.said:Fire("noarrows")
		return
	end
	Hands.blunt=nocked=="blunts"
	Bow.drawing = true
	Bow.draw = 0
	Bow.held = 0
	Ear.play("FloorCreak", nil, { vol = 0.25, pitch = 1.6 })
	Bow.said:Fire("bow")
end

local function interrupted(): boolean
	return not Bow.active or not Body.alive or Body.fallen or Body.bed ~= nil
		or Caught.by ~= nil or Body.ladder ~= nil or Body.climb ~= nil or Body.swimming
		or Interact.active ~= nil or Hands.flare ~= nil or not Input.enabled
end

function Bow.release()
	if not Bow.drawing then
		return
	end
	local power = Bow.draw
	Bow.cancel()
	if power < 0.22 or interrupted() then
		return
	end
	cooldown = 0.42
	local origin = Body.cf.Position
	local dir = Aim.shot(origin, Body.cf.LookVector, power, power)
	local hitId, hitWhere, hitPos = traceShot(origin, dir, power)
	spawnFlight(origin, dir, power, if hitId then hitPos else nil)
	Ear.play("WhooshLight", nil, { vol = 0.75, pitch = 1.4 })
	Ear.play("TwigSnap", nil, { vol = 0.22, pitch = 1.7 })
	Haptics.play("press", 0.5 + 0.5 * power)
	Body.heard(32 + 8 * power)
	Net.Act:FireServer("bow", origin, dir, power, hitId, hitWhere, hitPos, nocked)
end

-- One off something that isn't a bow, and does its own pulling (Gun)
function Bow.off(origin: Vector3, dir: Vector3, power: number, blunt: boolean)
	local hitId, hitWhere, hitPos = traceShot(origin, dir, power)
	spawnFlight(origin, dir, power, if hitId then hitPos else nil)
	local last = flying[#flying]
	if last and blunt then
		last.part.Color = Color3.fromRGB(177, 126, 72)
	end
	Net.Act:FireServer("loose", origin, dir, hitId, hitWhere, hitPos)
end

-- Show another player's arrow in flight
function Bow.other(origin: Vector3, dir: Vector3, draw: number)
	spawnFlight(origin, dir, draw, nil)
	Ear.play("WhooshLight", origin, { vol = 0.5, pitch = 1.35 })
end

function Bow.step(dt: number)
	if cooldown > 0 then
		cooldown = math.max(0, cooldown - dt)
	end
	if Bow.drawing then
		if interrupted() then
			Bow.cancel()
		else
			local before = Bow.draw
			Bow.draw = math.min(1, Bow.draw + dt / (drawSecs * Learned.sum.draw))
			Bow.held += dt
			if before < 1 and Bow.draw == 1 then Haptics.play("tap",.32) end
			local pull = Bow.draw
			local rise = math.min(1,pull*(if Hands.slung then 5 else 3))
			local tremor = math.clamp(Bow.held-TIRE_SECS,0,3)*.003
			local phase = Bow.held*6.5
			-- Cant the upper limb out to the right. Draw down and back to
			-- the shoulder, keeping the fingers below the line of sight.
			Hands.bowGrip = Body.cf * CFrame.new(.53-.09*rise,-.88+.26*rise,-1.85-.61*pull)
				* CFrame.Angles(.11+math.cos(phase*1.3)*tremor,-.25-math.sin(phase)*tremor,-.29)
			Hands.bowPull = pull
			Input.calm = 1-.27*rise
			if Bow.held > TIRE_SECS then
				Body.effort = math.min(1.2, Body.effort + dt*.06*(Hands.item.holds or 1))
			end
		end
	end
	if #flying > 0 then
		openWay()
	end
	for i = #flying, 1, -1 do
		local f = flying[i]
		f.life -= dt
		if f.life <= 0 or not f.part.Parent then
			if f.part.Parent then
				f.part:Destroy()
			end
			table.remove(flying, i)
		else
			local move, nextVel = Flight.advance(f.vel, dt)
			local hit = workspace:Raycast(f.pos, move, past)
			if hit then
				f.part.CFrame = CFrame.lookAt(hit.Position - f.vel.Unit * 0.4, hit.Position + f.vel.Unit * 0.5)
				f.life = math.min(f.life, 0.35)
			else
				f.pos += move
				f.vel = nextVel
				f.part.CFrame = CFrame.lookAt(f.pos, f.pos + f.vel)
			end
		end
	end
end

return Bow
