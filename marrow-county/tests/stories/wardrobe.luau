-- what you wear and what you carry, with nobody looking: ten places, more with a pack on, on, off, swapped, torn, mended,
-- hung up, lost and had back again; and blows that land somewhere
return function(P)
	local e, V = P.e, P.V
	local rs = e.game:GetService("ReplicatedStorage")
	local People, Brain, Director, Packs, Save, Home = P.server("People"), P.server("Brain"), P.server("Director"), P.server("Packs"), P.server("Save"), P.server("Home")
	local Items, Net, Outfit = e:require(rs.Shared.Items, "server"), e:require(rs.Shared.Net, "server"), e:require(rs.Shared.Outfit, "server")
	local bad, good = 0, 0
	local function want(ok, ...) if ok then good += 1 else bad += 1 P.say("WRONG:", ...) end end
	Director.calm = true
	for _, w in Brain.all do Brain.remove(w) end
	P.put(20, 300)
	P.run(1)
	local me = People.all[e.player]
	local function act(...) e:say(Net.Act, ...) P.run(0.15) end
	local function near(name)
		local n, part = 0, nil
		Home.lying(function(x, item, count) if item == name and (x.Position - me.pos).Magnitude < 5 then n += count part = x end end)
		return n, part
	end
	local function empty() for k in me.counts do me.counts[k] = 0 end table.clear(me.spare) table.clear(me.outfit) People.sendOutfit(me) P.run(0.1) end
	local function fill(n) local i = 0 for _, k in { "nails", "plank", "food", "water", "tape", "wire", "stone", "wood", "stick", "cord", "moss", "fibre", "cloth", "metal", "ore", "bottle", "saw", "knife", "weight", "flare", "rags", "hide", "meat", "vinegar", "pebbles" } do if i < n then me.counts[k] = 1 i += 1 end end People.sendBag(me) end
	-- ten to begin with
	empty()
	for _, k in { "nails", "plank", "food", "water", "tape", "wire", "stone", "wood", "stick", "cord", "moss" } do People.give(me, k, 1) end
	want(Items.used(me.counts) == 10 and me.counts.moss == 0, "ten, and no more", Items.used(me.counts))
	want(People.give(me, "nails", 9) == 9, "more of what you've got already is still all right")
	want(People.give(me, "quiver", 1) == 1 and People.give(me, "wovenpack", 1) == 1, "what's worn doesn't take a place")
	want(People.give(me, "moss", 3) == 3 and Items.room(me.counts) == 15, "five more, with a woven pack", Items.room(me.counts))
	want(P.client("Interact").bag.counts.moss == 0 or Items.room(me.counts) == 15, "and you've been told")
	-- on it goes, and into the pack if there's something there
	empty()
	want(People.give(me, "workcoat", 1, 0.6) == 1 and me.outfit.body.name == "workcoat" and me.outfit.body.wear == 0.6, "it didn't go on")
	want(People.give(me, "oilskin", 1, 0.9) == 1 and me.outfit.body.name == "workcoat" and me.spare[1].name == "oilskin", "the second one goes in the pack")
	want(Items.rooms[me.counts].n == 12, "thirteen places, and one of them's an oilskin", Items.rooms[me.counts].n)
	want(me.model:GetAttribute("Worn") == "workcoat", "nobody else can see it", me.model:GetAttribute("Worn"))
	act("dress", 1, me.bagRevision - 1)
	want(me.outfit.body.name == "workcoat", "an old bag is an old bag")
	act("dress", 1, me.bagRevision)
	want(me.outfit.body.name == "oilskin" and me.spare[1].name == "workcoat" and #me.spare == 1, "one for the other")
	act("dress", 1, me.bagRevision)
	fill(12)
	act("dress", 1, me.bagRevision)
	want(me.outfit.body.name == "workcoat", "there's more in the pockets than there'd be room for")
	act("doff", "body")
	want(me.outfit.body ~= nil, "and it can't come off, for the same reason")
	act("doff", "body", true)
	want(me.outfit.body ~= nil, "or be dropped")
	fill(0) for k in me.counts do me.counts[k] = 0 end fill(4)
	act("doff", "body")
	want(me.outfit.body == nil and #me.spare == 2, "off, and folded up")
	act("discard", "spare1", 1, me.bagRevision)
	want(#me.spare == 1 and near("oilskin") == 1, "one of them on the floor", #me.spare, near("oilskin"))
	local _, on = near("oilskin")
	want(on and math.abs(on:GetAttribute("Wear") - 0.9) < 0.01, "as worn as it was")
	act("take", on)
	want(me.outfit.body and me.outfit.body.name == "oilskin" and near("oilskin") == 0, "and picked up again, on")
	-- full up: it's one for the other, there on the floor
	for k in me.counts do me.counts[k] = 0 end
	table.clear(me.spare)
	fill(11)
	e.cx = "server"
	local lay = Home.lay
	lay("deputyvest", me.pos + V.new(0, 0.05, 2), 1, 1)
	local _, vest = near("deputyvest")
	act("take", vest)
	want(me.outfit.body.name == "deputyvest" and near("oilskin") == 1 and #me.spare == 0, "swapped", me.outfit.body.name, near("oilskin"))
	-- a rucksack, and only one back
	empty()
	People.give(me, "wovenpack", 1)
	People.give(me, "rucksack", 1)
	want(me.counts.wovenpack == 1 and #me.spare == 1, "it's in the woven one")
	act("dress", 1, me.bagRevision)
	want(me.counts.wovenpack == 0 and me.outfit.back.name == "rucksack" and near("wovenpack") == 1, "one comes off for the other")
	want(Items.room(me.counts) == 20, "twenty places", Items.room(me.counts))
	local _, woven = near("wovenpack")
	act("take", woven)
	want(me.counts.wovenpack == 0 and near("wovenpack") == 1, "not two of them")
	fill(18)
	act("doff", "back", true)
	want(me.outfit.back ~= nil, "it's got half the county in it")
	-- where it hurts
	People.sendBody(me, true)
	local Body = P.client("Body")
	me.bornAt, me.graced = -100, 0
	local total = 0
	e.cx = "server"
	for _ = 1, 6 do People.hurt(me, 5, me.pos + V.new(3, 0, 0), "claw") end
	for _, n in me.hurts do total += n end
	want(math.abs(total - 30) < 0.01, "all of it's somewhere", total)
	me.bleed = 0
	me.hp = 85
	People.sendBody(me, true)
	total = 0
	for _, n in me.hurts do total += n end
	want(math.abs(total - 15) < 0.01, "and gets better all over", total)
	-- a coat takes some of it, and pays for it
	me.outfit.arms = { name = "bracers", wear = 1 }
	me.hp = 100
	People.hurt(me, 10, me.pos + V.new(3, 0, 0), "guard")
	want(math.abs(me.hp - 96.8) < 0.01 and me.outfit.arms.wear < 1, "two thirds of it stopped on the tin", me.hp)
	me.outfit.arms.wear = 0.001
	People.hurt(me, 10, me.pos + V.new(3, 0, 0), "guard")
	want(me.outfit.arms.wear == 0 and string.find(me.model:GetAttribute("Worn"), "bracers~", 1, true), "in rags, and it shows")
	me.hp = 100
	People.hurt(me, 10, me.pos + V.new(3, 0, 0), "guard")
	want(math.abs(me.hp - 90) < 0.01, "and no more use", me.hp)
	-- mended, on you and in the pack
	for k in me.counts do me.counts[k] = 0 end
	me.outfit.head = { name = "woolhat", wear = 0.2 }
	table.insert(me.spare, { name = "workcoat", wear = 0.1 })
	me.counts.cloth = 2
	People.sendBag(me)
	act("patch", "head")
	want(math.abs(me.outfit.head.wear - 0.7) < 0.01 and me.counts.cloth == 1, "a patch on the hat")
	P.run(1.3)
	act("patch", #me.spare)
	want(math.abs(me.spare[#me.spare].wear - 0.6) < 0.01 and me.counts.cloth == 0, "and one on the coat", me.spare[#me.spare].wear)
	P.run(1.3)
	me.counts.metal = 1
	act("patch", "arms")
	want(me.outfit.arms.wear == 0 and me.counts.metal == 1, "tin wants a bench")
	-- one tool for another on your belt
	me.slots, me.hand = { { name = "hammer", wear = 1 }, { name = "bat", wear = 1 } }, 1
	People.sendBag(me)
	act("shift", 1, 3, me.bagRevision)
	want(me.slots[3].name == "hammer" and not me.slots[1] and me.hand == 3, "moved along, and still in your hand")
	act("shift", 3, 2, me.bagRevision)
	want(me.slots[2].name == "hammer" and me.slots[3].name == "bat" and me.hand == 2, "and the two of them changed over")
	-- lost, and had back, all in one
	me.counts.nails = 7
	People.sendBag(me)
	local had = Outfit.write(me.outfit)
	local spares = #me.spare
	me.hp = 1
	People.hurt(me, 400, me.pos + V.new(3, 0, 0), "claw")
	P.run(9)
	me = People.all[e.player]
	want(next(me.outfit) == nil and #me.spare == 0, "it's all gone")
	local x = Packs.all[1]
	want(x and x.w, "somebody's walking about in it")
	P.put(x.w.pos.X, x.w.pos.Z + 9)
	Brain.pin(x.w)
	P.run(1)
	e.cx = "server"
	Brain.struck(x.w, "head", 9999, V.new(0, 0, -5), 30, e.player)
	P.run(1.5)
	local part
	for _, y in Packs.all do part = part or y.part end
	want(part, "there's no pack")
	e.cx = "server"
	me.outfit.head = { name = "hardhat", wear = 1 }
	act("loot", part)
	want(me.outfit.head.name == "hardhat" and me.outfit.back and me.outfit.arms and #me.spare == spares + 1 and #Packs.all == 0, "had it all back", Outfit.write(me.outfit), had, #me.spare, spares)
	-- and into a pack that's been in and out of a page
	local page = Save.pages[e.player]
	Save.fill(e.player, page, false)
	local again = Outfit.unfold(page.spare)
	want(#again == #me.spare and Outfit.write(Outfit.kept(page.outfit)) == Outfit.write(me.outfit), "written down", #again)
	P.say(good, "right,", bad, "wrong")
	P.say(if bad == 0 then "wardrobe ALL RIGHT" else "wardrobe " .. bad .. " WRONG")
end
