-- Persistence test for dogs: legacy save without dogs loads cleanly, Dogs.fill -> Dogs.arrive round-trips name/breed/coat/trust/scar/hp
return function(P)
	local e, V = P.e, P.V
	local Dogs, People, Brain, Director, Save = P.server("Dogs"), P.server("People"), P.server("Brain"), P.server("Director"), P.server("Save")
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

	-- 1. Legacy save with no dogs field loads cleanly
	local legacyPage = { v = 1, at = "", beat = 0, day = 2, hour = 10, kept = {}, gone = {}, hand = 1, told = {}, chosen = {}, learnt = {}, chest = { tools = {}, counts = {} }, taken = { tools = {}, counts = {} } }
	Dogs.arrive(e.player, legacyPage)
	want(Dogs.active[e.player] == nil and #(Dogs.kennel[e.player] or {}) == 0, "legacy save without dogs loads with empty kennel")

	-- 2. Tame/spawn a dog, customize name/trust/scar/hp, fill page, clear runtime, arrive again
	local d = Dogs.spawn("cur", "merle", me.pos + V.new(3, 0, 0), false, e.player, 5555)
	Dogs.active[e.player] = d
	Dogs.kennel[e.player] = { { uid = d.uid, name = "Ranger", breed = "cur", coat = "merle", seed = 5555, trust = 0.62, scar = 0.14, hp = 54, active = true } }
	d.name, d.trust, d.scar, d.hp = "Ranger", 0.62, 0.14, 54
	local savedPage = table.clone(legacyPage)
	Dogs.fill(e.player, savedPage)
	want(type(savedPage.dogs) == "table" and #savedPage.dogs == 1, "Dogs.fill writes 1 saved dog")
	want(savedPage.dogs[1].name == "Ranger" and savedPage.dogs[1].breed == "cur" and savedPage.dogs[1].coat == "merle", "saved metadata matches")

	-- Simulate leaving & rejoining
	Dogs.leave(e.player)
	want(Dogs.active[e.player] == nil and Dogs.kennel[e.player] == nil, "Dogs.leave clears runtime state")
	Dogs.arrive(e.player, savedPage)
	local back = Dogs.active[e.player]
	want(back ~= nil, "Dogs.arrive respawns active dog")
	want(back and back.name == "Ranger" and back.breed == "cur" and back.coat == "merle", "restored dog preserves name/breed/coat")
	want(back and math.abs(back.trust - 0.62) < 0.02 and math.abs(back.scar - 0.14) < 0.02, "restored dog preserves trust and scar")
	want(back and math.round(back.hp) == 54, "restored dog preserves hp", back and tostring(back.hp) or "nil")

	-- 3. Enforce max 3 saved dogs on fill
	table.insert(Dogs.kennel[e.player], { uid = "d2", name = "Two", breed = "hound", coat = "tan", seed = 2, trust = 0.3, scar = 0, hp = 70, active = false })
	table.insert(Dogs.kennel[e.player], { uid = "d3", name = "Three", breed = "mastiff", coat = "black", seed = 3, trust = 0.4, scar = 0, hp = 100, active = false })
	table.insert(Dogs.kennel[e.player], { uid = "d4", name = "Four", breed = "shepherd", coat = "red", seed = 4, trust = 0.5, scar = 0, hp = 80, active = false })
	Dogs.fill(e.player, savedPage)
	want(#savedPage.dogs == 3, "Dogs.fill caps saved dogs at 3", tostring(#savedPage.dogs))

	Dogs.leave(e.player)
	savedPage.dogs[1].active = false
	savedPage.dogs[2].active = true
	Dogs.arrive(e.player, savedPage)
	want(Dogs.active[e.player].uid == "d2", "restores active companion in second slot")

	P.say(string.format("save_dogs: %d right, %d wrong", right, wrong))
	assert(wrong == 0)
end
