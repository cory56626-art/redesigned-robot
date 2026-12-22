--!strict
-- How one particular body moves. Everything here comes from its seed, so you can learn to know one by its walk.
local Hash = require(script.Parent.Hash)

export type Traits = {
	kind: string,
	bad: number, -- which leg is ruined: 1 left, 2 right, 0 neither
	limp: number, -- 0..1: how much less time it spends on that leg
	stiff: number, -- 0..1: how little that knee bends
	drag: number, -- 0..1: how much that foot scrapes
	width: number, -- how far apart the feet land
	toe: number, -- toes turned out, radians
	crouch: number, -- share of full leg length it stands at
	hunch: number, lean: number, twist: number, -- how the back is set
	drop: number, -- one shoulder lower
	tilt: number, -- the head's resting angle
	pace: number, -- multiplies step time
	loose: number, -- 0 hardened solid .. 1 slack
	twitch: number, -- how often something jumps
	arms: { { out: number, bend: number, forward: number, hold: number } }, -- left, right
	mass: number,
}

local Traits = {}

function Traits.of(kind: string, seed: number): Traits
	local function r(k: number, lo: number, hi: number): number
		return Hash.range(seed, k, lo, hi)
	end
	local t: Traits = {
		kind = kind, bad = if r(1, 0, 1) < 0.5 then 1 else 2, limp = r(2, 0, 0.35), stiff = r(3, 0, 0.5), drag = r(4, 0, 0.5), width = r(5, 0.62, 1.0), toe = r(6, 0.05, 0.4),
		crouch = r(7, 0.93, 0.975), hunch = r(8, 0.1, 0.32), lean = r(9, -0.09, 0.09), twist = r(10, -0.16, 0.16), drop = r(11, -0.13, 0.13), tilt = r(12, -0.28, 0.28), pace = r(13, 0.92, 1.1),
		loose = 0.75, twitch = r(14, 0.4, 1),
		arms = {
			{ out = r(15, 0.1, 0.3), bend = r(16, 0.15, 0.9), forward = r(17, -0.1, 0.35), hold = r(18, 3, 9) },
			{ out = r(19, 0.1, 0.3), bend = r(20, 0.15, 0.9), forward = r(21, -0.1, 0.35), hold = r(22, 3, 9) },
		},
		mass = 1,
	}
	if kind == "resident" then
		-- one side has set: that leg barely bends, that arm is fixed
		t.limp, t.stiff, t.drag = r(2, 0.25, 0.5), r(3, 0.7, 1), r(4, 0.4, 1)
		t.width, t.crouch, t.pace, t.loose = r(5, 0.85, 1.25), r(7, 0.945, 0.985), r(13, 1.12, 1.34), 0.35
		t.lean, t.drop, t.twitch, t.mass = r(9, 0.05, 0.17) * (if t.bad == 1 then -1 else 1), r(11, 0.08, 0.2) * (if t.bad == 1 then -1 else 1), r(14, 0.15, 0.5), 1.5
		t.arms[t.bad] = { out = r(15, 0.2, 0.5), bend = r(16, 0.9, 1.7), forward = r(17, 0.2, 0.7), hold = 26 }
	elseif kind == "doorman" then
		t.limp, t.stiff, t.drag, t.width, t.crouch, t.pace, t.loose = r(2, 0.05, 0.2), 0.8, 0.8, 1.55, 0.97, 1.7, 0.15
		t.hunch, t.lean, t.twist, t.drop, t.tilt, t.twitch, t.mass = 0.24, r(9, -0.05, 0.05), 0, 0.05, r(12, -0.15, 0.15), 0.1, 5
		t.arms = { { out = 0.35, bend = 0.5, forward = 0.15, hold = 14 }, { out = 0.35, bend = 0.5, forward = 0.15, hold = 14 } }
	elseif kind == "person" then
		t.limp, t.stiff, t.drag, t.width, t.toe, t.crouch, t.hunch = 0, 0, 0, 0.55, 0.12, 0.955, 0.08
		t.lean, t.twist, t.drop, t.tilt, t.pace, t.loose, t.twitch = 0, 0, 0, 0, 1, 0.8, 0
		t.arms = { { out = 0.12, bend = 0.35, forward = 0.05, hold = 10 }, { out = 0.12, bend = 0.35, forward = 0.05, hold = 10 } }
	end
	return t
end

return Traits
