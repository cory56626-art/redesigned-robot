-- what goes on down at the harbour with nobody making it: gulls going up off their posts because of you, or because of
-- something else; what that brings; the pier groaning in the swell; and how much of a run the surf covers
return function(P)
	local e, V, Land = P.e, P.V, P.Land
	local env = require("@lune/process").env
	local Body, Tide, Ear, Ambience, Gulls = P.client("Body"), P.client("Tide"), P.client("Ear"), P.client("Ambience"), P.client("Gulls")
	local Brain, Noise, Flock, People = P.server("Brain"), P.server("Noise"), P.server("Gulls"), P.server("People")
	local rs = e.game:GetService("ReplicatedStorage")
	local Sea, Shore = e:require(rs.Shared.Sea, "server"), e:require(rs.Shared.Shore, "server")
	P.server("Director").calm = true
	local function tide(want)
		for t = 0, 1400, 2 do
			if math.abs(Sea.level(t) - want) < 0.1 then
				e.workspace:SetAttribute("Began", e.now + 1000 - t)
				break
			end
		end
		P.run(0.3)
	end
	local heard = {}
	local emit = Noise.emit
	Noise.emit = function(at, level, carry, who, kind)
		if kind == "gull" then table.insert(heard, string.format("%.1f gull at %.0f,%.0f %.0f dB", P.clock, at.X, at.Z, level)) end
		return emit(at, level, carry, who, kind)
	end
	local played = {}
	local play = Ear.play
	Ear.play = function(name, where, o)
		played[name] = (played[name] or 0) + 1
		return play(name, where, o)
	end
	local part = env.PART or "pier"
	tide(tonumber(env.LEVEL or (if part == "flats" then "-2.6" else "1.6")))
	print(#Flock.all .. " gulls")
	for i, g in Flock.all do
		g.back = 0
		print(string.format("  %d at %.0f,%.1f,%.0f %s %s", i, g.at.X, g.at.Y, g.at.Z, if g.low then "low" else "", if g.there then "" else "away"))
	end
	local function about(note)
		local up = 0
		for _, g in Flock.all do if not g.there then up += 1 end end
		P.say(string.format("%-16s at %.0f,%.0f v %.1f; near %.0f surf %.2f sea %.0f dB; %d away, %d flying", note, Body.feet.X, Body.feet.Z, Body.speed, Tide.near, Tide.surf, Shore.loud(Shore.far(Body.feet.X, Body.feet.Z, Sea.now()), Tide.surf), up, Gulls.count))
	end
	if part == "pier" then
		P.put(480.6, 305, 10.1)
		Body.yaw, Body.pitch = math.pi, 0.06
		P.run(4)
		about("start")
		local w = Brain.spawn("resident", "resident_logger", V.new(520, 7, 262))
		w.think = 1e9
		P.run(0.2)
		w.think = 0
		P.shot("before", 400)
		e:key("W", true)
		for i = 1, 26 do
			P.run(0.5)
			if #heard > 0 and not P.seen then
				P.seen = true
				about("one's up")
				for k = 1, 6 do P.run(0.22) P.shot("up " .. k, 400) end
			end
			if i % 5 == 0 then about("walking") print("    it's " .. w.mood .. " at " .. string.format("%.0f,%.0f", w.pos.X, w.pos.Z)) end
		end
		e:key("W", false)
		P.run(12)
		about("stood still")
		P.shot("twelve seconds on", 400)
		print("    it's " .. w.mood .. " at " .. string.format("%.0f,%.0f", w.pos.X, w.pos.Z))
	elseif part == "flats" then
		P.put(478, 326, 10.1)
		Body.yaw, Body.pitch = math.rad(145), -0.12
		P.run(4)
		about("start")
		P.shot("the flats", 400)
		-- something that isn't you comes along
		local w = Brain.spawn("fresh", "fresh_denim", V.new(438, -2, 404))

		for i = 1, 24 do
			P.run(0.5)
			if #Flock.all > 0 and not Flock.all[18].there and not P.seen then
				P.seen = true
				about("they're up")
				for k = 1, 5 do P.run(0.3) P.shot("up " .. k, 400) end
			end
		end
		about("after")
		-- and back down, when it's gone and so have you
		Brain.remove(w)
		P.put(470, 262)
		for _, g in Flock.all do g.back = 0 end
		P.run(25)
		about("twenty-five seconds on")
	end
	for _, s in heard do print("  " .. s) end
	local list = {}
	for k, n in played do table.insert(list, k .. " " .. n) end
	table.sort(list)
	print("played: " .. table.concat(list, ", "))
	for _, p in e.game:GetService("SoundService"):GetChildren() do
		if p.ClassName == "AudioPlayer" and p.Looping and p.Volume > 0.01 then print(string.format("  bed %s at %.3f", p.Asset, p.Volume)) end
	end
end
