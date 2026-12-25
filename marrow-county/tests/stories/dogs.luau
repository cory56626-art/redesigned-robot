-- Wild & tamed dogs: breed stats, crouch/meat taming, self-defence, infected targeting filter, orders, wounds/scars, care, rename, and permanent death
return function(P)
	local e, V = P.e, P.V
	local Dogs, Brain, People, Director, Noise = P.server("Dogs"), P.server("Brain"), P.server("People"), P.server("Director"), P.server("Noise")
	local Dog = e:require(e.game:GetService("ReplicatedStorage").Shared.Dog, "server")
	local me = People.all[e.player]
	Director.calm = true
	me.bornAt = 1e9
	Dogs.allowUnfilteredForTest = true
	for _, w in Brain.all do Brain.remove(w) end
	table.clear(Dogs.all)
	Dogs.active[e.player] = nil
	Dogs.kennel[e.player] = nil

	local right, wrong = 0, 0
	local function want(ok, what, more)
		if ok then right += 1 else wrong += 1 end
		P.say(if ok then "right:" else "WRONG:", what, more or "")
	end

	-- 1. Breed stats, trust scaling, and scar penalty
	local mastiff = Dog.stats("mastiff", 42, 0, 0)
	local hound = Dog.stats("hound", 42, 0, 0)
	local cur = Dog.stats("cur", 42, 0, 0)
	want(mastiff.maxHp > hound.maxHp and mastiff.bite > hound.bite, "mastiff tougher & harder bite than hound")
	want(hound.runSpeed > mastiff.runSpeed and hound.nose > mastiff.nose, "hound faster & keener nose than mastiff")
	want(cur.quiet < mastiff.quiet, "cur quieter than mastiff")

	local trusted = Dog.stats("shepherd", 99, 1.0, 0)
	local base = Dog.stats("shepherd", 99, 0.0, 0)
	local scarred = Dog.stats("shepherd", 99, 0.0, 0.30)
	want(trusted.maxHp > base.maxHp and trusted.bite > base.bite, "trust improves stats slightly")
	want(scarred.hpCap < base.maxHp and scarred.bite < base.bite, "scars lower hpCap & bite")

	-- 2. Wild dog look parsing & Beasts templates exist
	local beasts = e.game:GetService("ReplicatedStorage"):FindFirstChild("Beasts")
	want(beasts ~= nil and #beasts:GetChildren() >= 8, "Beasts folder includes all 4 goats/wendigo + 4 dogs", if beasts then tostring(#beasts:GetChildren()) else "nil")
	for _, b in Dog.BREED_LIST do
		local tpl = beasts and beasts:FindFirstChild("dog_" .. b)
		want(tpl ~= nil, "dog_" .. b .. " template exists")
		local coat = tpl and tpl:GetAttribute("Coat_merle")
		want(type(coat) == "string" and string.find(coat, "rbxassetid://") == 1, "dog_" .. b .. " has Coat_merle")
	end
	local pb, pc = Dog.parseLook(Dog.look("hound", "brindle"))
	want(pb == "hound" and pc == "brindle", "parseLook round-trips breed and coat")

	-- 3. Uncrouched fast approach spooks wild dog; crouch + cooked meat tames cleanly
	local wild = Dogs.spawn("hound", "brindle", me.pos + V.new(4, 0, 0), true, nil, 777)
	me.counts.cooked = 2
	me.counts.meat = 2
	me.counts.rags = 1
	me.crouch = false
	me.vel = V.new(8, 0, 0)
	local okFast, whyFast = Dogs.offer(me, wild.w.id)
	want(not okFast and whyFast == "spooked", "uncrouched fast offer spooks wild dog", tostring(whyFast))
	want(me.counts.cooked == 2, "spooked offer consumes no meat")

	me.crouch = true
	me.vel = V.zero
	local ok1, why1 = Dogs.offer(me, wild.w.id)
	want(ok1 and why1 == "fed" and wild.wild and wild.tame >= 0.5, "first crouched cooked offer builds tame", tostring(wild.tame))
	local ok2, why2 = Dogs.offer(me, wild.w.id)
	want(ok2 and why2 == "tamed" and not wild.wild and wild.owner == e.player, "second crouched cooked offer tames dog", tostring(why2))
	want(Dogs.active[e.player] == wild and math.abs(wild.trust - 0.25) < 0.01, "tamed dog active with 0.25 trust")
	want(wild.anchor ~= nil and wild.anchor:GetAttribute("Use") == "dog" and wild.anchor:GetAttribute("Wild") == false, "anchor synced after taming")

	-- 4. Wild dog self-defence: warns/grows hostile when uncrouched player rushes close
	local wild2 = Dogs.spawn("shepherd", "bicolor", me.pos + V.new(5, 0, 0), true, nil, 888)
	me.crouch = false
	me.vel = V.new(9, 0, 0)
	local hpBefore = me.hp
	for _ = 1, 6 do
		Dogs.step(0.2)
		wild2.w.think = 0
		Brain.step(0.2)
	end
	want(wild2.w.mood == "loom" or wild2.w.mood == "attack" or me.hp < hpBefore, "wild dog defends against rushing player", tostring(wild2.w.mood))

	-- 5. Infected hunt wild dogs, STRICTLY ignore un-noticed tamed dogs, engage noticed tamed dogs after draw
	table.clear(Brain.all)
	local tamed = Dogs.spawn("mastiff", "black", V.new(100, 10, 100), false, e.player, 1234)
	Dogs.active[e.player] = tamed
	Dogs.kennel[e.player] = { { uid = tamed.uid, name = tamed.name, breed = tamed.breed, coat = tamed.coat, seed = tamed.seed, trust = tamed.trust, scar = tamed.scar, hp = tamed.hp, active = true } }
	tamed.noticedUntil = 0
	local z1 = Brain.spawn("fresh", "fresh_denim", V.new(112, 10, 100), V.new(-1, 0, 0), "wander", nil, false)
	for _ = 1, 20 do
		Dogs.nextHunt = 0
		Dogs.step(0.6)
	end
	want(z1.game == nil, "infected strictly ignores un-noticed tamed dog")

	-- Draw order makes tamed dog noticeable and emits loud bark noise
	me.pos = V.new(96, 10, 100)
	me.eye = me.pos + V.new(0, 5, 0)
	tamed.w.pos = V.new(100, 10, 100)
	local loudBark = 0
	local oldEmit = Noise.emit
	Noise.emit = function(pos, level, loss, who, kind)
		if kind == "voice" and level >= 80 then loudBark += 1 end
		return oldEmit(pos, level, loss, who, kind)
	end
	local okDraw = Dogs.order(me, "draw", V.new(118, 10, 100))
	Noise.emit = oldEmit
	want(okDraw and tamed.order == "draw" and loudBark >= 1, "draw order emits loud bark", tostring(loudBark))
	local huntedNoticed = false
	for _ = 1, 25 do
		Dogs.nextHunt = 0
		Dogs.step(0.6)
		if type(z1.game) == "table" and z1.game.dog == tamed then huntedNoticed = true; break end
	end
	want(huntedNoticed, "infected engages tamed dog after draw order")

	-- Wild dog hunted by infected
	local z2 = Brain.spawn("fresh", "fresh_denim", V.new(310, 10, 300), V.new(-1, 0, 0), "wander", nil, false)
	local wild3 = Dogs.spawn("cur", "white", V.new(300, 10, 300), true, nil, 999)
	z2.game = nil
	tamed.noticedUntil = 0
	tamed.w.pos = V.new(800, 10, 800)
	local huntedWild = false
	for _ = 1, 25 do
		Dogs.nextHunt = 0
		Dogs.step(0.6)
		if type(z2.game) == "table" and z2.game.dog == wild3 then huntedWild = true; break end
	end
	want(huntedWild, "infected hunts wild dog")

	-- 6. Wounds, licking slow heal up to hpCap, and care (rags/meat) + pet
	tamed.w.pos = me.pos + V.new(3, 0, 0)
	tamed.order = "stay"
	tamed.orderAt = tamed.w.pos
	tamed.hp = 40
	tamed.w.hp = 40
	tamed.scar = 0.2
	local st = Dog.stats(tamed.breed, tamed.seed, tamed.trust, tamed.scar)
	tamed.hpCap = st.hpCap
	local hpStart = tamed.hp
	for _ = 1, 20 do
		tamed.w.think = 0
		Brain.step(0.25)
	end
	want(tamed.hp > hpStart and tamed.hp <= tamed.hpCap, "untreated wounded dog slowly licks up toward hpCap", tostring(tamed.hp))

	local beforeHeal = tamed.hp
	local beforeTrust = tamed.trust
	local okHeal, healWhy = Dogs.heal(me, tamed.w.id)
	want(okHeal and tamed.hp > beforeHeal and tamed.trust > beforeTrust, "healing with rags restores hp and trust", tostring(healWhy))

	local beforePet = tamed.trust
	tamed.petAt = -99
	local okPet, petWhy = Dogs.pet(me, tamed.w.id)
	want(okPet and tamed.trust > beforePet, "petting increases trust", tostring(petWhy))

	-- 7. Rename trims and stores name
	local okName, newName = Dogs.rename(me, tamed.w.id, "  Copper  ")
	want(okName and newName == "Copper" and tamed.name == "Copper", "rename trims and updates dog name", tostring(newName))

	-- 8. Permanent death removes dog from active and kennel
	Brain.struck(tamed.w, "chest", 9999, V.zero, 50, nil)
	want(Dogs.all[tamed.w.id] == nil and Dogs.active[e.player] == nil, "dead dog removed from active & all")
	local foundInKennel = false
	for _, s in (Dogs.kennel[e.player] or {}) do
		if s.uid == tamed.uid then foundInKennel = true end
	end
	want(not foundInKennel, "dead dog permanently removed from kennel")

	-- 9. Kinematic check across ALL 4 dog breeds and modes (no NaNs, no leg clipping through torso, no ragdoll on lick)
	local Shared = e.game:GetService("ReplicatedStorage").Shared
	local Rig = e:require(Shared.Rig, "server")
	local Beast = e:require(Shared.Beast, "server")
	local function flatGround(p)
		return V.new(p.X, 0, p.Z), V.new(0, 1, 0)
	end
	local function isFinite(cf)
		local p = cf.Position
		return p.X == p.X and p.Y == p.Y and p.Z == p.Z and math.abs(p.X) < 1e4 and math.abs(p.Y) < 1e4 and math.abs(p.Z) < 1e4
	end
	local modes = {
		{ "still", 0 }, { "still", 4 }, { "still", 9 }, { "still", 17 },
		{ "bark", 0 }, { "warn", 0 }, { "strike", 4 }, { "lick", 0 },
		{ "scent", 2 }, { "guard", 0 }, { "listen", 0 }, { "pursue", 15 },
		{ "happy", 0 }, { "heel", 6 }, { "flee", 18 }, { "dead", 0 },
	}
	for _, bname in Dog.BREED_LIST do
		local tpl = beasts:FindFirstChild("dog_" .. bname)
		local clone = tpl:Clone()
		local rig = Rig.read(clone)
		local body = Beast.new(rig, Dog.plan, 101, V.new(0, 0, 0), V.new(0, 0, -1), flatGround)
		local okAll, detail = true, ""
		for _, spec in modes do
			local m, spd = spec[1], spec[2]
			local vel = V.new(0, 0, -spd)
			for f = 1, (if m == "dead" then 35 else 24) do
				Beast.step(body, 1 / 30, { pos = body.at + vel * (1 / 30), vel = vel, face = V.new(0, 0, -1), mode = m, jaw = 0, near = 1 })
				if m ~= "dead" then
					local function toe(part)
						return rig.world[rig.index[part]].Position.Z - body.at.Z
					end
					local front = math.max(toe("ToeL"), toe("ToeR"))
					local back = math.min(toe("HoofL"), toe("HoofR"))
					if front >= .35 or back <= -.35 or front >= back then
						okAll, detail = false, string.format("%s frame %d front %.2f back %.2f", m, f, front, back)
						break
					end
				end
			end
			for i, cf in rig.world do
				if not isFinite(cf) then
					okAll, detail = false, m .. " nan on " .. rig.joints[i].name
					break
				end
			end
			if not okAll then break end
			if m == "lick" and body.heap ~= nil then
				okAll, detail = false, "lick triggered ragdoll heap"
				break
			end
			if m == "dead" then
				if body.heap == nil then
					okAll, detail = false, "dead did not trigger ragdoll heap"
					break
				end
			else
				local rootInv = V.new(body.at.X, body.at.Y, body.at.Z)
				local chestCf = rig.world[rig.index.Chest]
				local ll = chestCf:PointToObjectSpace(rig.world[rig.index.LoArmL].Position)
				local lr = chestCf:PointToObjectSpace(rig.world[rig.index.LoArmR].Position)
				local tl = rig.world[rig.index.ToeL].Position - rootInv
				local tr = rig.world[rig.index.ToeR].Position - rootInv
				local hl = rig.world[rig.index.HoofL].Position - rootInv
				local hr = rig.world[rig.index.HoofR].Position - rootInv
				if math.abs(ll.X) < 0.14 or math.abs(lr.X) < 0.14 then
					okAll, detail = false, string.format("%s elbow collapsed chestX=(%.2f, %.2f)", m, ll.X, lr.X)
					break
				end
				if spd == 0 then
					if tl.Z >= -0.45 or tr.Z >= -0.45 then
						okAll, detail = false, string.format("%s front toe clipped back z=(%.2f, %.2f)", m, tl.Z, tr.Z)
						break
					end
					if hl.Z <= 0.45 or hr.Z <= 0.45 then
						okAll, detail = false, string.format("%s hind hoof forward z=(%.2f, %.2f)", m, hl.Z, hr.Z)
						break
					end
				else
					if tl.Z >= 0.35 or tr.Z >= 0.35 then
						okAll, detail = false, string.format("%s@%d front toe behind pelvis z=(%.2f, %.2f)", m, spd, tl.Z, tr.Z)
						break
					end
					if hl.Z <= -0.35 or hr.Z <= -0.35 then
						okAll, detail = false, string.format("%s@%d hind hoof ahead of chest z=(%.2f, %.2f)", m, spd, hl.Z, hr.Z)
						break
					end
					if (tl.Z + tr.Z) * 0.5 >= (hl.Z + hr.Z) * 0.5 - 0.6 then
						okAll, detail = false, string.format("%s@%d front/hind crossed f=%.2f h=%.2f", m, spd, (tl.Z + tr.Z) * 0.5, (hl.Z + hr.Z) * 0.5)
						break
					end
				end
			end
		end
		clone:Destroy()
		want(okAll, "dog_" .. bname .. " Beast.step kinematics valid across " .. #modes .. " poses", detail)
	end

	-- 10. Original canine audio assertions (no goat hoof/bleat reuse)
	local SoundBank = e:require(Shared.SoundBank, "server")
	local Hooves = e:require(e.game:GetService("ReplicatedStorage").Client.Hooves, "server")
	want(Hooves.kinds.dog.tread == "DogPaw", "dog tread uses DogPaw instead of GoatHoof", tostring(Hooves.kinds.dog.tread))
	want(Hooves.kinds.dog.canine == true, "dog kind flagged canine (skips goat bells & grazing)")
	local reqSounds = { "DogPawSoft", "DogPawHard", "DogPawWood", "DogAlert", "DogGrowl", "DogAttack", "DogHurt", "DogDie", "DogIdle", "DogHappy", "DogLick" }
	for _, sname in reqSounds do
		local entry = SoundBank.sounds[sname]
		local valid = type(entry) == "table" and type(entry.layers) == "table" and #entry.layers > 0 and #entry.layers[1].clips > 0 and type(entry.layers[1].clips[1].id) == "number"
		want(valid, "SoundBank." .. sname .. " defined with valid clips")
	end

	P.say(string.format("dogs: %d right, %d wrong", right, wrong))
	assert(wrong == 0)
end
