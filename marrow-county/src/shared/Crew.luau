--!strict
-- What one player's device tells the others about its body, a dozen times a second: how hard it's working, where it's
-- looking and where both hands are. Legs, back and weight are worked out again on every screen from that.
export type State = {
	crouched: boolean, light: boolean, climbing: boolean, held: boolean, sprinting: boolean, listening: boolean, swimming: boolean, ladder: boolean,
	effort: number, pitch: number, crouch: number, poses: { number }, -- left, right: which of POSES the fingers are in
	left: CFrame, right: CFrame, -- hands, measured from the eyes looking straight along
	turn: number, bend: number, -- how far a swing has the shoulders round (+ left) and the back bent (+ forward), -1..1
}

local Crew = {}

Crew.SIZE = 32
Crew.RATE = 12
Crew.FAST = 20 -- while something's being swung
Crew.LOOKS = { "a", "b", "c", "d" } -- one each, in the order people arrive
Crew.POSES = { "relax", "grip", "fat", "fist", "flat", "splay", "hook", "pinch", "trigger", "pull", "ready", "draw" }

local clamp, round, pi = math.clamp, math.round, math.pi

-- how high the eyes are over the soles
function Crew.eye(crouch: number): number
	return 5.3 - 2.3 * crouch
end
-- and how high the middle of the body the engine moves is
function Crew.stand(crouch: number): number
	return 2.95 - 1.4 * crouch
end

local function hand(b: buffer, at: number, cf: CFrame)
	local p = cf.Position
	buffer.writei16(b, at, clamp(round(p.X * 6000), -32767, 32767))
	buffer.writei16(b, at + 2, clamp(round(p.Y * 6000), -32767, 32767))
	buffer.writei16(b, at + 4, clamp(round(p.Z * 6000), -32767, 32767))
	local x, y, z = cf:ToOrientation()
	buffer.writei16(b, at + 6, clamp(round(x / pi * 32767), -32767, 32767))
	buffer.writei16(b, at + 8, clamp(round(y / pi * 32767), -32767, 32767))
	buffer.writei16(b, at + 10, clamp(round(z / pi * 32767), -32767, 32767))
end
local function unhand(b: buffer, at: number): CFrame
	local p = Vector3.new(buffer.readi16(b, at), buffer.readi16(b, at + 2), buffer.readi16(b, at + 4)) / 6000
	return CFrame.new(p) * CFrame.fromOrientation(buffer.readi16(b, at + 6) / 32767 * pi, buffer.readi16(b, at + 8) / 32767 * pi, buffer.readi16(b, at + 10) / 32767 * pi)
end

function Crew.pack(s: State): buffer
	local b = buffer.create(Crew.SIZE)
	buffer.writeu8(b, 0, (if s.crouched then 1 else 0) + (if s.light then 2 else 0) + (if s.climbing then 4 else 0) + (if s.held then 8 else 0) + (if s.sprinting then 16 else 0) + (if s.listening then 32 else 0) + (if s.swimming then 64 else 0) + (if s.ladder then 128 else 0))
	buffer.writeu8(b, 1, clamp(round(s.effort * 200), 0, 255))
	buffer.writei16(b, 2, clamp(round(s.pitch * 20000), -32767, 32767))
	buffer.writeu8(b, 4, clamp(round(s.crouch * 255), 0, 255))
	buffer.writeu8(b, 5, clamp(s.poses[1], 0, 15) * 16 + clamp(s.poses[2], 0, 15))
	hand(b, 6, s.left)
	hand(b, 18, s.right)
	buffer.writei8(b, 30, clamp(round(s.turn * 127), -127, 127))
	buffer.writei8(b, 31, clamp(round(s.bend * 127), -127, 127))
	return b
end

-- just how far up somebody's looking
function Crew.pitch(b: buffer): number
	return clamp(buffer.readi16(b, 2) / 20000, -1.5, 1.5)
end

function Crew.read(b: buffer): State?
	if buffer.len(b) ~= Crew.SIZE then
		return nil
	end
	local f = buffer.readu8(b, 0)
	local p = buffer.readu8(b, 5)
	return {
		crouched = f % 2 >= 1, light = f % 4 >= 2, climbing = f % 8 >= 4, held = f % 16 >= 8, sprinting = f % 32 >= 16, listening = f % 64 >= 32, swimming = f % 128 >= 64, ladder = f >= 128,
		effort = buffer.readu8(b, 1) / 200, pitch = clamp(buffer.readi16(b, 2) / 20000, -1.5, 1.5), crouch = buffer.readu8(b, 4) / 255, poses = { p // 16, p % 16 },
		left = unhand(b, 6), right = unhand(b, 18), turn = buffer.readi8(b, 30) / 127, bend = buffer.readi8(b, 31) / 127,
	}
end

return Crew
