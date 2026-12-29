--!strict
-- Light scattered in through the windows. Only the openings in your room
-- get a light. A boarded window, a deep porch and a sunny window differ.
local Lighting = game:GetService("Lighting")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Acoustics = require(Shared:WaitForChild("Acoustics"))
local Body = require(script.Parent.Body)
local Doors = require(script.Parent.Doors)

local SashLight = {}
local UP = Vector3.yAxis
local SKY = Color3.fromRGB(186, 211, 241)
local SUN = Color3.fromRGB(255, 239, 209)
local LOW = Color3.fromRGB(255, 186, 117)

type Window = { way: Doors.Way, at: Vector3, inward: Vector3, score: number }
type Light = { fixture: Part, spot: SpotLight, dust: ParticleEmitter, window: Window?, target: number }
local rooms: { [number]: { Window } } = {}
local lights: { Light } = {}
local count = -1

local function index()
	table.clear(rooms)
	for _, w in Doors.list do
		if w.kind ~= "window" then continue end
		local a, b = w.model:GetAttribute("A"), w.model:GetAttribute("B")
		if a ~= 0 and b ~= 0 then continue end
		local inward = w.model:GetAttribute("Normal") * (if a == 0 then 1 else -1)
		local at = w.at * Vector3.new(0, (w.sill + w.head) / 2, 0)
		local list = rooms[w.house] or {}
		table.insert(list, { way = w, at = at, inward = inward, score = 0 })
		rooms[w.house] = list
	end
	count = #Doors.list
end

local function make(): Light
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Transparency = "Window spill", true, 1
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.AudioCanCollide = false, false, false, false, false
	p.Size = Vector3.new(2.2, 1.8, 0.1)
	local spot = Instance.new("SpotLight")
	spot.Name, spot.Brightness, spot.Face = "Skylight", 0, Enum.NormalId.Front
	spot.Parent = p
	-- A few flecks of house dust seen edge on against the dark.
	local dust = Instance.new("ParticleEmitter")
	dust.Name, dust.Enabled = "Sun dust", false
	dust.Texture = "rbxassetid://72921498661930"
	dust.Size = NumberSequence.new(0.055)
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.28, 0.38),
		NumberSequenceKeypoint.new(0.62, 0.55), NumberSequenceKeypoint.new(1, 1),
	})
	dust.EmissionDirection, dust.SpreadAngle = Enum.NormalId.Front, Vector2.new(13, 14)
	dust.Lifetime, dust.Rate = NumberRange.new(1.8, 3.1), 6
	dust.Speed, dust.Acceleration = NumberRange.new(0.48, 1.15), -UP * 0.12
	dust.LightInfluence, dust.LightEmission = 0, 0.48
	dust.Parent = p
	return { fixture = p, spot = spot, dust = dust, target = 0 }
end

local function off(s: Light)
	if not s.window then return end
	s.dust.Enabled = false
	s.dust:Clear()
	s.fixture.Parent = nil
	s.spot.Brightness, s.target, s.window = 0, 0, nil
end

local function illuminate(s: Light, w: Window, sun: Vector3, daylight: number, clear: number, detail: number, motion: boolean)
	local origin = w.at + w.inward * 0.56
	local direct = math.max(0, -sun:Dot(w.inward)) * clear
	if direct > 0 and Body.cast(w.at - w.inward * 0.5, sun * 48) then direct = 0 end
	local low = math.clamp((0.57 - sun.Y) / 0.48, 0, 1)
	local toward = (w.inward - UP * 0.58):Lerp(-sun, direct * 0.78).Unit
	local hit = Body.cast(origin, toward * 18)
	local depth = if hit then hit.Distance else 18
	-- Keep the short unshadowed light on a phone inside the first wall.
	local shadows = detail >= 3
	local reach = math.min(12 + direct * 5, depth + (if shadows then 3 else 0.55))
	local color = SKY:Lerp(SUN:Lerp(LOW, low), math.min(1, direct * 1.8))
	local spot = s.spot
	s.window = w
	s.fixture.CFrame = CFrame.lookAt(origin, origin + toward)
	spot.Range, spot.Angle, spot.Shadows = reach, 111 - direct * 44, shadows
	spot.Color = color
	local aperture = math.clamp(w.way.width * (w.way.head - w.way.sill) / 20, 0.48, 1.25)
	s.target = daylight * (0.43 + 1.18 * direct) * aperture * math.clamp(depth / 4, 0, 1)
	s.dust.Color = ColorSequence.new(color)
	local showDust = detail >= 3 and motion and direct > 0.28 and depth > 4 and daylight > 0.18
	if s.dust.Enabled and not showDust then s.dust:Clear() end
	s.dust.Enabled = showDust
	s.fixture.Parent = workspace.CurrentCamera
end

-- Called on the sky's slow tick. Retain each light in its window as the
-- player moves, so a change in sort order doesn't move the shadows.
function SashLight.step(eye: Vector3, clear: number, detail: number, motion: boolean)
	local sun = Lighting:GetSunDirection()
	local day = math.clamp(sun.Y * 5, 0, 1) * (0.6 + 0.4 * clear)
	local house = if day > 0 and detail > 1 then Acoustics.houseAt(eye) else nil
	if house and count ~= #Doors.list then index() end
	local list = if house then rooms[house.id] else nil
	if not list then
		for _, s in lights do off(s) end
		return
	end
	local limit = if detail >= 4 then 2 else 1
	for _, w in list do
		local d = eye - w.at
		w.score = 0
		if d.Magnitude > 23 or d:Dot(w.inward) <= 0 or not w.way.model.Parent or Doors.count(w.way) > 0 then continue end
		w.score = (1 + math.max(0, -sun:Dot(w.inward)) * clear) / (4 + d.Magnitude)
		for _, s in lights do
			if s.window == w then w.score *= 1.22 end
		end
	end
	table.sort(list, function(a, b) return a.score > b.score end)
	local wanted: { Window } = {}
	for i = 1, math.min(#list, 4) do
		local w = list[i]
		if w.score <= 0 or #wanted == limit then break end
		local gap = w.at + w.inward * 0.56 - eye
		if gap.Magnitude < 0.1 or not Body.cast(eye, gap) then table.insert(wanted, w) end
	end
	for i, s in lights do
		local k = if s.window then table.find(wanted, s.window) else nil
		if not k or i > limit then
			off(s)
		else
			illuminate(s, table.remove(wanted, k), sun, day, clear, detail, motion)
		end
	end
	for i = 1, limit do
		if #wanted == 0 then break end
		local s = lights[i] or make()
		lights[i] = s
		if not s.window then illuminate(s, table.remove(wanted), sun, day, clear, detail, motion) end
	end
	for _, s in lights do
		s.spot.Brightness += (s.target - s.spot.Brightness) * 0.4
	end
end

return SashLight
