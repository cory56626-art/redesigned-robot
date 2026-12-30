--!strict
-- What sort of a county it is, laid out to be argued over: three ready made, and eleven things to move about for yourself. It's
-- the same list on the way in and in the settings. The words on the right are chalked up, like everything else in the county
-- that somebody's decided.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Terms = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Terms"))
local Ear = require(script.Parent.Ear)
local Haptics = require(script.Parent.Haptics)
local Hud = require(script.Parent.Hud)
local kit = Hud.kit
local me = Players.LocalPlayer
local make, text = kit.make, kit.text

local PLATES = "rbxassetid://78804351394562" -- (assets/menu)
local DARK = Color3.fromRGB(26, 34, 29)
local GREEN = Color3.fromRGB(74, 104, 84)
local HEADS = { many = "THE INFECTED", find = "THE COUNTY", death = "DYING" }
local ROW = 48

export type Dials = {
	set: Terms.Set, locked: boolean, high: number,
	show: (set: Terms.Set, locked: boolean) -> (), first: TextButton,
}
local Dials = { PLATES = PLATES, GREEN = GREEN, DARK = DARK }

-- An enamel plate with words on it. kind: "main" is cream with dark letters, and there's one to a page; "plain" is green
export type Plate = { b: TextButton, plate: ImageLabel, rim: ImageLabel, label: TextLabel, lit: (on: boolean) -> (), say: (words: string) -> (), able: (on: boolean) -> () }
function Dials.plate(on: Instance, words: string, kind: string, size: number, set: { [string]: any }): Plate
	local b = make("TextButton", on, { Text = words, TextTransparency = 1, TextSize = size, FontFace = kit.ROAD, BackgroundTransparency = 1, AutoButtonColor = false, BorderSizePixel = 0 }) :: TextButton
	for k, v in set do
		(b :: any)[k] = v
	end
	local z = b.ZIndex
	local cream = kind == "main"
	local face = if cream then Color3.fromRGB(236, 226, 196) else GREEN
	local ink = if cream then DARK else kit.PAINT
	local plate = make("ImageLabel", b, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = PLATES, ImageRectOffset = Vector2.new(0, if cream then 600 else 440), ImageRectSize = Vector2.new(512, 144), ImageColor3 = face, ZIndex = z })
	local rim = make("ImageLabel", b, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 4, 1, 4), BackgroundTransparency = 1, Image = PLATES, ImageRectOffset = Vector2.new(512, 600), ImageRectSize = Vector2.new(512, 144), ImageColor3 = if cream then Color3.fromRGB(255, 190, 120) else kit.PAINT, ImageTransparency = 1, ZIndex = z + 1 })
	local label = text(b, size, kit.ROAD, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -16, 1, -8), Text = words, TextColor3 = ink, TextStrokeTransparency = 1, TextScaled = true, ZIndex = z + 1 })
	make("UITextSizeConstraint", label, { MaxTextSize = size, MinTextSize = 8 })
	b.SelectionImageObject = make("Frame", nil :: any, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) })
	local lit, over, able = false, false, true
	local function show()
		local k = if not able then 0.55 elseif over and not cream then 1.22 else 1
		plate.ImageColor3 = Color3.new(math.min(1, face.R * k), math.min(1, face.G * k), math.min(1, face.B * k))
		plate.ImageTransparency = if able then 0 else 0.25
		label.TextTransparency = if able then 0 else 0.35
		rim.ImageTransparency = if lit then 0 elseif over and able then 0.35 else 1
	end
	local function point(at: boolean)
		return function()
			over = at
			show()
		end
	end
	b.MouseEnter:Connect(point(true))
	b.MouseLeave:Connect(point(false))
	b.SelectionGained:Connect(point(true))
	b.SelectionLost:Connect(point(false))
	b.Activated:Connect(function()
		if able then
			Ear.play("Click", nil, { vol = 0.4, pitch = 0.9, dry = true })
			Haptics.play("press", 0.65)
			plate.Size = UDim2.fromScale(0.97, 0.94)
			task.delay(0.09, function()
				plate.Size = UDim2.fromScale(1, 1)
			end)
		end
	end)
	return {
		b = b, plate = plate, rim = rim, label = label,
		lit = function(x)
			lit = x
			show()
		end,
		say = function(w)
			b.Text, label.Text = w, w
		end,
		able = function(x)
			able = x
			b.Active, b.Selectable = x, x
			show()
		end,
	}
end

-- One of them: what it is, what it's at, and a slide with a notch for everything it can be
type Dial = { show: (n: number, locked: boolean) -> () }
local function dial(on: Frame, y: number, wide: number, row: Terms.Row, get: () -> number, put: (n: number) -> (), scroll: ScrollingFrame, z: number): Dial
	local n = #row.words
	local f = make("TextButton", on, { Name = row.id, Text = "", BackgroundTransparency = 1, AutoButtonColor = false, Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(wide, ROW - 4), ZIndex = z }) :: TextButton
	f.SelectionImageObject = make("Frame", nil :: any, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) })
	local glow = make("Frame", f, { Size = UDim2.new(1, 12, 1, 0), Position = UDim2.fromOffset(-6, 0), BackgroundColor3 = kit.PAINT, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = z })
	make("UICorner", glow, { CornerRadius = UDim.new(0, 4) })
	local label = text(f, 16, kit.ROAD, { Position = UDim2.fromOffset(0, 1), Size = UDim2.new(0.6, 0, 0, 20), Text = row.label, TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 1, TextScaled = true, ZIndex = z + 1 })
	make("UITextSizeConstraint", label, { MaxTextSize = 16, MinTextSize = 9 })
	local word = text(f, 17, Hud.CHALK, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0.4, 0, 0, 22), TextColor3 = kit.PAINT, TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 1, TextScaled = true, ZIndex = z + 1 })
	make("UITextSizeConstraint", word, { MaxTextSize = 17, MinTextSize = 9 })
	local EDGE = 8
	local groove = make("Frame", f, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(EDGE, 33), Size = UDim2.new(1, -2 * EDGE, 0, 3), BackgroundColor3 = Color3.fromRGB(74, 78, 74), BorderSizePixel = 0, ZIndex = z + 1 })
	for i = 1, n do
		make("Frame", groove, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((i - 1) / (n - 1), 0.5), Size = UDim2.fromOffset(if i == row.mid then 3 else 2, if i == row.mid then 13 else 8), BackgroundColor3 = Color3.fromRGB(122, 126, 118), BorderSizePixel = 0, ZIndex = z + 1 })
	end
	local knob = make("Frame", groove, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 22), BackgroundColor3 = kit.PAINT, BorderSizePixel = 0, ZIndex = z + 2 })
	make("UICorner", knob, { CornerRadius = UDim.new(0, 3) })
	make("Frame", knob, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 2, 0.6, 0), BackgroundColor3 = DARK, BackgroundTransparency = 0.4, BorderSizePixel = 0, ZIndex = z + 3 })
	local locked, at = false, 0
	local function show(i: number, shut: boolean)
		at, locked = i, shut
		word.Text = row.words[i]
		knob.Position = UDim2.fromScale((i - 1) / (n - 1), 0.5)
		word.TextTransparency, label.TextTransparency = if shut then 0.3 else 0, if shut then 0.3 else 0
		knob.BackgroundColor3 = if shut then Color3.fromRGB(116, 114, 104) else kit.PAINT
		f.Selectable = not shut
	end
	local function to(i: number)
		i = math.clamp(i, 1, n)
		if i ~= at and not locked then
			Ear.play("Click", nil, { vol = 0.22, pitch = 0.8 + 0.12 * i, dry = true })
			Haptics.play("press", 0.3)
			put(i)
		end
	end
	local held: InputObject?, from, live = nil, Vector3.zero, false
	local function along(x: number)
		to(math.floor((x - groove.AbsolutePosition.X) / math.max(1, groove.AbsoluteSize.X) * (n - 1) + 1.5))
	end
	f.InputBegan:Connect(function(io)
		local t = io.UserInputType
		if locked then
			return
		elseif t == Enum.UserInputType.MouseButton1 then
			held, from, live = io, io.Position, true
			along(io.Position.X)
		elseif t == Enum.UserInputType.Touch then
			held, from, live = io, io.Position, false -- (it might only be somebody scrolling)
		elseif io.KeyCode == Enum.KeyCode.DPadLeft or io.KeyCode == Enum.KeyCode.Left then
			to(at - 1)
		elseif io.KeyCode == Enum.KeyCode.DPadRight or io.KeyCode == Enum.KeyCode.Right then
			to(at + 1)
		end
	end)
	f.SelectionGained:Connect(function()
		glow.BackgroundTransparency = 0.9
	end)
	f.SelectionLost:Connect(function()
		glow.BackgroundTransparency = 1
	end)
	local moved = UIS.InputChanged:Connect(function(io)
		if not held or not (io == held or (live and io.UserInputType == Enum.UserInputType.MouseMovement)) then
			return
		end
		if not live then
			local d = io.Position - from
			if math.abs(d.Y) > 9 and math.abs(d.Y) >= math.abs(d.X) then
				held = nil
				return
			elseif math.abs(d.X) > 7 then
				live = true
				scroll.ScrollingEnabled = false
			else
				return
			end
		end
		along(io.Position.X)
	end)
	local ended = UIS.InputEnded:Connect(function(io)
		if held and (io == held or io.UserInputType == Enum.UserInputType.MouseButton1) then
			if not live and io.UserInputState ~= Enum.UserInputState.Cancel then
				along(io.Position.X)
			end
			held = nil
			scroll.ScrollingEnabled = true
		end
	end)
	-- the phone's rung, or Roblox's menu's come up, and nobody's said the thumb came off: the list scrolls again all the same
	local function forget()
		if held then
			held = nil
			scroll.ScrollingEnabled = true
		end
	end
	local rung, covered = UIS.WindowFocusReleased:Connect(forget), GuiService.MenuOpened:Connect(forget)
	f.Destroying:Connect(function()
		moved:Disconnect()
		ended:Disconnect()
		rung:Disconnect()
		covered:Disconnect()
	end)
	return { show = show }
end

-- The whole list, into something that scrolls, from so far down it. changed: what to do about it
function Dials.new(scroll: ScrollingFrame, top: number, wide: number, set: Terms.Set, locked: boolean, changed: (set: Terms.Set) -> ()): Dials
	local z = scroll.ZIndex + 1
	local on = make("Frame", scroll, { Name = "Dials", Position = UDim2.fromOffset(0, top), Size = UDim2.fromOffset(wide, 10), BackgroundTransparency = 1, ZIndex = z })
	local self = { set = table.clone(set), locked = locked, high = 0 } :: any
	local plates: { Plate } = {}
	local dials: { [string]: Dial } = {}
	local each = (wide - 12) / 3
	local say: TextLabel
	local function show()
		local kind = Terms.kind(self.set)
		for i, k in Terms.KINDS do
			plates[i].lit(kind == k)
			plates[i].able(not self.locked or kind == k)
		end
		say.Text = if kind then kind.say else "Your own mix."
		for _, r in Terms.LIST do
			dials[r.id].show(self.set[r.id], self.locked)
		end
	end
	for i, k in Terms.KINDS do
		local p = Dials.plate(on, string.upper(k.name), "plain", 14, { Position = UDim2.fromOffset((i - 1) * (each + 6), 2), Size = UDim2.fromOffset(each, 38), ZIndex = z })
		plates[i] = p
		p.b.Activated:Connect(function()
			if not self.locked and not Terms.same(self.set, k.set) then
				self.set = table.clone(k.set)
				show()
				changed(self.set)
			end
		end)
	end
	self.first = plates[1].b
	say = text(on, 14, kit.TYPED, { Position = UDim2.fromOffset(0, 46), Size = UDim2.fromOffset(wide, 34), TextColor3 = kit.INK, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, TextStrokeTransparency = 1, ZIndex = z + 1 })
	local y = 88
	for _, r in Terms.LIST do
		if HEADS[r.id] then
			text(on, 12, kit.ROAD, { Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(wide, 16), Text = HEADS[r.id], TextColor3 = kit.DIM, TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 1, ZIndex = z + 1 })
			make("Frame", on, { Position = UDim2.fromOffset(0, y + 17), Size = UDim2.fromOffset(wide, 1), BackgroundColor3 = kit.DIM, BackgroundTransparency = 0.72, BorderSizePixel = 0, ZIndex = z })
			y += 24
		end
		dials[r.id] = dial(on, y, wide, r, function()
			return self.set[r.id]
		end, function(n)
			self.set[r.id] = n
			show()
			changed(self.set)
		end, scroll, z)
		y += ROW
		if r.note and me:GetAttribute("In") then
			text(on, 12, kit.ROAD, { Position = UDim2.fromOffset(0, y - 5), Size = UDim2.fromOffset(wide, 14), Text = r.note, TextColor3 = kit.DIM, TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 1, ZIndex = z + 1 })
			y += 14
		end
	end
	self.high = y + 6
	on.Size = UDim2.fromOffset(wide, self.high)
	self.show = function(to: Terms.Set, shut: boolean)
		self.set, self.locked = table.clone(to), shut
		show()
	end
	show()
	return self
end

return Dials
