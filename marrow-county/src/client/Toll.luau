--!strict
-- The Bellwether's bell, and everybody's feet behind it. As he walks it rings once in so many steps, and there's no word from
-- the server about that: it goes by the same clock the feet do, so for everybody it's the same stroke on the same foot.
-- Anything else it does, he does on purpose, and that comes as word.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bells = require(Shared:WaitForChild("Bells"))
local Ear = require(script.Parent.Ear)
local Haptics = require(script.Parent.Haptics)

-- a: how far it's swung, side to side (radians), v: how fast; b and u: the same for what's inside it. left: how many more
-- strokes there are to come, next: when the next is. last: which foot it last rang on. on: is there still a bell
type Bell = { a: number, v: number, b: number, u: number, left: number, next: number, last: number, on: boolean, side: number }

local Toll = {
	bells = {} :: { [number]: Bell },
	-- where the feet have got to: nobody's; his; and whoever's behind one of you
	beats = { { at = 0, secs = Bells.BEAT[1] }, { at = 0, secs = Bells.BEAT[2] } },
	heard = 0, -- how many times you've heard him walking (Hints)
	rang = 0, -- and how many times he's rung for somebody
	near = 1e9, -- how far off he is
	trod = 0, -- the last lot of feet: how many
}

local clock = 0
local UP = Vector3.yAxis
local sin, pi = math.sin, math.pi
local treads = { -1, -1 }

local function of(id: number): Bell
	local b = Toll.bells[id]
	if not b then
		b = { a = 0, v = 0, b = 0, u = 0, left = 0, next = 0, last = -1, on = true, side = 1 }
		Toll.bells[id] = b
	end
	return b
end

local function mouth(o: any): any
	return if o.level < 4 and o.mesh.Parent then o.mesh else o.pos + UP * 4
end

local function ring(o: any, b: Bell, name: string, much: number)
	Ear.play(name, mouth(o), { vol = 1 })
	b.side = -b.side
	b.v += b.side * much
	b.u -= b.side * much * 3
end

-- how: "slow", one of them; "fast", he's seen somebody; "call", he's telling them where; "struck", somebody's hit it; "crack",
-- that's the end of it; "still", it's stopped; "drop", it's gone over with him
function Toll.told(o: any, how: string)
	local b = of(o.id)
	if how == "slow" then
		ring(o, b, "TollWalk", 1.1)
	elseif how == "fast" then
		b.left, b.next = 6, clock
		Toll.rang += 1
		if o.dist < 110 then
			Haptics.play("hurt", 0.3 + 0.5 * (1 - o.dist / 110))
		end
	elseif how == "call" then
		ring(o, b, "TollCall", 2.2)
	elseif how == "struck" then
		b.left = 0
		ring(o, b, "TollHit", 1.6)
	elseif how == "crack" then
		b.on, b.left = false, 0
		Ear.play("TollCrack", mouth(o), { vol = 1 })
	elseif how == "still" then
		b.on, b.left = false, 0
		Ear.play("TollStill", mouth(o), { vol = 1 })
	elseif how == "drop" then
		b.on, b.left = false, 0
		Ear.play("TollHit", mouth(o), { vol = 0.8, pitch = 0.8 })
	end
end

-- How a piece of it hangs from where it's fixed, which is the top of it
function Toll.hang(id: number, name: string, tall: number): CFrame
	local b = Toll.bells[id]
	if not b then
		return CFrame.identity
	end
	local a = if name == "tongue" then b.a + b.b else b.a
	return CFrame.new(0, tall * 0.5, 0) * CFrame.Angles(0, 0, a) * CFrame.new(0, -tall * 0.5, 0)
end

function Toll.gone(id: number)
	Toll.bells[id] = nil
end

function Toll.tips(): { string }
	local out = {}
	if Toll.heard > 0 and Toll.near < 200 then
		table.insert(out, "bellwether")
	end
	if Toll.rang > 0 then
		table.insert(out, "tolling")
	end
	return out
end

-- order: all of them there are, nearest first (Herd)
function Toll.step(dt: number, order: { any })
	clock += dt
	local now = workspace:GetServerTimeNow() % 86400
	for how, beat in Toll.beats do
		beat.at = now / beat.secs
	end
	local foot = math.floor(Toll.beats[1].at)
	local near = 1e9
	local sum, count = { Vector3.zero, Vector3.zero }, { 0, 0 }
	for _, o in order do
		if o.beat > 0 and not o.dead and not o.down and o.vel.Magnitude > 1 and o.dist < 230 then
			sum[o.beat] += o.pos
			count[o.beat] += 1
		end
		if o.kind == "bellwether" then
			local b = of(o.id)
			local walks = o.vel.Magnitude > 1 and not o.dead and not o.down
			if b.on and not o.dead then
				near = math.min(near, o.dist)
			end
			if walks and b.on and o.beat > 0 and b.left == 0 and foot % Bells.EVERY == 0 and foot ~= b.last then
				b.last = foot
				ring(o, b, "TollWalk", 0.9)
				if o.dist < 150 then
					Toll.heard += 1
				end
			end
			if b.left > 0 and clock >= b.next then
				b.left -= 1
				b.next = clock + 0.42
				if o.dead then
					b.left = 0
				else
					ring(o, b, "TollFast", 2.6)
				end
			end
			-- it goes from one side to the other as he does, and what's in it comes after
			local h = math.min(dt, 0.05)
			local want = if walks and o.beat > 0 then 0.055 * sin(pi * Toll.beats[1].at) else 0
			b.v += ((want - b.a) * 46 - b.v * 2.6) * h
			b.a = math.clamp(b.a + b.v * h, -0.24, 0.24)
			b.u += (-b.b * 30 - b.u * 1.5 - b.v * 5) * h
			b.b = math.clamp(b.b + b.u * h, -0.3, 0.3)
		end
	end
	Toll.near = near
	for how, beat in Toll.beats do
		local n = math.floor(beat.at)
		if n ~= treads[how] then
			treads[how] = n
			if count[how] >= 3 then
				-- every one of them at once
				local at = sum[how] / count[how]
				Toll.trod = count[how]
				Ear.play("Tread", at, { vol = 0.4 + 0.085 * math.min(count[how], 8), pitch = 0.96 + 0.08 * (n % 2) })
			end
		end
	end
end

return Toll
