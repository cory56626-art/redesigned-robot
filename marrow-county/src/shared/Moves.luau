--!strict
-- What a fight's made of: a quick swing or a heavy one, and what a heavy one does with that sort of thing on the end of it;
-- and getting something in the way of a blow, or catching it just as it comes. Both ends of the wire go by this.
local Items = require(script.Parent.Items)

-- hurt: how much more it does than a quick one. knock: how much more it staggers them. floors: an ordinary one goes flat.
-- throw: how much further it sends them. carry: what's left of it for the next one along.
-- lunge: how much further you'll step in for it. hush: how much quieter it is (dB). breath: what it costs, in quick ones
export type Heavy = { hurt: number, knock: number, floors: boolean, throw: number, carry: number, lunge: number, hush: number, breath: number }

local function heavy(t: { [string]: any }): Heavy
	return {
		hurt = t.hurt or 1.7, knock = t.knock or 1.4, floors = t.floors == true, throw = t.throw or 1.15,
		carry = t.carry or 0, lunge = t.lunge or 0, hush = t.hush or 0, breath = t.breath or 2.1,
	}
end

local Moves = {
	CHARGE = 0.3, -- held up this much longer than it takes to get there, and there's all of you behind it
	BREATH = 0.03, -- on top of what the thing itself takes out of you
	HEAVY = {
		crush = heavy({ hurt = 1.75, knock = 2.2, floors = true }),
		cleave = heavy({ hurt = 1.65, carry = 0.8 }),
		drive = heavy({ hurt = 1.45, knock = 1.7, throw = 3.3 }),
		dart = heavy({ hurt = 2, lunge = 5, hush = 14, breath = 1.6 }),
		fists = heavy({ hurt = 1.9, knock = 2.4 }),
	} :: { [string]: Heavy },

	-- Getting something in the way
	EARLY = 0.3, -- caught it, if it was due in no more than this
	EARLY_THUMB = 0.36, -- and it takes a thumb a little longer to get there
	LATE = 0.07, -- or it had only just landed
	WAIT = 0.2, -- the longest a blow's held back for word of that to arrive
	OPEN = 2, -- what your next one does to somebody who's been turned aside
	FRONT = 0.28, -- how far round to the side it'll cover: the cosine
	REACH = 9.5, -- and from how far off
	WEARY = 1.02, -- how out of breath you can be and still hold it up
	-- Where it lands
	ARM = 0.2, -- this much of what it can take, in one arm, and that arm's no more use to it
	ARMS = { 1, 0.6, 0.2 }, -- what a blow from it's worth, with both, one, and neither
	LEAN = { 1, 0.65, 0.35 }, -- and against a door
	LAME = 0.5, -- how bad a leg has to be before it goes from under it

	-- One that doesn't know you're there
	BEHIND = -0.35, -- and how far round behind it: the cosine
	LOW = 0.3, -- how fast it gets to be sure there's somebody at its back, if they're keeping low (a second)
	UPRIGHT = 1.2, -- and if they're only walking
	WARY = 0.55, -- as sure of you as that, and it's too late

	SECOND = 0.35, -- how long before you can try that again
}

-- What sort of a thing it is to be hit with
function Moves.family(item: Items.Item): string
	if item.name == "fists" then
		return "fists"
	elseif item.thrust then
		return "drive"
	elseif item.blade > item.blunt then
		return if item.mass < 0.95 then "dart" else "cleave"
	end
	return "crush"
end

function Moves.heavy(item: Items.Item): Heavy
	return Moves.HEAVY[Moves.family(item)]
end

-- How long it takes to get it back over your shoulder; and to have it ready again once it's gone through
function Moves.back(item: Items.Item): number
	return 0.13 + 0.065 * item.mass
end
function Moves.after(item: Items.Item, big: boolean, met: boolean): number
	if big then
		return (0.24 + 0.1 * item.mass) * (if met then 1 else 1.45) -- and nothing there to stop it
	end
	return 0.17 + 0.075 * item.mass
end

-- What a quick one costs you, and a heavy one
function Moves.cost(item: Items.Item, big: boolean): number
	return if big then item.effort * Moves.heavy(item).breath + Moves.BREATH else item.effort
end

-- The ones a good hard knock will put on their backs. The rest are too heavy, or too low, or have too many legs
local ORDINARY: { [string]: boolean } = { fresh = true, resident = true, dowser = true, searcher = true, lodger = true, climber = true, repeater = true }
function Moves.ordinary(kind: string): boolean
	return ORDINARY[kind] == true
end

-- Everything takes a while to do, and nobody does it faster by saying so. But word of it comes unevenly: two blows half a
-- second apart can turn up together, and both of them were real. So each gets the time it'd have been due, and what's
-- counted is how many there've been, not how close behind the last one it came.
-- due: when the next could have been (0 to begin with); every: the least there is between them. Nil if they can't have
-- done that; otherwise when the one after it could be
local BUNCHED = 0.6
function Moves.due(due: number, now: number, every: number): number?
	return if now < due - BUNCHED then nil else math.max(due, now) + every
end

-- The soonest a heavy one can follow whatever you did last, as far as the server's concerned (it's not to be too fussy)
function Moves.soonest(item: Items.Item): number
	return (Moves.back(item) + Moves.CHARGE) * 0.75
end

-- What a blow does with your arms in the way of it. how: as People.hurt has it. Nil for the sort nothing stops: something
-- that's running at you, or that's got hold of you
-- share: how much of it still gets through; back: how hard it drives you back; open: how long whoever threw it stands
-- there if you catch it right; tires: what holding it off costs
export type Stop = { share: number, back: number, open: number, tires: number }
function Moves.stop(kind: string, how: string, damage: number): Stop?
	if how == "slab" then
		return { share = 0.4, back = 17, open = 1.1, tires = 0.4 }
	elseif how == "rake" then
		return { share = 0.45, back = 13, open = 0.9, tires = 0.36 }
	elseif how ~= "claw" then
		return nil
	end
	local much = math.clamp((damage - 10) / 20, 0, 1)
	return {
		share = 0.22 + 0.1 * much, back = 3 + 5 * much,
		open = if kind == "crusted" or kind == "stander" then 1.35 else 1.6, tires = 0.13 + 0.12 * much,
	}
end

-- How you'd end one from behind with that. secs: how long it takes. edge: and then there's not a sound. stab: in, not down.
-- off: how far behind it you stand to do it. close: as near as you have to be before you start.
-- Nil for anything that needs both your hands for something else
export type Take = { secs: number, edge: boolean, stab: boolean, off: number, close: number }
function Moves.take(item: Items.Item): Take?
	if item.gun or item.bow or item.bell then
		return nil
	elseif item.name == "fists" then
		return { secs = 1.25, edge = false, stab = false, off = 1.7, close = 4.1 }
	end
	local edge = item.blade > item.blunt
	local stab = item.thrust == true or (edge and item.mass < 0.95)
	local long = item.thrust == true
	return { secs = 0.5 + 0.07 * item.mass, edge = edge, stab = stab, off = if long then item.head - 0.5 else 1.75, close = if long then item.head + 1.6 else 4.1 }
end
-- and which of them you could get an arm round
local QUARRY: { [string]: boolean } = { fresh = true, resident = true, dowser = true, searcher = true, climber = true, repeater = true, bellwether = true }
function Moves.quarry(kind: string): boolean
	return QUARRY[kind] == true
end

-- How long to hold a blow back for, for word from somebody that far off (seconds, one way)
function Moves.grace(ping: number): number
	return math.clamp(2 * ping + Moves.LATE + 0.04, 0.1, Moves.WAIT)
end

-- Would a press now have caught it? left: how long till it lands, as you see it. From a long way off it has to be a bit
-- sooner, or it's all over by the time anybody hears; and then you've that much sooner to do it in
function Moves.timely(left: number, thumb: boolean, ping: number, more: number?): boolean
	local last = math.max(-Moves.LATE, 2 * ping + 0.03 - Moves.grace(ping))
	return left >= last and left <= (if thumb then Moves.EARLY_THUMB else Moves.EARLY) + (more or 0) + math.max(0, last - 0.12)
end

return Moves
