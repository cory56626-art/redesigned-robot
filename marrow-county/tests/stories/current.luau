-- Stand on the bank, follow the water round a bend and walk away.
return function(P)
	local e = P.e
	local brain = P.server("Brain")
	P.server("Director").calm = true
	for _, w in brain.all do brain.remove(w) end
	local land = e:require(e.game:GetService("ReplicatedStorage").Shared.Land, "server")
	local bank = e:require(e.game:GetService("ReplicatedStorage").Shared.SoundBank, "client")
	local quality = P.client("Quality")
	local function creek(limit)
		local spots, voice = {}, nil
		for _, p in e.wrap(e.terrain):GetChildren() do
			if p.Name == "Current" then
				local at = p.Position
				local d = land.near(land.creek, at.X, at.Z)
				assert(d < 5 and land.height(at.X, at.Z) < land.WATER)
				assert(p.CFrame.LookVector.Y > 0.99 and math.abs(at.Y - land.WATER) < 0.15)
				assert(p.Anchored and not p.CanCollide and not p.CanQuery and not p.CanTouch and not p.CastShadow)
				assert(p.Decal.Transparency >= 0.65)
				table.insert(spots, p)
			elseif p.Name == "Voice" then
				local a = p:FindFirstChildOfClass("AudioPlayer")
				if a and a.IsPlaying and a.Looping and a.Asset == "rbxassetid://" .. bank.sounds.Trickle.layers[1].clips[1].id then
					assert(not voice, "two creek loops")
					voice = a
				end
			end
		end
		assert(#spots <= limit)
		return spots, voice
	end

	P.put(50, 213)
	P.run(1)
	quality.index = 4
	P.run(0.4)
	local spots, voice = creek(23)
	-- (g: how far down its recording has to be turned to come out as loud as it always has)
	assert(#spots >= 4 and voice and voice.Volume > 0.1 * (bank.sounds.Trickle.layers[1].clips[1].g or 1), "no current at the bank")
	local old = {}
	for _, p in spots do old[p] = p.Position end
	P.run(0.19)
	local moved = 0
	for p, before in old do
		local dx = p.Position.X - before.X
		if dx > 0.06 and dx < 1.1 then moved += 1 end
	end
	assert(moved >= #spots / 2, "foam doesn't move downstream")
	quality.index = 1
	P.put(144, 274)
	P.run(0.45)
	local fewer, nextVoice = creek(13)
	assert(#fewer > 0 and #fewer < #spots and nextVoice == voice and voice.Volume > 0.1 * (bank.sounds.Trickle.layers[1].clips[1].g or 1))
	P.say("flowing", moved, "of", #spots, "low tier", #fewer)
	P.put(0, 0)
	P.run(1.6)
	local _, gone = creek(0)
	assert(not gone and not voice.IsPlaying, "creek followed the player home")
	P.say("current ALL RIGHT")
end
