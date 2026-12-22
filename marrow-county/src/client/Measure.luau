--!strict
-- Library recordings were mastered by different hands and come at very different levels. This listens to each one on
-- the device, quietly, without playing it, and evens them out. The results also go back with the flight recorder so
-- that later builds can start with the right numbers.
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Bank = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SoundBank"))
local Diagnostics = require(script.Parent.Diagnostics)
local Ear = require(script.Parent.Ear)

local Measure = { done = 0, failed = 0 }

local WANT = 0.62 -- the peak they're brought to

function Measure.start()
	task.spawn(function()
		local out: { string } = {}
		local function send()
			if #out > 0 then
				Diagnostics.note("survey", table.concat(out, " "))
				table.clear(out)
			end
		end
		for _, id in Bank.library do
			local p = Instance.new("AudioPlayer")
			p.AutoPlay = false
			p.Asset = "rbxassetid://" .. id
			p.Parent = SoundService
			local t0 = os.clock()
			while not p.IsReady and os.clock() - t0 < 7 do
				task.wait(0.1)
			end
			local ok, wave = pcall(function()
				return p:GetWaveformAsync(NumberRange.new(0, math.max(0.1, p.TimeLength)), 900)
			end)
			if ok and type(wave) == "table" and #wave > 50 then
				local peak, sum = 0, 0
				local first = 0
				for i, x in wave do
					local a = math.abs(x)
					if a > peak then
						peak = a
					end
					sum += a * a
					if first == 0 and a > 0.03 then
						first = i
					end
				end
				if peak > 0.004 then
					Ear.gain[id] = math.clamp(WANT / peak, 0.35, 5)
					Ear.lead[id] = math.max(0, first / #wave * p.TimeLength - (if peak > 0.3 then 0.012 elseif peak > 0.12 then 0.06 else 0.25))
				end
				Measure.done += 1
				-- id, length, peak, average, silence at the front
				table.insert(out, string.format("%d:%.2f:%.3f:%.3f:%.2f", id, p.TimeLength, peak, math.sqrt(sum / #wave), first / #wave * p.TimeLength))
			else
				Measure.failed += 1
				table.insert(out, id .. ":x")
			end
			p:Destroy()
			if #out >= 16 then
				send()
			end
			task.wait(0.05)
		end
		send()
		Diagnostics.note("survey", string.format("done %d failed %d", Measure.done, Measure.failed))
	end)
end

return Measure
