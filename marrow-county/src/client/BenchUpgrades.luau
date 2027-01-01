--!strict
-- The left page shows what's bolted down here. The right page quotes
-- the cost of the next job, whether that's fitting it or using it.
local UIS = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Shared
local BenchModels = require(Shared.BenchModels)
local Fittings = require(Shared.Fittings)
local Items = require(Shared.Items)
local Net = require(Shared.Net)
local Learned = require(script.Parent.Learned)
local Body = require(script.Parent.Body)
local Caught = require(script.Parent.Caught)
local Hud = require(script.Parent.Hud)
local Input = require(script.Parent.Input)
local Interact = require(script.Parent.Interact)
local Motion = require(script.Parent.MenuMotion)

local Upgrades = {}
local kit = Hud.kit
local offset = UDim2.fromOffset
local last = Fittings.all[1]

local function scaled(b: GuiObject, max: number)
	kit.make("UITextSizeConstraint", b, {MinTextSize=7, MaxTextSize=max})
end

function Upgrades.tab(p: Frame, label: string, tapped: () -> (), shortcut: ((Enum.KeyCode) -> ())?)
	local b = kit.button(p, label, {Position=offset(205,9), Size=offset(152,40), TextSize=17, TextColor3=kit.PAINT})
	b.Activated:Connect(tapped)
	if Input.device=="keys" then
		kit.text(b,13,kit.ROAD,{Position=offset(127,0),Size=offset(22,40),Text="U",TextColor3=kit.DIM})
	end
	local conn = UIS.InputBegan:Connect(function(io, processed)
		if processed or not p.Parent or io.UserInputType~=Enum.UserInputType.Keyboard then return end
		if io.KeyCode==Enum.KeyCode.U then tapped() elseif shortcut then shortcut(io.KeyCode) end
	end)
	p.Destroying:Connect(function() conn:Disconnect() end)
end

type Start = (f: Fittings.Fitting, fitting: boolean, lots: number) -> ()
function Upgrades.open(bench: BasePart, back: () -> (), start: Start): () -> ()
	local p = kit.sheet("Bench", "Upgrades", 401)
	local function words(x: number, y: number, w: number, h: number, size: number, s: string)
		local t = kit.text(p, size, kit.ROAD, {Text=s, TextScaled=true, Position=offset(x,y), Size=offset(w,h),
			TextXAlignment=Enum.TextXAlignment.Left, TextColor3=kit.DIM})
		scaled(t, size)
		return t
	end
	words(20,58,174,19,14,"ON THIS BENCH")
	local view = kit.make("ViewportFrame",p,{Position=offset(209,56),Size=offset(270,105),BackgroundTransparency=1,
		Ambient=Color3.fromRGB(166,156,141),LightColor=Color3.fromRGB(249,224,196),LightDirection=Vector3.new(.35,-1,-.55)})
	local cam = kit.make("Camera",view,{FieldOfView=34})
	view.CurrentCamera = cam
	local preview: Model?
	local benefit = words(209,163,270,25,18,"")
	benefit.TextColor3 = kit.PAINT
	local quote = words(209,196,150,20,14,"")
	words(368,196,111,20,14,"HAVE   /   NEED")
	local rows = {}
	for i=1,3 do
		local y = 221+(i-1)*26
		rows[i] = {words(209,y,154,23,16,""),words(368,y,111,23,16,"")}
	end
	local note = words(20,315,174,64,15,"Stays here for the whole crew.")
	note.TextWrapped = true
	if Input.device=="keys" then note.Text = "Stays here for the crew.\n1–4   Select    M   Max\nEnter   Start" end
	local status = words(209,300,270,20,14,"")
	local qty = kit.button(p,"1",{Position=offset(209,330),Size=offset(75,52),TextSize=17})
	local action = kit.button(p,"",{Position=offset(292,330),Size=offset(187,52),TextScaled=true,TextColor3=kit.PAINT})
	scaled(action,18)
	local buttons, marks = {}, {}
	local selected, all = last, false
	local shown: Fittings.Fitting?
	local fitting, lots = false, 0
	local function draw()
		local counts = Interact.bag.counts
		for i, f in Fittings.all do
			local has = Fittings.has(bench, f)
			buttons[i].BackgroundColor3 = if selected==f then kit.SIGN else kit.BLACK
			buttons[i].TextColor3 = if selected==f then kit.PAINT else kit.INK
			marks[i].Text = if has then "FITTED" else "UNFITTED"
			marks[i].TextColor3 = if has then kit.PAINT else kit.DIM
		end
		if shown ~= selected then
			if preview then preview:Destroy() end
			local model = BenchModels.build(selected, CFrame.identity, 1)
			model.Parent = view
			preview, shown = model, selected
			cam.CFrame = CFrame.lookAt(Vector3.new(-.64,1.02,-1.37),Vector3.new(0,.17,0))
		end
		fitting = not Fittings.has(bench,selected)
		local job = if fitting then selected.fit else selected.make
		local n, why = Fittings.maximum(selected,fitting,counts,Interact.bag.tools,Interact.bag.more)
		lots = if all then n else math.min(n,1)
		benefit.Text = Fittings.yieldText(selected)
		quote.Text = if fitting then "TO FIT" else "TO MAKE"
		for i, pair in rows do
			local c = job.cost[i]
			local have = if c then Items.have(counts, c.name) else 0
			local need = if c then c.count * math.max(1,lots) else 0
			pair[1].Text = if c then Items.all[c.name].label else ""
			pair[2].Text = if c then have.."   /   "..need else ""
			pair[2].TextColor3 = if have < need then Color3.fromRGB(234,149,105) else kit.PAINT
		end
		status.Text = why or string.format("%.1f SEC",job.secs*lots*Learned.sum.secs)
		local wide = fitting or selected.make.tool
		if Input.device~="keys" then
			note.Text = if selected.id=="tray" then "Select a worn find in TOOLS to restore it or take it apart." else "Stays here for the whole crew."
		end
		qty.Visible, qty.Text = not wide, if all then "MAX" else "1 / MAX"
		action.Position = offset(if wide then 209 else 292,330)
		action.Size = offset(if wide then 270 else 187,52)
		action.Text = if fitting then "FIT "..selected.name elseif selected.make.tool then "BUILD HEDGER" else "MAKE  ×"..(selected.make.count*math.max(1,lots))
		action.TextColor3 = if why then kit.DIM else kit.PAINT
	end
	local function selectRow(f: Fittings.Fitting)
		selected, last, all = f, f, false
		draw()
	end
	for i,f in Fittings.all do
		local b = kit.button(p,f.name,{Position=offset(20,82+(i-1)*57),Size=offset(174,52),TextSize=17})
		kit.make("UIPadding",b,{PaddingBottom=UDim.new(0,18)})
		buttons[i] = b
		marks[i] = kit.text(b,13,kit.ROAD,{Position=offset(0,31),Size=offset(174,18)})
		b.Activated:Connect(function() selectRow(f) end)
	end
	local function toggle()
		if fitting or selected.make.tool then return end
		all = not all
		draw()
	end
	local function order()
		-- A teammate may have fitted it since this quote was painted.
		if Fittings.has(bench,selected) == fitting or lots == 0 then
			draw()
			Motion.deny(action)
			Motion.flash(status,false)
			return
		end
		Hud.shut("Bench")
		start(selected,fitting,lots)
	end
	qty.Activated:Connect(toggle)
	action.Activated:Connect(order)
	Upgrades.tab(p, "TOOLS", back, function(key)
		local i = table.find({Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four}, key)
		if i then selectRow(Fittings.all[i])
		elseif key==Enum.KeyCode.M then toggle()
		elseif key==Enum.KeyCode.Return then order() end
	end)
	draw()
	if Input.device == "pad" then game:GetService("GuiService").SelectedObject = buttons[table.find(Fittings.all,selected) or 1] end
	return draw
end

-- Keep one receipt outstanding. Only a paid, completed lot can start
-- the next, and only while the player is still working at the bench.
local serial = 0
local resume: ((why: string?) -> ())?
local function run(c: Interact.Choice, start: (number) -> (), again: (() -> ())?)
	serial += 1
	local ticket = serial
	local stop, done = c.stop, c.done
	local origin, hp = Body.feet, Body.hp
	local finished = false
	c.stop = function()
		resume = nil
		Net.Act:FireServer("workshop", "stop", ticket)
		if stop then stop() end
	end
	c.done = function()
		if done then done() end
		finished = true
		Net.Act:FireServer("workshop", "finish", ticket)
	end
	resume = function(why)
		if why then
			if Interact.active == c then Interact.cancel() end
			Hud.note(why)
		elseif finished and again and Body.alive and not Body.fallen and not Caught.by and Body.hp >= hp
			and not Hud.menu and not Interact.active and Input.move.Magnitude < .6 and (Body.feet-origin).Magnitude < 1.5
			then
			again()
		end
	end
	Interact.busy(c)
	start(ticket)
end

function Upgrades.work(bench: BasePart, f: Fittings.Fitting, fitting: boolean, lots: number, animate: () -> Interact.Choice)
	run(animate(),function(ticket)
		Net.Act:FireServer("workshop", if fitting then "fit" else "make", ticket, bench, f.id)
	end,function()
		if lots>1 and Fittings.maximum(f,false,Interact.bag.counts)>0 then
			Upgrades.work(bench,f,false,lots-1,animate)
		end
	end)
end

function Upgrades.service(c: Interact.Choice, bench: BasePart, slot: number, id: string)
	run(c,function(ticket)
		Net.Act:FireServer("service", ticket, bench, slot, id, Interact.bag.revision)
	end,nil)
end

Net.listen(function(what, ticket, why)
	local nextLot = resume
	if what == "workshop" and ticket == serial and nextLot then
		resume = nil
		nextLot(why)
	end
end)

return Upgrades
