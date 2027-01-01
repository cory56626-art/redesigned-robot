--!strict
-- Wild and tamed dogs in Marrow County. Wild packs roam the woods, defend themselves from loud or close threats, and are
-- hunted by infected. Crouch in slowly and offer goat meat to earn one's trust. Tamed dogs can be named, cared for, ordered
-- (heel, stay, draw off, attack), and are ignored by infected unless they bark, draw attention, or bite first.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Shared = ReplicatedStorage.Shared
local County = require(Shared.County)
local Dog = require(Shared.Dog)
local Hull = require(Shared.Hull)
local Items = require(Shared.Items)
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Brain = require(script.Parent.Brain)
local Boat = require(script.Parent.Boat)
local DogRest = require(script.Parent.DogRest)
local DogSense = require(script.Parent.DogSense)
local Director = require(script.Parent.Director)
local Lunge = require(script.Parent.Lunge)
local HouseDogs = require(script.Parent.HouseDogs)
local Footing = require(script.Parent.Footing)
local Noise = require(script.Parent.Noise)
local Openings = require(script.Parent.Openings)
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
	easyTill: number?, turnTill: number?, trail: DogRest.Trail?, alert: number?,
	targetId: number?, defending: boolean?, noticedUntil: number,
	nextBite: number, nextBark: number, calmAt: number,
	warn: number, coolUntil: number, repath: number, fedAt: number, petAt: number,
	woundClock: number, lowHpClock: number,
	anchor: BasePart?, syncAt: number,
	yieldTo: Vector3?, yieldTill: number?, yieldAt: number?, -- stepping out of somebody's way
	uneasyAt: number?, -- when it'll next growl at a Repeater
	noseAt: number?, noseTill: number?, nosed: boolean?, -- when it'll next go and smell its owner's hand, till when it's at it, and whether it's said so
	berth: number?, growled: number?, -- it's in the boat, and whereabouts; and when it last had something to say about what's got hold of her
	lungeAt: number?, backTill: number?, -- when it's got its breath back for another go at something big; and backing off for a run at it
	lost: { least: number, since: number, at: Vector3 }?, -- not getting any nearer to its owner, and since when
	guard: HouseDogs.Guard?, -- it's at home, and hasn't got you to follow
	body: People.Person?, -- who its owner was the last time it looked: a new one when they've died and come round
}

type Chase = { grudge: boolean?, dog: DogRec, t: number, repath: number, near: number, rush: boolean }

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
local TURNS = 0.5
local FIGHT_HEALTH = .28
local POST_RANGE = 40
local HUNGRY: { [string]: number } = { fresh = 1, resident = 0.85, crusted = 0.45 }
local MAX_SAVED = 3
local BITE_REACH = 3.45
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
	d.hp = math.clamp(d.hp, 0, d.hpCap)
	d.w.hp = d.hp
	d.w.limp = math.clamp(1 - d.hp / math.max(1, d.maxHp), 0, 0.9)
end

local function nextDog(d: DogRec): SavedDog?
	local list = d.owner and Dogs.kennel[d.owner]
	if list and #list > 1 then
		for i,s in list do
			if s.uid == d.uid then return list[i%#list+1] end
		end
	end
	return nil
end

local function statePayload(d: DogRec): { [string]: any }
	local other = nextDog(d)
	return {
		nextName = if other then other.name else nil,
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
		defending = d.defending,
		noticed = clock < d.noticedUntil,
		wounded = d.hp < d.maxHp - 0.5,
	}
end

local function sendState(d: DogRec)
	if d.owner and d.owner.Parent and Dogs.active[d.owner] == d then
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
		-- Interaction uses the Use tag and bounds. A raycastable box here
		-- becomes a 2.6-stud platform under the running dog's own paws.
		part.CanQuery = false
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
		part:SetAttribute("Wounded", d.hp < d.maxHp - 0.5)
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

local function protect(w: Brain.Infected)
	w.companion = true
	Net.Tell:FireAllClients("companion", w.id)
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
		warn = 0, coolUntil = 0,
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
	if not wild then protect(w) end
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
	local grudge = w.game and w.game.grudge
	w.game = nil
	w.pace = 0
	if w.state == "stalk" then
		if grudge and (w.prey or w.siege) then
			Brain.become(w, "hunt", "hunt")
			w.repath = 9
		else
			Brain.become(w, "wander", "idle")
		end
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
	if q.dead or Dogs.all[q.id] ~= d or not isNoticeable(d) or w.leave or w.shift or w.light
		or (dc.grudge and (dc.t >= 4 or q.hp <= .28*d.maxHp))
		or (not dc.grudge and (w.prey or w.siege or dc.t > 22)) then
		clearGame(w)
		return false
	end
	if dc.grudge and (w.state == "attack" or w.passing) then return true end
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
	if dist < BITE_REACH and math.abs(q.pos.Y - w.pos.Y) < 3 and w.cool <= 0 and Brain.clear(w.pos + UP * 2, q.pos + UP * 1.6) then
		w.cool = w.k.rest
		local dmg = if dc.grudge then w.k.damage * .5 else math.max(6, w.k.damage * 0.72)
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
		if best and rng:NextNumber() < (if best.wild then 0.28 else 0.85) * keen and Brain.clear(w.pos + UP * 3, best.w.pos + UP * 1.6) then
			w.game = { dog = best, t = 0, repath = 9, near = rng:NextNumber(11, 18), rush = false } :: Chase
			Recorder.note(nil, "dog", string.format("a %s is after a %s dog from %.0f", w.kind, if best.wild then "wild" else "noticed tamed", far))
			return
		end
	end
end

-- Damage, death & care --------------------------------------------------------------------------------------------------------

local function onHurt(d: DogRec, by: Player?)
	local lost = d.hp - d.w.hp
	local whose = if d.owner and by ~= d.owner then People.all[d.owner] else nil
	if whose and whose.sk.dogs < 1 and lost > 0 and not d.w.dead then
		d.w.hp += lost * (1 - whose.sk.dogs)
		lost *= whose.sk.dogs
	end
	d.coolUntil = clock + 5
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
		syncKennelRecord(d)
		sendState(d)
	end
	syncAnchor(d, true)
end

-- Not in the county for now. Nothing can happen to it there
local function putAway(player: Player, d: DogRec)
	Lunge.drop(d.w)
	syncKennelRecord(d)
	for _,w in Brain.all do
		if type(w.game) == "table" and w.game.dog == d then clearGame(w) end
	end
	destroyAnchor(d)
	Dogs.all[d.w.id] = nil
	Brain.remove(d.w)
end

local function recall(p: People.Person, rec: SavedDog, at: Vector3)
	rec.active = true
	for _, g in Dogs.all do
		if not g.guard or g.owner ~= p.player or g.uid ~= rec.uid or g.w.dead then continue end
		if flat(g.w.pos, p.pos) < 60 then
			-- it's only in the next room
			Lunge.drop(g.w)
			g.guard, g.order, g.trail, g.targetId, g.defending, g.yieldTo, g.lost, g.body, g.w.soft = nil, "heel", nil, nil, nil, nil, nil, p, nil
			g.repath = 9
			Dogs.active[p.player] = g
			syncAnchor(g, true)
			sendState(g)
			return
		end
		putAway(p.player, g)
		break
	end
	local d = spawnOne(rec.breed, rec.coat, rec.seed, at, false, p.player, rec.name, rec.uid, rec.trust, rec.scar, rec.hp)
	Dogs.active[p.player] = d
	sendState(d)
end

local function stow(player: Player, d: DogRec)
	Dogs.active[player] = nil
	putAway(player, d)
end

local changed: {[Player]:number} = setmetatable({}, {__mode="k"}) :: any
function Dogs.change(p: People.Person, id: number, release: boolean): boolean
	local d = Dogs.active[p.player]
	if not p.alive or p.down or not d or d.w.id ~= id or d.w.dead or d.owner ~= p.player then return false end
	local other = nextDog(d)
	if not other and not release then return false end
	if clock < (changed[p.player] or 0) then
		Net.Tell:FireClient(p.player,"note","Give them a moment.")
		return false
	end
	changed[p.player] = clock + 1
	local post = HouseDogs.posts[p.player]
	if post and not release and p.cell // 100 == post.house and d.w.cell // 100 == post.house and not d.w.passing then
		-- they're both at home: the one lies down and the other gets up
		Lunge.drop(d.w)
		Dogs.active[p.player] = nil
		d.guard, d.order, d.orderAt, d.targetId, d.defending, d.trail = HouseDogs.new(post.house), "heel", nil, nil, nil, nil
		syncKennelRecord(d)
		syncAnchor(d, true)
	else
		stow(p.player,d)
	end
	if release then
		dropKennelRecord(p.player,d.uid)
		Net.Tell:FireClient(p.player,"dogReleased",d.name)
	end
	if other then recall(p,other,p.pos) end
	Save.soon(p.player)
	return true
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
		Save.soon(d.owner)
		if d.owner.Parent then
			Net.Tell:FireClient(d.owner, "dogDied", { id = d.w.id, uid = d.uid, name = d.name, byPlayer = by ~= nil })
		end
		local list = Dogs.kennel[d.owner]
		local owner = People.all[d.owner]
		if owner and list and list[1] and not Dogs.active[d.owner] then recall(owner,list[1],owner.pos) end
		Recorder.note(d.owner, "dog", string.format("%s died permanently", d.name))
	end
end

-- Movement helpers ------------------------------------------------------------------------------------------------------------

local function moveToward(d: DogRec, dest: Vector3, speed: number, mood: string)
	local w = d.w
	d.repath = 0
	w.pace = speed * (0.58 + 0.42 * math.min(1, d.hp / (0.72 * d.maxHp)))
	Brain.become(w, "stalk", mood)
	Brain.go(w, dest)
end

local function fleeFrom(d: DogRec, from: Vector3, mood: string)
	if d.repath < 0.52 and d.w.target then return end
	local away = twoVec(d.w.pos, from)
	local dest = d.w.pos + away * 32
	local clamped = fit(dest.X, dest.Z) or Vector3.new(dest.X, Land.height(dest.X, dest.Z), dest.Z)
	moveToward(d, clamped, d.stats.runSpeed, mood)
end

local function biteInfected(d: DogRec, target: Brain.Infected)
	local w = d.w
	local harder, every = Dog.bites(Dog.heft(d.breed))
	d.nextBite = clock + every
	w.look_ = target.pos + UP * 2
	Brain.become(w, "curious", "attack")
	local delta = target.pos - w.pos
	local push = unit(delta * FLAT, w.face) * 5
	local side = if delta:Dot(target.face:Cross(UP)) > 0 then "legL" else "legR"
	local damage = d.stats.bite * harder * (0.55 + 0.45 * d.hp / d.maxHp)
	local fate = Brain.struck(target, side, damage, push, 14, nil, "bite")
	-- Use the same wound, recoil and collapse feedback as melee hits.
	Net.Tell:FireAllClients("struck", target.id, side, push, .75, fate, true)
	Noise.emit(w.pos + UP * 1.8, 52 * d.stats.quiet, 0.25, nil, "hit")
	Net.Tell:FireAllClients("voice", w.id, "Attack")
	if not d.wild then
		if fate == "dead" and not target.k.tame then Director.putDown(d.owner) end
		local quiet = clock >= d.noticedUntil
		d.noticedUntil = math.max(d.noticedUntil, clock + 22)
		if quiet then sendState(d) end
		-- Only one grudge per dog at a time. Further bites never restart it.
		if not target.dead and HUNGRY[target.kind] and clock >= (d.turnTill or 0)
			and not (target.game and target.game.grudge) and rng:NextNumber() < TURNS then
			d.turnTill = clock + 12
			target.game = { dog = d, grudge = true, t = 0, repath = 9, near = 16, rush = true } :: Chase
		end
	end
end

local function bitePlayer(d: DogRec, p: People.Person)
	local w = d.w
	d.nextBite = clock + 1.05
	w.look_ = p.eye
	Brain.become(w, "stalk", "attack")
	People.hurt(p, math.round(d.stats.bite * 0.85), w.pos, "claw", true)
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
	if calm and clock >= d.coolUntil and d.hp < d.hpCap then
		local before = math.floor(d.hp / 2)
		d.hp = math.min(d.hpCap, d.hp + HEAL_LICK * dt)
		d.w.hp = d.hp
		d.w.limp = math.clamp(1 - d.hp / math.max(1, d.maxHp), 0, 0.9)
		d.woundClock += dt
		if d.hp < d.maxHp * 0.45 and d.woundClock > 10 then
			d.woundClock = 0
			d.scar = math.min(0.35, d.scar + 0.02)
			refreshStats(d)
		end
		if before ~= math.floor(d.hp / 2) or d.hp == d.hpCap then sendState(d) end
		if not d.wild and d.woundClock % 5 < 2 and d.w.mood ~= Dog.SIT and d.w.mood ~= Dog.SLEEP then
			Brain.become(d.w, "curious", "work")
		end
	end
end

-- A pause actually ends the route. Otherwise the shared walker resumes it
-- after its curiosity timer expires, even under a STAY order.
local function pause(d: DogRec, mood: string, look: Vector3?)
	local w = d.w
	if not w.passing then
		w.target, w.way, w.leg = nil, nil, 1
		table.clear(w.legs)
	end
	w.look_, w.burst = look, math.huge
	Brain.become(w, "curious", mood)
end

local function track(d: DogRec, at: Vector3, speed: number, mood: string, every: number)
	if d.repath >= every or not d.w.target then
		moveToward(d, at, speed, mood)
	end
end

-- What it's got to bring to a lunge
local function mettle(d: DogRec): Lunge.Dog
	return {
		weight = Dog.heft(d.breed), trust = d.trust, bite = d.stats.bite, nerve = d.stats.nerve,
		fit = math.clamp(d.hp / math.max(1, d.maxHp), 0, 1), quiet = d.stats.quiet,
	}
end

-- One of the big ones. True if it's seeing to it its own way, and there's to be no biting at its ankles
local function rush(d: DogRec, foe: Brain.Infected): boolean
	local w = d.w
	if d.wild or clock < (d.lungeAt or 0) or not Lunge.big(foe) or Lunge.held[foe.id] then return false end
	if Lunge.try(w, foe, mettle(d), d.backTill ~= nil and clock > d.backTill) then
		d.lungeAt, d.backTill = clock + Dog.breather(Dog.heft(d.breed), rng:NextNumber()), nil
		d.noticedUntil = math.max(d.noticedUntil, clock + 22)
		pause(d, "attack", foe.pos + UP * 2)
		return true
	end
	local far = flat(w.pos, foe.pos)
	if far >= 5.4 or foe.state == "down" or foe.state == "rise" then
		d.backTill = nil
		return false
	end
	-- too close to get a run at it. It goes round and back a bit, if there's room to
	if not d.backTill then
		d.backTill = clock + 1.3
	elseif clock > d.backTill then
		return false -- (there's nowhere to back off to. It'll have to go from here)
	end
	local out = unit(w.pos - foe.pos, -w.face)
	local to = foe.pos + out * 8
	if Nav.cell(to) ~= w.cell or not Brain.clear(w.pos + UP * 1.6, to + UP * 1.6) then
		d.backTill = clock - .01
		return false
	end
	track(d, to, d.stats.runSpeed, "hunt", .3)
	return true
end

local function engage(d: DogRec, foe: Brain.Infected)
	local w = d.w
	if rush(d, foe) then return end
	local aim = foe.pos + UP * 1.6
	-- Leave room for collision separation, especially against heavy infected.
	local reach = math.max(BITE_REACH, w.k.radius + foe.k.radius + .85)
	if flat(w.pos, foe.pos) <= reach and math.abs(w.pos.Y - foe.pos.Y) < 2.6 and Brain.clear(w.pos + UP * 1.6, aim) then
		pause(d, if d.nextBite - clock > .56 then "attack" else "loom", aim)
		if clock >= d.nextBite then biteInfected(d, foe) end
	else
		track(d, foe.pos, d.stats.runSpeed, "hunt", .24)
	end
end

local function wildMind(d: DogRec, dt: number)
	local w = d.w
	local wen = nearestWendigo(d, 90)
	if wen then fleeFrom(d, wen.pos, "cower") return end
	local foe = nearestThreatInfected(d, 18, true)
	if foe then
		if d.hp < .37 * d.maxHp then fleeFrom(d, foe.pos, "cower") else engage(d, foe) end
		return
	end

	-- A nose on the wind, then a warning. A still crouching player with
	-- meat can let the dog cover the last few yards itself.
	local person: People.Person?, range = nil, 24 * d.stats.nose
	for _, p in People.list do
		local dist = (p.pos - w.pos).Magnitude
		if p.alive and not p.ghost and dist < range and Brain.clear(w.pos + UP * 1.7, p.eye) then
			person, range = p, dist
		end
	end
	if person then
		local p = person
		local speed = (p.vel * FLAT).Magnitude
		local calm = p.crouch and speed <= 5.5
		local meat = (p.counts.cooked or 0) + (p.counts.meat or 0) > 0
		if not calm and (range < 11 or speed > 7 and range < 16) then
			d.warn = math.min(2, d.warn + dt)
			if clock >= d.nextBark then
				d.nextBark = clock + 3
				say(d, "Growl", 39 * d.stats.quiet, .16)
			end
			if d.hp < d.maxHp * .35 or (range > 7 and d.warn > 1.55 * d.stats.nerve) then
				fleeFrom(d, p.pos, "cower")
			elseif d.warn * d.stats.nerve > .64 and range < 6.5 then
				if range > BITE_REACH then
					track(d, p.pos, d.stats.runSpeed * .78, "loom", .22)
				elseif clock >= d.nextBite then
					pause(d, "attack", p.eye)
					bitePlayer(d, p)
				else
					pause(d, if d.nextBite-clock > .78 then "attack" else "loom", p.eye)
				end
			else
				pause(d, "loom", p.eye)
			end
			return
		end
		d.warn = math.max(0, d.warn - dt*2)
		if calm and range < 17*d.stats.nose and (meat or range < 9) then
			if clock < d.fedAt + 1.45 then
				pause(d, "root", nil)
			elseif range > 6 and meat and speed < 2 and clock >= d.calmAt then
				track(d, p.pos, d.stats.walkSpeed*.46, "creep", .65)
			else
				pause(d, if d.tame > 0 then "clutch" else "curious", p.eye)
			end
			return
		end
	else
		d.warn = 0
	end

	local pack = d.pack
	if pack and d.repath > 5.5 + (d.seed % 37)*.1 then
		if clock > pack.till then
			pack.till = clock + rng:NextNumber(28, 70)
			pack.at = nearPos(pack.home, 0, 28) or pack.home
		end
		local dest = nearPos(pack.at, 3, 15)
		if dest then moveToward(d, dest, d.stats.walkSpeed*.62, "creep") end
	elseif not w.target or d.repath > 4.5 then
		pause(d, "root", nil)
		tickWound(d, dt, true)
	end
end

-- A companion on heel only runs ahead when its owner can see the danger.
local function withinGuard(d: DogRec, owner: People.Person, foe: Brain.Infected): boolean
	local distance = flat(owner.pos, foe.pos)
	if owner.bed or d.order == "stay" then return distance <= POST_RANGE end
	if distance <= 9 then return true end
	if foe.game and foe.game.dog == d and distance <= 24 then return true end
	return distance <= 16 and d.w.hp >= .5*d.maxHp and owner.hp >= 40
		and Brain.clear(owner.eye, foe.pos + UP*3)
end

-- Respond to a real hit on this owner. An explicit lure or marked
-- target takes priority. A defending companion can be called back with heel.
function Dogs.defend(owner: People.Person, foe: Brain.Infected)
	local d = Dogs.active[owner.player]
	if not d or d.w.dead or d.wild or d.owner ~= owner.player or not owner.alive then return end
	if d.order ~= "heel" and d.order ~= "stay" then return end
	if d.w.hp < FIGHT_HEALTH*d.maxHp or foe.dead or foe.k.tame or foe.kind == "wendigo" or foe.state == "root" then return end
	local onPost = d.order == "stay"
	local post = if onPost then d.orderAt or d.w.pos else d.w.pos
	if flat(owner.pos,post) > (if onPost then POST_RANGE else 48) then return end
	if not withinGuard(d, owner, foe) then return end
	-- Defending is temporary. Never overwrite the order or its return point.
	d.targetId, d.orderTill = foe.id, clock + 10
	d.defending, d.repath = true, 9
	sendState(d)
	syncAnchor(d, true)
end

local function incoming(d: DogRec, owner: People.Person): Brain.Infected?
	local best, near = nil :: Brain.Infected?, if owner.bed then POST_RANGE else 16
	for _, foe in Brain.all do
		if foe.dead or foe.state == "still" or foe.state == "root" or foe.k.tame or foe.kind == "wendigo" then continue end
		-- one that's come for the dog itself. It isn't going to stand there and be bitten
		local after = foe.game
		if not owner.bed and after and after.dog == d and flat(d.w.pos, foe.pos) < 9 and flat(owner.pos, foe.pos) < 24 then return foe end
		-- (and one on the other side of a doorway from you is as good as in the room)
		if foe.cell // 100 ~= owner.cell // 100 and (owner.bed or flat(owner.pos, foe.pos) > 9 or not Brain.clear(owner.eye, foe.pos + UP * 3)) then continue end
		if not owner.bed and not HUNGRY[foe.kind] and foe.kind ~= "dowser" and foe.kind ~= "searcher" and foe.kind ~= "repeater" and foe.kind ~= "bellwether" then continue end
		if (owner.bed and foe.cell ~= 0) or (foe.prey == owner.player and foe.seen <= 4 and not foe.leave) or (foe.siege and foe.cell ~= 0) then
			local dist = flat(owner.pos, foe.pos)
			if dist <= near and withinGuard(d, owner, foe) then best, near = foe, dist end
		end
	end
	return best
end

local function safeToSlip(w: Brain.Infected): boolean
	for _, foe in Brain.all do
		if not foe.dead and not foe.k.tame and flat(foe.pos, w.pos) <= 9 then return false end
	end
	return true
end

-- Bedside sentries wake on entry, even before the intruder picks a victim.
local function watchBed(d: DogRec, p: People.Person, foe: Brain.Infected?)
	if not foe then d.alert = nil return end
	if d.alert == foe.id then return end
	d.alert = foe.id
	if clock >= d.nextBark then
		d.nextBark, d.noticedUntil = clock+2.1, math.max(d.noticedUntil,clock+14)
		say(d,"Alert",78,.6)
		sendState(d)
	end
	-- HEEL can break off this fight. Only a new arrival starts another.
	Dogs.defend(p,foe)
end

-- A bed's worth of places it could be lying or sitting that somebody else hasn't got
local function reserved(d: DogRec): { Vector3 }
	local out = {}
	for _, other in Dogs.active do
		if other ~= d and not other.w.dead then
			local place = if other.order == "stay" then other.orderAt else other.trail and other.trail.spot
			table.insert(out, place or other.w.pos)
		end
	end
	for _, other in Dogs.all do
		if other.guard and other ~= d and not other.w.dead then table.insert(out, other.guard.spot or other.w.pos) end
	end
	for _, other in People.list do
		if other.alive then table.insert(out, other.pos) end
	end
	return out
end

-- There's something the matter with that hand, and it wants to know what. It knows a good while before they do; and once it's
-- got used to the idea, it doesn't ask so often. True for as long as it's at it
local function nose(d: DogRec, p: People.Person): boolean
	local w = d.w
	if p.set <= 0 or p.bed or p.down then
		d.noseAt, d.noseTill = nil, nil
		return false
	end
	local due = d.noseAt or clock + 14 + 16 * rng:NextNumber()
	d.noseAt = due
	if clock < due then
		return false
	end
	local till = d.noseTill
	if not till then
		if (p.vel * FLAT).Magnitude > 7 or w.cell // 100 ~= p.cell // 100 or flat(w.pos, p.pos) > 26 or not DogSense.calm(p.pos, p.cell) then
			d.noseAt = clock + 2 -- not just now
			return false
		end
		till, d.nosed = clock + 8, false
		d.noseTill = till
	end
	local over = clock > till :: number or not DogSense.calm(p.pos, p.cell)
	if not over then
		local look = unit(p.root.CFrame.LookVector, Vector3.zAxis)
		local hand = p.pos + look * 1.5 + look:Cross(UP) * (if (w.pos - p.pos):Dot(look:Cross(UP)) >= 0 then 1 else -1) * 1.1
		local off = (w.pos - hand) * FLAT
		if off.Magnitude > 2.4 or w.cell ~= p.cell then
			track(d, hand + unit(off, look) * 1.9, math.clamp(off.Magnitude * 1.6, 3.5, d.stats.runSpeed), "stalk", 0.3)
		else
			if not d.nosed then
				d.nosed, d.noseTill = true, clock + 3.4
				Net.Tell:FireClient(p.player, "nosed", w.pos + UP * 1.8)
			end
			pause(d, "creep", hand + UP * 2.6)
		end
		return true
	end
	d.noseTill = nil
	d.noseAt = clock + (if not d.nosed then 8 elseif p.set < 0.2 then 55 + 50 * rng:NextNumber() else 220 + 200 * rng:NextNumber())
	return false
end

-- There's one of them that only ever stands out there and listens. You wouldn't know. A dog does, trees or no trees: it stops,
-- and looks right at her, and growls. It won't go out after her
local function uneasy(d: DogRec, p: People.Person): boolean
	local w = d.w
	if p.bed or w.cell ~= p.cell or flat(w.pos, p.pos) > 11 then return false end
	local her: Brain.Infected?, near = nil, 1e9
	for _, foe in Brain.all do
		-- (and it's got him from half a mile off. It can feel that bell in its feet)
		local far = if foe.dead then 0 elseif foe.kind == "repeater" then 62 elseif foe.kind == "bellwether" and foe.beat > 0 then 230 else 0
		if far > 0 then
			local d = flat(foe.pos, w.pos)
			if d < far and d < near then her, near = foe, d end
		end
	end
	if not her then return false end
	-- (if you're on your way somewhere it comes along, and only looks back at her now and then)
	if (p.vel * FLAT).Magnitude > 3 and (clock + d.seed) % 7 > 1.6 then return false end
	pause(d, "loom", her.pos + UP * 4)
	if clock >= (d.uneasyAt or 0) then
		d.uneasyAt = clock + 5 + 4 * rng:NextNumber()
		say(d, "Growl", 39 * d.stats.quiet, .16)
		Net.Tell:FireClient(p.player, "uneasy", w.id, her.kind)
	end
	return true
end

local function follow(d: DogRec, p: People.Person, dt: number)
	if uneasy(d, p) or nose(d, p) then return end
	local w = d.w
	local t = d.trail or DogRest.new(p,clock)
	d.trail = t
	local spot, sit = DogRest.follow(t,p,if d.seed%2==0 then 1 else -1,clock,function() return reserved(d) end)
	if spot then
		local dist = flat(spot,w.pos)
		if w.cell ~= t.cell or dist > (if t.origin then .65 else 1.45) then
			local speed = math.clamp(dist*1.65, 3.5, d.stats.runSpeed)
			if w.cell ~= t.cell then speed = math.max(speed,d.stats.walkSpeed) end
			track(d,spot,speed,"stalk",.32)
			return
		end
	else
		sit = false
		-- no room in there for the two of you. By the door, then, and not wherever it happened to be
		local by = if t.cell > 0 and w.cell ~= t.cell then HouseDogs.byDoor(t.cell, p.pos) else nil
		if by and flat(by, w.pos) > 1.2 then
			track(d, by, math.clamp(flat(by, w.pos) * 1.65, d.stats.walkSpeed, d.stats.runSpeed), "stalk", .5)
			return
		end
	end
	t.settled = sit
	local sleeping = p.bed and (d.hp <= .5*d.maxHp or d.trust < .5) and not d.alert
	local pleased = clock - math.max(d.petAt,d.fedAt) < 3
	-- Dog-specific uses of the existing four-bit moods. No extra pose packets.
	local mood = if sit then (if sleeping then Dog.SLEEP else Dog.SIT) elseif pleased then "clutch" else "stalk"
	pause(d,mood,if p.bed then t.door else p.eye)
	tickWound(d,dt,true)
end

-- There all of a sudden, for its owner; nobody's seen it come
local function turnUp(d: DogRec, at: Vector3, p: People.Person)
	for _, w in Brain.all do
		if type(w.game) == "table" and w.game.dog == d then clearGame(w) end
	end
	Brain.place(d.w, at)
	d.w.face = unit(p.pos - at, d.w.face)
	d.trail, d.lost, d.yieldTo, d.alert, d.repath = nil, nil, nil, nil, 9
	syncAnchor(d, true)
	sendState(d)
	Recorder.note(d.owner, "dogback", string.format("%s at %.0f,%.0f", d.name, at.X, at.Z))
end

-- In the boat, with whoever it goes about with: it sits where it's been put, and goes where she goes
local function ride(w: Brain.Infected, dt: number)
	local d = Dogs.all[w.id]
	local at = if d and d.berth then Hull.DOGS[d.berth] else nil
	if not d or not at then
		w.aloft = nil
		return
	end
	if w.hp < d.hp then
		onHurt(d, w.prey)
		if w.dead then
			return
		end
	end
	w.pos, w.vel, w.cell = Boat.cf * at, Vector3.zero, 0
	w.face = unit(Boat.cf.LookVector * FLAT, w.face)
	pause(d, if clock - math.max(d.petAt, d.fedAt) < 3 then "clutch" else Dog.SIT, nil)
	tickWound(d, dt, true)
	d.lost, d.yieldTo, d.trail, d.repath = nil, nil, nil, 9
	local p = d.owner and People.all[d.owner]
	for _, g in Boat.grips do
		-- it can hear them under there before you can see them
		if clock >= (d.growled or 0) then
			d.growled = clock + 3
			w.face = unit((Boat.cf * Vector3.new(g.side * 3, 0, g.z) - w.pos) * FLAT, w.face)
			say(d, "Growl", 39 * d.stats.quiet, .16)
		end
	end
	if p and p.alive and not p.down and not p.aboard and d.order == "heel" and flat(p.pos, w.pos) < 40 and p.pos.Y > Footing.height(p.pos) - 1 and Footing.deep(p.pos, Footing.height(p.pos)) < 1.5 then
		-- you've got out, and you're standing on something: so does it
		local to = p.pos
		for _ = 1, 8 do
			local x = nearPos(p.pos, 2.5, 7)
			if x and Boat.off(x) > 2.4 and math.abs(x.Y - p.pos.Y) < 3 then
				to = x
				break
			end
		end
		d.berth = nil
		Brain.place(w, to)
		d.repath = 9
		syncAnchor(d, true)
	end
end

-- There's you in the boat, and it's on the quay. In it gets, if there's room for it
local function embark(d: DogRec, p: People.Person, far: number): boolean
	local w = d.w
	if not p.aboard or Boat.phase ~= "out" or d.order ~= "heel" or w.passing or w.dead or flat(w.pos, Boat.cf.Position) > far then
		return false
	end
	for i in Hull.DOGS do
		if not Boat.dogs[i] then
			Boat.dogs[i], d.berth = w.id, i
			d.targetId, d.defending, d.alert, d.lost = nil, nil, nil, nil
			w.aloft, w.perch, w.fall, w.wet = ride, nil, nil, 0
			Recorder.note(d.owner, "dogaboard", d.name)
			return true
		end
	end
	return false
end

-- Its owner has died and come round somewhere else. It's there when they open their eyes, unless it was told to stay
-- in a house they've kept
local function wakeWith(d: DogRec, p: People.Person)
	if d.order == "stay" and d.orderAt and People.beds[Nav.cell(d.orderAt) // 100] then return end
	d.order, d.orderAt, d.targetId, d.defending = "heel", nil, nil, nil
	if flat(d.w.pos, p.pos) < 30 and d.w.cell // 100 == p.cell // 100 then
		sendState(d)
		return
	end
	-- (in front of a friend it'd have to find its own way back, or wait till they look away)
	if DogSense.watched(d.w.pos, p) then
		d.lost = { least = 0, since = -99, at = d.w.pos }
		return
	end
	local cell = Nav.cell(p.pos)
	p.cell = cell
	local spot = DogRest.follow(DogRest.new(p, clock), p, if d.seed % 2 == 0 then 1 else -1, clock, function() return reserved(d) end)
	turnUp(d, spot or nearPos(p.pos, 5, 14) or p.pos - unit(p.root.CFrame.LookVector, Vector3.zAxis) * 4, p)
	Net.Tell:FireClient(p.player, "note", d.name .. " is here.")
end

-- Following, and a long way behind or getting nowhere: the tide's in, there's a ladder, you swam for it. It finds its own way
-- round, and catches you up when nobody's looking
local function mislaid(d: DogRec)
	local p = d.owner and People.all[d.owner]
	if not p or not p.alive or p.down or d.w.dead or d.wild then return end
	if d.body ~= p then
		local before = d.body
		d.body = p
		if before then wakeWith(d, p) end
	end
	if d.berth then return end
	local far = flat(d.w.pos, p.pos)
	if p.aboard and Boat.phase == "out" and far >= 28 then
		-- it's not going to be left standing there. It swims for it, if nobody's watching how well
		if not DogSense.watched(d.w.pos) or far > 90 then embark(d, p, 1e9) end
		return
	end
	if d.order ~= "heel" or d.defending or d.w.passing or p.bed or far < 28 then
		d.lost = nil
		return
	end
	local lost = d.lost or { least = far, since = clock, at = d.w.pos }
	d.lost = lost
	if far < lost.least - 4 or (far < 60 and flat(d.w.pos, lost.at) > 8) then
		lost.least, lost.since, lost.at = math.min(far, lost.least), clock, d.w.pos
	end
	local patience = if far > 150 then 1.5 else 6
	if clock - lost.since < patience or DogSense.watched(d.w.pos) then return end
	local at = DogSense.behind(p, function(): Vector3?
		if p.cell == 0 then return nearPos(p.pos, 16, 34) end
		-- indoors: just outside one of the doors
		local house, doors = p.cell // 100, {} :: { Openings.State }
		for _, s in Openings.all do
			if s.o.house == house and s.o.kind == "door" and (s.way.a == 0 or s.way.b == 0) then table.insert(doors, s) end
		end
		if #doors == 0 then return nil end
		local spot = Nav.beside(doors[rng:NextInteger(1, #doors)].way, 0, rng:NextNumber(4, 9))
		return if Nav.cell(spot) == 0 and Footing.deep(spot, Footing.height(spot)) < .5 then spot else nil
	end)
	if at then
		turnUp(d, at, p)
		if far > 60 then Net.Tell:FireClient(p.player, "note", d.name .. " has caught you up.") end
	end
end

-- Somebody's coming through. It gets out of their way before they have to go round it, and goes back once they're by
local function makeWay(d: DogRec): boolean
	local w = d.w
	if clock >= (d.yieldAt or 0) then
		d.yieldAt = clock + .1
		local to, p, dir = DogSense.yield(w.pos, w.cell)
		if p and dir and not DogSense.calm(w.pos, w.cell) then to, p = nil, nil end
		if p and to and (not d.yieldTo or clock >= (d.yieldTill or 0) - .5) then
			d.yieldTo, d.yieldTill, d.repath = to, clock + 1.1, 9
		elseif p and d.yieldTo then
			d.yieldTill = math.max(d.yieldTill or 0, clock + .5)
		end
		if p and dir and d.trail and p.player == d.owner then
			DogRest.aside(d.trail, p.pos, p.pos + dir * 9, w.pos, clock)
		end
	end
	local to = d.yieldTo
	if not to then return false end
	if clock >= (d.yieldTill or 0) then
		d.yieldTo, d.repath = nil, 9
		return false
	end
	if flat(to, w.pos) > .5 then
		track(d, to, math.max(9, d.stats.runSpeed * .62), "stalk", .3)
	else
		local owner = d.owner and People.all[d.owner]
		pause(d, "stalk", if owner then owner.eye else nil)
	end
	return true
end

function Dogs.aside(p: People.Person, at: Vector3)
	if not ((p.pos-at).Magnitude <= 14) then return end
	for _,d in Dogs.active do
		if d.trail and d.order=="heel" and not d.defending and d.w.cell==p.cell then
			DogRest.aside(d.trail,p.pos,at,d.w.pos,clock)
		end
	end
end

local function tamedMind(d: DogRec, dt: number)
	local w = d.w
	local owner = d.owner and People.all[d.owner]
	w.squeeze = owner ~= nil and owner.alive and w.cell ~= owner.cell and safeToSlip(w)
	if w.passing then return end
	if owner and owner.alive and not Lunge.on[w.id] and embark(d, owner, 27) then return end
	local wen = nearestWendigo(d,72)
	if Lunge.on[w.id] then
		-- it's busy; till you call it off, or it's had enough
		if not wen and (d.defending or d.order == "attack") and d.hp >= FIGHT_HEALTH*d.maxHp then
			d.orderTill = math.max(d.orderTill, clock + 2)
			return
		end
		Lunge.drop(w)
	end
	if wen then
		if w.mood ~= "cower" then d.repath = 9 end
		fleeFrom(d,wen.pos,"cower")
		return
	end

	if not owner or not owner.bed then d.alert = nil end
	if owner and owner.alive and d.order=="heel" then
		if owner.bed then
			watchBed(d,owner,incoming(d, owner))
		elseif not d.defending and d.hp >= FIGHT_HEALTH*d.maxHp and clock >= (d.easyTill or 0) then
			local foe = incoming(d, owner)
			if foe then Dogs.defend(owner,foe) end
		end
	end

	if d.defending or d.order == "attack" or d.order == "draw" then
		local foe = if d.targetId then Brain.all[d.targetId] else nil
		local fitToFight = d.hp >= FIGHT_HEALTH*d.maxHp and owner and owner.alive
		local inRange = owner and foe and (if d.defending then withinGuard(d, owner, foe) else flat(foe.pos, owner.pos) <= 58)
		if fitToFight and (d.defending or d.order=="attack") and foe and not foe.dead and not foe.k.tame and owner and inRange and clock < d.orderTill then
			engage(d, foe)
			return
		elseif fitToFight and d.order == "draw" and d.orderAt and clock < d.orderTill then
			local dest = d.orderAt
			if clock >= d.nextBark then
				d.nextBark, d.noticedUntil = clock + 2.1, clock + 14
				say(d, "Alert", 88, .7)
			end
			local hunter = nearestThreatInfected(d, 9, true)
			if hunter then
				fleeFrom(d, hunter.pos, "cower")
			elseif flat(dest, w.pos) > 4 then
				track(d, dest, d.stats.runSpeed, "rear", .42)
			else
				pause(d, "rear", nil)
			end
			return
		end
		if not d.defending then d.order, d.orderAt = "heel", nil end
		d.targetId, d.repath, d.defending = nil, 9, nil
		sendState(d)
		syncAnchor(d, true)
	end

	if makeWay(d) then return end

	if d.order == "stay" and d.orderAt then
		local dist = flat(d.orderAt,w.pos)
		if dist > .7 and People.clear(d.orderAt) > 2.6 then
			track(d,d.orderAt,math.clamp(dist*1.5,3.5,d.stats.walkSpeed),"stalk",.35)
			return
		end
		pause(d,Dog.SIT,if owner then owner.eye else nil)
		tickWound(d,dt,true)
	elseif owner and owner.alive then
		follow(d,owner,dt)
	else
		pause(d,Dog.SIT,nil)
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
	elseif d.guard then
		HouseDogs.mind(d, dt, clock)
	else
		tamedMind(d, dt)
	end
	syncAnchor(d)
end

-- Public player actions -------------------------------------------------------------------------------------------------------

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
	if not p.alive or p.down or (p.pos - d.w.pos).Magnitude > 10 or not Brain.clear(d.w.pos + UP*1.6, p.eye) then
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
	d.warn = 0
	d.tame = math.min(1, d.tame + gain)
	d.calmAt = 0
	Brain.become(d.w, "curious", "clutch")
	if d.tame >= 1 then
		-- Tamed! Enforce max 3 saved, 1 active following (stow old active if replacing)
		removeFromPack(d)
		Dogs.kennel[p.player] = list
		local prev = Dogs.active[p.player]
		if prev and prev ~= d and not prev.w.dead then
			stow(p.player,prev)
		end
		d.wild = false
		protect(d.w)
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
	if not p.alive or p.down or (p.pos - d.w.pos).Magnitude > 10 or not Brain.clear(d.w.pos + UP*1.6, p.eye) then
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
	if not p.alive or p.down or (p.pos - d.w.pos).Magnitude > 10 or not Brain.clear(d.w.pos + UP*1.6, p.eye) then
		return false, "far"
	end
	if d.hp >= d.maxHp and d.scar == 0 then return false, "well" end
	local healAmt, trustAmt, scarCut = 0, 0, 0
	if consume(p, "cooked") then
		healAmt, trustAmt, scarCut = 38, 0.08, 0.02
	elseif consume(p, "rags") then
		healAmt, trustAmt, scarCut = 22, 0.05, 0.02
	elseif consume(p,"plantbandage") then
		healAmt, trustAmt, scarCut = 12, .025, .01
	elseif consume(p, "meat") then
		healAmt, trustAmt, scarCut = 20, 0.04, 0.01
	else
		return false, "none"
	end
	d.fedAt = clock
	d.scar = math.max(0, d.scar - scarCut)
	d.trust = math.min(1, d.trust + trustAmt)
	refreshStats(d)
	d.hp = math.min(d.hpCap, d.hp + healAmt)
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
	if not p.alive or p.down then return false, "invalid" end
	if aimPos and not (aimPos.Magnitude < 1e5) then return false, "invalid" end
	if (order == "attack" or order == "draw") and d.hp < FIGHT_HEALTH*d.maxHp then return false, "hurt" end
	d.repath = 9
	if order == "heel" then
		d.easyTill = clock + 8
		d.trail = nil
		d.defending = nil
		d.order, d.orderAt, d.targetId = "heel", nil, nil
		d.lost = if flat(d.w.pos, p.pos) > 60 then { least = 0, since = -99, at = d.w.pos } else nil
		sendState(d)
		syncAnchor(d, true)
		return true, "heel"
	elseif order == "stay" then
		d.defending = nil
		d.order, d.orderAt, d.targetId = "stay", d.w.pos, nil
		d.trail = nil
		pause(d,Dog.SIT,p.eye)
		sendState(d)
		syncAnchor(d, true)
		return true, "stay"
	elseif order == "draw" then
		local look = if aimPos then unit(aimPos - p.pos, p.root.CFrame.LookVector) else unit(p.root.CFrame.LookVector, Vector3.zAxis)
		local raw = p.pos + look * (if aimPos then math.clamp(flat(p.pos, aimPos), 9, 45) else 36)
		local dest = fit(raw.X, raw.Z) or Vector3.new(raw.X, Land.height(raw.X, raw.Z), raw.Z)
		d.defending = nil
		d.order = "draw"
		d.orderAt = dest
		d.orderTill = clock + 8
		d.targetId = nil
		d.noticedUntil = math.max(d.noticedUntil, clock + 22)
		d.nextBark = clock + 2.1
		say(d, "Alert", 88, 0.7)
		sendState(d)
		syncAnchor(d, true)
		return true, "draw"
	elseif order == "attack" then
		local axis = unit(((aimPos or p.pos + p.root.CFrame.LookVector) - p.pos)*FLAT, p.root.CFrame.LookVector)
		local best: Brain.Infected?, score = nil, math.huge
		for _, o in Brain.all do
			local offset = (o.pos - p.pos)*FLAT
			local along = offset:Dot(axis)
			local miss = (offset - axis * along).Magnitude
			if not o.dead and not o.k.tame and o.state ~= "root" and along > 0 and along < 55
				and miss < 2.5 + .12*along and miss + along*.05 < score and Brain.clear(p.eye, o.pos+UP*2) then
				best, score = o, miss + along*.05
			end
		end
		if not best then
			return false, "notarget"
		end
		d.defending = nil
		d.order = "attack"
		d.targetId = best.id
		d.orderTill = clock + 14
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
	clean = Save.dogName(clean)
	if clean == "" then return false, "empty" end
	local filtered: string? = nil
	local ok, result = pcall(function()
		local res = TextService:FilterStringAsync(clean, p.player.UserId)
		return res:GetNonChatStringForBroadcastAsync()
	end)
	if ok and type(result) == "string" and #result > 0 then
		filtered = Save.dogName(result)
	elseif Dogs.allowUnfilteredForTest then
		filtered = clean
	end
	if Dogs.all[dogId] ~= d or d.w.dead then return false, "invalid" end
	if not filtered or filtered == "" or string.find(filtered,"#",1,true) then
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
	for _, g in Dogs.all do
		if g.guard and g.owner == player and not g.w.dead then syncKennelRecord(g) end
	end
	local out: { SavedDog } = {}
	for i = 1, math.min(MAX_SAVED, #list) do
		local s = list[i]
		table.insert(out, {
			uid = s.uid,
			name = Save.dogName(s.name),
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
	local chosen = 1
	for i, dog in page.dogs do
		if type(dog) == "table" and dog.active == true and Dog.BREEDS[dog.breed] then chosen = i break end
	end
	for i = 1, math.min(MAX_SAVED, #page.dogs) do
		local s = page.dogs[i]
		if type(s) == "table" and type(s.breed) == "string" and Dog.BREEDS[s.breed] then
			local rec: SavedDog = {
				uid = if type(s.uid) == "string" and #s.uid > 0 then s.uid else ("dog_" .. tostring(i) .. "_" .. tostring(player.UserId)),
				name = if type(s.name) == "string" and #s.name > 0 then Save.dogName(s.name) else Dog.BREEDS[s.breed].label,
				breed = s.breed,
				coat = if type(s.coat) == "string" and table.find(Dog.COATS, s.coat) then s.coat else "tan",
				seed = if type(s.seed) == "number" then s.seed else 1000 + i,
				trust = if type(s.trust) == "number" then math.clamp(s.trust, 0, 1) else 0.25,
				scar = if type(s.scar) == "number" then math.clamp(s.scar, 0, 0.35) else 0,
				hp = if type(s.hp) == "number" then math.max(1, s.hp) else 80,
				active = s.active == true,
			}
			table.insert(list, rec)
			rec.active = i == chosen
		end
	end
	if p and #list > 0 then
		local rec = list[1]
		for _,s in list do if s.active then rec = s break end end
		local at = p.pos - p.root.CFrame.LookVector * 5 + Vector3.new(2, 0, 2)
		recall(p,rec,Vector3.new(at.X,Land.height(at.X, at.Z),at.Z))
	end
end

-- The ones that aren't with you live in the last kept house you were in (HouseDogs)
local function guardOf(player: Player, uid: string): DogRec?
	for _, d in Dogs.all do
		if d.guard and d.owner == player and d.uid == uid and not d.w.dead then return d end
	end
	return nil
end

local function clearGuards(player: Player)
	for _, g in Dogs.all do
		if g.guard and g.owner == player then putAway(player, g) end
	end
end

HouseDogs.kit = {
	spare = function(player: Player): { any }
		local out, active = {}, Dogs.active[player]
		if active then
			for _, rec in Dogs.kennel[player] or {} do
				if rec.uid ~= active.uid then table.insert(out, rec) end
			end
		end
		return out
	end,
	out = guardOf,
	bring = function(player: Player, rec: any, at: Vector3, guard: HouseDogs.Guard): any
		local d = spawnOne(rec.breed, rec.coat, rec.seed, at, false, player, rec.name, rec.uid, rec.trust, rec.scar, rec.hp)
		d.guard = guard
		pause(d, Dog.SIT, nil)
		return d
	end,
	away = putAway, clear = clearGuards, go = track, pause = pause, engage = engage, say = say, makeWay = makeWay, wound = tickWound,
	quit = function(d: DogRec)
		d.noticedUntil = 0
		for _, w in Brain.all do
			if type(w.game) == "table" and w.game.dog == d then clearGame(w) end
		end
	end,
	taken = function(d: DogRec): { Vector3 } return reserved(d) end,
}

function Dogs.leave(player: Player)
	HouseDogs.leave(player)
	clearGuards(player)
	local d = Dogs.active[player]
	if d then
		Dogs.all[d.w.id] = nil
		destroyAnchor(d)
		d.w.dead = true
		Brain.remove(d.w)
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
	Lunge.step(dt, function(w: Brain.Infected): Vector3?
		local d = Dogs.all[w.id]
		local owner = d and d.owner and People.all[d.owner]
		return if owner then owner.pos else nil
	end)
	if not spawned and Director.began ~= 0 and not Director.calm and County.land() == "coast" then
		spawned = true
		for _, pk in PACK_HOMES do
			Dogs.put(pk.at, pk.many)
		end
	end
	for i in Hull.DOGS do
		local id = Boat.dogs[i]
		local d = if id then Dogs.all[id] else nil
		if id and (not d or d.berth ~= i or d.w.aloft ~= ride or d.w.dead) then
			-- (somewhere else altogether, by some other way)
			if d and d.berth == i then d.berth = nil end
			Boat.dogs[i] = nil
		end
		local m = Boat.model
		if m and m:GetAttribute("Dog" .. i) ~= Boat.dogs[i] then m:SetAttribute("Dog" .. i, Boat.dogs[i]) end
	end
	for id, d in Dogs.all do
		if Brain.all[id] ~= d.w then
			Dogs.all[id] = nil
			removeFromPack(d)
			destroyAnchor(d)
		elseif not d.w.dead then
			if d.noticedUntil > 0 and clock >= d.noticedUntil then
				d.noticedUntil = 0
				sendState(d)
			end
			syncAnchor(d)
		end
	end
	tick += dt
	if tick < 0.5 then
		return
	end
	tick = 0
	for _, p in People.list do
		HouseDogs.tick(p, clock)
		DogSense.remember(p)
	end
	for _, d in Dogs.active do mislaid(d) end
	hunger()
end

return Dogs
