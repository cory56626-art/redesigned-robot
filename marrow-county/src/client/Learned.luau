--!strict
-- What you've got better at, as the server last said, and what it all comes to.
local Shared = game:GetService("ReplicatedStorage").Shared
local Skills = require(Shared.Skills)

local Learned = {
	known = Skills.none(),
	sum = Skills.sum(nil),
	changed = 0, -- goes up whenever any of it does
}

function Learned.set(known: any)
	Learned.known = Skills.kept(known)
	Learned.sum = Skills.sum(Learned.known)
	Learned.changed += 1
end

return Learned
