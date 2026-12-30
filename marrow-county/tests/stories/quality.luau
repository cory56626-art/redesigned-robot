-- the detail, on devices of one sort and another: it settles, and it doesn't go back and forth. Each is how many frames a
-- second it gets out of each of the five levels
return function(P)
	local Quality = P.client("Quality")
	local step, start = Quality.step, Quality.start
	Quality.step = function() end -- (this is the one with its hand on it now)
	local wrong = 0
	local function device(name, starts, fps, mins, most, last, hitch)
		-- as it is when you come in
		Quality.reset(starts)
		local t, changes, at, since, low = 0, 0, Quality.index, {}, 0
		local was, turned, way = Quality.index, 0, 0
		while t < mins * 60 do
			local f = fps[Quality.index]
			local dt = 1 / (f * (0.97 + 0.06 * math.random()))
			if hitch and math.random() < dt / hitch then dt = 0.12 + 0.3 * math.random() end
			step(dt)
			t += dt
			if f < 50 then low += dt end
			since[Quality.index] = (since[Quality.index] or 0) + dt
			if Quality.index ~= was then
				changes += 1
				local w = if Quality.index > was then 1 else -1
				if way ~= 0 and w ~= way then turned += 1 end
				was, way = Quality.index, w
			end
		end
		local ok = turned <= most and (type(last) ~= "table" and Quality.index == last or type(last) == "table" and table.find(last, Quality.index) ~= nil)
		if not ok then wrong += 1 end
		local s = {}
		for i = 1, 5 do table.insert(s, string.format("%d: %.0f%%", i, 100 * (since[i] or 0) / t)) end
		P.say(string.format("%s%-44s ends on %d, %d changes, turned back %d times, under 50 a second %.0f%% of the time (%s)", if ok then "" else "WRONG ", name, Quality.index, changes, turned, 100 * low / t, table.concat(s, ", ")))
	end
	device("sixty whatever it's asked for", 2, { 60, 60, 60, 60, 60 }, 10, 0, 5)
	device("a hundred and twenty", 2, { 120, 120, 120, 118, 110 }, 10, 0, 5)
	device("that iPad: 54 on everything, else sixty", 2, { 60, 60, 60, 59.8, 54 }, 25, 6, { 4, 5 })
	device("the same, and it stutters now and then", 2, { 60, 60, 60, 59.8, 54 }, 25, 6, { 4, 5 }, 20)
	device("a phone that's held to thirty", 2, { 30, 30, 30, 30, 30 }, 10, 0, 2)
	device("an old phone", 2, { 40, 34, 25, 20, 16 }, 10, 0, 2)
	device("a very old phone", 2, { 28, 22, 18, 15, 12 }, 10, 0, 1)
	device("fifty-six: neither one thing nor the other", 2, { 60, 60, 60, 56, 56 }, 20, 0, { 4 })
	device("a laptop with no card in it", 4, { 60, 60, 58, 44, 36 }, 25, 6, { 3, 4 })
	device("a computer that's only just all right", 4, { 60, 60, 60, 60, 50 }, 25, 6, { 4, 5 })
	device("a computer that's held to thirty", 4, { 30, 30, 30, 30, 30 }, 10, 0, 4)
	P.say(wrong, "WRONG")
	Quality.step = step
	start()
end
