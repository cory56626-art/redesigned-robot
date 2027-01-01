--!strict
-- Quiet drawn arrows. Nothing like a rifle: a creak, a whisper, a thud, and whatever you shot goes down without bringing the
-- whole road. Most arrows that miss or pass clean through can be pulled back out and used again.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage.Shared.Net)
local Guns = require(ReplicatedStorage.Shared.Guns)
local Moves = require(ReplicatedStorage.Shared.Moves)
local Brain = require(script.Parent.Brain)
local Build = require(script.Parent.Build)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Plates = require(ReplicatedStorage.Shared.Plates)
local Recorder = require(script.Parent.FlightRecorder)

local Archery = { flown = 0 } -- (how many have)
local Flight = require(ReplicatedStorage.Shared.ArrowFlight)
local KEEP_SECS = 150
local MAX_STUCK = 36

local nextShot: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local stuck: { { part: BasePart, at: number } } = {}
local rng = Random.new(9021)
local clock = 0

local function finite(v: Vector3): boolean
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z and math.abs(v.X) < 1e5 and math.abs(v.Y) < 1e5 and math.abs(v.Z) < 1e5
end

local function spawnStuck(pos: Vector3, dir: Vector3, ammo: string)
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
		m:SetAttribute("Item", ammo)
		if ammo=="blunts" then m.Color=Color3.fromRGB(177,126,72) end
		m:SetAttribute("Count", 1)
		CollectionService:AddTag(m, "Use")
		return m
	end)
	if ok and p then
		table.insert(stuck, { part = p, at = clock })
	end
end

local params = RaycastParams.new() -- what stops one
params.FilterType = Enum.RaycastFilterType.Exclude

-- Server ballistic trace along the same arc the client previews
local function trace(p: People.Person, origin: Vector3, dir: Vector3, draw: number, aim: Vector3?): (Vector3, boolean, boolean, Vector3)
	local launch = Flight.launch(dir, draw)
	local pos = origin
	local vel = launch
	local ignore: { Instance } = { p.model }
	local bodies = workspace:FindFirstChild("World") and (workspace :: any).World:FindFirstChild("Bodies")
	if bodies then
		table.insert(ignore, bodies)
	end
	local world = workspace:FindFirstChild("World")
	local dogs = world and world:FindFirstChild("Dogs")
	if dogs then table.insert(ignore,dogs) end
	-- what's lying about doesn't stop one, least of all the last one: they'll often be on just the same line
	local items = world and world:FindFirstChild("Items")
	if items then
		table.insert(ignore, items)
	end
	params.FilterDescendantsInstances = ignore
	for _ = 1, Flight.steps do
		local move, nextVel = Flight.advance(vel, Flight.step)
		local hit = workspace:Raycast(pos, move, params)
		local stop = if hit then hit.Position else pos+move
		if aim then
			local along = (aim-pos):Dot(move.Unit)
			if along >= 0 and along <= (stop-pos).Magnitude + .02 then
				local closest = pos+move.Unit*along
				if (aim-closest).Magnitude < .55 then return aim,false,true,move.Unit end
			end
		end
		if hit then return stop,true,false,move.Unit end
		pos,vel = stop,nextVel
	end
	return pos,false,false,vel.Unit
end

-- off: what threw it, if it wasn't a bow. Gunfire has seen to what was on it, and to the wear
function Archery.shoot(p: People.Person, origin: any, dir: any, draw: any, hitId: any, hitWhere: any, hitPos: any, requested: any, off: Guns.Gun?): (boolean, string?)
	if not p.alive or p.down then
		return false, nil
	end
	local target = if type(hitId) == "number" then Brain.all[hitId] else nil
	if target and target.companion then return false,nil end
	local heldItem, heldTool = People.held(p)
	if not heldTool or not heldItem.bow and not off then
		return false, nil
	end
	local due = Moves.due(nextShot[p.player] or 0, os.clock(), 0.42)
	if not due then
		return false, nil
	end
	if typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" or not finite(origin) or not finite(dir) or dir.Magnitude < 0.1 then
		return false, nil
	end
	if (origin - p.eye).Magnitude > 5 or not Brain.clear(p.eye, origin) then
		return false, nil
	end
	local power = if off then off.power or 1 else math.clamp(if type(draw) == "number" and draw == draw then draw else 0.5, 0.2, 1)
	local blunt = requested=="blunts"
	local ammo = if blunt then "blunts" else "arrows"
	if not off and not People.use(p, ammo, 1) then
		Net.Tell:FireClient(p.player, "note", "Out of arrows.")
		return false, nil
	end
	nextShot[p.player] = due
	Archery.flown += 1
	if heldTool.name=="backedbow" and (heldTool.load or 0)>1 then
		heldTool.load = (heldTool.load or 0)-1
		if heldTool.load==1 then Net.Tell:FireClient(p.player,"note","Sling frayed. Mend it at a bench.") end
	end

	-- Wear the bowstring down slightly per shot
	if not off then
		heldTool.wear = math.max(0, heldTool.wear - p.sk.wear / (heldItem.break_ or 55))
		if heldTool.wear <= 0 then
			p.slots[p.hand] = nil
			Net.Tell:FireClient(p.player, "broke", heldItem.name)
		end
		People.sendBag(p)
	end

	local unitDir = dir.Unit
	-- Quiet whisper compared with firearms (gunshots carry 250-450+ studs)
	Noise.emit(p.pos, if off then off.loud else 32 + 8 * power, 0.1, p.player, "swing")

	for _, q in People.list do
		if q ~= p and q.alive and (q.pos - p.pos).Magnitude < 160 then
			Net.Crew:FireClient(q.player, p.seat, "arrow", origin, unitDir, power)
		end
	end

	local where = if type(hitWhere) == "string" and (hitWhere == "head" or hitWhere == "chest" or hitWhere == "belly" or hitWhere == "armL" or hitWhere == "armR" or hitWhere == "legL" or hitWhere == "legR") then hitWhere else "chest"
	local aim: Vector3? = nil
	if target and not target.dead and typeof(hitPos) == "Vector3" and finite(hitPos) then
		local offset = hitPos - target.pos
		local radius = if target.kind == "wendigo" then 16 else 7.5
		if offset.Magnitude <= radius then aim = hitPos end
	end
	local landAt, surface, hitBody, tangent = trace(p, origin, unitDir, power, aim)
	local fate: string? = nil
	if target and hitBody then
		local base = if off then off.damage else (22 + 34 * power) * (heldItem.hurt or 1)
		local mult = if where == "head" then 2.2 elseif where == "chest" then 1.0 else 0.78
		local dmg = base * mult * p.sk.hurt
		if blunt then dmg *= if target.kind=="crusted" then .14 elseif target.kind=='goat' or target.kind=='dog' then 1.08 else .75 end
		local push = tangent * (if off then off.push else 6 + 8 * power)
		local impact = if off then off.impact else 0.55 + 0.45 * power
		-- what it's learnt to grow since (Lessons) turns an arrow like it turns a blade, and wears down just the same. What a
		-- crusted one was always covered in is as it was
		local plate, broke = nil :: string?, false
		if target.plates and (target.plates.bell or (target.known and target.kind ~= "crusted")) then
			plate = Plates.met(target.plates, where, unitDir, target.face, target.state == "down" or target.state == "rise")
			if plate then
				if blunt then dmg *= .18 end
				broke = plate ~= "bell" and Brain.crack(target, plate, dmg * (if Plates.scab(plate) then 0.55 else 0.4)) -- (all that does to a bell is ring it)
				dmg *= if Plates.scab(plate) then 0.5 else 0.3
			end
		end
		fate = Brain.struck(target, where, dmg, push, impact, p.player, "arrow")
		Net.Tell:FireAllClients("struck", target.id, where, push, math.clamp(0.5 + dmg / 110, 0.6, 1.4), fate, true, p.player, plate, broke)
		Noise.emit(landAt, 44, 0.15, p.player, "hit")
		Recorder.note(p.player, "arrow", string.format("%s %s %.0f %s", target.kind, where, dmg, fate or ""))
	end
	if surface then
		Noise.emit(landAt,40,.1,p.player,"hit")
		if blunt or rng:NextNumber() < .78 + p.sk.arrows then spawnStuck(landAt,tangent,ammo) end
	elseif fate == "dead" and (blunt or rng:NextNumber() < .65 + p.sk.arrows) then
		-- it goes down with them, and lies there; it isn't left hanging where they stood
		local floor = workspace:Raycast(landAt, Vector3.yAxis * -14, params)
		if floor then
			local flat = tangent * Vector3.new(1, 0, 1)
			spawnStuck(floor.Position + Vector3.yAxis * 0.1, (if flat.Magnitude > 0.05 then flat.Unit else Vector3.zAxis) - Vector3.yAxis * 0.05, ammo)
		else
			spawnStuck(landAt, tangent, ammo)
		end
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
