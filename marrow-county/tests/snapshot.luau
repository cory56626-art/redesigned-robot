-- Writes what the pretend engine's world looks like to JSON, for tests/preview (Three.js) to draw.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Snapshot = {}

local function n(x) return math.round(x * 1e4) / 1e4 end
local function cf12(cf) local t = { cf:GetComponents() } for i, x in t do t[i] = n(x) end return t end

function Snapshot.new(e) return setmetatable({ e = e, parts = {}, index = {}, frames = {}, meshes = {} }, { __index = Snapshot }) end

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
	end
	-- a picture stuck on it, by which number it is
	local decal = p:FindFirstChildWhichIsA("Decal")
	-- words written on it
	local words = nil
	for _, g in p:GetChildren() do
		if g.ClassName == "SurfaceGui" then
			for _, l in g:GetChildren() do
				if l.ClassName == "TextLabel" then
					words = words or {}
					table.insert(words, { face = g.Face.Name, px = g.PixelsPerStud, text = l.Text, font = string.match(l.FontFace.Family, "([%w]+)%.json") or "", col = { n(l.TextColor3.R), n(l.TextColor3.G), n(l.TextColor3.B) }, clear = n(l.TextTransparency), rot = l.Rotation, pos = { n(l.Position.X.Scale), n(l.Position.Y.Scale) }, size = { n(l.Size.X.Scale), n(l.Size.Y.Scale) } })
				end
			end
		end
	end
	return { words = words, decal = decal and { id = string.match(decal.Texture, "%d+$") or "", face = decal.Face.Name } or nil, c = p.ClassName, s = { n(p.Size.X), n(p.Size.Y), n(p.Size.Z) }, col = { n(p.Color.R), n(p.Color.G), n(p.Color.B) }, m = p.Material.Name, t = n(p.Transparency), mesh = p:IsA("MeshPart") and (self.names[p.MeshId] or p.Name) or nil, id = p:IsA("MeshPart") and p.MeshId or nil, shape = p.ClassName == "Part" and p.Shape.Name or nil, sm = mesh and mesh.MeshType.Name or nil, name = p.Name }
end

-- one picture: the camera, everything visible, and every skeleton
function Snapshot:take(camera, fov, note, within, sea)
	local e = self.e
	local f = { cam = cf12(camera), fov = fov or 70, parts = {}, rigs = {}, lights = {}, note = note, sea = sea }
	local function hidden(d) return ((e.extra[d] and e.extra[d].ltm) or 0) > 0.98 end -- only on this device
	for _, d in e.workspace:GetDescendants() do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" and not hidden(d) and (d.Transparency < 0.98 or d:FindFirstChildWhichIsA("SurfaceGui") or d:FindFirstChildWhichIsA("Decal")) and (not within or (d.CFrame.Position - camera.Position).Magnitude < within + d.Size.Magnitude / 2) then
			local k = self.index[d]
			if not k then
				k = #self.parts + 1
				self.index[d] = k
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
				local stuck = d:FindFirstChildWhichIsA("Decal")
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
	return { x = cx - half, z = cz - half, step = step, n = math.floor(half * 2 / step) + 1, h = h, c = c, w = if water then w else nil, tide = if water then tide else nil }
end

return Snapshot
