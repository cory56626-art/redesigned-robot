--!strict
-- Quiet drawn arrows. Nothing like a rifle: a creak, a whisper, a thud, and whatever you shot goes down without bringing the
-- whole road. Most arrows that miss or pass clean through can be pulled back out and used again.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage.Shared.Net)
local Brain = require(script.Parent.Brain)
local Build = require(script.Parent.Build)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)

local Archery = {}
local GRAVITY = -38
local KEEP_SECS = 150
local MAX_STUCK = 36

local lastShot: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local stuck: { { part: BasePart, at: number } } = {}
local rng = Random.new(9021)
local clock = 0

local function finite(v: Vector3): boolean
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z and math.abs(v.X) < 1e5 and math.abs(v.Y) < 1e5 and math.abs(v.Z) < 1e5
end

local function spawnStuck(pos: Vector3, dir: Vector3)
	if #stuck >= MAX_STUCK then
		local old = table.remove(stuck, 1)
		if old and old.part.Parent then
			old.part:Destroy()
		end
	end
	local world = workspace:FindFirstChild("World")
	local items = world and world:FindFirstChild("Items")
	if not items then
		return
	end
	local ok, p = pcall(function()
		local cf = CFrame.lookAt(pos - dir * 0.45, pos + dir * 0.6)
		local m = Build.prop("arrow", cf, 1, items)
		m.CFrame = cf
		m.CanQuery = true
		m.CanCollide = false
		m.CastShadow = false
		m:SetAttribute("Use", "take")
		m:SetAttribute("Item", "arrows")
		m:SetAttribute("Count", 1)
		CollectionService:AddTag(m, "Use")
		return m
	end)
	if ok and p then
		table.insert(stuck, { part = p, at = clock })
	end
end

-- Server ballistic trace along the same arc the client previews
local function trace(p: People.Person, origin: Vector3, dir: Vector3, draw: number): (Vector3, boolean)
	local speed = 115 + 75 * draw
	local pos = origin
	local vel = dir * speed
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { p.model }
	local bodies = workspace:FindFirstChild("World") and (workspace :: any).World:FindFirstChild("Bodies")
	if bodies then
		table.insert(ignore, bodies)
	end
	params.FilterDescendantsInstances = ignore
	local step = 0.04
	for _ = 1, 45 do
		local nextVel = vel + Vector3.new(0, GRAVITY * step, 0)
		local move = (vel + nextVel) * (0.5 * step)
		local hit = workspace:Raycast(pos, move, params)
		if hit then
			return hit.Position, true
		end
		pos += move
		vel = nextVel
	end
	return pos, false
end

function Archery.shoot(p: People.Person, origin: any, dir: any, draw: any, hitId: any, hitWhere: any, hitPos: any): (boolean, string?)
	if not p.alive or p.down then
		return false, nil
	end
	local heldItem, heldTool = People.held(p)
	if not heldTool or heldItem.name ~= "bow" then
		return false, nil
	end
	local now = os.clock()
	if now - (lastShot[p.player] or 0) < 0.42 then
		return false, nil
	end
	if typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" or not finite(origin) or not finite(dir) or dir.Magnitude < 0.1 then
		return false, nil
	end
	if (origin - p.eye).Magnitude > 8 then
		return false, nil
	end
	local power = math.clamp(if type(draw) == "number" and draw == draw then draw else 0.5, 0.2, 1)
	if not People.use(p, "arrows", 1) then
		Net.Tell:FireClient(p.player, "note", "Out of arrows.")
		return false, nil
	end
	lastShot[p.player] = now

	-- Wear the bowstring down slightly per shot
	heldTool.wear = math.max(0, heldTool.wear - 1 / (heldItem.break_ or 55))
	if heldTool.wear <= 0 then
		p.slots[p.hand] = nil
		Net.Tell:FireClient(p.player, "broke", "bow")
	end
	People.sendBag(p)

	local unitDir = dir.Unit
	-- Quiet whisper compared with firearms (gunshots carry 250-450+ studs)
	Noise.emit(p.pos, 32 + 8 * power, 0.1, p.player, "swing")

	for _, q in People.list do
		if q ~= p and q.alive and (q.pos - p.pos).Magnitude < 160 then
			Net.Crew:FireClient(q.player, p.seat, "arrow", origin, unitDir, power)
		end
	end

	local target = if type(hitId) == "number" then Brain.all[hitId] else nil
	local where = if type(hitWhere) == "string" and (hitWhere == "head" or hitWhere == "chest" or hitWhere == "belly" or hitWhere == "armL" or hitWhere == "armR" or hitWhere == "legL" or hitWhere == "legR") then hitWhere else "chest"
	local landAt: Vector3? = nil
	local hitBody = false
	local fate: string? = nil

	if target and not target.dead and typeof(hitPos) == "Vector3" and finite(hitPos) then
		local dist = (hitPos - origin).Magnitude
		local toHit = hitPos - origin
		local aimDot = if dist > 0.1 then toHit.Unit:Dot(unitDir) else 1
		local nearTarget = (hitPos - target.pos).Magnitude <= 9.5
		local maxDist = (115 + 75 * power) * 1.9
		if dist <= maxDist and nearTarget and aimDot > 0.72 then
			hitBody = true
			landAt = hitPos
			local base = 22 + 34 * power
			local mult = if where == "head" then 2.2 elseif where == "chest" then 1.0 else 0.78
			local dmg = base * mult
			local push = unitDir * (6 + 8 * power)
			local impact = 0.55 + 0.45 * power
			fate = Brain.struck(target, where, dmg, push, impact, p.player, "arrow")
			Noise.emit(hitPos, 44, 0.15, p.player, "hit")
			Recorder.note(p.player, "arrow", string.format("%s %s %.0f %s", target.kind, where, dmg, fate or ""))
		end
	end

	if not hitBody then
		local worldPos, didHit = trace(p, origin, unitDir, power)
		landAt = worldPos
		if didHit then
			Noise.emit(worldPos, 40, 0.1, p.player, "hit")
			if rng:NextNumber() < 0.78 then
				spawnStuck(worldPos, unitDir)
			end
		end
	elseif fate == "dead" and landAt and rng:NextNumber() < 0.65 then
		spawnStuck(landAt, unitDir)
	end

	return hitBody, fate
end

function Archery.step(dt: number)
	clock += dt
	for i = #stuck, 1, -1 do
		local s = stuck[i]
		if not s.part.Parent or clock - s.at > KEEP_SECS then
			if s.part.Parent then
				s.part:Destroy()
			end
			table.remove(stuck, i)
		end
	end
end

return Archery
