-- Writes what the pretend engine's world looks like to JSON, for tests/preview (Three.js) to draw.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local Screen = require("./screen")
local V3, CFrame_ = roblox.Vector3.new, roblox.CFrame.Angles
-- (Lune has no Random of its own)
local Random_ = {}
Random_.new = function(seed)
	local s = (math.floor(seed) * 48271 + 11) % 2147483647
	return { NextNumber = function(_, lo, hi)
		s = s * 48271 % 2147483647
		local u = s / 2147483647
		return if lo then lo + (hi - lo) * u else u
	end }
end
local Snapshot = {}

local function n(x) return math.round(x * 1e4) / 1e4 end
local function cf12(cf) local t = { cf:GetComponents() } for i, x in t do t[i] = n(x) end return t end

function Snapshot.new(e) return setmetatable({ e = e, parts = {}, index = {}, frames = {}, meshes = {}, big = {} }, { __index = Snapshot }) end

function Snapshot:describe(p)
	local mesh = p:FindFirstChildWhichIsA("SpecialMesh")
	if not self.names then
		-- things get renamed once they're in the world; the mesh number still says what they are
		self.names = {}
		local rs = self.e.unwrap(self.e.game):GetService("ReplicatedStorage")
		local kit = rs:FindFirstChild("Kit")
		for _, d in if kit then kit:GetDescendants() else {} do
			if d:IsA("MeshPart") then self.names[d.MeshId] = d.Name end
		end
		local woods = rs:FindFirstChild("Woods")
		for _, d in if woods then woods:GetChildren() else {} do self.names[d.MeshId] = "woods/preview/" .. d.Name end
	end
	-- a picture stuck on it, by which number it is
	local decal = p:FindFirstChildOfClass("Decal")
	-- and whatever's written on it, as pictures
	local signs = nil
	for _, d in p:GetChildren() do
		if d.ClassName == "Decal" and d.Name == "Words" then
			signs = signs or {}
			table.insert(signs, { id = string.match(d.Texture, "[%w]+$"), face = d.Face.Name })
		end
	end
	if signs then decal = nil end
	-- words written on it
	local words = nil
	for _, g in p:GetChildren() do
		if g.ClassName == "SurfaceGui" and g.SizingMode.Name ~= "FixedSize" then -- (those are drawn whole: faces)
			for _, l in g:GetChildren() do
				if l.ClassName == "TextLabel" then
					words = words or {}
					table.insert(words, { face = g.Face.Name, px = g.PixelsPerStud, text = l.Text, font = string.match(l.FontFace.Family, "([%w]+)%.json") or "", col = { n(l.TextColor3.R), n(l.TextColor3.G), n(l.TextColor3.B) }, clear = n(l.TextTransparency), rot = l.Rotation, pos = { n(l.Position.X.Scale), n(l.Position.Y.Scale) }, size = { n(l.Size.X.Scale), n(l.Size.Y.Scale) } })
				end
			end
		end
	end
	return { words = words, signs = signs, decal = decal and { id = string.match(decal.Texture, "%d+$") or "", face = decal.Face.Name } or nil, c = p.ClassName, s = { n(p.Size.X), n(p.Size.Y), n(p.Size.Z) }, col = { n(p.Color.R), n(p.Color.G), n(p.Color.B) }, m = p.Material.Name, v = if p.MaterialVariant ~= "" then p.MaterialVariant else nil, t = n(p.Transparency), mesh = p:IsA("MeshPart") and (self.names[p.MeshId] or p.Name) or nil, id = p:IsA("MeshPart") and p.MeshId or nil, shape = p.ClassName == "Part" and p.Shape.Name or nil, sm = mesh and mesh.MeshType.Name or nil, name = p.Name }
end

-- Everything drifting about in the air: what's been thrown off things, and what's still coming off them. Worked out the way
-- the engine says it does it: a drag of d halves the speed d times a second
local function along(s, u) -- a NumberSequence or a ColorSequence, part of the way along
	local k = s.Keypoints
	for i = 2, #k do
		if u <= k[i].Time then
			local a, b = k[i - 1], k[i]
			local w = if b.Time > a.Time then (u - a.Time) / (b.Time - a.Time) else 1
			if typeof(a.Value) == "number" then return a.Value + (b.Value - a.Value) * w end
			return a.Value:Lerp(b.Value, w)
		end
	end
	return k[#k].Value
end
local TURN = { Top = CFrame_(0, 0, 0), Bottom = CFrame_(math.pi, 0, 0), Front = CFrame_(-math.pi / 2, 0, 0), Back = CFrame_(math.pi / 2, 0, 0), Left = CFrame_(0, 0, math.pi / 2), Right = CFrame_(0, 0, -math.pi / 2) }
-- the ones whose picture matters: what the preview calls them
local PICTURES = { ["75674662888218"] = 3, ["137811441551044"] = 4, ["74982940886070"] = 5, ["102954186101725"] = 6, ["91776647415725"] = 7, ["140425466728128"] = 8 }
local function motes(e, camera, within)
	local out, eye = {}, camera.Position
	local function one(rng, at, box, look, age, life)
		if age >= life then return end
		local a, b = math.rad(look.SpreadAngle.X), math.rad(look.SpreadAngle.Y)
		local dir = (at.Rotation * TURN[look.EmissionDirection.Name] * CFrame_((rng:NextNumber() * 2 - 1) * a, 0, (rng:NextNumber() * 2 - 1) * b)).YVector
		local v = dir * rng:NextNumber(look.Speed.Min, math.max(look.Speed.Min, look.Speed.Max))
		local p = if box then at * V3((rng:NextNumber() - 0.5) * box.X, (rng:NextNumber() - 0.5) * box.Y, (rng:NextNumber() - 0.5) * box.Z) else at.Position
		local steps = math.max(1, math.ceil(age / 0.03))
		local dt = age / steps
		local slow = 2 ^ (-look.Drag * dt)
		for _ = 1, steps do
			v = (v + look.Acceleration * dt) * slow
			p += v * dt
		end
		local far = (p - eye).Magnitude
		local u = age / life
		local clear = along(look.Transparency, u)
		if far > within or clear > 0.995 then return end
		local c = along(look.Color, u)
		local id = look.Texture
		local kind = PICTURES[string.match(id, "%d+$") or ""] or (if string.find(id, "sparkle") then 2 else 0)
		local turn = if kind > 2 then look.Rotation.Min + rng:NextNumber() * (look.Rotation.Max - look.Rotation.Min) else 0
		local up = if look.Orientation.Name == "VelocityParallel" and v.Magnitude > 0.01 then v.Unit elseif look.Orientation.Name == "FacingCameraWorldUp" then V3(0, 1, 0) else nil
		table.insert(out, { n(p.X), n(p.Y), n(p.Z), n(along(look.Size, u)), n(along(look.Squash, u)), n(c.R * look.Brightness), n(c.G * look.Brightness), n(c.B * look.Brightness), n(1 - clear), kind, n(look.LightInfluence), if up then n(up.X) else 0, if up then n(up.Y) else 0, if up then n(up.Z) else 0, n(look.LightEmission), far, n(turn), if look.Orientation.Name == "VelocityPerpendicular" then 1 else 0 })
	end
	for _, m in e.motes do
		local rng = Random_.new(m.seed * 7 + 1)
		for _ = 1, m.n do one(rng, m.at, m.size, m.look, e.now - m.born, rng:NextNumber(m.look.Lifetime.Min, math.max(m.look.Lifetime.Min, m.look.Lifetime.Max))) end
	end
	for _, d in e.workspace:GetDescendants() do
		if d.ClassName == "ParticleEmitter" and d.Enabled and d.Rate > 0 and d.Parent then
			local p = d.Parent
			local at = if p:IsA("Attachment") then e.GET.Attachment.WorldCFrame(p) else p.CFrame
			if (at.Position - eye).Magnitude < within then
				local rng = Random_.new(math.floor(e.now * 13) + math.floor(at.X * 7))
				local most = d.Lifetime.Max
				for _ = 1, math.min(400, math.ceil(d.Rate * most)) do one(rng, at, if p:IsA("BasePart") then p.Size else nil, d, rng:NextNumber() * most, rng:NextNumber(d.Lifetime.Min, math.max(d.Lifetime.Min, most))) end
			end
		end
	end
	for _, d in e.workspace:GetDescendants() do -- light with something in the air: a few smudges the length of it, wider and wider
		if d.ClassName == "Beam" and d.Enabled and d.Attachment0 and d.Attachment1 then
			local a, b = e.GET.Attachment.WorldCFrame(d.Attachment0).Position, e.GET.Attachment.WorldCFrame(d.Attachment1).Position
			local clear, c, way = d.Transparency.Keypoints[1].Value, d.Color.Keypoints[1].Value, b - a
			for i = 0, 3 do
				local u = (i + 0.5) / 4
				local p, wide, long = a + way * u, d.Width0 + (d.Width1 - d.Width0) * u, way.Magnitude * 0.42
				table.insert(out, { n(p.X), n(p.Y), n(p.Z), n(wide), n(long / wide - 1), n(c.R), n(c.G), n(c.B), n(1 - clear), 0, 0, n(way.Unit.X), n(way.Unit.Y), n(way.Unit.Z), 1, (p - eye).Magnitude, 0, 0 })
			end
		end
	end
	table.sort(out, function(a, b) return a[16] < b[16] end)
	for i = #out, 1501, -1 do out[i] = nil end
	return out
end

-- one picture: the camera, everything visible, and every skeleton
function Snapshot:take(camera, fov, note, within, sea)
	local e = self.e
	local f = { cam = cf12(camera), fov = fov or 70, parts = {}, rigs = {}, lights = {}, note = note, sea = sea }
	local function hidden(d) return ((e.extra[d] and e.extra[d].ltm) or 0) > 0.98 end -- only on this device
	for _, d in e.workspace:GetDescendants() do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" and not hidden(d) and (d.Transparency < 0.98 or d:FindFirstChildWhichIsA("SurfaceGui") or d:FindFirstChildOfClass("Decal")) and (not within or (d.CFrame.Position - camera.Position).Magnitude < within + d.Size.Magnitude / 2) then
			local k = self.index[d]
			if k and (self.big[k] - d.Size).Magnitude > 0.02 and not d:IsA("MeshPart") then
				k = nil -- (some things aren't the size they were the last time: a rope, or a ring going out along the ground)
			end
			if not k then
				k = #self.parts + 1
				self.index[d] = k
				self.big[k] = d.Size
				self.parts[k] = self:describe(d)
			end
			local cf = d.CFrame
			local skinned = d:IsA("MeshPart") and d:FindFirstChildWhichIsA("Bone")
			if skinned then
				local bones = {}
				local function walk(from, at)
					for _, b in from:GetChildren() do
						if b.ClassName == "Bone" then
							local w = at * b.CFrame * ((e.extra[b] and e.extra[b].tf) or e.identity)
							bones[b.Name] = cf12(w)
							walk(b, w)
						end
					end
				end
				walk(d, cf)
				table.insert(f.rigs, { k - 1, bones })
			else
				-- what's running down it
				for _, x in d:GetChildren() do
					if x.ClassName == "Texture" and x.Transparency < 0.98 then
						f.films = f.films or {}
						table.insert(f.films, { cf12(cf), { n(d.Size.X), n(d.Size.Y), n(d.Size.Z) }, x.Face.Name, string.match(x.Texture, "%d+$") or "", n(x.StudsPerTileU), n(x.OffsetStudsU), n(x.OffsetStudsV), n(x.Transparency) })
					end
				end
				-- a whole screen of its own, which can change: a watch's face
				local g = d:FindFirstChildOfClass("SurfaceGui")
				if g and g.Enabled and g.SizingMode.Name == "FixedSize" then
					local kids = {}
					for _, x in g:GetChildren() do table.insert(kids, Screen.node(x)) end
					f.faces = f.faces or {}
					table.insert(f.faces, { k - 1, g.Face.Name, n(g.CanvasSize.X), n(g.CanvasSize.Y), n(g.LightInfluence), kids })
				end
				local stuck = d:FindFirstChildOfClass("Decal")
				table.insert(f.parts, { k - 1, cf12(cf), n(if stuck then stuck.Transparency else d.Transparency), { n(d.Color.R), n(d.Color.G), n(d.Color.B) } })
			end
		elseif d:IsA("Light") and d.Enabled then
			local h = d.Parent
			local at = if h:IsA("Attachment") then e.GET.Attachment.WorldCFrame(h) elseif h:IsA("BasePart") then h.CFrame else nil
			if at then
				table.insert(f.lights, { d.ClassName, cf12(at), n(d.Brightness), n(d.Range), { n(d.Color.R), n(d.Color.G), n(d.Color.B) }, d.ClassName == "SpotLight" and d.Angle or 0 })
			end
		end
	end
	-- the renderer only draws a handful of lights: the nearest first
	f.motes = if e.options.motes then motes(e, camera, math.min(within or 150, 150)) else nil
	-- lightning: the picture of it, and how bright it's made everything
	local gui = e.player and e.player:FindFirstChild("PlayerGui")
	for _, g in if gui then gui:GetDescendants() else {} do
		if g.ClassName == "BillboardGui" and g.Name == "Bolt" and g.Enabled and g.Adornee then
			local at = e.GET.Attachment.WorldCFrame(g.Adornee).Position
			local i = g:FindFirstChildOfClass("ImageLabel")
			f.bolt = { n(at.X), n(at.Y), n(at.Z), n(g.Size.X.Scale), n(g.Size.Y.Scale), i.ImageRectOffset.X / 341, n(1 - i.ImageTransparency) }
		end
	end
	f.flash = e.flash and e.flash() or nil
	local eye = camera.Position
	table.sort(f.lights, function(a, b)
		local function off(l) return ((l[2][1] - eye.X) ^ 2 + (l[2][2] - eye.Y) ^ 2 + (l[2][3] - eye.Z) ^ 2) ^ 0.5 - l[4] end
		return off(a) < off(b)
	end)
	table.insert(self.frames, f)
end

-- `land` is what Snapshot.ground makes, or that as JSON already
function Snapshot:save(path, land)
	if type(land) == "table" then land = serde.encode("json", land) end
	local out = serde.encode("json", { parts = self.parts, frames = self.frames })
	fs.writeFile(path, string.sub(out, 1, -2) .. ',"land":' .. land .. "}")
end

-- the ground takes a while to work out and only changes when the land does, so it's kept next to the builds
function Snapshot.kept(source, make)
	local path = "build/ground_" .. string.sub(serde.hash("blake3", source), 1, 16) .. ".json"
	if fs.isFile(path) then return fs.readFile(path) end
	local text = serde.encode("json", make())
	fs.writeFile(path, text)
	return text
end

-- the ground around a point, as a grid of heights and colours. `water` is how high it stands there; a second answer of true
-- means it's the sea's, and goes up and down with the picture's own `sea`
function Snapshot.ground(land, colour, cx, cz, half, step, water)
	local h, c, w, tide = {}, {}, {}, {}
	for z = cz - half, cz + half, step do
		for x = cx - half, cx + half, step do
			table.insert(h, n(land(x, z)))
			if water then
				local y, sea = water(x, z)
				table.insert(w, n(math.max(-99, y)))
				table.insert(tide, if sea then 1 else 0)
			end
			local col = colour(x, z)
			for k = 1, 3 do table.insert(c, n(col[k])) end
		end
	end
	return { x = cx - half, z = cz - half, step = step, n = math.floor(half * 2 / step + 1e-6) + 1, h = h, c = c, w = if water then w else nil, tide = if water then tide else nil }
end

return Snapshot
