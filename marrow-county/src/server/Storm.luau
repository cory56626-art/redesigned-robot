--!strict
-- What the weather does to the county that isn't only noise (that's in Noise) or only wet (that's in People): what keeps
-- the rain off, and what they do when it thunders.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Weather = require(ReplicatedStorage.Shared.Weather)
local Brain = require(script.Parent.Brain)
local Build = require(script.Parent.Build)
local People = require(script.Parent.People)

local Storm = { claps = 0 }

local over = RaycastParams.new()
over.FilterType = Enum.RaycastFilterType.Include
over.IgnoreWater = true

local rng = Random.new()
local last: number? = nil

function Storm.start()
	over.FilterDescendantsInstances = { Build.folders.Shell, Build.folders.Openings, Build.folders.Dress } :: { Instance }
	People.sheltered = function(eye: Vector3): boolean
		return workspace:Raycast(eye, Vector3.new(0, 64, 0), over) ~= nil
	end
end

function Storm.step(_dt: number)
	local now = workspace:GetServerTimeNow()
	local t = now - ((workspace:GetAttribute("Began") or now) :: number)
	local from = last or t
	last = t
	if t <= from or t - from > 2 then
		return
	end
	for _, x in Weather.claps(from, t) do
		Storm.claps += 1
		if Weather.clap(x.far) > 60 then
			-- all of them, all at once
			Brain.hush(rng:NextNumber(1.5, 2.2))
		end
	end
end

return Storm
