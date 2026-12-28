-- everything there is to put on: on a friend from in front and behind, on your own legs, and on your own arms with the watch up
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local Body, Others, Watch, Hands = P.client("Body"), P.client("Others"), P.client("Watch"), P.client("Hands")
	local People, Brain, Director = P.server("People"), P.server("Brain"), P.server("Director")
	local rs = e.game:GetService("ReplicatedStorage")
	local Net, Outfit = e:require(rs.Shared.Net, "server"), e:require(rs.Shared.Outfit, "server")
	local only = require("@lune/process").env.ONLY
	Director.calm = true
	P.run(1)
	local mate = e:join2("Friend")
	local back = false
	e.toMate = function(name, ...)
		if name == "Crew" then
			local _, what = ...
			if typeof(what) == "buffer" then e:say2(Net.Crew, what) end
		end
	end
	e:say2(Net.Report, "ready")
	P.run(0.6)
	for _, w in Brain.all do Brain.remove(w) end
	P.put(20, 300)
	local other, me = People.all[mate], People.all[e.player]
	local function follow()
		if other.root.Parent then
			local flat = CF.new(e.player.Character.HumanoidRootPart.Position) * CF.Angles(0, Body.yaw, 0)
			local at = (flat * CF.new(V.new(0.2, 0, -5.2))).Position
			at = V.new(at.X, P.Land.height(at.X, at.Z) + 2.95, at.Z)
			other.root.CFrame = CF.new(at) * CF.Angles(0, Body.yaw + (if back then 0.5 else 2.7), 0)
		end
	end
	local function run(s) P.run(s, follow) end
	run(1)
	local LOOKS = {
		{ "a", "woolhat", "workcoat", "wraps", "hideleggings", "feltboots" },
		{ "b", "hardhat", "oilskin", "gauntlets", "waders", "rubberboots", "rucksack" },
		{ "c", "hockeyhelmet", "platevest", "bracers", "chaps", "toecaps" },
		{ "d", "hardhat", "hidecoat", "wraps", "hideleggings", "toecaps", "rucksack" },
		{ "a", "hockeyhelmet", "deputyvest", "bracers", "waders", "rubberboots" },
		{ "a" },
	}
	for n, look in LOOKS do
		if only and not string.find(only, tostring(n)) then continue end
		for _, p in { other, me } do
			table.clear(p.outfit)
			for i = 2, #look do
				p.outfit[Outfit.all[look[i]].place] = { name = look[i], wear = 1 }
			end
			People.sendOutfit(p)
		end
		if other.look ~= look[1] then
			other.look = look[1]
			other.model:SetAttribute("Look", look[1])
			P.client("Others").all[mate].look = look[1]
		end
		back = false Body.pitch = -0.12 run(0.6) P.shot(n .. " in front")
		back = true run(0.6) P.shot(n .. " behind")
		Body.pitch = -1.2 run(0.5) P.shot(n .. " looking down")
		Body.pitch = -0.1 Watch.press() run(0.9) P.shot(n .. " the watch")
		Watch.release() Watch.lower() run(0.4)
	end
end
