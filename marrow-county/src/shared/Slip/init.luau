--!strict
-- The harbour, as drawings: one module to a building, the same way as the town's. x runs to the right as you look at a
-- building from its front, which is on the +z side.
local Draw = require(script.Parent.Draw)
local bunkhouse = require(script.Bunkhouse)
local chandlery = require(script.Chandlery)
local boatshed = require(script.Boatshed)
local office = require(script.Office)
local icehouse = require(script.Icehouse)
local cannery = require(script.Cannery)
local cottage = require(script.Cottage)

-- Where each stands: u east and v south of where the road meets the quay, to the middle of the building; the last of them
-- is across the bar, on Gannet Point
local PLOTS: { Draw.Plot } = {
	{ plan = bunkhouse, u = -51, v = -34, turn = 0 }, { plan = chandlery, u = 35, v = -29, turn = 0 }, { plan = boatshed, u = -68, v = 12, turn = 0 },
	{ plan = office, u = -22, v = 22, turn = 180 }, { plan = icehouse, u = 42, v = 22, turn = 180 }, { plan = cannery, u = 128, v = 30, turn = 180 },
	{ plan = cottage, u = -108, v = 290, turn = 180 },
}

-- The ones nobody can get into any more
local SHUT: { Draw.Shut } = {
	{ u = 75, v = -30, turn = 0, w = 27, d = 22, front = 0, siding = { 0.36, 0.40, 0.40 }, trim = { 0.52, 0.51, 0.46 }, upper = 0, said = "FULL UP\nTRY THE PIER" },
	{ u = 113, v = -30, turn = 0, w = 24, d = 22, front = 0, siding = { 0.33, 0.22, 0.17 }, trim = { 0.44, 0.42, 0.36 }, upper = 0, said = "4 HERE\nDON'T KNOCK" },
}

return { plots = PLOTS, shut = SHUT }
