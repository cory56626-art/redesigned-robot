-- Writes down everything on the player's screen, so tests/preview/screen.js can draw it over a picture of the world.
local serde = require("@lune/serde")
local fs = require("@lune/fs")
local Screen = {}

local function ud(u) return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset } end
local function col(c) return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) } end

local function node(d)
	if d:IsA("GuiObject") then
		if not d.Visible then return nil end
		local n = { c = d.ClassName, name = d.Name, pos = ud(d.Position), size = ud(d.Size), anchor = { d.AnchorPoint.X, d.AnchorPoint.Y }, rot = d.Rotation, bg = col(d.BackgroundColor3), bt = d.BackgroundTransparency, z = d.ZIndex, clip = d.ClipsDescendants, order = d.LayoutOrder, kids = {} }
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			n.text, n.font, n.weight, n.ts, n.scaled, n.wrap = d.Text, d.FontFace.Family, d.FontFace.Weight.Name, d.TextSize, d.TextScaled, d.TextWrapped
			n.tc, n.tt, n.sc, n.st = col(d.TextColor3), d.TextTransparency, col(d.TextStrokeColor3), d.TextStrokeTransparency
			n.ax, n.ay = d.TextXAlignment.Name, d.TextYAlignment.Name
		end
		if d:IsA("ScrollingFrame") then n.clip, n.off = true, { d.CanvasPosition.X, d.CanvasPosition.Y } end
		if d:IsA("ImageLabel") then
			n.image, n.it, n.ic = string.match(d.Image, "%d+"), d.ImageTransparency, col(d.ImageColor3)
			local z = d.ImageRectSize
			if d.ScaleType.Name == "Slice" then n.slice = { d.SliceCenter.Min.X, d.SliceCenter.Min.Y, d.SliceCenter.Max.X, d.SliceCenter.Max.Y, d.SliceScale } end
			if z.X > 0 then n.rect = { d.ImageRectOffset.X, d.ImageRectOffset.Y, z.X, z.Y } end
		end
		for _, k in d:GetChildren() do
			if k:IsA("UICorner") then n.corner = { k.CornerRadius.Scale, k.CornerRadius.Offset }
			elseif k:IsA("UIStroke") then n.stroke = { col = col(k.Color), w = k.Thickness, t = k.Transparency, border = k.ApplyStrokeMode.Name == "Border" }
			elseif k:IsA("UIScale") then n.scale = k.Scale
			elseif k:IsA("UITextSizeConstraint") then n.max, n.min = k.MaxTextSize, k.MinTextSize
			elseif k:IsA("UIListLayout") then n.list = { dir = k.FillDirection.Name, h = k.HorizontalAlignment.Name, v = k.VerticalAlignment.Name, pad = k.Padding.Offset }
			elseif k:IsA("UIGradient") then
				local s = {}
				for _, p in k.Transparency.Keypoints do table.insert(s, { p.Time, p.Value }) end
				local c = {}
				for _, p in k.Color.Keypoints do table.insert(c, { p.Time, p.Value.R, p.Value.G, p.Value.B }) end
				n.grad = { off = { k.Offset.X, k.Offset.Y }, rot = k.Rotation, s = s, c = c }
			else
				local x = node(k)
				if x then table.insert(n.kids, x) end
			end
		end
		return n
	end
	return nil
end

Screen.node = node

function Screen.take(e, note)
	local out = { note = note, w = e.view.X, h = e.view.Y, guis = {} }
	for _, g in e.unwrap(e.player.PlayerGui):GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled then
			local s = { name = g.Name, order = g.DisplayOrder, inset = g.ScreenInsets.Name, kids = {} }
			for _, d in g:GetChildren() do
				local x = node(d)
				if x then table.insert(s.kids, x) end
			end
			table.insert(out.guis, s)
		end
	end
	return out
end

function Screen.save(path, list) fs.writeFile(path, serde.encode("json", list)) end

return Screen
