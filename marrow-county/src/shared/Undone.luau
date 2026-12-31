--!strict
-- What was it that gave you away? Said in the dark once you've died: the one thing worth knowing for next time.
local Undone = {}

-- what: a kind of noise, or "seen", "light", "knot", "food", "water", or nothing in particular; level: how loud it was, where
-- it was made; far: from how far off it was noticed; kind: what it was that noticed
export type Why = { what: string, level: number, far: number, kind: string }

local DOING: { [string]: string } = {
	breath = "panting", gasp = "gasp for breath", cough = "cough", voice = "cry out", swing = "fighting", hit = "fighting", glass = "breaking glass",
	thicket = "pushing through the bushes", twig = "step on a twig", body = "brush against something", door = "at the door", land = "land", item = "fumbling with your things",
	splash = "go into the water", swim = "swimming", struggle = "struggling", search = "going through the drawers", drip = "dripping on the floor", hammer = "hammering", gun = "fire a gun",
}

local function doing(why: Why): string
	if why.what == "step" then
		return if why.level >= 54 then "running" elseif why.level >= 41 then "walking" else "creeping"
	end
	return DOING[why.what] or "moving"
end

function Undone.said(how: string, why: Why?): string
	if how == "cold" then
		return "The sea keeps nothing. It'll bring you in on the next tide, with all you had on you."
	elseif how == "fire" then
		return "You were standing in it. It burns for nine seconds, and it's nobody's friend."
	elseif how == "blast" then
		return "That was your own tin of nails. They go fifteen feet every way, so be further off than that, or behind something."
	elseif how == "fall" then
		return "That was further down than it looked."
	elseif how == "starved" then
		return if why and why.what == "water" then "You'd gone too long without a drink. There's water in most kitchens, and in the church." else "You'd gone too long without food. There's some in most kitchens, and at the grocer's."
	elseif how == "set" then
		return "It got all the way in. Vinegar holds it back, and the drugstore's got the most of it. Early on, one jug's enough."
	elseif how == "snatch" or how == "drag" then
		return "It had you out through the wall. Keep back from the windows and the doors when it knows you're in there. Every board you've nailed across is one more it has to break first."
	elseif not why then
		return if how == "bled" then "You bled out. A rag and a few quiet seconds would have stopped it." else "It was on you before you knew it was there. Stop now and then, and listen."
	elseif why.kind == "doorman" then
		return "He knocks three times, and then he comes through. Brace the door, or be somewhere else."
	elseif why.kind == "wrack" then
		return "It was under the weed. Weed doesn't breathe: watch a heap before you walk by it, or put something long into it first."
	elseif why.kind == "stander" then
		return "That wasn't a tree. It only comes on while nobody's looking at it: so keep looking round, or walk away from it backwards."
	elseif why.kind == "climber" then
		return "It came out of a tree. Before you cut one down, stand back and look up it: they can't keep still for long."
	elseif why.kind == "lodger" then
		return "It lives in the walls, and it only comes out when it's quiet. Make a noise now and then. Or sit with your back to one."
	elseif why.kind == "searcher" then
		return "The search party found you. When its light goes out, it's running at where you were standing. So don't still be standing there."
	elseif why.kind == "repeater" then
		return "It was only giving you back what it had heard you do. It can't hear or see while it's at it: that's when to go and find it."
	elseif why.kind == "bellwether" then
		return "He can't see you. He rings, and he feels whatever's moving when it gets there: so stand still. And when he rears up, get back from him."
	elseif why.kind == "wendigo" then
		local heard = if DOING[why.what] or why.what == "step" then "It heard you " .. doing(why) .. ", from " .. math.max(10, math.round(why.far / 10) * 10) .. " feet away. " else ""
		return heard .. "There's no outrunning it. But it's only bone from the hips down: break its legs."
	elseif why.what == "knot" then
		return "They all felt the knot go, and they came for that. You were what they found."
	elseif why.what == "" then
		return "It was on you before you knew it was there. Stop now and then, and listen."
	end
	-- a stud's a foot, near enough
	local feet = math.max(10, math.round(why.far / 10) * 10)
	if why.what == "seen" then
		return if why.far < 9 then "You walked right into it." else "It saw you, from " .. feet .. " feet away."
	elseif why.what == "light" then
		return "It saw your light, from " .. feet .. " feet away."
	elseif why.what == "flare" then
		return if why.far < 9 then "You were holding a flare." else "It saw the flare you were holding, from " .. feet .. " feet away."
	end
	return (if why.kind == "dowser" then "It felt you " else "It heard you ") .. doing(why) .. (if why.far < 9 then ", right beside it." else ", from " .. feet .. " feet away.")
end

return Undone
