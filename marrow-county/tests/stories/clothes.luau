-- where the clothes are: each of the ones that's always there, what the button says about it, and putting it on
return function(P)
	local e, V = P.e, P.V
	local rs = e.game:GetService("ReplicatedStorage")
	local Interact, Input, Hud, Worn, Body = P.client("Interact"), P.client("Input"), P.client("Hud"), P.client("Worn"), P.client("Body")
	local People, Director, Brain = P.server("People"), P.server("Director"), P.server("Brain")
	local Outfit = e:require(rs.Shared.Outfit, "server")
	local good, bad = 0, 0
	local function want(ok, ...) if ok then good += 1 else bad += 1 P.say("WRONG:", ...) end end
	Director.calm = true
	local me = People.all[e.player]
	local all = {}
	for _, x in e.game:GetService("CollectionService"):GetTagged("Use") do
		if x:GetAttribute("Use") == "take" and Outfit.all[x:GetAttribute("Item") or ""] and x:IsDescendantOf(e.workspace) then table.insert(all, x) end
	end
	table.sort(all, function(a, b) return a.Position.X < b.Position.X end)
	want(#all == 10, "ten of them lying about", #all)
	local swaps = 0
	for _, x in all do
		local name, at = x:GetAttribute("Item"), x.Position
		for _, w in Brain.all do Brain.remove(w) end
		-- stood back from it, on whichever side there's a floor and a clear view of it
		local found
		for _, r in { 4.2, 3.2 } do
			for a = 0, 7 do
				if not found then
					local t = a / 8 * 6.283
					P.put(at.X + math.cos(t) * r, at.Z + math.sin(t) * r, at.Y - 0.4)
					P.face(at)
					P.run(0.35)
					local c = Interact.choice
					if c and c.key == "take" and (c.at - at).Magnitude < 0.1 then found = c end
				end
			end
		end
		want(found, "can't be got at:", name, at)
		if found then
			P.face(at) P.run(0.2)
			P.say(name, found.verb, (string.gsub(found.label, "\n", " | ")))
			P.shot(name)
			local before = me.outfit[Outfit.all[name].place]
			want(found.verb == (if before then "TAKE" else "WEAR"), "the button says", found.verb)
			found.start()
			P.run(0.7)
			if before then
				want(#me.spare > 0 and me.spare[#me.spare].name == name, name, "isn't in the pack")
			else
				want(me.outfit[Outfit.all[name].place] and me.outfit[Outfit.all[name].place].name == name, name, "isn't on")
				want(Worn.on[Outfit.all[name].place] and Worn.on[Outfit.all[name].place].name == name, "and you don't know it")
			end
			want(not x.Parent, "it's still there")
			P.shot(name .. ", taken")
		end
	end
	P.say(string.format("clothes: %d right, %d wrong", good, bad))
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
