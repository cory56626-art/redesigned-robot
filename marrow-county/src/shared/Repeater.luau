--!strict
-- The Repeater: what it can say. It hasn't a word of its own. All there is in it is what it's heard you do, and it gives you
-- that back in the order you did it, with the same waits in between, a little lower and with air in it.
--
-- And only ever what people do. Nothing it says is a knock at the door, or a tap on the boards, or any of the others: what
-- you've learnt about those goes on being true.

-- What it's got hold of: what it was, who did it, and when
export type Said = { key: string, who: Player?, at: number }
-- sound: what it plays (SoundBank), how low and how loud; level: how loud that is to the rest of them (decibels, as in
-- Noise). It's a throat, so a gun out of it's nothing like a gun. said: what it was, for whoever goes by the words
export type Kind = { id: number, sound: string, pitch: number, vol: number, level: number, said: string, far: number }

local LOWER = 0.93

local Repeater = {
	KINDS = {} :: { [string]: Kind },
	LIST = {} :: { string },
	GAP = 3.4, -- longer than that between one thing and the next, and they'd nothing to do with each other
	MOST = 4, -- in one go
	LONGEST = 1.5, SHORTEST = 0.16, -- the waits it'll keep to
	KEEPS = 12, FORGETS = 420, -- how many things it can have hold of; and for how long
	BREATH = 1.25, -- in, first. That's how you know
}

local function kind(key: string, sound: string, level: number, said: string, vol: number?, pitch: number?, far: number?)
	table.insert(Repeater.LIST, key)
	Repeater.KINDS[key] = { id = #Repeater.LIST, sound = sound, pitch = (pitch or 1) * LOWER, vol = vol or 1, level = level, said = said, far = far or 230 }
end
kind("gun38", "Shot38", 93, "gunshot", 0.62, nil, 420)
kind("gun12", "Shot12", 95, "gunshot", 0.62, nil, 420)
kind("rifle", "ShotRifle", 95, "gunshot", 0.62, nil, 420)
kind("pipe38", "ShotPipe", 92, "gunshot", 0.6, nil, 420)
kind("lever", "Shot38", 93, "gunshot", 0.62, 0.93, 420)
kind("nailgun", "ShotNail", 74, "nail gun")
kind("bang", "Shot12", 95, "nail bomb", 0.62, 0.62, 420)
kind("hammer", "Nail1", 78, "hammer", 0.9)
kind("door", "DoorSlam", 80, "door", 0.85)
kind("glass", "HitGlass", 83, "breaking glass", 0.9)
kind("tins", "TinAlarm", 84, "tins", 0.95)
kind("axe", "Chop", 78, "axe", 0.95)
kind("wood", "HitWood", 76, "banging", 0.95)
kind("tree", "TreeFall", 95, "tree coming down", 0.75, nil, 420)
kind("nail", "NailSqueal", 70, "nail coming out", 1)
kind("cough", "Cough", 66, "cough")
kind("cry", "Pain", 72, "voice")
kind("shout", "Pain", 79, "voice", 1.25, 1.1)
kind("bark", "DogAlert", 78, "dog", 0.95)

-- Is that worth its while? what and level: as they go through Noise, and as loud as it was where it was made. named: whose it
-- was, if it said (a gun). dog: it came out of somebody's dog. out: it was out of doors
function Repeater.key(what: string, level: number, who: boolean, named: string?, dog: boolean, out: boolean): string?
	if what == "gun" then
		return if named and Repeater.KINDS[named] then named elseif level > 110 and not who then "bang" else nil
	elseif what == "hammer" then
		return if level >= 64 then "hammer" else nil
	elseif what == "door" then
		return if level >= 74 then "door" else nil
	elseif what == "glass" then
		return if level >= 70 then "glass" else nil
	elseif what == "pry" then
		return if level >= 64 then "nail" else nil
	elseif what == "item" and not who then
		return if level >= 105 then "tree" elseif level >= 86 and level <= 90 then "tins" else nil
	elseif what == "hit" and who then
		return if level < 68 then nil elseif out then "axe" else "wood"
	elseif what == "cough" and who then
		return if level >= 60 then "cough" else nil
	elseif what == "voice" then
		return if dog then (if level >= 70 then "bark" else nil) elseif not who then nil elseif level > 68 then "shout" elseif level > 58 then "cry" else nil
	end
	return nil
end

-- What's worth having out of all that: somebody crying out isn't, while somebody really is on the floor
function Repeater.voice(key: string): boolean
	return key == "cry" or key == "shout"
end

-- One go: some of what it's heard, oldest first, and how long after the first of them each of the rest comes. last: when the
-- first of what it said the time before was, so that it isn't always the same thing. roll: 0 to 1
function Repeater.phrase(heard: { Said }, now: number, last: number, down: boolean, roll: number): { { t: number, said: Said } }?
	local lots: { { Said } } = {}
	local before = -1e9
	for _, s in heard do
		if now - s.at > Repeater.FORGETS or (down and Repeater.voice(s.key)) then
			continue
		end
		if s.at - before > Repeater.GAP or #lots == 0 then
			table.insert(lots, { s })
		else
			table.insert(lots[#lots], s)
		end
		before = s.at
	end
	-- (it doesn't say the same thing twice running if there's anything else)
	if #lots > 1 then
		for i, lot in lots do
			if lot[1].at == last then
				table.remove(lots, i)
				break
			end
		end
	end
	if #lots == 0 then
		return nil
	end
	-- what it's only just heard, more often than not
	local lot = lots[math.clamp(#lots - math.floor(roll * roll * #lots), 1, #lots)]
	local out, t = {}, 0
	for i = 1, math.min(#lot, Repeater.MOST) do
		if i > 1 then
			t += math.clamp(lot[i].at - lot[i - 1].at, Repeater.SHORTEST, Repeater.LONGEST)
		end
		table.insert(out, { t = t, said = lot[i] })
	end
	return out
end

-- For whoever goes by the words. mine: it was you
function Repeater.words(key: string, mine: boolean): string
	local k = Repeater.KINDS[key]
	return (if mine then "your " else "your friend's ") .. (if k then k.said else "footstep") .. ", but hollow"
end

return Repeater
