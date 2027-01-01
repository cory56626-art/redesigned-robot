--!strict
-- Taking a piece of furniture apart, for as long as you hold the button: blow after blow with whatever's in your hand, and
-- it gives a bit with each of them. What comes of it's in Scrap; that it's gone is up to the server.
local Shared = game:GetService("ReplicatedStorage").Shared
local Net = require(Shared.Net)
local Scrap = require(Shared.Scrap)
local Surfaces = require(Shared.Surfaces)
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Fx = require(script.Parent.Fx)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Herd = require(script.Parent.Herd)
local Input = require(script.Parent.Input)
local Learned = require(script.Parent.Learned)
local Loose = require(script.Parent.Loose)

local UP, FLAT = Vector3.yAxis, Vector3.new(1, 0, 1)
local REACH = 6.4

local Strip = { lack = false } -- lack: you're looking at something that'd come apart, if you'd anything to do it with
local random = math.random

-- what the inside of it's like, whatever it was painted
local INSIDE: { [string]: { any } } = {
	metal = { Color3.fromRGB(112, 108, 102), Enum.Material.Metal }, cloth = { Color3.fromRGB(148, 136, 116), Enum.Material.Fabric }, wood = { Color3.fromRGB(150, 118, 80), Enum.Material.Wood },
}

-- What you're looking at, if it's any good: the server's own part, the one that's to be seen (it may have been knocked
-- over), where on it, and which way that faces
function Strip.aimed(eye: Vector3, look: Vector3): (BasePart?, BasePart?, Vector3, Vector3)
	local from, mine = Loose.aimed(eye, look, REACH)
	if from and mine then
		return from, mine, mine.Position, -look
	end
	local hit = Body.cast(eye, look * REACH)
	local on = if hit then hit.Instance else nil
	if hit and on and on:IsA("BasePart") then
		return on, on, hit.Position, hit.Normal
	end
	return nil, nil, eye, -look
end

-- The job, if there's one there
function Strip.offer(eye: Vector3, look: Vector3): any
	Strip.lack = false
	local from, seen, at, normal = Strip.aimed(eye, look)
	if not from or not seen or not from:GetAttribute("Apart") or (from:GetAttribute("Use") == "search" and not from:GetAttribute("Searched")) then
		return nil
	end
	local kind, tool = from.Name, Hands.name
	local secs = Scrap.secs(kind, tool)
	if not secs then
		Strip.lack = Scrap.standing[kind] ~= nil
		return nil
	end
	local s = (Surfaces.all :: any)[from:GetAttribute("Surface") or "wood"] or Surfaces.all.wood
	local metal = Scrap.metal(kind)
	local rest = seen.CFrame
	local due, give = 0, 0
	local function still()
		if seen.Parent then
			seen.CFrame = rest
		end
	end
	return {
		key = "strip", verb = if Scrap.ONCE[kind] then "CUT IT DOWN" else "TAKE APART", label = Scrap.words(Scrap.standing[kind]), at = at, score = 1, hold = secs * Learned.sum.secs,
		start = function()
			due, give = 0, 0
			rest = seen.CFrame
			local side = look:Cross(UP)
			Hands.reach("L", "strip", function()
				-- the other hand's flat on it, holding it still
				return Hands.palm("L", at - side.Unit * 0.75 - UP * 0.1, normal, UP)
			end, "flat", 0.2, 999)
			Ear.play("HandOnWood", at, { vol = 0.5 })
		end,
		keep = function(dt: number)
			due -= dt
			if due <= 0 then
				local spot = at + Vector3.new(random() - 0.5, random() - 0.5, random() - 0.5) * 0.4
				if Hands.tap(spot, normal, 0.75 + 0.2 * random(), function()
					-- (it's being held: it won't go over)
					local knock = Fx.knock
					Fx.knock = nil
					Fx.impact(spot, normal, s, if metal then 0.5 else 0.42)
					Fx.knock = knock
					Ear.play(s.hit, spot, { vol = 0.75, pitch = 0.92 + 0.16 * random() })
					Body.noise("item", if metal then 58 elseif s.name == "cloth" then 46 else 54, 0.4, spot)
					Haptics.play("tap", 0.7)
					give = 1
				end) then
					due = 0.52
				end
			end
			-- it jumps under each one
			give *= math.exp(-9 * dt)
			if seen.Parent then
				seen.CFrame = CFrame.new(-normal * FLAT * 0.06 * give) * rest * CFrame.Angles(0.018 * give, 0, 0.014 * give)
			end
			return from.Parent ~= nil and Hands.name == tool and not Herd.facing and not Body.fallen and not Body.climb and (at - Body.cf.Position).Magnitude < REACH + 3 and Input.move.Magnitude < 0.7
		end,
		done = function()
			still()
			Hands.letGo("strip")
			Net.Act:FireServer("strip", from)
		end,
		stop = function()
			still()
			Hands.letGo("strip")
		end,
	}
end

-- Somebody's had the last of it off, and down it comes
function Strip.gone(cf: CFrame, size: Vector3, surface: string)
	local s = (Surfaces.all :: any)[surface] or Surfaces.all.wood
	local d = (cf.Position - Body.cf.Position).Magnitude
	if d > 110 then
		return
	end
	local metal = s.name == "metal"
	Ear.play(if metal then "HitMetal" elseif s.name == "cloth" then "HitCloth" else "BoardBreak", cf.Position, { vol = 0.9, pitch = 0.86 })
	if d > 60 then
		return
	end
	Fx.dust(cf.Position, UP, s.dust, 1, 0.8)
	local inside = INSIDE[s.name] or INSIDE.wood
	local wide = math.clamp(size.Magnitude / 5, 0.5, 1.6)
	for _ = 1, 4 do
		local at = cf * Vector3.new((random() - 0.5) * size.X, (random() - 0.5) * size.Y, (random() - 0.5) * size.Z)
		Fx.bits(at, UP, 3, 7, 0.8, if metal then Vector3.new(0.3, 0.04, 0.22) * wide else Vector3.new(0.12, 0.08, 0.7) * wide, inside[1]:Lerp(Color3.new(), 0.25 * random()), inside[2])
	end
end

return Strip
