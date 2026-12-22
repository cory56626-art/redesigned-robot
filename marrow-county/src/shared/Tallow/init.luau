--!strict
-- The town, as drawings: one module to a building. In each, x runs to the right as you look at it from the street and the
-- front is on the +z side; where it stands and which way it's turned come from the plot it's on, below.
local Plan = require(script.Parent.Plan)
local hollis = require(script.Hollis)
local drug = require(script.Drug)
local bell = require(script.Bell)
local sheriff = require(script.Sheriff)
local marsh = require(script.Marsh)
local pruitt = require(script.Pruitt)
local clinic = require(script.Clinic)
local orpheum = require(script.Orpheum)
local church = require(script.Church)
local dunmore = require(script.Dunmore)
local mill = require(script.Mill)

-- Where each stands: how far along Main Street from the crossroads (or which way it's turned), and what's beside it.
-- u is east of the middle of the crossing, v south of it; both are to the middle of the building.
export type Plot = { plan: Plan.Blueprint, u: number, v: number, turn: number }
local PLOTS: { Plot } = {
	{ plan = bell, u = -30, v = -28, turn = 0 }, { plan = drug, u = -68, v = -30, turn = 0 }, { plan = hollis, u = -107, v = -31, turn = 0 },
	{ plan = sheriff, u = 70, v = -31, turn = 0 }, { plan = marsh, u = 111, v = -41, turn = 0 },
	{ plan = pruitt, u = -66, v = 32, turn = 180 }, { plan = dunmore, u = -109, v = 54, turn = 180 },
	{ plan = clinic, u = 29, v = 30, turn = 180 }, { plan = orpheum, u = 72, v = 38, turn = 180 },
	{ plan = church, u = 0, v = -112, turn = 0 }, { plan = mill, u = -32, v = 74, turn = 90 },
}

-- The ones nobody can get into any more: how wide, how deep, how tall in front
export type Shut = { u: number, v: number, turn: number, w: number, d: number, front: number, siding: { number }, trim: { number }, sign: string?, back: { number }?, ink: { number }?, upper: number, said: string? }
local SHUT: { Shut } = {
	{ u = 29, v = -29, turn = 0, w = 30, d = 28, front = 18, siding = { 0.29, 0.185, 0.13 }, trim = { 0.46, 0.44, 0.36 }, sign = "TALLOW TELEPHONE EXCHANGE", back = { 0.11, 0.105, 0.10 }, ink = { 0.66, 0.61, 0.46 }, upper = 4, said = "SHE KEPT THE LINE OPEN" },
	{ u = -27, v = 28, turn = 180, w = 26, d = 26, front = 14.4, siding = { 0.40, 0.44, 0.47 }, trim = { 0.52, 0.50, 0.43 }, sign = "SUDS  COIN LAUNDRY", back = { 0.15, 0.25, 0.33 }, ink = { 0.72, 0.70, 0.62 }, upper = 0, said = "6 INSIDE\nDO NOT OPEN" },
	{ u = 114, v = 30, turn = 180, w = 28, d = 30, front = 19, siding = { 0.32, 0.15, 0.10 }, trim = { 0.14, 0.13, 0.12 }, sign = "MERCANTILE", back = { 0.13, 0.12, 0.11 }, ink = { 0.68, 0.58, 0.34 }, upper = 4, said = "GONE TO THE CHURCH" },
	{ u = 27, v = 80, turn = -90, w = 26, d = 22, front = 0, siding = { 0.46, 0.33, 0.29 }, trim = { 0.50, 0.48, 0.42 }, upper = 0, said = "5 HERE\n5 SET" },
}

return { plots = PLOTS, shut = SHUT }
