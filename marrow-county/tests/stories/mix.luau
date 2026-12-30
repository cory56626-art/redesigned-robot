-- Exercise the real voice allocator and mixer. No audio device is required.
return function(P)
	local e, Ear = P.e, P.client("Ear")
	local sound = e.wrap(e.game:GetService("SoundService"))
	local bank = e:require(e.game:GetService("ReplicatedStorage").Shared.SoundBank, "client")
	local brain = P.server("Brain")
	P.server("Director").calm = true
	for _, w in brain.all do brain.remove(w) end
	P.run(1)
	e.cx = "client"

	local function playing(cue)
		local players = {}
		for _, a in sound:GetChildren() do
			if a:IsA("AudioPlayer") and not a.Looping and a.IsPlaying then
				for _, clip in bank.sounds[cue].layers[1].clips do
					if a.Asset == "rbxassetid://" .. clip.id and math.abs(a.PlaybackRegion.Min - clip.a) < 0.001 then
						table.insert(players, a)
						break
					end
				end
			end
		end
		return players
	end
	local function advance(n)
		for i = 1, n do Ear.step(1/30, e.camera.CFrame) end
	end

	-- Even when input bounces, hear one soft contact. Vary the next one.
	assert(#bank.sounds.Pickup.layers == 1)
	for i = 1, 6 do Ear.play("Pickup") Ear.play("Cloth") end
	local first = playing("Pickup")
	assert(#first == 1 and #playing("Cloth") == 1 and first[1].Volume < 0.65)
	local region = first[1].PlaybackRegion.Min
	advance(18)
	Ear.play("Pickup")
	assert(#playing("Pickup") == 1 and playing("Pickup")[1].PlaybackRegion.Min ~= region)
	advance(60)

	-- Near simultaneous cries lower the bed, never swallowing a local
	-- button or losing a second attacker's caption.
	local wind = sound.bed.Volume
	local hits = 0
	local sub = Ear.heard.Event:Connect(function(caption)
		if caption == bank.sounds.FreshAttack.caption then hits += 1 end
	end)
	for i = 1, 3 do Ear.play("FreshAttack", Ear.pos + P.V.new(i,0,0)) end
	for i = 1, 16 do Ear.play("Pain") end
	Ear.play("Click", nil, { dry = true, vol = 0.35 })
	local buttons = playing("Click")
	-- (g: how far down its recording has to be turned to come out as loud as it always has)
	assert(#buttons == 1 and buttons[1].Volume > 0.3 * (bank.sounds.Click.layers[1].clips[1].g or 1), "button lost under load")
	advance(4)
	local down = sound.bed.Volume
	assert(down < wind * 0.8 and down >= wind * 0.6, "wind failed to yield")
	advance(140)
	assert(sound.bed.Volume >= wind * 0.98, "background stayed down")
	P.run(0.1)
	sub:Disconnect()
	assert(hits == 3, "lost an attack cue")
	P.say("wind before, during, after", wind, down, sound.bed.Volume)

	-- The sizzle must stop even if you put the food away early.
	e.cx = "client"
	local work = P.client("Fieldwork")
	for _, finish in {false, true} do
		local job = work.action("hand", "roast", Ear.pos, 5, function() end, e.wrap(e.player.Character.HumanoidRootPart))
		job.start()
		advance(9)
		local hiss
		for _, p in e.wrap(e.terrain):GetChildren() do
			local a = p:FindFirstChildOfClass("AudioPlayer")
			if a and a.Looping and a.IsPlaying and a.Asset == "rbxassetid://" .. bank.sounds.FlareBurn.layers[1].clips[1].id and a.PlaybackSpeed > 1 then hiss = a end
		end
		assert(hiss and hiss.Volume > 0.1, "no sizzle")
		if finish then job.done() else job.stop() end
		advance(18)
		assert(not hiss.IsPlaying, "sizzle outlived cooking")
	end
	-- The field recordings replace their predecessors, including on a
	-- repeat play. The three effects must stay in their own regions.
	local ids = {}
	for name, length in {BedForest = 35, BedNight = 35, BedHouse = 29, BedSurf = 31} do
		local clip = bank.beds[name]
		assert(clip.len == length and not ids[clip.id], name)
		ids[clip.id] = true
		local live = 0
		for _, a in sound:GetChildren() do
			if a:IsA("AudioPlayer") and a.Asset == "rbxassetid://" .. clip.id and a.Looping and a.IsPlaying then
				live += 1
			end
		end
		assert(live == 1, name .. " should loop once")
	end
	local sheet = bank.sounds.FreshAlert.layers[1].clips[1].id
	assert(not ids[sheet])
	for name, span in {HouseSettle = {0.05, 2.44}, SignSwing = {2.54, 4.65}, FreshAlert = {4.75, 5.622}} do
		local layers = bank.sounds[name].layers
		assert(#layers == 1 and #layers[1].clips == 1 and layers[1].clips[1].id == sheet, name)
		for _ = 1, 2 do
			Ear.play(name)
			local voices = playing(name)
			assert(#voices == 1, name)
			local region = voices[1].PlaybackRegion
			assert(math.abs(region.Min - span[1]) < 0.001 and math.abs(region.Max - span[2]) < 0.001, name)
			advance(100)
			assert(#playing(name) == 0, name .. " crossed into another effect")
		end
	end

	P.say("mix ALL RIGHT")
end
