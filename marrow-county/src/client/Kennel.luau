--!strict
-- Contextual dog chip, compact 4-option order wheel, and county-paper naming modal. Hidden completely when you have no active
-- dog. Scales cleanly with Settings.coverScreen so nothing clips on the 948x1048 cover display.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dog = require(Shared:WaitForChild("Dog"))
local Net = require(Shared:WaitForChild("Net"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Hud = require(script.Parent.Hud)
local Input = require(script.Parent.Input)
local Settings = require(script.Parent.Settings)
local Touch = require(script.Parent.Touch)

export type DogState = {
	id: number, uid: string?, name: string, breed: string?, coat: string?,
	hp: number, maxHp: number, hpCap: number?, trust: number?, scar: number?,
	order: string, noticed: boolean?, wounded: boolean?,
}

local Kennel = {
	active = nil :: DogState?,
	open = false,
	naming = false,
	gui = nil :: ScreenGui?,
	chip = nil :: TextButton?,
	panel = nil :: Frame?,
	modal = nil :: Frame?,
}

local INK = Color3.fromRGB(230, 226, 214)
local DIM = Color3.fromRGB(150, 147, 138)
local RUST = Color3.fromRGB(196, 104, 66)
local BLACK = Color3.fromRGB(16, 15, 13)
local BORDER = Color3.fromRGB(84, 80, 72)
local PAPER = Color3.fromRGB(211, 202, 176)
local TYPE = Color3.fromRGB(43, 38, 33)
local FAINT = Color3.fromRGB(112, 102, 84)
local ROAD = Font.new("rbxasset://fonts/families/HighwayGothic.json")
local TYPED = Font.new("rbxasset://fonts/families/SpecialElite.json")

local ORDER_LABEL: { [string]: string } = {
	heel = "HEEL",
	stay = "STAY",
	draw = "DRAW",
	attack = "GO",
}

local ORDER_BTNS: { { order: string, label: string, sub: string } } = {
	{ order = "heel", label = "HEEL", sub = "Follow quietly" },
	{ order = "stay", label = "STAY", sub = "Hold this spot" },
	{ order = "draw", label = "DRAW OFF", sub = "Bark & lure" },
	{ order = "attack", label = "SIC", sub = "Strike ahead" },
}

local screen: ScreenGui? = nil
local root: Frame? = nil
local scale: UIScale? = nil
local chip: TextButton? = nil
local chipName: TextLabel? = nil
local chipOrder: TextLabel? = nil
local chipHpFill: Frame? = nil
local condition: TextLabel? = nil
local chipDot: Frame? = nil
local panel: Frame? = nil
local modal: Frame? = nil
local nameBox: TextBox? = nil
local modalSub: TextLabel? = nil
local orderButtons: { [string]: TextButton } = {}
local dpadHeld = 0
local dpadFired = false
local unit = 1
local lastSize = Vector2.zero
local lastCover = false

local function computeUnit(sz: Vector2): number
	local h = math.min(sz.Y, sz.X * 0.75)
	if Settings.coverScreen then
		local want = math.min((h / 390) ^ 0.75 * 0.64, sz.X / 680, sz.Y / 520)
		return math.clamp(want, 0.45, 1.15)
	end
	return math.clamp((h / 390) ^ 0.75, 0.85, 2.1)
end

local function make(className: string, parent: Instance, props: { [string]: any }): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	inst.Parent = parent
	return inst
end

local function syncFree()
	if Kennel.open or Kennel.naming then
		Input.free = true
	elseif not Hud.menu then
		Input.free = false
	end
end

local function refreshChip()
	local d = Kennel.active
	if not chip or not chipName or not chipOrder or not chipHpFill or not chipDot then
		return
	end
	if not d then
		chip.Visible = false
		return
	end
	chipName.Text = string.upper(d.name or "DOG")
	chipOrder.Text = ORDER_LABEL[d.order] or "HEEL"
	local pct = math.clamp((d.hp or 0) / math.max(1, d.maxHp or 1), 0, 1)
	if condition then
		local bond = math.round(100*(d.trust or 0))
		local status = if pct < .29 then "BADLY HURT" elseif d.noticed then "HUNTED" elseif d.wounded then "HURT" else string.upper(d.breed or "DOG")
		condition.Text = string.format("%s   %d / %d   TRUST %d%%",status,d.hp or 0,d.maxHp or 1,bond)
		condition.TextColor3 = if pct < .4 then RUST else INK
	end
	chipHpFill.Size = UDim2.new(pct, 0, 1, 0)
	local hurt = d.wounded == true or pct < 0.75
	chipHpFill.BackgroundColor3 = if pct < 0.4 then RUST else INK
	chipDot.Visible = hurt
	chipDot.BackgroundColor3 = if pct < 0.4 then Color3.fromRGB(178, 56, 42) else RUST
	for ord, btn in orderButtons do
		local selected = d.order == ord
		btn.BackgroundColor3 = if selected then Color3.fromRGB(48, 44, 38) else BLACK
		btn.BackgroundTransparency = if selected then 0.08 else 0.2
		btn.TextColor3 = if selected then Color3.fromRGB(238, 226, 198) else INK
	end
end

local function layout()
	if not screen or not root or not scale or not chip or not panel or not modal then
		return
	end
	local sz = screen.AbsoluteSize
	if sz.X <= 0 or sz.Y <= 0 then
		local cam = workspace.CurrentCamera
		sz = if cam and cam.ViewportSize.X > 0 then cam.ViewportSize else Vector2.new(1280, 720)
	end
	lastSize = sz
	lastCover = Settings.coverScreen
	unit = computeUnit(sz)
	scale.Scale = unit
	local w, h = sz.X / unit, sz.Y / unit
	root.Size = UDim2.fromOffset(w, h)

	local cover = Settings.coverScreen
	local chipW, chipH = if cover then 138 else 148, if cover then 34 else 36
	local pad = if cover then 12 else 18
	-- On the cover display the bottom 172 units are pockets and three caption rows.
	local chipY = if cover then h - 200 else h - 92
	local maxRight = w - pad - (if Input.device == "touch" then 0.56 * Touch.span / unit else 0)
	local chipX = if cover then pad + chipW / 2 else math.clamp(w * 0.5 + 150, chipW / 2 + pad, math.max(chipW / 2 + pad, maxRight - chipW / 2))
	chip.Size = UDim2.fromOffset(chipW, chipH)
	chip.Position = UDim2.fromOffset(chipX, chipY)

	local panelW, panelH = if cover then 236 else 256, if cover then 134 else 142
	local panelX = math.clamp(chipX, panelW / 2 + pad, math.max(panelW / 2 + pad, w - panelW / 2 - pad))
	local panelY = math.clamp(chipY - chipH / 2 - panelH / 2 - 8, panelH / 2 + pad + (if cover then 28 else 0), h - panelH / 2 - pad)
	panel.Size = UDim2.fromOffset(panelW, panelH)
	panel.Position = UDim2.fromOffset(panelX, panelY)

	local modalW = math.min(280, w - 2 * pad)
	local modalH = 148
	modal.Size = UDim2.fromOffset(modalW, modalH)
	modal.Position = UDim2.fromOffset(w / 2, math.clamp(h * (if cover then 0.44 else 0.46), modalH / 2 + pad, h - modalH / 2 - pad))
end

local function forwardAim(): Vector3
	local origin = Body.cf.Position
	local look = Body.cf.LookVector
	local hit = Body.cast(origin, look * 60)
	if hit then
		return hit.Position
	end
	return origin + look * 36
end

local function sendOrder(order: string)
	local d = Kennel.active
	if not d then
		return
	end
	-- The server confirms the order after finding a valid target.
	Net.Act:FireServer("dogOrder", order, forwardAim())
	Ear.play("Pickup", nil, { vol = 0.45, pitch = 1.05 })
	Kennel.open = false
	if panel then
		panel.Visible = false
	end
	syncFree()
end

local function closeNaming(saveName: boolean)
	local d = Kennel.active
	if saveName and d and nameBox then
		local raw = nameBox.Text
		local clean = string.match(string.gsub(raw, "[%c]", ""), "^%s*(.-)%s*$") or ""
		if #clean >= 1 then
			Net.Act:FireServer("dogName", d.id, clean)
			Ear.play("Paper", nil, { vol = 0.4, pitch = 1.1 })
		end
	end
	Kennel.naming = false
	if modal then
		modal.Visible = false
	end
	if nameBox then
		nameBox:ReleaseFocus()
	end
	syncFree()
end

function Kennel.openRename()
	local d = Kennel.active
	if not d or not modal or not nameBox or not modalSub then
		return
	end
	Kennel.open = false
	if panel then
		panel.Visible = false
	end
	local b = Dog.BREEDS[d.breed or "shepherd"]
	modalSub.Text = (if b then b.label else "DOG") .. (if d.coat then " · " .. string.upper(d.coat) else "")
	nameBox.Text = d.name or ""
	Kennel.naming = true
	modal.Visible = true
	layout()
	syncFree()
end

function Kennel.toggle()
	if not Kennel.active or Hud.menu or Kennel.naming then
		return
	end
	Kennel.open = not Kennel.open
	if panel then
		panel.Visible = Kennel.open
	end
	if Kennel.open then
		Ear.play("Cloth", nil, { vol = 0.35 })
		layout()
	end
	syncFree()
end

function Kennel.update(state: any)
	if type(state) ~= "table" then
		return
	end
	Kennel.active = state :: DogState
	refreshChip()
	layout()
end

function Kennel.tamed(state: any)
	if type(state) ~= "table" then
		return
	end
	Kennel.active = state :: DogState
	refreshChip()
	Kennel.openRename()
end

function Kennel.died()
	Kennel.active = nil
	Kennel.open = false
	Kennel.naming = false
	if chip then chip.Visible = false end
	if panel then panel.Visible = false end
	if modal then modal.Visible = false end
	syncFree()
end

function Kennel.start()
	if screen then
		return
	end
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	screen = make("ScreenGui", pg, {
		Name = "Kennel",
		ResetOnSpawn = false,
		DisplayOrder = 6,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	})
	root = make("Frame", screen :: ScreenGui, {
		Name = "Root",
		Size = UDim2.fromOffset(800, 600),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	})
	scale = make("UIScale", root :: Frame, { Scale = 1 })

	-- Contextual Dog Chip (hidden until you have an active dog)
	chip = make("TextButton", root :: Frame, {
		Name = "DogChip",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(148, 36),
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 0.24,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Visible = false,
		ZIndex = 3,
	})
	make("UIStroke", chip :: TextButton, { Color = BORDER, Thickness = 1, Transparency = 0.35 })
	chipName = make("TextLabel", chip :: TextButton, {
		Position = UDim2.fromOffset(8, 3),
		Size = UDim2.new(1, -54, 0, 18),
		BackgroundTransparency = 1,
		FontFace = ROAD,
		Text = "DOG",
		TextColor3 = INK,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 4,
	})
	chipOrder = make("TextLabel", chip :: TextButton, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -7, 0, 4),
		Size = UDim2.fromOffset(42, 16),
		BackgroundTransparency = 1,
		FontFace = ROAD,
		Text = "HEEL",
		TextColor3 = DIM,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 4,
	})
	local barBg = make("Frame", chip :: TextButton, {
		Position = UDim2.new(0, 8, 1, -8),
		Size = UDim2.new(1, -16, 0, 3),
		BackgroundColor3 = Color3.fromRGB(45, 42, 38),
		BorderSizePixel = 0,
		ZIndex = 4,
	})
	chipHpFill = make("Frame", barBg, {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = INK,
		BorderSizePixel = 0,
		ZIndex = 5,
	})
	chipDot = make("Frame", chip :: TextButton, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -3, 0, 3),
		Size = UDim2.fromOffset(5, 5),
		BackgroundColor3 = RUST,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 5,
	})
	make("UICorner", chipDot :: Frame, { CornerRadius = UDim.new(1, 0) })
	;(chip :: TextButton).MouseButton1Click:Connect(Kennel.toggle)

	-- Compact 4-option Order Panel
	panel = make("Frame", root :: Frame, {
		Name = "OrderPanel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(256, 142),
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 0.14,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 5,
	})
	make("UIStroke", panel :: Frame, { Color = BORDER, Thickness = 1, Transparency = 0.25 })
	condition = make("TextLabel", panel :: Frame, {
		Position = UDim2.fromOffset(10, 5),
		Size = UDim2.new(1, -20, 0, 16),
		BackgroundTransparency = 1,
		FontFace = TYPED,
		Text = "ORDERS", TextScaled = true,
		TextColor3 = DIM,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 6,
	})
	for idx, info in ORDER_BTNS do
		local col = (idx - 1) % 2
		local row = (idx - 1) // 2
		local btn = make("TextButton", panel :: Frame, {
			Name = "Order_" .. info.order,
			Position = UDim2.new(col * 0.5, if col == 0 then 8 else 4, 0, 24 + row * 40),
			Size = UDim2.new(0.5, -12, 0, 34),
			BackgroundColor3 = BLACK,
			BackgroundTransparency = 0.2,
			BorderSizePixel = 0,
			FontFace = ROAD,
			Text = info.label .. "\n" .. info.sub,
			TextColor3 = INK,
			TextSize = 13,
			AutoButtonColor = true,
			ZIndex = 6,
		})
		make("UIStroke", btn, { Color = BORDER, Thickness = 1, Transparency = 0.4 })
		btn.MouseButton1Click:Connect(function()
			sendOrder(info.order)
		end)
		orderButtons[info.order] = btn
	end
	local renameBtn = make("TextButton", panel :: Frame, {
		Name = "RenameBtn",
		Position = UDim2.new(0, 8, 1, -28),
		Size = UDim2.new(1, -16, 0, 22),
		BackgroundColor3 = Color3.fromRGB(32, 30, 26),
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		FontFace = TYPED,
		Text = "RENAME",
		TextColor3 = DIM,
		TextSize = 11,
		ZIndex = 6,
	})
	make("UIStroke", renameBtn, { Color = BORDER, Thickness = 1, Transparency = 0.5 })
	renameBtn.MouseButton1Click:Connect(Kennel.openRename)

	-- County-paper Naming Modal
	modal = make("Frame", root :: Frame, {
		Name = "NameModal",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(280, 148),
		BackgroundColor3 = PAPER,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 8,
	})
	make("UIStroke", modal :: Frame, { Color = TYPE, Thickness = 1, Transparency = 0.5 })
	make("TextLabel", modal :: Frame, {
		Position = UDim2.fromOffset(14, 10),
		Size = UDim2.new(1, -28, 0, 20),
		BackgroundTransparency = 1,
		FontFace = TYPED,
		Text = "NAME YOUR DOG",
		TextColor3 = TYPE,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 9,
	})
	modalSub = make("TextLabel", modal :: Frame, {
		Position = UDim2.fromOffset(14, 30),
		Size = UDim2.new(1, -28, 0, 16),
		BackgroundTransparency = 1,
		FontFace = TYPED,
		Text = "",
		TextColor3 = FAINT,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 9,
	})
	nameBox = make("TextBox", modal :: Frame, {
		Position = UDim2.fromOffset(14, 54),
		Size = UDim2.new(1, -28, 0, 34),
		BackgroundColor3 = Color3.fromRGB(224, 217, 200),
		BorderSizePixel = 0,
		FontFace = TYPED,
		PlaceholderText = "Enter a name...",
		Text = "",
		TextColor3 = TYPE,
		PlaceholderColor3 = FAINT,
		TextSize = 15,
		ClearTextOnFocus = false,
		ZIndex = 9,
	})
	make("UIStroke", nameBox :: TextBox, { Color = TYPE, Thickness = 1, Transparency = 0.55 })
	local okBtn = make("TextButton", modal :: Frame, {
		Position = UDim2.new(0, 14, 1, -44),
		Size = UDim2.new(0.5, -18, 0, 30),
		BackgroundColor3 = TYPE,
		BorderSizePixel = 0,
		FontFace = ROAD,
		Text = "NAME",
		TextColor3 = PAPER,
		TextSize = 13,
		ZIndex = 9,
	})
	local skipBtn = make("TextButton", modal :: Frame, {
		Position = UDim2.new(0.5, 4, 1, -44),
		Size = UDim2.new(0.5, -18, 0, 30),
		BackgroundColor3 = Color3.fromRGB(186, 178, 154),
		BorderSizePixel = 0,
		FontFace = ROAD,
		Text = "SKIP",
		TextColor3 = TYPE,
		TextSize = 13,
		ZIndex = 9,
	})
	okBtn.MouseButton1Click:Connect(function()
		closeNaming(true)
	end)
	skipBtn.MouseButton1Click:Connect(function()
		closeNaming(false)
	end)

	Kennel.gui = screen
	Kennel.chip = chip
	Kennel.panel = panel
	Kennel.modal = modal
	layout()
	refreshChip()
end

function Kennel.step(dt: number)
	if not screen or not chip or not panel or not modal then
		return
	end
	if screen.AbsoluteSize ~= lastSize or Settings.coverScreen ~= lastCover then
		layout()
	end
	local hasDog = Kennel.active ~= nil
	local showChip = hasDog and not Hud.menu and Body.alive
	chip.Visible = showChip
	if (not hasDog or Hud.menu or not Body.alive) and (Kennel.open or Kennel.naming) then
		Kennel.open = false
		Kennel.naming = false
		panel.Visible = false
		modal.Visible = false
		syncFree()
	end
	if hasDog and not Hud.menu and Body.alive and not Kennel.naming then
		if Input.pressed.dogOrder then
			Kennel.toggle()
		end
		if Input.device == "pad" and Input.down.slot3 then
			dpadHeld += dt
			if dpadHeld >= 0.35 and not dpadFired then
				dpadFired = true
				Kennel.toggle()
			end
		else
			dpadHeld = 0
			dpadFired = false
		end
	else
		dpadHeld = 0
		dpadFired = false
	end
end

return Kennel
