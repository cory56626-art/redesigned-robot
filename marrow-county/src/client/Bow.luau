--!strict
-- Drawing and loosing a hand-strung bow. Hold to draw back (quiet creak of seasoned wood, arm tremor if you hold too long),
-- let go to loose a near-silent arrow that drops with gravity.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Held = require(script.Parent.Held)
local Herd = require(script.Parent.Herd)
local Interact = require(script.Parent.Interact)

type Flying = { part: BasePart, pos: Vector3, vel: Vector3, life: number }

local Bow = {
	active = false,
	drawing = false,
	draw = 0,
	held = 0,
	said = Instance.new("BindableEvent"),
}

local Flight = require(Shared:WaitForChild("ArrowFlight"))
local DRAW_SECS = 0.85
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
	for _ = 1, Flight.steps do
		local move, nextVel = Flight.advance(vel, Flight.step)
		local worldHit = Body.cast(pos, move)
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
	local on = t ~= nil and t.name == "bow"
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
	Held.hide()
	Hands.letGo("bow")
end

function Bow.press()
	if not Bow.active or Bow.drawing or cooldown > 0 then
		return
	end
	if (Interact.bag.counts.arrows or 0) <= 0 then
		Bow.said:Fire("noarrows")
		return
	end
	Bow.drawing = true
	Bow.draw = 0
	Bow.held = 0
	Ear.play("FloorCreak", nil, { vol = 0.25, pitch = 1.6 })
	-- Nocked arrow visible in the drawing hand while pulling back
	Held.show("arrow", function()
		local grip = Hands.bowGrip or Body.cf * CFrame.new(.35,-.35,-1.6)
		local nock = grip * CFrame.new(-.096,.135,.57 + Bow.draw*1.03)
		return nock * CFrame.new(0,0,-1.18), nock * CFrame.new(-.12,-.07,.02)
	end, "pinch", 0.18, 4.0)
	Bow.said:Fire("bow")
end

function Bow.release()
	if not Bow.drawing then
		return
	end
	local power = Bow.draw
	local heldFor = Bow.held
	Bow.cancel()
	if power < 0.22 then
		return
	end
	cooldown = 0.42
	local origin = Body.cf.Position
	local sway = math.clamp(heldFor - TIRE_SECS, 0, 3) * 0.012
	local dir = Body.cf.LookVector
	if sway > 0 then
		local t = os.clock() * 6.5
		dir = (dir + Body.cf.RightVector * (math.sin(t) * sway) + Body.cf.UpVector * (math.cos(t * 1.3) * sway)).Unit
	end
	local hitId, hitWhere, hitPos = traceShot(origin, dir, power)
	spawnFlight(origin, dir, power, if hitId then hitPos else nil)
	Ear.play("WhooshLight", nil, { vol = 0.75, pitch = 1.4 })
	Ear.play("TwigSnap", nil, { vol = 0.22, pitch = 1.7 })
	Haptics.play("press", 0.5 + 0.5 * power)
	Body.heard(32 + 8 * power)
	Net.Act:FireServer("bow", origin, dir, power, hitId, hitWhere, hitPos)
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
		if not Bow.active or not Body.alive or Body.fallen then
			Bow.cancel()
		else
			Bow.draw = math.min(1, Bow.draw + dt / DRAW_SECS)
			Bow.held += dt
			local pull = Bow.draw
			local tremor = math.clamp(Bow.held-TIRE_SECS,0,3)*.012
			local phase = os.clock()*6.5
			local rise = math.min(1,pull*3)
			Hands.bowGrip = Body.cf * CFrame.new(.34-.12*rise,-.49+.26*rise,-1.62-.62*pull)
				* CFrame.Angles(math.cos(phase*1.3)*tremor,-math.sin(phase)*tremor,.21)
			Hands.bowPull = pull
			if Bow.held > TIRE_SECS then
				Body.effort = math.min(1.2, Body.effort + dt * 0.09)
				if Body.effort > 1.1 or Bow.held > 5.8 then
					Bow.release()
				end
			end
		end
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
			local hit = Body.cast(f.pos, move)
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
