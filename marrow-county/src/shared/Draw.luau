--!strict
-- What the drawings of the town and the harbour are written with: its colours and its hands, and short ways to say where a thing stands.
local Plan = require(script.Parent.Plan)

-- Where a building stands: how far east and south of the middle of the place it's in (to the middle of the building), and
-- which way it's turned
export type Plot = { plan: Plan.Blueprint, u: number, v: number, turn: number }
-- One that nobody can get into any more: how wide, how deep, how tall in front
export type Shut = { u: number, v: number, turn: number, w: number, d: number, front: number, siding: { number }, trim: { number }, sign: string?, back: { number }?, ink: { number }?, upper: number, said: string? }

local Draw = {
	PINE = { 0.36, 0.27, 0.18 }, OAK = { 0.30, 0.215, 0.14 }, DARK = { 0.21, 0.15, 0.10 }, LINO = { 0.42, 0.40, 0.33 }, SLAB = { 0.30, 0.295, 0.28 },
	RED = { 0.31, 0.135, 0.095 }, BROWN = { 0.245, 0.165, 0.12 }, CREAM = { 0.50, 0.465, 0.375 },
	WHITE = { 0.80, 0.77, 0.67 }, INK = { 0.09, 0.085, 0.08 }, PAPER = { 0.64, 0.61, 0.50 }, CHALK = { 0.86, 0.85, 0.79 },
	SERIF = "rbxasset://fonts/families/Merriweather.json", HAND = "rbxasset://fonts/families/PermanentMarker.json", ROAD = "rbxasset://fonts/families/HighwayGothic.json", TYPED = "rbxasset://fonts/families/SpecialElite.json", TALL = "rbxasset://fonts/families/Oswald.json",
}

-- against a wall
type Extra = { turn: number?, scale: number?, pool: string?, soft: boolean?, y: number? }
local NONE: Extra = {}
function Draw.wall(prop: string, x: number, z: number, wall: string, o: Extra?): Plan.Dress
	local e: Extra = o or NONE
	return { prop = prop, x = x, z = z, wall = wall, turn = e.turn, scale = e.scale, pool = e.pool, y = e.y, solid = not e.soft }
end
-- standing out in the room
function Draw.floor(prop: string, x: number, z: number, face: string, turn: number?, scale: number?, pool: string?): Plan.Dress
	return { prop = prop, x = x, z = z, face = face, turn = turn, scale = scale, pool = pool, solid = true }
end
-- on top of something, or underfoot
function Draw.put(prop: string, x: number, y: number, z: number, face: string?, turn: number?, scale: number?, tilt: { number }?): Plan.Dress
	return { prop = prop, x = x, y = y, z = z, face = face, turn = turn, scale = scale, tilt = tilt }
end
function Draw.chalk(text: string, x: number, y: number, z: number, face: string, w: number, h: number, tilt: number?): Plan.Words
	return { text = text, x = x, y = y, z = z, face = face, w = w, h = h, color = Draw.CHALK, font = Draw.HAND, clear = 0.1, tilt = tilt }
end
function Draw.sign(text: string, x: number, y: number, z: number, face: string, w: number, h: number, ink: { number }, back: { number }, font: string?): Plan.Words
	return { text = text, x = x, y = y, z = z, face = face, w = w, h = h, color = ink, back = back, font = font or Draw.TYPED, clear = 0.05 }
end

return Draw
