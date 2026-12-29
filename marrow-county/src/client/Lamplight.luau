--!strict
-- Old reflector torch. The filament throws a bright centre inside the
-- wider amber pool. A close wall bounces some colour back onto your cuffs.
local Body = require(script.Parent.Body)
local Quality = require(script.Parent.Quality)

local Lamplight = {}
local lamp: Part, patch: Part
local pool: SpotLight, core: SpotLight, bounce: SpotLight
local spill: PointLight
local due, close, target = 0, 0, 0
local WARM = Color3.fromRGB(255, 226, 186)

local function anchor(parent: Instance, name: string): Part
	local p = Instance.new("Part")
	p.Name, p.Transparency, p.Anchored = name, 1, true
	p.Size = Vector3.one * 0.1
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.AudioCanCollide = false, false, false, false, false
	p.Parent = parent
	return p
end

local function cone(p: Part, name: string, color: Color3, angle: number, reach: number): SpotLight
	local l = Instance.new("SpotLight")
	l.Name, l.Color, l.Angle, l.Range = name, color, angle, reach
	l.Face, l.Brightness, l.Enabled = Enum.NormalId.Front, 0, false
	l.Parent = p
	return l
end

function Lamplight.start(parent: Instance)
	lamp = anchor(parent, "Lamp")
	pool = cone(lamp, "Reflector", Color3.fromRGB(255, 217, 161), 54, 60)
	core = cone(lamp, "Filament", Color3.fromRGB(255, 241, 207), 24, 60)
	spill = Instance.new("PointLight")
	spill.Range, spill.Color, spill.Brightness, spill.Enabled = 9, WARM, 0, false
	spill.Parent = lamp
	patch = anchor(parent, "Reflected light")
	bounce = cone(patch, "Bounce", WARM, 128, 7)
end

local function sample(from: CFrame)
	local hit = Body.cast(from.Position, from.LookVector * 13)
	target = if hit then math.clamp((12 - hit.Distance) / 9, 0, 1) else 0
	bounce.Enabled, bounce.Brightness = false, 0
	if not hit or target == 0 or Quality.index < 3 then return end
	if hit.Instance.Transparency > 0.5 or hit.Material == Enum.Material.Water then return end
	local facing = -from.LookVector:Dot(hit.Normal)
	if facing < 0.2 then return end
	local at = hit.Position + hit.Normal * 0.16
	local axis = if math.abs(hit.Normal.Y) > 0.98 then Vector3.zAxis else Vector3.yAxis
	patch.CFrame = CFrame.lookAt(at, at + hit.Normal, axis)
	local tint = hit.Instance.Color
	bounce.Color = WARM:Lerp(tint, 0.32)
	bounce.Brightness = target * facing * (0.14 + 0.23 * tint.G)
	bounce.Enabled = true
end

-- cap: it's the one on your hat. Shorter and wider, and not so much of it on your own hands
function Lamplight.step(from: CFrame?, flicker: number, dt: number, cap: boolean?)
	if not from then
		if pool.Enabled then
			pool.Enabled, core.Enabled, spill.Enabled, bounce.Enabled = false, false, false, false
			pool.Brightness, core.Brightness, spill.Brightness, bounce.Brightness = 0, 0, 0, 0
			due, target, close = 0, 0, 0
		end
		return
	end
	lamp.CFrame = from
	local reach = if cap then 45 else 60
	pool.Angle, core.Angle, pool.Range = if cap then 72 else 54, if cap then 34 else 24, reach
	local detail = Quality.index
	due -= dt
	if due <= 0 then
		due = if detail >= 3 then 1/18 else 1/10
		sample(from)
		if not pool.Enabled then close = target end
	end
	close += (target - close) * (1 - math.exp(-13 * dt))
	pool.Enabled, core.Enabled, spill.Enabled = true, detail > 1, true
	pool.Shadows, core.Shadows = Quality.level.shadows, detail >= 4
	-- Keep the old reach and useful light even on the lowest setting.
	-- Near a wall let the halo carry more of the light than the hot spot.
	pool.Brightness = (if detail == 1 then 3.4 else 2.45) * flicker * (1 - 0.31 * close)
	core.Brightness = if core.Enabled then (1.85 - 1.44 * close) * flicker else 0
	core.Range = if detail < 4 then reach * (1 - 52 / 60 * close) else reach
	spill.Brightness = (0.32 - 0.12 * close) * flicker * (if cap then 0.5 else 1)
end

return Lamplight
