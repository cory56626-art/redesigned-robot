--!strict
-- What there is to throw that isn't on fire. They'll go and see what a noise was, and while they're seeing, you're not there.
-- loud: how loud it is coming down on something hard. Moss, mud and carpet take a good deal of that off it.
export type Kind = { id: string, name: string, loud: number, carry: number, keeps: boolean }

local Toss = {
	-- in the order they come to hand, after a flare
	LIST = {
		{ id = "emptytin", name = "TIN", loud = 67, carry = 0.5, keeps = true }, -- and it's still a tin, if you go and get it
		{ id = "pebbles", name = "PEBBLE", loud = 57, carry = 0.3, keeps = false },
	} :: { Kind },
	by = {} :: { [string]: Kind },
	REST = 0.55, -- at least this long between one and the next
}
for _, k in Toss.LIST do
	Toss.by[k.id] = k
end

-- How loud that is, on that, going at that speed. The first time it lands is always the loudest
function Toss.sounds(k: Kind, loud: number, soft: number, speed: number): number
	return k.loud + math.clamp(loud, 0, 4) * 0.5 - soft * 7 + 10 * math.log10(math.clamp(speed / 34, 0.05, 1.3))
end

return Toss
