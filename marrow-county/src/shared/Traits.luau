--!strict
-- How one particular body moves. Everything here comes from its seed, so you can learn to know one by its walk.
local Hash = require(script.Parent.Hash)
local Lessons = require(script.Parent.Lessons)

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
	clubbed: boolean?, -- it hasn't the arms for reaching any more
	quick: number, -- how long it takes over getting up, against the rest of its kind
}

local Traits = {}

-- known: what it's learnt (Lessons), and what that's done to the way it stands
function Traits.of(kind: string, seed: number, known: { [string]: boolean }?): Traits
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
		mass = 1, quick = 1,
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
	elseif kind == "crusted" then
		-- all the weight's at the top. It goes along bent double under it, feet wide, and never quite catches itself up
		t.limp, t.stiff, t.drag, t.width, t.crouch, t.pace, t.loose = r(2, 0.06, 0.2), r(3, 0.15, 0.45), r(4, 0.5, 0.9), r(5, 1.0, 1.3), r(7, 0.9, 0.93), r(13, 1.18, 1.36), 0.3
		t.hunch, t.lean, t.twist, t.drop, t.tilt, t.twitch, t.mass = r(8, 0.44, 0.58), r(9, -0.05, 0.05), r(10, -0.1, 0.1), r(11, -0.05, 0.05), r(12, -0.14, 0.14), r(14, 0.1, 0.3), 2.2
		t.arms = {
			{ out = r(15, 0.22, 0.42), bend = r(16, 0.2, 0.6), forward = r(17, 0.3, 0.6), hold = r(18, 5, 9) },
			{ out = r(19, 0.22, 0.42), bend = r(20, 0.2, 0.6), forward = r(21, 0.3, 0.6), hold = r(22, 5, 9) },
		}
	elseif kind == "dowser" then
		-- careful where it puts its feet, head on one side
		t.limp, t.stiff, t.drag, t.width, t.crouch, t.pace, t.loose = r(2, 0, 0.12), r(3, 0, 0.25), r(4, 0, 0.2), r(5, 0.6, 0.8), r(7, 0.84, 0.88), r(13, 1.0, 1.14), 0.5
		t.hunch, t.tilt, t.twitch, t.mass = r(8, 0.6, 0.74), r(12, 0.24, 0.44) * (if t.bad == 1 then -1 else 1), 0.25, 0.9
	elseif kind == "searcher" then
		-- there's next to nothing wrong with how it walks. It has to pass for somebody
		t.limp, t.stiff, t.drag, t.width, t.toe, t.crouch, t.pace, t.loose = r(2, 0, 0.08), r(3, 0, 0.1), 0, r(5, 0.55, 0.65), 0.12, r(7, 0.95, 0.965), r(13, 0.98, 1.06), 0.7
		t.hunch, t.lean, t.twist, t.drop, t.tilt, t.twitch = r(8, 0.12, 0.2), r(9, -0.03, 0.03), 0, 0, r(12, 0.08, 0.2) * (if t.bad == 1 then -1 else 1), 0
		t.arms = { { out = 0.14, bend = 0.4, forward = 0.08, hold = 9 }, { out = 0.14, bend = 0.4, forward = 0.05, hold = 7 } }
	elseif kind == "repeater" then
		-- narrow, and careful with it, and her head right over on one side to hear
		t.limp, t.stiff, t.drag, t.width, t.toe, t.crouch, t.pace, t.loose = r(2, 0, 0.06), r(3, 0, 0.15), 0, r(5, 0.4, 0.52), 0.1, r(7, 0.94, 0.965), r(13, 0.94, 1.02), 0.55
		t.hunch, t.lean, t.twist, t.drop, t.tilt, t.twitch, t.mass = r(8, 0.06, 0.14), r(9, -0.03, 0.03), r(10, -0.06, 0.06), 0, r(12, 0.34, 0.46) * (if t.bad == 1 then -1 else 1), 0.15, 0.8
		t.arms = { { out = 0.08, bend = 0.75, forward = 0.3, hold = 11 }, { out = 0.08, bend = 0.6, forward = 0.22, hold = 12 } }
	elseif kind == "bellwether" then
		-- leaning back against the weight of it, with his arms held off it to either side. There's nothing the matter with his legs
		t.limp, t.stiff, t.drag, t.width, t.toe, t.crouch, t.pace, t.loose = r(2, 0, 0.05), r(3, 0.2, 0.35), r(4, 0.1, 0.3), r(5, 1.0, 1.12), 0.26, r(7, 0.94, 0.96), r(13, 1.1, 1.2), 0.3
		t.hunch, t.lean, t.twist, t.drop, t.tilt, t.twitch, t.mass = r(8, -0.2, -0.15), r(9, -0.02, 0.02), 0, 0, r(12, -0.06, 0.06), 0.05, 2
		t.arms = { { out = 0.62, bend = 0.5, forward = 0.3, hold = 14 }, { out = 0.62, bend = 0.5, forward = 0.3, hold = 14 } }
	elseif kind == "climber" then
		-- it's quicker with its hands down. Bent right over, arms hanging out ahead of it, and nothing the matter with its legs
		t.limp, t.stiff, t.drag, t.width, t.toe, t.crouch, t.pace, t.loose = r(2, 0, 0.06), r(3, 0, 0.1), 0, r(5, 0.85, 1.05), 0.34, r(7, 0.8, 0.84), r(13, 0.88, 0.98), 0.55
		t.hunch, t.lean, t.twist, t.drop, t.tilt, t.twitch, t.mass = r(8, 0.66, 0.8), r(9, -0.05, 0.05), r(10, -0.12, 0.12), r(11, -0.06, 0.06), r(12, -0.3, 0.3), 0.35, 0.9
		t.arms = {
			{ out = r(15, 0.3, 0.5), bend = r(16, 0.35, 0.8), forward = r(17, 0.55, 0.95), hold = r(18, 6, 10) },
			{ out = r(19, 0.3, 0.5), bend = r(20, 0.35, 0.8), forward = r(21, 0.55, 0.95), hold = r(22, 6, 10) },
		}
	elseif kind == "stander" then
		-- feet together and both arms up, and it's stood like that so long it goes about like it too
		t.limp, t.stiff, t.drag, t.width, t.toe, t.crouch, t.pace, t.loose = r(2, 0.02, 0.14), 0.92, 0.6, 0.44, 0.1, 0.985, r(13, 0.92, 1.02), 0.12
		t.hunch, t.lean, t.twist, t.drop, t.tilt, t.twitch, t.mass = r(8, 0, 0.07), r(9, -0.05, 0.05), r(10, -0.08, 0.08), 0, r(12, -0.2, 0.2), 0, 3
		t.arms = {
			{ out = r(15, -0.05, 0.85), bend = r(16, 0.02, 0.62), forward = r(17, 2.35, 3.05), hold = 13 },
			{ out = r(19, -0.05, 0.85), bend = r(20, 0.02, 0.62), forward = r(21, 2.35, 3.05), hold = 13 },
		}
		if r(23, 0, 1) < 0.45 then
			-- and some have one that's come half off, and sticks out
			t.arms[t.bad] = { out = r(15, 0.75, 1.15), bend = r(16, 0.1, 0.5), forward = r(17, 1.7, 2.2), hold = 13 }
		end
	elseif kind == "lodger" then
		-- (it's only ever a Walker when it's lying in a heap: how it gets about is in Lodger)
		t.limp, t.stiff, t.drag, t.loose, t.twitch, t.mass = 0, 0, 0, 0.9, 0.9, 0.6
	elseif kind == "person" then
		t.limp, t.stiff, t.drag, t.width, t.toe, t.crouch, t.hunch = 0, 0, 0, 0.55, 0.12, 0.955, 0.08
		t.lean, t.twist, t.drop, t.tilt, t.pace, t.loose, t.twitch = 0, 0, 0, 0, 1, 0.8, 0
		t.arms = { { out = 0.12, bend = 0.35, forward = 0.05, hold = 10 }, { out = 0.12, bend = 0.35, forward = 0.05, hold = 10 } }
	end
	if known then
		if known.head then
			-- it goes along under it, and it's always about to go over
			t.hunch += 0.2
			t.tilt = r(30, 0.24, 0.42) * (if t.tilt < 0 then -1 else 1)
			t.width += 0.15
		end
		if known.chest then
			-- all one piece: bolt upright, elbows out
			t.hunch, t.twist, t.loose, t.twitch = if known.head then 0.12 else 0, 0, math.min(t.loose, 0.3), t.twitch * 0.4
			for _, a in t.arms do
				a.out += 0.26
			end
		end
		if known.legs then
			t.width, t.drag, t.pace, t.crouch = math.max(t.width, 1.15), math.max(t.drag, 0.6), t.pace * 1.14, 0.985
		end
		if known.arms then
			t.clubbed = true
			t.hunch += 0.1
			for _, a in t.arms do
				a.out, a.bend, a.forward, a.hold = 0.32, r(31, 0.1, 0.3), r(32, 0.15, 0.3), 5
			end
		end
		if known.none then
			-- one ear to it
			t.tilt = r(33, 0.4, 0.55) * (if seed % 2 == 0 then 1 else -1)
		end
		if known.floor then
			t.quick, t.loose, t.twitch = Lessons.QUICK, 1, t.twitch * 1.6
		end
	end
	return t
end

return Traits
