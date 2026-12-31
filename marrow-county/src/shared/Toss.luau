--!strict
-- What there is to throw that isn't a flare. They'll go and see what a noise was, and while they're seeing, you're not
-- there; and some of it does a good deal more than make a noise.
-- loud: how loud it is coming down on something hard. Moss, mud and carpet take a good deal of that off it.
-- ends: what becomes of it. Nothing: it only lies there. smash: it breaks on the first thing it meets, and that may be
-- one of them. fire: and there was lamp oil in it. bang: it goes off, once it's had time to. pops: and goes on doing it.
-- calls: it's got a Repeater's reed in it, and it gives back the last loud thing you did, for whoever wants to come and see
local Flight = require(script.Parent.Flight)

export type Kind = { id: string, name: string, loud: number, carry: number, keeps: boolean, ends: string?, held: number? }

local Toss = {
	-- in the order they come to hand, after a flare
	LIST = {
		{ id = "bottle", name = "BOTTLE", loud = 77, carry = 0.5, keeps = false, ends = "smash" },
		{ id = "crackers", name = "CRACKERS", loud = 50, carry = 0.1, keeps = false, ends = "pops" },
		{ id = "firejar", name = "FIRE", loud = 72, carry = 0.4, keeps = false, ends = "fire" },
		{ id = "nailbomb", name = "NAIL BOMB", loud = 66, carry = 0.4, keeps = false, ends = "bang" },
		{ id = "emptytin", name = "TIN", loud = 67, carry = 0.5, keeps = true }, -- and it's still a tin, if you go and get it
		{ id = "echotin", name = "ECHO TIN", loud = 62, carry = 0.4, keeps = true, ends = "calls" },
		{ id = "pebbles", name = "PEBBLE", loud = 57, carry = 0.3, keeps = false },
	} :: { Kind },
	by = {} :: { [string]: Kind },
	REST = 0.55, -- at least this long between one and the next
	FUSE = 2.3, SETTLE = 0.65, -- the most a nail bomb has from leaving your hand; and what it has once it's come down on something
	POPS = 7, POP = 0.38, -- how long a string of firecrackers goes on for, and how long between one and the next
	CALLS = 3, CALL = 4.2, AFTER = 1.3, -- how often the tin says it; how long from one to the next; and how long till it starts
	DAZED = 2.2, -- how long a bottle in the face puts one of them off
}
for _, k in Toss.LIST do
	Toss.by[k.id] = k
end

-- How loud that is, on that, going at that speed. The first time it lands is always the loudest
function Toss.sounds(k: Kind, loud: number, soft: number, speed: number): number
	return k.loud + math.clamp(loud, 0, 4) * 0.5 - soft * 7 + 10 * math.log10(math.clamp(speed / 34, 0.05, 1.3))
end

-- Something made of glass only lands once. (So does a string of firecrackers: it's only paper)
function Toss.brittle(k: Kind): boolean
	return k.ends == "smash" or k.ends == "fire"
end
function Toss.cut(k: Kind, path: Flight.Path): Flight.Path
	local a, b = path.arcs[1], path.arcs[2]
	if not (Toss.brittle(k) or k.ends == "pops") or not b or b.sinks or a.sinks then
		return path -- (or it goes in the water, and that's the end of it)
	end
	return { arcs = { a }, till = b.t, rest = b.at }
end

return Toss
