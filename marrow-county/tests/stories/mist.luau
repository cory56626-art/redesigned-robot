-- What's in the air: mist in the low places, light on its way down from the street lamps, the last sun between the trees.
-- PART=look: pictures of all of it. PART=wet, PART=air: the one half or the other. Without: that it's there when it should be, that there's never too much, and that it goes
local process = require("@lune/process")
return function(P)
	local e, V = P.e, P.V
	local Body, Mist, Sky, Quality = P.client("Body"), P.client("Mist"), P.client("Sky"), P.client("Quality")
	local People, Director = P.server("People"), P.server("Director")
	Director.calm = true
	local me = People.all[e.player]
	local function stand(x, z, at, hour, level)
		me.hp, me.bleed = 100, 0
		Sky.pose = hour
		Quality.index = level or 5
		P.put(x, z)
		P.face(V.new(at[1], Body.cf.Position.Y + (at[3] or 0), at[2]))
		P.run(5)
	end
	local function count()
		local n, most = 0, 0
		for _, p in e.workspace.Mist:GetChildren() do
			if p.Name == "Mist" then
				n += 1
				most = math.max(most, 1 - p:FindFirstChildOfClass("Decal").Transparency)
			end
		end
		local lit = 0
		for _, b in e.workspace.Mist["Light in it"]:GetChildren() do
			if b.ClassName == "Beam" and b.Enabled then lit += 1 end
		end
		return n, most, lit
	end
	if process.env.PART == "look" then
		local views = {
			{ "the creek at six", 0, 190, { 40, 212, -3 }, 6.4 }, { "the wood at dusk", 20, 118, { -40, 118, 3 }, 17.3 }, { "the yard at dawn", 14, 60, { 60, 40, -1 }, 6.4 },
			{ "into the sun", 20, 118, "sun", 17 }, { "into the sun, by the creek", 0, 190, "sun", 7.4 },
			{ "Main Street at night", 352, -17, { 420, -20, 1 }, 22 }, { "the bay at dawn", 470, 296, { 470, 420, -9 }, 6.6 }, { "the harbour at night", 470, 285, { 430, 270, 2 }, 21 },
		}
		local only = process.env.ONLY -- (some of them)
		for _, v in views do
			if only and not string.find(v[1], only, 1, true) then continue end
			if v[4] == "sun" then
				Sky.pose = v[5] P.run(0.5)
				local d = e.game:GetService("Lighting"):GetSunDirection()
				P.say("the sun's at", d)
				v[4] = { v[2] + d.X * 60, v[3] + d.Z * 60, 14 }
			end
			for _, on in { true, false } do
				Mist.wear(on)
				stand(v[2], v[3], v[4], v[5])
				P.say(v[1], count())
				P.shot(v[1] .. (if on then "" else ", as it was"), 150)
			end
		end
		return
	end

	local Finish, Weather = e:require(e.game:GetService("ReplicatedStorage").Shared.Finish, "client"), e:require(e.game:GetService("ReplicatedStorage").Shared.Weather, "client")
	local MS, M = e.game:GetService("MaterialService"), require("@lune/roblox").Enum.Material
	local wide, high = string.match(process.env.VIEW or "844x390", "(%d+)x(%d+)")
	local small = math.min(tonumber(wide), tonumber(high)) < 560
	assert(Finish.small == small, "the wrong set for this screen")
	local wet, rain = 0, 0
	Weather.wet, Weather.rain, Weather.cloud = function() return wet end, function() return rain end, function() return rain end
	local function over(m) return MS:GetBaseMaterialOverride(m) end
	local slabs = {}
	for _, p in e.workspace.World.Dress:GetChildren() do
		if p.Name == "Slab" then slabs[p] = p.Color end
	end
	assert(next(slabs), "there aren't any pavements")
	local function pavements(k, variant, when)
		for p, c in slabs do
			assert(p.MaterialVariant == variant, `{when}: a pavement's "{p.MaterialVariant}"`)
			assert(math.abs(p.Color.R - c.R * k) < 0.01, `{when}: a pavement's {p.Color.R}, and it was {c.R}`)
		end
	end

	if process.env.PART ~= "air" then
	-- the rain: darker by degrees, then there's water on it, and then it dries and is just what it was
	stand(352, -17, { 420, -20 }, 12)
	assert(over(M.Asphalt) == "Asphalt" and over(M.Ground) == "Earth", "it's not dry to begin with")
	pavements(1, "", "dry")
	wet = 0.3 P.run(1)
	assert(over(M.Asphalt) == "Asphalt", "there's water lying after a drop of rain")
	assert(next(slabs).Color.R < slabs[next(slabs)].R - 0.005, "it's no darker for being rained on")
	wet = 1 P.run(1)
	local pool = if small then { "Asphalt", "Earth", "Mud", "" } else { "AsphaltWet", "EarthWet", "MudWet", "ConcreteWet" }
	assert(over(M.Asphalt) == pool[1] and over(M.Ground) == pool[2] and over(M.Mud) == pool[3], "wet through: " .. over(M.Asphalt))
	assert(over(M.Concrete) == "Concrete", "it's wet indoors")
	pavements(0.78, pool[4], "wet through")
	Finish.wear(false) P.run(1)
	assert(over(M.Asphalt) == "", "the old surfaces are wet")
	Finish.wear(true) P.run(1)
	assert(over(M.Asphalt) == pool[1], "the new surfaces, on again in the rain, are dry")
	Mist.wear(false) P.run(1)
	assert(over(M.Asphalt) == "Asphalt", "the new weather's off, and there's water about")
	Mist.wear(true) P.run(1)
	wet = 0.4 P.run(1)
	assert(over(M.Asphalt) == pool[1], "it comes and goes on the edge")
	wet = 0 P.run(1)
	assert(over(M.Asphalt) == "Asphalt" and over(M.Mud) == "Mud", "it never dries")
	pavements(1, "", "dry again")

		if process.env.PART == "wet" then P.say("ALL RIGHT") return end
	end

	-- the mist: never more of it than there's to be, none up off the ground, and none in a house
	local Land = e:require(e.game:GetService("ReplicatedStorage").Shared.Land, "client")
	local NEAR, FAR, LIGHT = { 0, 5, 9, 14, 20 }, { 0, 0, 5, 8, 11 }, { 0, 3, 9, 15, 20 }
	local places = { { 0, 190 }, { 20, 118 }, { 14, 60 }, { 352, -17 }, { 470, 296 }, { 470, 285 }, { 380, -60 }, { 60, 20 } }
	for level = 5, 1, -1 do
		local seen = 0
		Quality.index = level P.run(2.5)
		for i, at in places do
			if (i + level) % 2 == 0 or level == 5 then
				Sky.pose, Quality.index = if i % 2 == 0 then 6.5 else 22, level
				me.hp, me.bleed = 100, 0
				P.put(at[1], at[2])
				P.run(2.5)
				local n, most, lit = count()
				seen = math.max(seen, most)
				assert(n <= 2 * (NEAR[level] + 6) + FAR[level] + 6, `quality {level}: {n} sheets of it`)
				assert(lit <= LIGHT[level] + 4, `quality {level}: {lit} lights in it`)
				assert(most < 0.6, `it's as thick as {most}`)
				for _, p in e.workspace.Mist:GetChildren() do
					if p.Name == "Mist" and p.Size.X < 60 then
						local q = p.CFrame.Position
						assert(q.Y < math.max(Land.height(q.X, q.Z), Land.water(q.X, q.Z, 0)) + 7, `it's {q.Y - Land.height(q.X, q.Z)} off the ground at {q}`)
					end
				end
			end
		end
		P.say("quality", level, "at its thickest", seen)
		if level > 1 then assert(seen > 0.05, `quality {level}: there isn't any`) end
	end
	P.run(6)
	assert(count() == 0, "there's still some at the lowest quality")
	Quality.index = 5
	Mist.wear(false) P.run(8)
	assert(count() == 0, "it's off, and there's some about")
	P.say("ALL RIGHT")
end
