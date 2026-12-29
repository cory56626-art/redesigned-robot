-- What things are made of, close to: a look at a wall, a floor and the ground in each sort of place. For trying surfaces on in the preview
return function(P)
	local V = P.V
	if require("@lune/process").env.PART == "switch" then -- on, off and on again; and which set this screen's got
		local Finish, Skins = P.e:require(P.e.game:GetService("ReplicatedStorage").Shared.Finish, "client"), P.e:require(P.e.game:GetService("ReplicatedStorage").Shared.Skins, "client")
		local MS = P.e.game:GetService("MaterialService")
		local SMOOTH = require("@lune/roblox").Enum.Material.SmoothPlastic
		local wide, high = string.match(require("@lune/process").env.VIEW or "844x390", "(%d+)x(%d+)")
		local little = math.min(tonumber(wide), tonumber(high)) < 560
		local all = 0
		for _ in Skins do all += 1 end
		local function is(new, when)
			for name, s in Skins do
				local v = MS:FindFirstChild(name)
				assert((v ~= nil) == new, `{when}: {name} {if new then "isn't" else "is still"} there`)
				if not s.asked then
					local now = MS:GetBaseMaterialOverride(s.base)
					assert(now == (if new then name else ""), `{when}: {s.base.Name} is "{now}"`)
				end
			end
			assert(#MS:GetChildren() == (if new then all else 0), when .. ": there's something else there")
		end
		P.run(0.5)
		assert(Finish.small == little, "the wrong set for this screen")
		is(true, "to begin with")
		local first = MS:FindFirstChild("Siding").ColorMap
		local spare = P.e.game:GetService("ReplicatedStorage"):FindFirstChild("SmallSurfaces")
		assert(little == (spare:FindFirstChild("Siding") == nil), "the small set's in the wrong place")
		Finish.wear(false) is(false, "off")
		Finish.wear(false) is(false, "off twice")
		Finish.wear(true) is(true, "on again")
		assert(MS:FindFirstChild("Siding").ColorMap == first, "a different picture from before")
		-- everything that asks for one gets one that's there, and of its own sort
		local n = 0
		for _, d in P.e.workspace:GetDescendants() do
			if d:IsA("BasePart") and d.MaterialVariant ~= "" then
				n += 1
				assert(Skins[d.MaterialVariant] and Skins[d.MaterialVariant].base == d.Material, d.MaterialVariant .. " on " .. d.Material.Name .. ": " .. d:GetFullName())
			end
		end
		assert(n > 1000, "hardly anything asks for one: " .. n)
		-- nothing shines that oughtn't to: SmoothPlastic's dull all over, bar glass, and what's painted or polished
		assert(MS:GetBaseMaterialOverride(SMOOTH) == "Dull", "SmoothPlastic's as it comes")
		local kit = P.e.game:GetService("ReplicatedStorage").Kit.Props
		for name, want in { sedan1 = "Enamel", rifle = "Enamel", gun38_cyl = "Enamel", sofa = "", crate = "", gun12_pump = "Enamel" } do
			assert(kit[name].MaterialVariant == want, name .. "'s " .. kit[name].MaterialVariant)
		end
		local panes = 0
		for _, d in P.e.workspace:GetDescendants() do
			if d:IsA("BasePart") and d.Material == SMOOTH and d.Name == "Glass" and d.MaterialVariant == "Glaze" then panes += 1 end
		end
		assert(panes > 10, "the windows aren't glazed: " .. panes)
		P.say("ALL RIGHT", n .. " ask for their own")
		return
	end
	P.server("Brain").still = true
	P.server("Director").calm = true
	local SETS = {
		house = { { "farmhouse, living room", -4, 10, V.new(-20, 1.2, 2) }, { "farmhouse, hall", 2, 12, V.new(1, 2.5, -4) }, { "farmhouse, from the yard", -14, 27, V.new(-2, 6, 12) }, { "up the road", 14, 120, V.new(8, 6, 40) } },
		signs = { { "mailbox", 10, 53, V.new(9.4, 3, 47) }, { "junction", 27, 113, V.new(24, 6.4, 101) }, { "the county line", 11, 322, V.new(16, 5, 310) }, { "in the hall", 1, 6, V.new(1, 4, -6) } },
		town = { { "Main Street", 402, -16, V.new(440, 7, -40) }, { "the Bell", 420, -18, V.new(424, 8, -34) }, { "the way in", 316, 10, V.new(310, 6, -7) }, { "the sheriff's", 520, -20, V.new(516, 5, -34) }, { "down to the Slip", 463, 70, V.new(464, 6, 82) }, { "the crossing", 445, -2, V.new(437, 8, -10) } },
		slip = { { "the way down", 429, 158, V.new(429, 6, 172) }, { "the quay", 470, 262, V.new(505, 6, 246) }, { "the cannery", 585, 284, V.new(597, 8, 270) }, { "the cannery, outside", 560, 248, V.new(590, 8, 272) }, { "the icehouse", 520, 258, V.new(545, 7, 280) }, { "to the point", 425, 242, V.new(425, 7, 254) } },
	}
	local SPOTS = SETS[require("@lune/process").env.PART or "house"]
	for _, s in SPOTS do
		P.put(s[2], s[3])
		local eye = P.client("Body").cf.Position
		P.face(V.new(s[4].X, eye.Y - 3 + s[4].Y, s[4].Z))
		P.run(0.6)
		P.shot(s[1])
	end
end
