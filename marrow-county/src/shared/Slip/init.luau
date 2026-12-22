--!strict
-- The harbour, as drawings: one module to a building, the same way as the town's. x runs to the right as you look at a
-- building from its front, which is on the +z side.
local Draw = require(script.Parent.Draw)

-- Where each stands: u east and v south of where the road meets the quay; both are to the middle of the building
local PLOTS: { Draw.Plot } = {}

-- The ones nobody can get into any more
local SHUT: { Draw.Shut } = {
	{ u = 75, v = -30, turn = 0, w = 27, d = 22, front = 0, siding = { 0.36, 0.40, 0.40 }, trim = { 0.52, 0.51, 0.46 }, upper = 0, said = "FULL UP\nTRY THE PIER" },
	{ u = 113, v = -30, turn = 0, w = 24, d = 22, front = 0, siding = { 0.33, 0.22, 0.17 }, trim = { 0.44, 0.42, 0.36 }, upper = 0, said = "4 HERE\nDON'T KNOCK" },
}

return { plots = PLOTS, shut = SHUT }
