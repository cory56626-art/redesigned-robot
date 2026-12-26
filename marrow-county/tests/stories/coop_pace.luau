return function(P)
	local Pace=P.server("Pace")
	for crew = 2, 4 do
		for since = 0, 60 do
			local most, total = Pace.crowd(crew,since)
			assert(most == 3+crew+since and total == 5+3*crew+since)
			for shade = 0,100 do
				local dark = shade / 100
				local want = math.floor(1.2 + 0.8 * (crew - 1) + dark * (2 + 0.7 * (crew - 1) + 1.4 * since))
				assert(Pace.want(crew,since,dark) == want + math.floor(dark*(if crew==2 then 1 else 2)+1e-6))
				assert(Pace.shot(crew,dark) == (if dark > .5 then 2 else 1))
				local wake, gun = Pace.wakes(crew,since,want)
				assert(wake == 3+crew+since and gun == wake*2)
			end
		end
	end
	P.say("co-op ramp ALL RIGHT")
	end
