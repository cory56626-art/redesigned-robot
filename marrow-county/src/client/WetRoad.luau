--!strict
-- Reflected streetlights in the wet tar of Main Street. Intersect the ray
-- to a lamp's virtual image with the road. Rough tarmac stretches the
-- reflection along that ray and breaks it into a few smaller glints.
local CollectionService = game:GetService("CollectionService")
local Glare = require(script.Parent.Glare)
local Quality = require(script.Parent.Quality)

local WetRoad = {}
local UP = Vector3.yAxis
local LIMIT = {0, 1, 2, 3, 3}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.IgnoreWater = false
local ready = false
type Pool = { plane: Part, picture: CanvasGroup }
local pools: {Pool} = {}
local candidates: {BasePart} = {}
local shown = 0

local function make(): Pool
	local p = Instance.new("Part")
	p.Name, p.Transparency, p.Anchored = "Lamp reflection", 1, true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.AudioCanCollide = false, false, false, false, false
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Top
	surface.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	surface.CanvasSize = Vector2.new(96, 256)
	surface.LightInfluence, surface.Brightness = 0, 1.35
	surface.AlwaysOnTop, surface.Active = false, false
	surface.Parent = p
	local art = Instance.new("CanvasGroup")
	art.BackgroundTransparency = 1
	art.Size = UDim2.fromScale(1, 1)
	art.Parent = surface
	local function smear(x: number, y: number, w: number, h: number, strength: number)
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position, image.Size = UDim2.fromScale(x, y), UDim2.fromScale(w, h)
		image.Image, image.ImageTransparency = Glare.image, 1 - strength
		image.Parent = art
	end
	smear(0.5, 0.5, 1, 1, 0.62)
	smear(0.52, 0.49, 0.4, 0.83, 0.85)
	smear(0.43, 0.28, 0.52, 0.06, 0.56)
	smear(0.56, 0.45, 0.7, 0.08, 0.85)
	smear(0.48, 0.55, 0.53, 0.09, 0.77)
	smear(0.53, 0.68, 0.42, 0.05, 0.46)
	return {plane = p, picture = art}
end

local function road(at: Vector3): RaycastResult?
	local hit = workspace:Raycast(at + UP * 1.5, UP * -5, params)
	if not hit or hit.Normal.Y < 0.98 then return nil end
	if hit.Material == Enum.Material.Asphalt or hit.Instance.Name == "Slab" then return hit end
	return nil
end

local function reflect(view: CFrame, lamp: BasePart, light: Light, wet: number, slot: number): boolean
	local eye, source = view.Position, lamp.Position
	local towards = source - eye
	local d = towards.Magnitude
	-- Street lamp heads stand eleven studs above the pavement. Correct the
	-- first estimate to the actual surface (including the kerb's step).
	local guess = eye:Lerp(source, 0.32)
	local first = road(Vector3.new(guess.X, source.Y - 11.35, guess.Z))
	if not first then return false end
	local a, b = eye.Y - first.Position.Y, source.Y - first.Position.Y
	if a < 1 or b < 2 then return false end
	local mirror = source - UP * (2 * b)
	local hit = road(eye:Lerp(mirror, a / (a + b)))
	if not hit or math.abs(hit.Position.Y - first.Position.Y) > 0.55 then return false end
	local at, normal = hit.Position, hit.Normal
	local incident = source - at
	local along = incident - normal * incident:Dot(normal)
	if along.Magnitude < 2 then return false end
	-- Geometry depth-tests the view side. Also test the other leg so a
	-- truck, wall or awning between the lamp and the ground blocks it.
	local point = at + normal * 0.055
	if workspace:Raycast(point, (source - point) * 0.95, params) then return false end
	local grazing = 1 - math.clamp(a / (eye - at).Magnitude, 0, 1)
	local fade = math.clamp((64 - d) / 20, 0, 1)
	local strength = math.min(0.85, light.Brightness * 0.46) * wet * fade * (0.25 + 0.75 * grazing)
	if strength < 0.012 then return false end
	local pool = pools[slot] or make()
	pools[slot] = pool
	local plane, picture = pool.plane, pool.picture
	plane.Size = Vector3.new(1.2 + wet, 0.02, 2.3 + grazing * 5.1)
	plane.CFrame = CFrame.lookAt(point, point + along, normal)
	picture.GroupColor3, picture.GroupTransparency = light.Color, 1 - strength
	plane.Parent = workspace.CurrentCamera
	return true
end

function WetRoad.step(view: CFrame, wet: number)
	local limit = LIMIT[Quality.index]
	local n = 0
	if wet > 0.045 and limit > 0 and view.X >= 210 then
		if not ready then
			local world = workspace:FindFirstChild("World")
			if not world then return end
			params.FilterDescendantsInstances = {world, workspace.Terrain}
			ready = true
		end
		-- The nearest visible lamps get first choice of the small mobile
		-- budget. Don't raycast a whole street if they are behind a wall.
		table.clear(candidates)
		for _, bulb in CollectionService:GetTagged("Lamp") do
			if not bulb:IsA("BasePart") or bulb.Name ~= "Bulb" then continue end
			local towards = bulb.Position - view.Position
			local d = towards.Magnitude
			if d > 7 and d < 64 and view.LookVector:Dot(towards) > d * 0.1 then
				table.insert(candidates, bulb)
			end
		end
		table.sort(candidates, function(a, b)
			return (a.Position - view.Position).Magnitude < (b.Position - view.Position).Magnitude
		end)
		for i, bulb in candidates do
			if i > limit + 1 then break end
			local light = bulb:FindFirstChildOfClass("PointLight")
			if light and light.Enabled and reflect(view, bulb, light, wet, n + 1) then
				n += 1
				if n == limit then break end
			end
		end
	end
	for i = n + 1, shown do pools[i].plane.Parent = nil end
	shown = n
end

return WetRoad
