-- opt-in Cover screen (948x1048) setting under MISC: defaults off, persists, avoids text clipping and overlaps across cover viewports. TOUCH=1: with thumbs
return function(P)
	local e = P.e
	local process = require("@lune/process")
	local THUMB = process.env.TOUCH ~= nil
	local Hud, Settings = P.client("Hud"), P.client("Settings")
	local People, Save, Director, Brain = P.server("People"), P.server("Save"), P.server("Director"), P.server("Brain")
	local me = People.all[e.player]
	Director.calm = true
	for _, w in Brain.all do Brain.remove(w) end
	local right, wrong = 0, 0
	local function want(ok, what, more)
		if ok then right += 1 else wrong += 1 end
		P.say(if ok then "right:" else "WRONG:", what, more or "")
	end
	local function findText(parent, txt)
		for _, d in parent:GetDescendants() do
			if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text == txt then
				return d
			end
		end
		return nil
	end
	local function findCoverButton(panel)
		local label = findText(panel, "Cover screen (948×1048)")
		if not label then return nil end
		local rowY = label.Position.Y.Offset
		for _, d in panel:GetDescendants() do
			if d:IsA("TextButton") and math.abs(d.Position.Y.Offset - (rowY - 1)) < 2 then
				return d
			end
		end
		return nil
	end
	local function tapBtn(b)
		local was = e.cx
		e.cx = "client"
		e.signal(e.unwrap(b), "Activated"):Fire()
		e.cx = was
	end
	local function inside(f, w, h, eps)
		eps = eps or 2
		local p, s = f.AbsolutePosition, f.AbsoluteSize
		return p.X >= -eps and p.Y >= -eps and p.X + s.X <= w + eps and p.Y + s.Y <= h + eps, string.format("%.1f,%.1f %.1fx%.1f in %dx%d", p.X, p.Y, s.X, s.Y, w, h)
	end

	local w, h = e.view.X, e.view.Y
	P.say(string.format("testing VIEW=%dx%d TOUCH=%s", w, h, tostring(THUMB)))
	P.run(0.8)
	want(Settings.coverScreen == false, "coverScreen defaults to false")

	-- Open settings and verify MISC + Cover screen (948x1048) row
	Hud.settings(true)
	P.run(0.2)
	local page = e.player.PlayerGui.Hud.Page
	local panel = page:FindFirstChild("Settings")
	want(panel ~= nil, "Settings panel opened")
	want(panel and findText(panel, "MISC") ~= nil, "MISC section header is shown")
	local toggle = panel and findCoverButton(panel)
	want(toggle ~= nil, "Cover screen (948×1048) toggle button exists")
	want(toggle and toggle.Text == "Off", "toggle starts at Off", toggle and toggle.Text or "nil")

	-- Settings row labels must scale cleanly and stay clear of toggle buttons at x=256
	for _, lblText in { "Cover screen (948×1048)", "Show sounds as words" } do
		local lbl = panel and findText(panel, lblText)
		want(lbl ~= nil and lbl.TextScaled == true, lblText .. " has TextScaled=true")
		want(lbl ~= nil and lbl.Position.X.Offset + lbl.Size.X.Offset <= 256, lblText .. " clears toggle at x=256")
	end

	-- Enable cover screen mode
	tapBtn(toggle)
	P.run(0.2)
	want(Settings.coverScreen == true, "tapping toggle enables Settings.coverScreen")
	want(toggle.Text == "On", "toggle label updates to On", toggle.Text)

	-- Check Settings panel fits viewport
	local okS, infoS = inside(panel, w, h, 2)
	want(okS, string.format("Settings panel fits %dx%d", w, h), infoS)

	-- Persist on close
	Hud.settings(false)
	P.run(0.3)
	local saved = Save.pages[e.player]
	want(saved and saved.chosen and saved.chosen.coverScreen == true, "closing Settings persists coverScreen=true")

	-- Populate HUD with radio, hint, captions, and full 4-tool bag + pockets
	me.slots = { { name = "crowbar", wear = 1 }, { name = "sledge", wear = 0.6 }, { name = "hatchet", wear = 0.4 }, { name = "wrench", wear = 0.9 } }
	me.hand = 1
	me.counts.plank, me.counts.nails, me.counts.tape, me.counts.food, me.counts.water = 4, 12, 2, 1, 2
	People.sendBag(me)
	Hud.say("County emergency band. If you can hear this, stay off the road and keep your doors shut.", 25)
	Hud.hint("Hold the small button to bandage yourself, and keep still while you do it.", 25, true)
	Hud.caption("Footsteps on wood", nil, 0.9)
	P.run(0.6)

	local radioLbl, pocketsLbl = nil, nil
	local captionRows = {}
	-- Verify visible HUD text elements stay within viewport bounds
	for _, d in page:GetChildren() do
		if d:IsA("TextLabel") and d.Visible and d.Text ~= "" then
			local ok, info = inside(d, w, h, 2)
			want(ok, string.format("HUD label %q fits %dx%d", string.sub(d.Text, 1, 20), w, h), info)
			if string.find(d.Text, "County emergency", 1, true) then radioLbl = d end
			if string.find(d.Text, "PLANKS", 1, true) then pocketsLbl = d end
		end
	end
	-- Check caption rows and hint banner
	for _, d in page:GetChildren() do
		if d:IsA("Frame") and d.Visible then
			if d.Size.Y.Offset == 20 and d.BackgroundTransparency >= 0.99 and d.Name ~= "Strip" then
				local ok, info = inside(d, w, h, 2)
				want(ok, string.format("caption row fits %dx%d", w, h), info)
				table.insert(captionRows, d)
			elseif d.BackgroundColor3 and d:FindFirstChildOfClass("UIGradient") then
				local ok, info = inside(d, w, h, 2)
				want(ok, string.format("hint banner fits %dx%d", w, h), info)
			end
		end
	end
	-- Check Touch buttons & constraints + clear of radio/captions/pockets
	if THUMB then
		local tg = e.player.PlayerGui.Touch
		local watchBtn = nil
		for _, b in tg:GetChildren() do
			if b:IsA("Frame") and b.Visible and b.Name ~= "Frame" then
				local ok, info = inside(b, w, h, 2)
				want(ok, string.format("touch button %s fits %dx%d", b.Name, w, h), info)
				local lbl = b:FindFirstChildOfClass("TextLabel")
				local lim = lbl and lbl:FindFirstChildOfClass("UITextSizeConstraint")
				if lim then
					want(lim.MinTextSize <= 5 and lim.MaxTextSize >= lim.MinTextSize, string.format("touch button %s text constraint valid", b.Name), string.format("%d..%d", lim.MinTextSize, lim.MaxTextSize))
				end
				if b.Name == "watch" then watchBtn = b end
			end
		end
		if watchBtn then
			local watchRight = watchBtn.AbsolutePosition.X + watchBtn.AbsoluteSize.X
			if radioLbl then
				want(radioLbl.AbsolutePosition.X >= watchRight - 2, "radio clears left WATCH button", string.format("radio.x=%.1f watchRight=%.1f", radioLbl.AbsolutePosition.X, watchRight))
			end
			for _, cr in captionRows do
				want(cr.AbsolutePosition.X >= watchRight - 2, "caption row clears left WATCH button", string.format("cap.x=%.1f watchRight=%.1f", cr.AbsolutePosition.X, watchRight))
			end
		end
		if pocketsLbl then
			local pocketsTop = pocketsLbl.AbsolutePosition.Y
			for _, cr in captionRows do
				local capBottom = cr.AbsolutePosition.Y + cr.AbsoluteSize.Y
				if cr.AbsoluteSize.X > 130 then -- actual caption row (skip 150px-ish strip if matched)
					want(capBottom <= pocketsTop + 2, "caption row stays above pockets", string.format("capBottom=%.1f pocketsTop=%.1f", capBottom, pocketsTop))
				end
			end
		end
	end

	-- Verify cover-screen hint LineHeight polish and Kennel UI bounds
	local hintBack = nil
	local hintLbl = nil
	for _, d in page:GetChildren() do
		if d:IsA("Frame") and d.Visible and d:FindFirstChildOfClass("UIGradient") then
			hintBack = d
			hintLbl = d:FindFirstChildOfClass("TextLabel")
			break
		end
	end
	if hintLbl then
		want(hintLbl.LineHeight >= 1.15, "cover-screen hint LineHeight >= 1.15", tostring(hintLbl.LineHeight))
	end
	local Kennel = P.client("Kennel")
	local function checkOrders()
		local buttons = {}
		for _, action in { "Order_heel", "Order_stay", "Order_draw", "Order_attack", "RenameBtn", "CloseBtn", "SwapBtn", "ReleaseBtn" } do
			local btn = Kennel.panel:FindFirstChild(action)
			local pos, size = btn.AbsolutePosition, btn.AbsoluteSize
			local spaced = true
			for _, other in buttons do
				local at, dims = other.AbsolutePosition, other.AbsoluteSize
				if pos.X < at.X + dims.X + 9 and at.X < pos.X + size.X + 9 and
					pos.Y < at.Y + dims.Y + 9 and at.Y < pos.Y + size.Y + 9 then spaced = false end
			end
			want(spaced and size.Y >= (if action == "RenameBtn" or action == "CloseBtn" or action == "SwapBtn" or action == "ReleaseBtn" then 40 else 48) and btn.TextScaled
				and not btn.Text:find("\n") and inside(btn,w,h,2), action .. " clear, large single action", tostring(size))
			table.insert(buttons, btn)
		end
		local name, order = findText(Kennel.chip,"MASTIFF"), findText(Kennel.chip,"FOLLOW")
		want(name and order and name.TextScaled and order.TextScaled and name.AbsolutePosition.X + name.AbsoluteSize.X + 5 < order.AbsolutePosition.X, "name and order have separate space")
	end
	local state = { id = 99, name = "Mastiff", breed = "mastiff", coat = "brindle", hp = 60, maxHp = 140, trust = .35, order = "heel", wounded = true }
	Kennel.update(state)
	P.run(0.2)
	want(Kennel.chip ~= nil and Kennel.chip.Visible, "Kennel chip visible with active dog")
	if Kennel.chip then
		local okC, infoC = inside(Kennel.chip, w, h, 2)
		want(okC, string.format("Kennel chip fits %dx%d", w, h), infoC)
		if hintBack and hintBack.Visible then
			local noOverlap = Kennel.chip.AbsolutePosition.Y >= hintBack.AbsolutePosition.Y + hintBack.AbsoluteSize.Y - 2
			want(noOverlap, "Kennel chip clears hintBack", string.format("chip.y=%.1f hintBottom=%.1f", Kennel.chip.AbsolutePosition.Y, hintBack.AbsolutePosition.Y + hintBack.AbsoluteSize.Y))
		end
	end
	tapBtn(Kennel.chip)
	P.run(0.2)
	want(Kennel.open and Kennel.panel ~= nil and Kennel.panel.Visible, "Kennel order panel opens")
	if Kennel.panel then
		local okP, infoP = inside(Kennel.panel, w, h, 2)
		want(okP, string.format("Kennel order panel fits %dx%d", w, h), infoP)
	end
	checkOrders()
	tapBtn(Kennel.panel.RenameBtn)
	P.run(.1)
	want(Kennel.naming and Kennel.modal.Visible and not Kennel.panel.Visible, "rename opens alone")
	local box = Kennel.modal:FindFirstChildOfClass("TextBox")
	box:CaptureFocus()
	P.press("SKIP")
	want(not Kennel.naming and not e.focused, "dismiss rename and release focus")
	Kennel.died()

	-- Toggle back off and verify default state restored
	Hud.settings(true)
	P.run(0.15)
	panel = page:FindFirstChild("Settings")
	toggle = panel and findCoverButton(panel)
	want(toggle and toggle.Text == "On", "reopened Settings still shows On")
	tapBtn(toggle)
	P.run(0.2)
	want(Settings.coverScreen == false, "toggling again restores coverScreen=false")
	want(toggle.Text == "Off", "toggle label updates back to Off")
	Hud.settings(false)
	Hud.hint("Default line height check.", 10, true)
	P.run(0.25)
	if hintLbl then
		want(math.abs(hintLbl.LineHeight - 1.0) < 0.01, "default hint LineHeight is 1.0 when coverScreen off", tostring(hintLbl.LineHeight))
	end

	Kennel.update(state)
	P.run(.15)
	tapBtn(Kennel.chip)
	P.run(.15)
	want(Kennel.open and inside(Kennel.panel,w,h,2), "orders fit with cover setting disabled")
	checkOrders()
	tapBtn(Kennel.panel.CloseBtn)
	P.run(.1)
	want(not Kennel.open and Kennel.chip.Visible, "close restores dog control")
	Kennel.died()
	P.say(string.format("%d right, %d wrong", right, wrong))
	P.say(if wrong == 0 then "ALL RIGHT" else wrong .. " WRONG")
end
