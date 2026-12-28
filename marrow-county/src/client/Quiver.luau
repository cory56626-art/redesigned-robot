--!strict
-- A preference, never a second inventory. If that pocket is empty, use
-- the other bundle. Lock the kind of arrow at the start of a draw.
local Quiver = {preferred="arrows"}

function Quiver.pick(counts: {[string]: number}): string
	if (counts[Quiver.preferred] or 0)>0 then return Quiver.preferred end
	return if (counts.blunts or 0)>0 then "blunts" else "arrows"
end

return Quiver
