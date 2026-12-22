-- down on the beach: wade out until there's no bottom, swim, get cold, and come back in
return function(P)
	local e, V, Land = P.e, P.V, P.Land
	local env = require("@lune/process").env
	local Body, Hands, Breath, Tide = P.client("Body"), P.client("Hands"), P.client("Breath"), P.client("Tide")
	local Sea = e:require(e.game:GetService("ReplicatedStorage").Shared.Sea, "server")
	P.server("Director").calm = true
	-- what time the tide thinks it is: hours after five o'clock on the first day
	local function tide(hours)
		e.workspace:SetAttribute("Began", e.now + 1000 - hours)
		P.run(0.2)
	end
	local want = tonumber(env.LEVEL or "2.4")
	local at = 0
	for t = 0, 1400, 5 do
		if math.abs(Sea.level(t) - want) < 0.12 then at = t break end
	end
	tide(at)
	local x0 = tonumber(env.X or "340")
	local z0 = 230
	while Land.inland(x0, z0) > (tonumber(env.BACK or "26")) do z0 += 1 end
	P.put(x0, z0)
	Body.yaw, Body.pitch = math.pi, -0.12
	P.run(6) -- the shore's shape gets worked out, a bit at a time
	local function how(note)
		local p = P.server("People").all[e.player]
		P.say(string.format("%-14s at %.0f,%.1f,%.0f  sea %.2f bed %.2f in %.2f  %s v %.1f effort %.2f cold %.2f/%.2f wet %.2f hp %.0f  near %.0f surf %.2f", note, Body.feet.X, Body.feet.Y, Body.feet.Z, Tide.level, Land.height(Body.feet.X, Body.feet.Z), Body.water, if Body.swimming then "SWIMS" else "stands", Body.speed, Body.effort, Body.cold, p and p.cold or -1, p and p.wet or -1, p and p.hp or -1, Tide.near, Tide.surf))
	end
	how("on the beach")
	P.shot("on the beach", 400)
	if env.PART == "look" then
		for i = 1, 7 do
			P.run(0.8)
			P.shot(string.format("%.1f", i * 0.8), 400)
		end
		return
	end
	e:key("W", true)
	local swam = false
	for i = 1, 60 do
		P.run(0.5)
		if i % 6 == 0 then how("walking in") end
		if i % 8 == 0 and not swam then P.shot("wading " .. i, 400) end
		if Body.swimming and not swam then
			swam = true
			how("no bottom")
			for k = 1, 8 do
				P.run(0.35)
				P.shot("swimming " .. k, 400)
			end
			break
		end
	end
	P.run(6)
	how("a way out")
	e:key("LeftShift", true)
	P.run(6)
	how("hurrying")
	P.shot("hurrying", 400)
	P.run(14)
	how("still hurrying")
	e:key("LeftShift", false)
	e:key("W", false)
	P.run(10)
	how("treading water")
	P.shot("treading water", 400)
	Body.yaw = 0
	P.run(0.5)
	P.shot("the shore", 400)
	e:key("W", true)
	for i = 1, 160 do
		P.run(0.5)
		if i % 20 == 0 then how("coming back") end
		if not Body.swimming and Body.water < 0.1 then break end
	end
	how("out")
	P.shot("out", 400)
	e:key("W", false)
	P.run(20)
	how("20 s later")
end
