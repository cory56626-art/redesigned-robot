--!strict
-- Contextual dog chip, order panel, and county-paper naming modal. Hidden completely when you have no active
-- dog. Scales cleanly with Settings.coverScreen so nothing clips on the 948x1048 cover display.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Beast = require(Shared:WaitForChild("Beast"))
local Rig = require(Shared:WaitForChild("Rig"))
local Dog = require(Shared:WaitForChild("Dog"))
local Net = require(Shared:WaitForChild("Net"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Hud = require(script.Parent.Hud)
local Input = require(script.Parent.Input)
local Settings = require(script.Parent.Settings)

export type DogState = {
	id: number, nextName: string?, uid: string?, name: string, breed: string?, coat: string?,
	hp: number, maxHp: number, hpCap: number?, trust: number?, scar: number?,
	order: string, defending: boolean?, noticed: boolean?, wounded: boolean?,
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
	heel = "FOLLOW",
	stay = "STAY",
	draw = "DISTRACT",
	attack = "ATTACK",
}
local ORDERS = { "heel", "stay", "draw", "attack" }

local screen: ScreenGui? = nil
local root: Frame? = nil
local scale: UIScale? = nil
local chip: TextButton? = nil
local chipName: TextLabel? = nil
local chipOrder: TextLabel? = nil
local chipHpFill: Frame? = nil
local condition: TextLabel? = nil
local chipDot: Frame? = nil
local swapButton: TextButton? = nil
local confirm: Frame? = nil
local confirming: number? = nil
local function resetConfirm()
	confirming = nil
	if confirm then confirm.Visible = false end
end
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
	-- Keep the touch targets usable in both display modes, including
	-- when the OS letterboxes the cover display to 948 by 839.
	local short = math.min(sz.X, sz.Y)
	local desired = math.clamp(short / 560, 1, 1.5)
	if Settings.coverScreen then desired = math.max(1, desired * .84) end
	return math.min(desired, sz.X / 376, sz.Y / 360)
end

local function make(className: string, parent: Instance, props: { [string]: any }): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	-- Fixed text sizes can overflow at larger Roblox text preferences.
	-- Give every label its own bounded area, including the chip and modal.
	if inst:IsA("TextLabel") or inst:IsA("TextBox") or (inst:IsA("TextButton") and inst.Text ~= "") then
		local limit = Instance.new("UITextSizeConstraint")
		limit.MinTextSize, limit.MaxTextSize = 7, inst.TextSize
		limit.Parent = inst
		inst.TextScaled = true
		inst.ClipsDescendants = true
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
	if swapButton then
		swapButton.Text = if d.nextName then "SWAP · "..d.nextName else "NO OTHER DOG"
		swapButton.TextColor3 = if d.nextName then INK else DIM
		swapButton.AutoButtonColor = d.nextName ~= nil
	end
	chipName.Text = string.upper(d.name or "DOG")
	chipOrder.Text = if d.defending and d.order~="stay" then "DEFEND" else ORDER_LABEL[d.order] or "FOLLOW"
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
		btn.BackgroundColor3 = if selected then Color3.fromRGB(91, 65, 44) else Color3.fromRGB(40, 38, 34)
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

	-- Keep the closed control away from the right thumb, pockets and radio.
	-- On the square display it fits between the tips and the watch.
	local square = sz.Y >= sz.X * .8
	panel.Size = UDim2.fromOffset(344, 298)
	panel.Position = UDim2.fromOffset(math.clamp(w * .46, 184, w - 184), h * .5)
	chip.Size = UDim2.fromOffset(200, 48)
	chip.Position = if square then UDim2.fromOffset(112, h * .405) else UDim2.fromOffset(w * .43, h * .66 + 30)
	modal.Size = UDim2.fromOffset(320, 168)
	modal.Position = UDim2.fromOffset(w / 2, h * .44)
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
		if #clean == 0 then
			Hud.note("Enter a name first.")
		else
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
	resetConfirm()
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
	if type(state)=="table" and confirming ~= state.id then resetConfirm() end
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
	resetConfirm()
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
		Position = UDim2.fromOffset(10, 6),
		Size = UDim2.fromOffset(106, 26),
		BackgroundTransparency = 1,
		FontFace = ROAD,
		Text = "DOG",
		TextColor3 = INK,
		TextSize = 19,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 4,
	})
	chipOrder = make("TextLabel", chip :: TextButton, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -11, 0, 7),
		Size = UDim2.fromOffset(64, 24),
		BackgroundTransparency = 1,
		FontFace = ROAD,
		Text = "FOLLOW",
		TextColor3 = INK,
		TextSize = 14,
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
	;(chip :: TextButton).Activated:Connect(Kennel.toggle)

	-- Compact 4-option Order Panel
	panel = make("Frame", root :: Frame, {
		Name = "OrderPanel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(256, 142),
		BackgroundColor3 = BLACK,
		BackgroundTransparency = 0.04,
		Active = true,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 5,
	})
	make("UIStroke", panel :: Frame, { Color = BORDER, Thickness = 1, Transparency = 0.25 })
	condition = make("TextLabel", panel :: Frame, {
		Position = UDim2.fromOffset(14, 8),
		Size = UDim2.new(1, -28, 0, 24),
		BackgroundTransparency = 1,
		FontFace = TYPED,
		Text = "ORDERS",
		TextColor3 = DIM,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 6,
	})
	for idx, order in ORDERS do
		local col = (idx - 1) % 2
		local row = (idx - 1) // 2
		local btn = make("TextButton", panel :: Frame, {
			Name = "Order_" .. order,
			Position = UDim2.fromOffset(14 + col * 165, 42 + row * 70),
			Size = UDim2.fromOffset(151, 56),
			BackgroundColor3 = BLACK,
			BackgroundTransparency = 0.2,
			BorderSizePixel = 0,
			FontFace = ROAD,
			Text = ORDER_LABEL[order],
			TextColor3 = INK,
			TextSize = 21,
			AutoButtonColor = true,
			ZIndex = 6,
		})
		make("UIStroke", btn, { Color = BORDER, Thickness = 1, Transparency = 0.4 })
		btn.Activated:Connect(function()
			sendOrder(order)
		end)
		orderButtons[order] = btn
	end
	local renameBtn = make("TextButton", panel :: Frame, {
		Name = "RenameBtn",
		Position = UDim2.fromOffset(14, 182),
		Size = UDim2.fromOffset(151, 44),
		BackgroundColor3 = Color3.fromRGB(32, 30, 26),
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		FontFace = TYPED,
		Text = "RENAME",
		TextColor3 = INK,
		TextSize = 15,
		ZIndex = 6,
	})
	make("UIStroke", renameBtn, { Color = BORDER, Thickness = 1, Transparency = 0.5 })
	renameBtn.Activated:Connect(Kennel.openRename)
	local closeBtn = renameBtn:Clone()
	closeBtn.Name = "CloseBtn"
	closeBtn.Text = "CLOSE"
	closeBtn.Position = UDim2.fromOffset(179, 182)
	closeBtn.Parent = panel
	closeBtn.Activated:Connect(Kennel.toggle)

	local function action(parent: Instance, key: string, label: string, x: number, y: number): TextButton
		local b = renameBtn:Clone()
		b.Name, b.Text, b.Position = key,label,UDim2.fromOffset(x,y)
		b.TextScaled, b.FontFace, b.ZIndex = true,ROAD,9
		b.Parent = parent
		return b
	end
	local swap = action(panel :: Frame,"SwapBtn","SWAP",14,240)
	swapButton = swap
	swap.Activated:Connect(function()
		local d = Kennel.active
		if d and d.nextName and not confirming then
			Kennel.toggle()
			Net.Act:FireServer("dogChange",d.id,"swap")
		end
	end)
	local release = action(panel :: Frame,"ReleaseBtn","RELEASE",179,240)
	local ask = make("Frame",panel :: Frame,{Name="ConfirmRelease",Size=UDim2.fromScale(1,1),
		Active=true,Visible=false,BackgroundColor3=BLACK,BorderSizePixel=0,ZIndex=10})
	confirm = ask
	local question = make("TextLabel",ask,{Position=UDim2.fromOffset(20,36),Size=UDim2.fromOffset(304,112),
		Text="Release",TextSize=20,TextWrapped=true,TextScaled=true,FontFace=TYPED,BackgroundTransparency=1,TextColor3=INK,ZIndex=11})
	local keep = action(ask,"KeepBtn","KEEP",179,206)
	local yes = action(ask,"LetGoBtn","LET GO",14,206)
	yes.TextColor3 = RUST
	keep.Activated:Connect(resetConfirm)
	release.Activated:Connect(function()
		local d = Kennel.active
		if not d then return end
		confirming = d.id
		question.Text = "Let "..d.name.." go? This permanently removes this dog from your pack."
		ask.Visible = true
		if Input.device=="pad" then game:GetService("GuiService").SelectedObject = keep end
	end)
	yes.Activated:Connect(function()
		local d = Kennel.active
		if not d or d.id ~= confirming or not Kennel.open or not ask.Visible then return end
		Kennel.toggle()
		Net.Act:FireServer("dogChange",d.id,"release")
	end)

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
		TextSize = 15,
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
		Position = UDim2.new(0, 14, 1, -56),
		Size = UDim2.new(0.5, -18, 0, 44),
		BackgroundColor3 = TYPE,
		BorderSizePixel = 0,
		FontFace = ROAD,
		Text = "NAME",
		TextColor3 = PAPER,
		TextSize = 17,
		ZIndex = 9,
	})
	local skipBtn = make("TextButton", modal :: Frame, {
		Position = UDim2.new(0.5, 4, 1, -56),
		Size = UDim2.new(0.5, -18, 0, 44),
		BackgroundColor3 = Color3.fromRGB(186, 178, 154),
		BorderSizePixel = 0,
		FontFace = ROAD,
		Text = "SKIP",
		TextColor3 = TYPE,
		TextSize = 17,
		ZIndex = 9,
	})
	okBtn.Activated:Connect(function()
		closeNaming(true)
	end)
	skipBtn.Activated:Connect(function()
		closeNaming(false)
	end)

	Kennel.gui = screen
	Kennel.chip = chip
	Kennel.panel = panel
	Kennel.modal = modal
	layout()
	refreshChip()
end

-- A dog on watch is part of the kept house. Never catch weapon rays,
-- interact prompts or the player's feet on it.
type Watch = { mesh: MeshPart, at: CFrame, body: Beast.Body, bark: number }
local sentry: Watch? = nil

local function poseWatch(dt: number)
	local dog = sentry
	if not dog or (Body.feet - dog.at.Position).Magnitude > 85 then return end
	dog.bark = math.max(0,dog.bark-dt)
	Beast.step(dog.body,dt,{
		pos = dog.at.Position, vel = Vector3.zero, face = dog.at.LookVector,
		mode = if dog.bark > .9 then "bark" elseif dog.bark > 0 then "listen" else "still",
		jaw = 0, near = 1,
	})
end

function Kennel.watch(at: CFrame?, breed: string?, coat: string?, seed: number?, name: string?)
	if sentry then sentry.mesh:Destroy() end
	sentry = nil
	if not at or not breed or not coat or not seed or not name then return end
	local beasts = ReplicatedStorage:FindFirstChild("Beasts")
	local from = beasts and beasts:FindFirstChild("dog_"..breed)
	if not from or not from:IsA("MeshPart") then return end
	local mesh = from:Clone()
	mesh.Name = "KennelDog"
	mesh.Anchored, mesh.CanCollide, mesh.CanTouch, mesh.CanQuery = true,false,false,false
	local sheet = mesh:GetAttribute("Coat_"..coat)
	if type(sheet) == "string" then mesh.TextureID = sheet end
	local floor = at.Position.Y
	local function ground(p: Vector3, _down: number): (Vector3,Vector3)
		return Vector3.new(p.X,floor,p.Z),Vector3.yAxis
	end
	local body = Beast.new(Rig.read(mesh),Dog.plan,seed % 9973,at.Position,at.LookVector,ground)
	sentry = {mesh=mesh,at=at,body=body,bark=0}
	poseWatch(1/60)
	-- A doubled wool blanket with a faded stripe at either end.
	for i = -1,1 do
		local cloth = Instance.new("Part")
		cloth.Name = "Blanket"
		cloth.Anchored, cloth.CanCollide, cloth.CanTouch, cloth.CanQuery = true,false,false,false
		cloth.Material = Enum.Material.Fabric
		cloth.Size = Vector3.new(2.2,.06,if i==0 then 4.8 else .13)
		cloth.Color = if i==0 then Color3.fromRGB(89,49,37) else Color3.fromRGB(163,139,98)
		cloth.CFrame = at * CFrame.new(0,if i==0 then .03 else .036,2.07*i)
		cloth.Parent = mesh
	end
	mesh.Parent = workspace
	Hud.note(name.." is on watch.",2.5)
end

function Kennel.bark()
	local dog = sentry
	if not dog then return end
	dog.bark = 1.6
	Ear.play("DogAlert",dog.at.Position + Vector3.yAxis*2,{vol=.85})
	Hud.note("Something outside.",2)
end

function Kennel.step(dt: number)
	poseWatch(dt)
	if not screen or not chip or not panel or not modal then
		return
	end
	if screen.AbsoluteSize ~= lastSize or Settings.coverScreen ~= lastCover then
		layout()
	end
	local hasDog = Kennel.active ~= nil
	local showChip = hasDog and not Hud.menu and Body.alive and not Kennel.open and not Kennel.naming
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
