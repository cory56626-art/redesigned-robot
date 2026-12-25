--!strict
-- Wild and tamed dogs in Marrow County. Wild packs roam the woods, defend themselves from loud or close threats, and are
-- hunted by infected. Crouch in slowly and offer goat meat to earn one's trust. Tamed dogs can be named, cared for, ordered
-- (heel, stay, draw off, attack), and are ignored by infected unless they bark, draw attention, or bite first.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Shared = ReplicatedStorage.Shared
local Dog = require(Shared.Dog)
local Items = require(Shared.Items)
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Brain = require(script.Parent.Brain)
local Director = require(script.Parent.Director)
local Footing = require(script.Parent.Footing)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local Save = require(script.Parent.Save)

export type SavedDog = {
	uid: string, name: string, breed: string, coat: string, seed: number,
	trust: number, scar: number, hp: number, active: boolean?,
}
export type Pack = {
	id: number, dogs: { DogRec }, many: number,
	home: Vector3, at: Vector3, till: number,
}
export type DogRec = {
	w: Brain.Infected, uid: string, pack: Pack?,
	wild: boolean, owner: Player?, ownerId: number,
	name: string, breed: string, coat: string, seed: number,
	trust: number, tame: number, scar: number,
	hp: number, maxHp: number, hpCap: number, stats: Dog.Stats,
	order: string, orderAt: Vector3?, orderTill: number,
	targetId: number?, noticedUntil: number,
	nextBite: number, nextBark: number, calmAt: number,
	warn: number, repath: number, fedAt: number, petAt: number,
	woundClock: number, lowHpClock: number,
	anchor: BasePart?, syncAt: number,
}

type Chase = { dog: DogRec, t: number, repath: number, near: number, rush: boolean }

local Dogs = {
	all = {} :: { [number]: DogRec }, -- keyed by Brain.Infected.id
	packs = {} :: { Pack },
	kennel = {} :: { [Player]: { SavedDog } }, -- up to 3 saved dogs per player
	active = {} :: { [Player]: DogRec }, -- at most 1 active following dog per player
	nextHunt = 0,
	allowUnfilteredForTest = false,
}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local PACK_HOMES: { { at: Vector3, many: number } } = {
	{ at = Vector3.new(-155, 0, 120), many = 2 }, -- west pinewoods
	{ at = Vector3.new(-110, 0, 310), many = 3 }, -- south forest off the creek
	{ at = Vector3.new(180, 0, 325), many = 2 }, -- east woods past town
	{ at = Vector3.new(-215, 0, -35), many = 2 }, -- northwest timberline
}
local HUNGRY: { [string]: number } = { fresh = 1, resident = 0.85, crusted = 0.45 }
local MAX_SAVED = 3
local BITE_REACH = 4.2
local HEAL_LICK = 0.35 -- HP per second while licking untreated wounds
local rng = Random.new()
local clock, tick, serial = 0, 0, 0
local spawned = false
local anchorFolder: Folder? = nil
local prevChase: ((Brain.Infected, number) -> boolean)? = nil

local function flat(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

local function unit(v: Vector3, or_: Vector3): Vector3
	local f = v * FLAT
	return if f.Magnitude > 0.05 then f.Unit else or_
end

local function round2(x: number): number
	return math.round(x * 100) / 100
end

local function twoVec(a: Vector3, b: Vector3): Vector3
	return unit(a - b, Vector3.new(math.cos(clock), 0, math.sin(clock)))
end

local function folder(): Folder?
	if anchorFolder and anchorFolder.Parent then
		return anchorFolder
	end
	local world = workspace:FindFirstChild("World")
	if not world then
		return nil
	end
	local f = world:FindFirstChild("Dogs")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Dogs"
		f.Parent = world
	end
	anchorFolder = f :: Folder
	return anchorFolder
end

local function fit(x: number, z: number): Vector3?
	local p = Vector3.new(x, 0, z)
	if Land.outside(x, z) > 0 or Nav.close(x, z, 2.2) then
		return nil
	end
	local y = Land.height(x, z)
	p = Vector3.new(x, y, z)
	if y <= Land.WATER + 0.4 or y > 48 or Nav.cell(p) ~= 0 or Footing.deep(p, y) > 0.3 then
		return nil
	end
	return p
end

local function nearPos(at: Vector3, least: number, most: number): Vector3?
	for _ = 1, 10 do
		local a, r = rng:NextNumber(0, 6.283), rng:NextNumber(least, most)
		local p = fit(at.X + math.cos(a) * r, at.Z + math.sin(a) * r)
		if p then
			return p
		end
	end
	return nil
end

local function refreshStats(d: DogRec)
	local s = Dog.stats(d.breed, d.seed, if d.wild then 0 else d.trust, d.scar)
	d.stats = s
	d.maxHp = s.maxHp
	d.hpCap = s.hpCap
	d.hp = math.clamp(d.hp, 0, d.maxHp)
	d.w.hp = d.hp
	d.w.limp = math.clamp(1 - d.hp / math.max(1, d.maxHp), 0, 0.9)
end

local function statePayload(d: DogRec): { [string]: any }
	return {
		id = d.w.id,
		uid = d.uid,
		name = d.name,
		breed = d.breed,
		coat = d.coat,
		hp = math.round(d.hp),
		maxHp = d.maxHp,
		hpCap = d.hpCap,
		trust = round2(d.trust),
		scar = round2(d.scar),
		order = d.order,
		noticed = clock < d.noticedUntil,
		wounded = d.hp < d.maxHp * 0.85,
	}
end

local function sendState(d: DogRec)
	if d.owner and d.owner.Parent then
		Net.Tell:FireClient(d.owner, "dogState", statePayload(d))
	end
end

local function syncAnchor(d: DogRec, force: boolean?)
	local a = d.anchor
	if not a or not a.Parent then
		local f = folder()
		if not f then
			return
		end
		local part = Instance.new("Part")
		part.Name = "DogAnchor_" .. d.w.id
		part.Size = Vector3.new(2.2, 2.4, 3.6)
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = true
		part.CastShadow = false
		part:SetAttribute("Use", "dog")
		part.Parent = f
		CollectionService:AddTag(part, "Use")
		d.anchor = part
		a = part
	end
	if force or clock >= d.syncAt then
		d.syncAt = clock + 0.12
		local part = a :: BasePart
		part.CFrame = CFrame.new(d.w.pos + UP * 1.4, d.w.pos + UP * 1.4 + d.w.face)
		part:SetAttribute("DogId", d.w.id)
		part:SetAttribute("Wild", d.wild)
		part:SetAttribute("OwnerId", d.ownerId)
		part:SetAttribute("DogName", d.name)
		part:SetAttribute("Breed", d.breed)
		part:SetAttribute("Coat", d.coat)
		part:SetAttribute("Wounded", d.hp < d.maxHp * 0.85)
		part:SetAttribute("Scarred", d.scar > 0.02)
		part:SetAttribute("Order", d.order)
		part:SetAttribute("Tame", round2(d.tame))
	end
end

local function destroyAnchor(d: DogRec)
	if d.anchor then
		CollectionService:RemoveTag(d.anchor, "Use")
		d.anchor:Destroy()
		d.anchor = nil
	end
end

local function say(d: DogRec, what: string, level: number, carry: number?)
	if level > 0 then
		Noise.emit(d.w.pos + UP * 2.2, level, carry or 0.25, nil, "voice")
	end
	Net.Tell:FireAllClients("voice", d.w.id, what)
end

local function removeFromPack(d: DogRec)
	local pk = d.pack
	if pk then
		local i = table.find(pk.dogs, d)
		if i then
			table.remove(pk.dogs, i)
		end
		d.pack = nil
	end
end

local function syncKennelRecord(d: DogRec)
	if not d.owner or d.wild then
		return
	end
	local list = Dogs.kennel[d.owner]
	if not list then
		list = {}
		Dogs.kennel[d.owner] = list
	end
	for _, s in list do
		if s.uid == d.uid then
			s.name = d.name
			s.trust = round2(d.trust)
			s.scar = round2(d.scar)
			s.hp = math.max(1, math.round(d.hp))
			s.active = Dogs.active[d.owner] == d
			return
		end
	end
	table.insert(list, {
		uid = d.uid,
		name = d.name,
		breed = d.breed,
		coat = d.coat,
		seed = d.seed,
		trust = round2(d.trust),
		scar = round2(d.scar),
		hp = math.max(1, math.round(d.hp)),
		active = Dogs.active[d.owner] == d,
	})
end

local function dropKennelRecord(owner: Player?, uid: string)
	if not owner then
		return
	end
	local list = Dogs.kennel[owner]
	if not list then
		return
	end
	for i = #list, 1, -1 do
		if list[i].uid == uid then
			table.remove(list, i)
		end
	end
end

local function spawnOne(breed: string, coat: string, seed: number, at: Vector3, wild: boolean, owner: Player?, name: string?, uid: string?, trust: number?, scar: number?, hp: number?): DogRec
	serial += 1
	local face = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))
	face = if face.Magnitude > 0.05 then face.Unit else Vector3.zAxis
	local look = Dog.look(breed, coat)
	local w = Brain.spawn("dog", look, at, face, "wander", nil, false)
	w.seed = seed
	local tVal = if wild then 0 else math.clamp(trust or 0.25, 0, 1)
	local sVal = if wild then 0 else math.clamp(scar or 0, 0, 0.35)
	local st = Dog.stats(breed, seed, tVal, sVal)
	local startHp = if hp then math.clamp(hp, 1, st.maxHp) else st.maxHp
	local bdef = Dog.BREEDS[breed] or Dog.BREEDS.shepherd
	local d: DogRec = {
		w = w,
		uid = uid or ("dog_" .. tostring(seed) .. "_" .. tostring(serial)),
		pack = nil,
		wild = wild,
		owner = owner,
		ownerId = if owner then owner.UserId else 0,
		name = name or bdef.label,
		breed = breed,
		coat = coat,
		seed = seed,
		trust = tVal,
		tame = if wild then 0 else 1,
		scar = sVal,
		hp = startHp,
		maxHp = st.maxHp,
		hpCap = st.hpCap,
		stats = st,
		order = "heel",
		orderAt = nil,
		orderTill = 0,
		targetId = nil,
		noticedUntil = 0,
		nextBite = 0,
		nextBark = 0,
		calmAt = 0,
		warn = 0,
		repath = 9,
		fedAt = -99,
		petAt = -99,
		woundClock = 0,
		lowHpClock = 0,
		anchor = nil,
		syncAt = 0,
	}
	w.hp = startHp
	w.limp = math.clamp(1 - startHp / math.max(1, st.maxHp), 0, 0.9)
	Dogs.all[w.id] = d
	syncAnchor(d, true)
	return d
end

function Dogs.put(at: Vector3, many: number): Pack
	local pk: Pack = { id = #Dogs.packs + 1, dogs = {}, many = many, home = at, at = at, till = clock + rng:NextNumber(25, 65) }
	table.insert(Dogs.packs, pk)
	for _ = 1, many do
		local p = nearPos(at, 2, 16) or Vector3.new(at.X, Land.height(at.X, at.Z), at.Z)
		local breed = Dog.BREED_LIST[rng:NextInteger(1, #Dog.BREED_LIST)]
		local coat = Dog.COATS[rng:NextInteger(1, #Dog.COATS)]
		local seed = rng:NextInteger(100, 999999)
		local d = spawnOne(breed, coat, seed, p, true, nil, nil, nil, 0, 0, nil)
		d.pack = pk
		table.insert(pk.dogs, d)
	end
	return pk
end

-- Helper for tests and spawning specific dogs directly
function Dogs.spawn(breed: string, coat: string, at: Vector3, wild: boolean, owner: Player?, seed: number?): DogRec
	return spawnOne(breed, coat, seed or rng:NextInteger(100, 999999), at, wild, owner, nil, nil, if wild then 0 else 0.25, 0, nil)
end

-- Infected hunting logic ------------------------------------------------------------------------------------------------------

local function clearGame(w: Brain.Infected)
	w.game = nil
	w.pace = 0
	if w.state == "stalk" then
		Brain.become(w, "wander", "idle")
	end
end

local function isNoticeable(d: DogRec): boolean
	return d.wild or clock < d.noticedUntil
end

local function chaseDog(w: Brain.Infected, dt: number): boolean
	local c = w.game
	if type(c) ~= "table" or not c.dog then
		return if prevChase then prevChase(w, dt) else false
	end
	local dc = c :: Chase
	local d = dc.dog
	local q = d.w
	dc.t += dt
	dc.repath += dt
	-- Strictly ignore un-noticed tamed dogs even if something assigned them
	if q.dead or Dogs.all[q.id] ~= d or not isNoticeable(d) or w.prey or w.siege or w.leave or w.shift or w.light or dc.t > 22 then
		clearGame(w)
		return false
	end
	local dist = flat(q.pos, w.pos)
	if dist > 64 then
		clearGame(w)
		return false
	end
	Brain.become(w, "stalk", if dc.rush then "hunt" else "curious")
	w.look_ = q.pos + UP * 1.8
	if not dc.rush and dist < dc.near then
		dc.rush, dc.repath = true, 9
		Net.Tell:FireAllClients("voice", w.id, "Alert")
	end
	w.pace = if dc.rush then w.k.run else w.k.walk
	if dist < BITE_REACH and math.abs(q.pos.Y - w.pos.Y) < 3 and w.cool <= 0 then
		w.cool = w.k.rest
		local dmg = math.max(6, w.k.damage * 0.72)
		local push = unit(q.pos - w.pos, w.face) * 8
		Brain.struck(q, "chest", dmg, push, 10, nil)
		Net.Tell:FireAllClients("voice", w.id, "Attack")
		Brain.become(w, "stalk", "attack")
	elseif dc.repath > (if dist < 14 then 0.2 else 0.5) then
		dc.repath = 0
		Brain.go(w, q.pos)
	end
	return true
end

local function hunger()
	if clock < Dogs.nextHunt then
		return
	end
	Dogs.nextHunt = clock + 1.2
	for _, w in Brain.all do
		local keen = HUNGRY[w.kind]
		if not keen or w.dead or w.game or w.prey or w.siege or w.leave or w.shift or w.light or w.post or w.fall or w.wet > 1 or w.sure > 0.3 then
			continue
		end
		if w.state ~= "wander" and w.state ~= "curious" then
			continue
		end
		local best: DogRec?, far = nil, 44
		for _, d in Dogs.all do
			if not d.w.dead and isNoticeable(d) then
				local dist = flat(d.w.pos, w.pos)
				if dist < far and math.abs(d.w.pos.Y - w.pos.Y) < 10 then
					best, far = d, dist
				end
			end
		end
		if best and rng:NextNumber() < 0.28 * keen then
			w.game = { dog = best, t = 0, repath = 9, near = rng:NextNumber(11, 18), rush = false } :: Chase
			Recorder.note(nil, "dog", string.format("a %s is after a %s dog from %.0f", w.kind, if best.wild then "wild" else "noticed tamed", far))
			return
		end
	end
end

-- Damage, death & care --------------------------------------------------------------------------------------------------------

local function onHurt(d: DogRec, by: Player?)
	local lost = d.hp - d.w.hp
	d.hp = math.max(0, d.w.hp)
	d.w.limp = math.clamp(1 - d.hp / math.max(1, d.maxHp), 0, 0.9)
	if lost > 0 and not d.w.dead and d.hp > 0 then
		Net.Tell:FireAllClients("voice", d.w.id, "Hurt")
	end
	if by and d.owner and by == d.owner and lost > 0 then
		d.trust = math.max(0, d.trust - 0.25)
		refreshStats(d)
		syncKennelRecord(d)
		sendState(d)
		Recorder.note(by, "dog", string.format("%s hit by owner, trust %.2f", d.name, d.trust))
	elseif d.wild and lost > 0 then
		d.noticedUntil = clock + 18
		if d.hp < d.maxHp * 0.35 then
			d.calmAt = clock + 8
		end
	elseif not d.wild and lost > 0 then
		d.noticedUntil = math.max(d.noticedUntil, clock + 10)
		sendState(d)
	end
	syncAnchor(d, true)
end

local function onKilled(id: number, _where: string, by: Player?)
	local d = Dogs.all[id]
	if not d then
		return
	end
	Net.Tell:FireAllClients("voice", d.w.id, "Die")
	Dogs.all[id] = nil
	removeFromPack(d)
	destroyAnchor(d)
	-- Release any infected chasing this dog
	for _, w in Brain.all do
		if type(w.game) == "table" and w.game.dog == d then
			clearGame(w)
		end
	end
	if d.owner then
		if Dogs.active[d.owner] == d then
			Dogs.active[d.owner] = nil
		end
		dropKennelRecord(d.owner, d.uid)
		if d.owner.Parent then
			Net.Tell:FireClient(d.owner, "dogDied", { id = d.w.id, uid = d.uid, name = d.name, byPlayer = by ~= nil })
		end
		Recorder.note(d.owner, "dog", string.format("%s died permanently", d.name))
	end
end

-- Movement helpers ------------------------------------------------------------------------------------------------------------

local function moveToward(d: DogRec, dest: Vector3, speed: number, mood: string)
	local w = d.w
	d.repath = 0
	w.pace = speed
	Brain.become(w, "stalk", mood)
	Brain.go(w, dest)
end

local function fleeFrom(d: DogRec, from: Vector3, mood: string)
	local away = twoVec(d.w.pos, from)
	local dest = d.w.pos + away * 32
	local clamped = fit(dest.X, dest.Z) or Vector3.new(dest.X, Land.height(dest.X, dest.Z), dest.Z)
	moveToward(d, clamped, d.stats.runSpeed, mood)
end

local function biteInfected(d: DogRec, target: Brain.Infected)
	local w = d.w
	d.nextBite = clock + 0.85
	w.look_ = target.pos + UP * 2
	Brain.become(w, "stalk", "attack")
	local push = unit(target.pos - w.pos, w.face) * 10
	Brain.struck(target, "legL", d.stats.bite, push, 14, nil)
	Noise.emit(w.pos + UP * 1.8, 52 * d.stats.quiet, 0.25, nil, "hit")
	Net.Tell:FireAllClients("voice", w.id, "Attack")
	if not d.wild then
		d.noticedUntil = math.max(d.noticedUntil, clock + 22)
		if not target.dead and not target.k.tame then
			target.game = { dog = d, t = 0, repath = 9, near = 16, rush = true } :: Chase
		end
	end
end

local function bitePlayer(d: DogRec, p: People.Person)
	local w = d.w
	d.nextBite = clock + 1.05
	w.look_ = p.eye
	Brain.become(w, "stalk", "attack")
	People.hurt(p, math.round(d.stats.bite * 0.85), w.pos, "claw")
	Noise.emit(w.pos + UP * 1.8, 56, 0.25, nil, "hit")
	Net.Tell:FireAllClients("voice", w.id, "Attack")
end

-- AI mind ---------------------------------------------------------------------------------------------------------------------

local function nearestThreatInfected(d: DogRec, maxDist: number, onlyHuntingMe: boolean): Brain.Infected?
	local best: Brain.Infected?, far = nil, maxDist
	for _, o in Brain.all do
		if o == d.w or o.dead or o.k.tame or o.state == "root" or o.state == "still" then
			continue
		end
		if onlyHuntingMe then
			local chasing = type(o.game) == "table" and o.game.dog == d
			if not chasing and flat(o.pos, d.w.pos) > 10 then
				continue
			end
		end
		local dist = flat(o.pos, d.w.pos)
		if dist < far then
			best, far = o, dist
		end
	end
	return best
end

local function nearestWendigo(d: DogRec, maxDist: number): Brain.Infected?
	for _, o in Brain.all do
		if not o.dead and o.kind == "wendigo" and flat(o.pos, d.w.pos) < maxDist then
			return o
		end
	end
	return nil
end

local function tickWound(d: DogRec, dt: number, calm: boolean)
	if d.hp <= 0 then
		return
	end
	if d.hp < d.maxHp * 0.3 then
		d.lowHpClock += dt
		if not d.wild and d.lowHpClock > 15 then
			d.lowHpClock = 0
			d.trust = math.max(0, d.trust - 0.015)
			refreshStats(d)
			sendState(d)
		end
	else
		d.lowHpClock = 0
	end
	if calm and d.hp < d.hpCap then
		d.hp = math.min(d.hpCap, d.hp + HEAL_LICK * dt)
		d.w.hp = d.hp
		d.w.limp = math.clamp(1 - d.hp / math.max(1, d.maxHp), 0, 0.9)
		d.woundClock += dt
		if d.hp < d.maxHp * 0.45 and d.woundClock > 10 then
			d.woundClock = 0
			d.scar = math.min(0.35, d.scar + 0.02)
			refreshStats(d)
		end
		if not d.wild then
			Brain.become(d.w, "curious", "work")
		end
	end
end

local function wildMind(d: DogRec, dt: number)
	local w = d.w
	local wen = nearestWendigo(d, 90)
	if wen then
		fleeFrom(d, wen.pos, "cower")
		return
	end
	-- Low HP: bolt away
	if d.hp < d.maxHp * 0.35 then
		local threat = nearestThreatInfected(d, 36, false)
		if threat then
			fleeFrom(d, threat.pos, "cower")
			return
		end
		for _, p in People.list do
			if p.alive and not p.ghost and flat(p.pos, w.pos) < 28 then
				fleeFrom(d, p.pos, "cower")
				return
			end
		end
	end
	-- Defend against infected hunting this dog
	local foe = nearestThreatInfected(d, 16, true)
	if foe then
		local dist = flat(foe.pos, w.pos)
		if dist < BITE_REACH and clock >= d.nextBite then
			biteInfected(d, foe)
		elseif d.repath > 0.35 then
			moveToward(d, foe.pos, d.stats.runSpeed, "attack")
		end
		return
	end
	-- Player interaction: calm crouch allowed, loud/fast/crowding triggers warn -> bite
	local nearestP: People.Person?, nearestD = nil, 32
	for _, p in People.list do
		if p.alive and not p.ghost and math.abs(p.pos.Y - w.pos.Y) < 12 then
			local dist = flat(p.pos, w.pos)
			if dist < nearestD then
				nearestP, nearestD = p, dist
			end
		end
	end
	if nearestP then
		local speed = (nearestP.vel * FLAT).Magnitude
		local threatening = (not nearestP.crouch and (speed > 6.0 or nearestD < 12)) or (nearestD < 5.0 and not nearestP.crouch)
		if threatening or clock < d.calmAt then
			w.look_ = nearestP.eye
			if nearestD < 6.5 and not nearestP.crouch then
				if clock >= d.nextBite then
					bitePlayer(d, nearestP)
				else
					moveToward(d, nearestP.pos, d.stats.runSpeed, "attack")
				end
				return
			end
			if nearestD < 16 or clock < d.calmAt then
				Brain.become(w, "curious", "loom")
				if clock >= d.nextBark then
					d.nextBark = clock + 2.6
					say(d, "Growl", 42, 0.16)
				end
				return
			end
		elseif clock - d.fedAt < 4 then
			w.look_ = nearestP.eye
			Brain.become(w, "curious", "clutch")
			return
		end
	end
	tickWound(d, dt, true)
	-- Roam around pack home
	if d.pack and d.repath > 2.5 then
		local pk = d.pack
		if clock > pk.till then
			pk.till = clock + rng:NextNumber(28, 70)
			pk.at = nearPos(pk.home, 0, 28) or pk.home
		end
		local dest = nearPos(pk.at, 2, 12)
		if dest and flat(dest, w.pos) > 3 then
			moveToward(d, dest, d.stats.walkSpeed * 0.72, "idle")
		else
			Brain.become(w, "curious", "idle")
			d.repath = 0
		end
	end
end

local function tamedMind(d: DogRec, dt: number)
	local w = d.w
	local owner = d.owner and People.all[d.owner]
	local wen = nearestWendigo(d, 72)
	if wen and d.order ~= "stay" then
		fleeFrom(d, wen.pos, "cower")
		return
	end
	-- Order: DRAW OFF (sprint out, loud bark, circle back after ~8s)
	if d.order == "draw" then
		local dest = d.orderAt or w.pos
		if clock >= d.orderTill then
			d.order = "heel"
			d.orderAt = nil
			sendState(d)
			syncAnchor(d, true)
		else
			local dist = flat(dest, w.pos)
			if dist > 6 and d.repath > 0.35 then
				moveToward(d, dest, d.stats.runSpeed, "rear")
			else
				Brain.become(w, "curious", "rear")
			end
			if clock >= d.nextBark then
				d.nextBark = clock + 1.8
				d.noticedUntil = math.max(d.noticedUntil, clock + 22)
				say(d, "Alert", 88, 0.7)
			end
			return
		end
	end
	-- Order: ATTACK target infected
	if d.order == "attack" then
		local target = if d.targetId then Brain.all[d.targetId] else nil
		if not target or target.dead or target.k.tame or (owner and flat(target.pos, owner.pos) > 58) then
			d.order = "heel"
			d.targetId = nil
			sendState(d)
			syncAnchor(d, true)
		else
			local dist = flat(target.pos, w.pos)
			if dist < BITE_REACH and clock >= d.nextBite then
				biteInfected(d, target)
			elseif d.repath > 0.28 then
				moveToward(d, target.pos, d.stats.runSpeed, "attack")
			end
			return
		end
	end
	-- Order: STAY
	if d.order == "stay" then
		local home = d.orderAt or w.pos
		if flat(home, w.pos) > 3.5 and d.repath > 0.5 then
			moveToward(d, home, d.stats.walkSpeed, "idle")
		else
			tickWound(d, dt, true)
			if d.hp >= d.hpCap then
				Brain.become(w, "curious", if clock - d.petAt < 3 or clock - d.fedAt < 3 then "clutch" else "idle")
			end
		end
		return
	end
	-- Default order: HEEL (quiet, stays calm, never attracts infected on its own)
	if owner and owner.alive then
		local back = owner.pos - owner.root.CFrame.LookVector * 5.2 + owner.root.CFrame.RightVector * 2.4
		local dist = flat(back, w.pos)
		if dist > 45 then
			-- Keep up if player climbed far away or respawned
			w.pos = Vector3.new(back.X, Land.height(back.X, back.Z), back.Z)
			Brain.become(w, "curious", "heel")
		elseif dist > 6.0 and d.repath > 0.3 then
			local spd = if dist > 16 then d.stats.runSpeed else d.stats.walkSpeed * 1.15
			moveToward(d, back, spd, "stalk")
		else
			tickWound(d, dt, true)
			if d.hp >= d.hpCap then
				w.look_ = owner.eye
				Brain.become(w, "curious", if clock - d.petAt < 3 or clock - d.fedAt < 3 then "clutch" else "heel")
			end
		end
	else
		tickWound(d, dt, true)
		if d.hp >= d.hpCap then
			Brain.become(w, "curious", "idle")
		end
	end
end

local function mind(w: Brain.Infected, dt: number)
	local d = Dogs.all[w.id]
	if not d then
		return
	end
	d.repath += dt
	if w.hp < d.hp then
		onHurt(d, w.prey)
		if w.dead then
			return
		end
	end
	if d.wild then
		wildMind(d, dt)
	else
		tamedMind(d, dt)
	end
	syncAnchor(d)
end

-- Public player actions -------------------------------------------------------------------------------------------------------

function Dogs.byId(dogId: number): DogRec?
	return Dogs.all[dogId]
end

local function consume(p: People.Person, name: string): boolean
	if (p.counts[name] or 0) > 0 then
		p.counts[name] -= 1
		if p.counts[name] <= 0 then
			p.counts[name] = 0
		end
		People.sendBag(p)
		return true
	end
	return false
end

function Dogs.offer(p: People.Person, dogId: number): (boolean, string)
	local d = Dogs.all[dogId]
	if not d or d.w.dead then
		return false, "gone"
	end
	if flat(p.pos, d.w.pos) > 10 then
		return false, "far"
	end
	if not d.wild then
		return Dogs.heal(p, dogId)
	end
	-- Must approach calmly crouched and slow
	local speed = (p.vel * FLAT).Magnitude
	if not p.crouch or speed > 5.5 then
		d.calmAt = clock + 4
		Brain.become(d.w, "curious", "loom")
		say(d, "Growl", 42, 0.16)
		return false, "spooked"
	end
	local list = Dogs.kennel[p.player] or {}
	local hasCooked = (p.counts.cooked or 0) > 0
	local hasMeat = (p.counts.meat or 0) > 0
	if not hasCooked and not hasMeat then
		return false, "nomeat"
	end
	local previewGain = if hasCooked then 0.55 else 0.36
	if d.tame + previewGain >= 1 and #list >= MAX_SAVED then
		return false, "full"
	end
	local gain = 0
	if consume(p, "cooked") then
		gain = 0.55
	elseif consume(p, "meat") then
		gain = 0.36
	else
		return false, "nomeat"
	end
	d.fedAt = clock
	d.tame = math.min(1, d.tame + gain)
	d.calmAt = 0
	Brain.become(d.w, "curious", "clutch")
	if d.tame >= 1 then
		-- Tamed! Enforce max 3 saved, 1 active following (stow old active if replacing)
		removeFromPack(d)
		Dogs.kennel[p.player] = list
		local prev = Dogs.active[p.player]
		if prev and prev ~= d and not prev.w.dead then
			prev.order = "stay"
			prev.orderAt = prev.w.pos
			syncKennelRecord(prev)
			syncAnchor(prev, true)
		end
		d.wild = false
		d.owner = p.player
		d.ownerId = p.player.UserId
		d.trust = 0.25
		d.order = "heel"
		d.orderAt = nil
		d.noticedUntil = 0
		refreshStats(d)
		d.hp = d.maxHp
		d.w.hp = d.hp
		d.w.limp = 0
		Dogs.active[p.player] = d
		syncKennelRecord(d)
		syncAnchor(d, true)
		Save.soon(p.player)
		Net.Tell:FireClient(p.player, "dogTamed", statePayload(d))
		Net.Tell:FireAllClients("voice", d.w.id, "Happy")
		Recorder.note(p.player, "dog", string.format("tamed %s %s", d.coat, d.breed))
		return true, "tamed"
	end
	Net.Tell:FireAllClients("voice", d.w.id, "Happy")
	syncAnchor(d, true)
	return true, "fed"
end

function Dogs.pet(p: People.Person, dogId: number): (boolean, string)
	local d = Dogs.all[dogId]
	if not d or d.w.dead or d.wild or d.owner ~= p.player then
		return false, "invalid"
	end
	if flat(p.pos, d.w.pos) > 10 then
		return false, "far"
	end
	if clock - d.petAt < 4 then
		return false, "cooldown"
	end
	d.petAt = clock
	d.trust = math.min(1, d.trust + (if d.hp < d.maxHp * 0.7 then 0.02 else 0.04))
	refreshStats(d)
	syncKennelRecord(d)
	sendState(d)
	Brain.become(d.w, "curious", "clutch")
	Net.Tell:FireAllClients("voice", d.w.id, "Happy")
	return true, "petted"
end

function Dogs.heal(p: People.Person, dogId: number): (boolean, string)
	local d = Dogs.all[dogId]
	if not d or d.w.dead or d.wild or d.owner ~= p.player then
		return false, "invalid"
	end
	if flat(p.pos, d.w.pos) > 10 then
		return false, "far"
	end
	local healAmt, trustAmt, scarCut = 0, 0, 0
	if consume(p, "cooked") then
		healAmt, trustAmt, scarCut = 38, 0.08, 0.02
	elseif consume(p, "rags") then
		healAmt, trustAmt, scarCut = 22, 0.05, 0.02
	elseif consume(p, "meat") then
		healAmt, trustAmt, scarCut = 20, 0.04, 0.01
	else
		return false, "none"
	end
	d.fedAt = clock
	d.scar = math.max(0, d.scar - scarCut)
	d.trust = math.min(1, d.trust + trustAmt)
	refreshStats(d)
	d.hp = math.min(d.maxHp, d.hp + healAmt)
	d.w.hp = d.hp
	d.w.limp = math.clamp(1 - d.hp / math.max(1, d.maxHp), 0, 0.9)
	d.woundClock = 0
	syncKennelRecord(d)
	syncAnchor(d, true)
	sendState(d)
	Save.soon(p.player)
	return true, "healed"
end

function Dogs.order(p: People.Person, order: string, aimPos: Vector3?): (boolean, string)
	local d = Dogs.active[p.player]
	if not d or d.w.dead then
		return false, "nodog"
	end
	if order == "heel" then
		d.order, d.orderAt, d.targetId = "heel", nil, nil
		sendState(d)
		syncAnchor(d, true)
		return true, "heel"
	elseif order == "stay" then
		d.order, d.orderAt, d.targetId = "stay", d.w.pos, nil
		sendState(d)
		syncAnchor(d, true)
		return true, "stay"
	elseif order == "draw" then
		local look = if aimPos then unit(aimPos - p.pos, p.root.CFrame.LookVector) else unit(p.root.CFrame.LookVector, Vector3.zAxis)
		local raw = p.pos + look * 45
		local dest = fit(raw.X, raw.Z) or Vector3.new(raw.X, Land.height(raw.X, raw.Z), raw.Z)
		d.order = "draw"
		d.orderAt = dest
		d.orderTill = clock + 8
		d.targetId = nil
		d.noticedUntil = math.max(d.noticedUntil, clock + 22)
		d.nextBark = 0
		say(d, "Alert", 88, 0.7)
		sendState(d)
		syncAnchor(d, true)
		return true, "draw"
	elseif order == "attack" then
		if d.trust < 0.30 and rng:NextNumber() < 0.25 then
			sendState(d)
			return false, "hesitate"
		end
		local pivot = aimPos or (p.pos + p.root.CFrame.LookVector * 12)
		local best: Brain.Infected?, far = nil, 32
		for _, o in Brain.all do
			if not o.dead and not o.k.tame and o.state ~= "root" then
				local dist = flat(o.pos, pivot)
				if dist < far then
					best, far = o, dist
				end
			end
		end
		if not best then
			return false, "notarget"
		end
		d.order = "attack"
		d.targetId = best.id
		d.noticedUntil = math.max(d.noticedUntil, clock + 22)
		sendState(d)
		syncAnchor(d, true)
		return true, "attack"
	end
	return false, "badorder"
end

function Dogs.rename(p: People.Person, dogId: number, rawName: string): (boolean, string)
	local d = Dogs.all[dogId]
	if not d or d.w.dead or d.wild or d.owner ~= p.player then
		return false, "invalid"
	end
	local clean = string.gsub(rawName, "[%c]", "")
	clean = string.match(clean, "^%s*(.-)%s*$") or ""
	if #clean < 1 then
		return false, "empty"
	end
	clean = string.sub(clean, 1, 18)
	local filtered: string? = nil
	local ok, result = pcall(function()
		local res = TextService:FilterStringAsync(clean, p.player.UserId)
		return res:GetNonChatStringForBroadcastAsync()
	end)
	if ok and type(result) == "string" and #result > 0 then
		filtered = string.sub(result, 1, 18)
	elseif Dogs.allowUnfilteredForTest then
		filtered = clean
	end
	if not filtered then
		return false, "filter"
	end
	d.name = filtered
	syncKennelRecord(d)
	syncAnchor(d, true)
	sendState(d)
	Save.soon(p.player)
	return true, filtered
end

-- Persistence hooks (registered with Home.onFill / Home.onArrive) -------------------------------------------------------------

function Dogs.fill(player: Player, page: Save.Page)
	local list = Dogs.kennel[player]
	if not list or #list == 0 then
		page.dogs = nil
		return
	end
	local active = Dogs.active[player]
	if active and not active.w.dead then
		syncKennelRecord(active)
	end
	local out: { SavedDog } = {}
	for i = 1, math.min(MAX_SAVED, #list) do
		local s = list[i]
		table.insert(out, {
			uid = s.uid,
			name = string.sub(s.name, 1, 18),
			breed = s.breed,
			coat = s.coat,
			seed = s.seed,
			trust = round2(s.trust),
			scar = round2(s.scar),
			hp = math.max(1, math.round(s.hp)),
			active = s.active == true,
		})
	end
	page.dogs = out
end

function Dogs.arrive(player: Player, page: Save.Page)
	local list: { SavedDog } = {}
	Dogs.kennel[player] = list
	if type(page.dogs) ~= "table" then
		return
	end
	local p = People.all[player]
	local activeDone = false
	for i = 1, math.min(MAX_SAVED, #page.dogs) do
		local s = page.dogs[i]
		if type(s) == "table" and type(s.breed) == "string" and Dog.BREEDS[s.breed] then
			local rec: SavedDog = {
				uid = if type(s.uid) == "string" and #s.uid > 0 then s.uid else ("dog_" .. tostring(i) .. "_" .. tostring(player.UserId)),
				name = if type(s.name) == "string" and #s.name > 0 then string.sub(s.name, 1, 18) else Dog.BREEDS[s.breed].label,
				breed = s.breed,
				coat = if type(s.coat) == "string" and table.find(Dog.COATS, s.coat) then s.coat else "tan",
				seed = if type(s.seed) == "number" then s.seed else 1000 + i,
				trust = if type(s.trust) == "number" then math.clamp(s.trust, 0, 1) else 0.25,
				scar = if type(s.scar) == "number" then math.clamp(s.scar, 0, 0.35) else 0,
				hp = if type(s.hp) == "number" then math.max(1, s.hp) else 80,
				active = s.active == true,
			}
			table.insert(list, rec)
			if not activeDone and p and (rec.active or i == 1) then
				activeDone = true
				rec.active = true
				local at = p.pos - p.root.CFrame.LookVector * 5 + Vector3.new(2, 0, 2)
				local ground = Vector3.new(at.X, Land.height(at.X, at.Z), at.Z)
				local d = spawnOne(rec.breed, rec.coat, rec.seed, ground, false, player, rec.name, rec.uid, rec.trust, rec.scar, rec.hp)
				Dogs.active[player] = d
				sendState(d)
			end
		end
	end
end

function Dogs.leave(player: Player)
	local d = Dogs.active[player]
	if d then
		Dogs.all[d.w.id] = nil
		destroyAnchor(d)
		d.w.dead = true
		Brain.all[d.w.id] = nil
		Dogs.active[player] = nil
	end
	Dogs.kennel[player] = nil
end

-- Lifecycle -------------------------------------------------------------------------------------------------------------------

function Dogs.start()
	Brain.minds.dog = mind
	Brain.blows.dog = function(_w: Brain.Infected, _where: string, damage: number, impact: number): (number, number, string?)
		return damage, impact, nil
	end
	-- Chain onto Goats' Brain.chase so both goats and dogs work seamlessly
	prevChase = Brain.chase
	Brain.chase = chaseDog;
	(Director.dawn :: BindableEvent).Event:Connect(function()
		for _, pk in Dogs.packs do
			for _ = #pk.dogs + 1, pk.many do
				local at = nearPos(pk.home, 2, 16)
				if at and People.clear(at) > 70 then
					local breed = Dog.BREED_LIST[rng:NextInteger(1, #Dog.BREED_LIST)]
					local coat = Dog.COATS[rng:NextInteger(1, #Dog.COATS)]
					local d = spawnOne(breed, coat, rng:NextInteger(100, 999999), at, true, nil, nil, nil, 0, 0, nil)
					d.pack = pk
					table.insert(pk.dogs, d)
				end
			end
		end
		for _, d in Dogs.all do
			if not d.wild and not d.w.dead then
				d.trust = math.min(1, d.trust + 0.05)
				refreshStats(d)
				syncKennelRecord(d)
				sendState(d)
			end
		end
	end);
	(Brain.killed :: BindableEvent).Event:Connect(onKilled)
end

function Dogs.step(dt: number)
	if Brain.still then
		return
	end
	clock += dt
	if not spawned and Director.began ~= 0 and not Director.calm then
		spawned = true
		for _, pk in PACK_HOMES do
			Dogs.put(pk.at, pk.many)
		end
	end
	for id, d in Dogs.all do
		if Brain.all[id] ~= d.w then
			Dogs.all[id] = nil
			removeFromPack(d)
			destroyAnchor(d)
		elseif not d.w.dead then
			syncAnchor(d)
		end
	end
	tick += dt
	if tick < 0.5 then
		return
	end
	tick = 0
	hunger()
end

return Dogs
