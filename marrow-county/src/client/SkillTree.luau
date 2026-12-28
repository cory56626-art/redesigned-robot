--!strict
-- The page of the pack that's about you: six trades, how good you've got at each, and the habits there are to settle on. The
-- trade you're looking at is drawn as what it is, a trunk with two forks in it, and you only ever go one way at a fork.
local Shared = game:GetService("ReplicatedStorage").Shared
local Net = require(Shared.Net)
local Skills = require(Shared.Skills)
local Ear = require(script.Parent.Ear)
local Haptics = require(script.Parent.Haptics)
local Hud = require(script.Parent.Hud)
local Kitbag = require(script.Parent.Kitbag)
local Learned = require(script.Parent.Learned)

local SkillTree = {}
local kit = Hud.kit
local lined, label = Kitbag.lined, Kitbag.label
local PANEL, LINE, WELL = Kitbag.PANEL, Kitbag.LINE, Kitbag.WELL
local GREEN, GONE = Color3.fromRGB(104, 148, 84), Color3.fromRGB(38, 39, 38)
local LEFT = { 6, 100, 194 } -- where the three ways at a fork are
local WIDE, TALL = 88, 46

local seen = "" -- which one was last being looked at

type Fork = { b: TextButton, edge: UIStroke, arm: Frame, slash: Frame }

function SkillTree.show(on: Frame): ((dt: number) -> (), TextButton)
	local you = kit.make("Frame", on, { Name = "Trades", Position = UDim2.fromOffset(12, 52), Size = UDim2.fromOffset(182, Kitbag.HIGH - 64), BackgroundColor3 = PANEL, BackgroundTransparency = 0.1, BorderSizePixel = 0 })
	local tree = kit.make("Frame", on, { Name = "Tree", Position = UDim2.fromOffset(200, 52), Size = UDim2.fromOffset(288, Kitbag.HIGH - 64), BackgroundColor3 = PANEL, BackgroundTransparency = 0.1, BorderSizePixel = 0 })
	local before = kit.make("Frame", on, { Name = "Before", Position = tree.Position, Size = tree.Size, BackgroundColor3 = PANEL, BackgroundTransparency = 0.1, BorderSizePixel = 0, Visible = false })
	lined(you, LINE)
	lined(tree, LINE)
	lined(before, LINE)
	local clock, drawn = 0, -1
	local tier, picked = 1, nil :: string? -- the fork, and which way, that you've put your thumb on
	local paint: () -> ()

	-- the six of them ---------------------------------------------------------------------------------------------------------
	label(you, 14, 8, 5, 166, 16).Text = "WHAT YOU'RE GOOD AT"
	local was = kit.button(you, "", { Name = "Was", Position = UDim2.fromOffset(6, 24), Size = UDim2.fromOffset(170, 26), BackgroundColor3 = WELL, TextSize = 13 })
	local rows = {}
	for i, t in Skills.all do
		local b = kit.button(you, "", { Name = "Trade_" .. t.id, Position = UDim2.fromOffset(6, 55 + (i - 1) * 52), Size = UDim2.fromOffset(170, 48), BackgroundColor3 = WELL })
		local edge = lined(b, LINE)
		local name = label(b, 14, 8, 6, 118, 18)
		name.Text = t.label
		local rank = label(b, 18, 120, 5, 42, 20)
		rank.TextXAlignment = Enum.TextXAlignment.Right
		local track = kit.make("Frame", b, { Position = UDim2.fromOffset(8, 31), Size = UDim2.fromOffset(154, 5), BackgroundColor3 = Color3.fromRGB(48, 48, 44), BorderSizePixel = 0 })
		local fill = kit.make("Frame", track, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN, BorderSizePixel = 0 })
		local mark = kit.make("Frame", b, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -2, 0, 3), Size = UDim2.fromOffset(9, 9), Rotation = 45, BackgroundColor3 = kit.RUST, BorderSizePixel = 0, ZIndex = 3 })
		b.Activated:Connect(function()
			seen, picked = t.id, nil
			paint()
		end)
		rows[i] = { t = t, b = b, edge = edge, rank = rank, fill = fill, mark = mark }
	end

	-- the one you're looking at -------------------------------------------------------------------------------------------------
	local title = label(tree, 19, 12, 6, 170, 22, kit.PAINT)
	local rank = label(tree, 15, 186, 9, 90, 18)
	rank.TextXAlignment = Enum.TextXAlignment.Right
	local track = kit.make("Frame", tree, { Position = UDim2.fromOffset(12, 32), Size = UDim2.fromOffset(264, 6), BackgroundColor3 = Color3.fromRGB(48, 48, 44), BorderSizePixel = 0 })
	local fill = kit.make("Frame", track, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN, BorderSizePixel = 0 })
	local gives = label(tree, 13, 12, 43, 264, 16)
	local how = label(tree, 12, 12, 60, 264, 15, kit.DIM)
	local forks: { { Fork } } = {}
	local knots: { TextLabel } = {}
	local stems: { Frame } = {}
	for n, at in Skills.AT do
		local y = 92 + (n - 1) * 92
		-- the trunk comes down to it, and it goes three ways
		stems[n] = kit.make("Frame", tree, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(144, if n == 1 then 78 else y - 27), Size = UDim2.fromOffset(3, if n == 1 then 14 else 27), BackgroundColor3 = kit.DIM, BorderSizePixel = 0 })
		kit.make("Frame", tree, { Position = UDim2.fromOffset(LEFT[1] + WIDE / 2, y + 9), Size = UDim2.fromOffset(LEFT[3] - LEFT[1], 1), BackgroundColor3 = kit.DIM, BorderSizePixel = 0 })
		local k = kit.text(tree, 13, kit.ROAD, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(144, y), Size = UDim2.fromOffset(62, 17), Text = "RANK " .. at, BackgroundTransparency = 0, BackgroundColor3 = PANEL, ZIndex = 3 })
		lined(k, LINE)
		knots[n], forks[n] = k, {}
		for i = 1, 3 do
			local arm = kit.make("Frame", tree, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(LEFT[i] + WIDE / 2, y + 9), Size = UDim2.fromOffset(1, 8), BackgroundColor3 = kit.DIM, BorderSizePixel = 0 })
			local b = kit.button(tree, "", { Name = "Fork" .. n .. "_" .. i, Position = UDim2.fromOffset(LEFT[i], y + 17), Size = UDim2.fromOffset(WIDE, TALL), BackgroundColor3 = WELL, TextSize = 13, TextWrapped = true })
			local edge = lined(b, LINE)
			local d = Vector2.new(WIDE - 6, TALL - 6)
			local slash = kit.make("Frame", b, { Name = "Slash", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(d.Magnitude, 1), Rotation = -math.deg(math.atan2(d.Y, d.X)), BackgroundColor3 = Color3.fromRGB(120, 120, 112), BackgroundTransparency = 0.6, BorderSizePixel = 0, ZIndex = 2 })
			b.Activated:Connect(function()
				local t = Skills.by[seen]
				tier, picked = n, t.habits[n][i].id
				paint()
			end)
			forks[n][i] = { b = b, edge = edge, arm = arm, slash = slash }
		end
	end
	local called = label(tree, 16, 12, 258, 264, 19, kit.PAINT)
	local says = label(tree, 14, 12, 278, 264, 36)
	says.TextWrapped, says.TextYAlignment = true, Enum.TextYAlignment.Top
	local settle = kit.button(tree, "", { Name = "Settle", Position = UDim2.fromOffset(12, 322), Size = UDim2.fromOffset(264, 42), TextSize = 16, TextColor3 = kit.PAINT })
	settle.Activated:Connect(function()
		if picked and Skills.may(Learned.known, seen, tier) then
			Net.Act:FireServer("habit", seen, tier, picked)
			settle.Visible = false
		end
	end)

	-- and who you were ----------------------------------------------------------------------------------------------------------
	label(before, 17, 12, 6, 264, 20, kit.PAINT).Text = "WHO WERE YOU, BEFORE?"
	label(before, 12, 12, 27, 264, 15, kit.DIM).Text = "It's a start. You only get to say once."
	local mine: string? = nil
	local lives = {}
	for i, w in Skills.was do
		local b = kit.button(before, "", { Name = "Was_" .. w.id, Position = UDim2.fromOffset(8, 47 + (i - 1) * 45), Size = UDim2.fromOffset(272, 41), BackgroundColor3 = WELL })
		label(b, 14, 10, 4, 130, 17).Text = w.label
		label(b, 12, 10, 21, 252, 15, kit.DIM).Text = w.says
		local start = label(b, 12, 142, 5, 122, 15)
		start.TextXAlignment = Enum.TextXAlignment.Right
		for trade, n in w.starts do
			start.Text = Skills.by[trade].label .. "  +" .. n
		end
		local edge = lined(b, LINE)
		b.Activated:Connect(function()
			mine = w.id
			paint()
		end)
		lives[w.id] = { b = b, edge = edge, w = w }
	end
	local that = kit.button(before, "THAT WAS ME", { Name = "ThatWasMe", Position = UDim2.fromOffset(8, 322), Size = UDim2.fromOffset(272, 42), TextSize = 16, TextColor3 = kit.PAINT })
	that.Activated:Connect(function()
		if mine then
			Net.Act:FireServer("was", mine)
			that.Visible = false
		end
	end)
	was.Activated:Connect(function()
		if not Learned.known.was then
			seen = ""
			paint()
		end
	end)

	paint = function()
		drawn = Learned.changed
		local k = Learned.known
		if seen == "" and k.was then
			-- whatever there's something to settle, or else whatever you're best at
			local best = -1
			for _, t in Skills.all do
				local much = (k.xp[t.id] or 0) + (if Skills.may(k, t.id, 1) or Skills.may(k, t.id, 2) then 1e6 else 0)
				if much > best then
					seen, best = t.id, much
				end
			end
		end
		was.Text = if k.was then "ONCE A " .. lives[k.was].w.label else "WHO WERE YOU, BEFORE?"
		was.TextColor3 = if k.was then kit.DIM else kit.PAINT
		was.BackgroundColor3 = if k.was then WELL else kit.SIGN
		for _, r in rows do
			local xp = k.xp[r.t.id] or 0
			r.rank.Text = tostring(Skills.rank(xp))
			r.fill.Size = UDim2.fromScale(Skills.along(xp), 1)
			r.mark.Visible = Skills.may(k, r.t.id, 1) or Skills.may(k, r.t.id, 2)
			r.edge.Color, r.edge.Thickness = if r.t.id == seen then kit.PAINT else LINE, if r.t.id == seen then 1.5 else 1
			r.b.BackgroundColor3 = if r.t.id == seen then Color3.fromRGB(43, 50, 43) else WELL
		end
		before.Visible, tree.Visible = seen == "", seen ~= ""
		if seen == "" then
			for id, x in lives do
				x.edge.Color, x.edge.Thickness = if id == mine then kit.PAINT else LINE, if id == mine then 1.5 else 1
				x.b.BackgroundColor3 = if id == mine then kit.SIGN else WELL
			end
			that.Visible = mine ~= nil
			return
		end
		local t = Skills.by[seen]
		local xp = k.xp[seen] or 0
		local r = Skills.rank(xp)
		title.Text, rank.Text = t.label, "RANK " .. r .. (if r >= Skills.TOP then "  ·  THE MOST" else "")
		fill.Size = UDim2.fromScale(Skills.along(xp), 1)
		gives.Text = t.says .. (if r > 0 then "  (" .. Skills.shows(t, r) .. ")" else "")
		how.Text = t.how
		for n, at in Skills.AT do
			local got = k.habits[Skills.slot(seen, n)]
			local open = r >= at
			stems[n].BackgroundColor3 = if open then GREEN else kit.DIM
			knots[n].TextColor3 = if open then kit.PAINT else kit.DIM
			for i, f in forks[n] do
				local h = t.habits[n][i]
				local this = got == h.id
				local gone = got ~= nil and not this
				f.b.Text = h.label
				f.b.BackgroundColor3 = if this then kit.SIGN elseif open and not gone then WELL else GONE
				f.b.BackgroundTransparency = if this or (open and not gone) then 0 else 0.45
				f.b.TextColor3 = if this then kit.PAINT elseif open and not gone then kit.INK else kit.DIM
				f.b.TextTransparency = if gone then 0.35 else 0
				f.slash.Visible = gone or not open
				f.arm.BackgroundColor3, f.arm.Size = if this then GREEN else kit.DIM, UDim2.fromOffset(if this then 3 else 1, 8)
				local held = picked == h.id and tier == n
				f.edge.Color, f.edge.Thickness = if held or this then kit.PAINT elseif open and not got then kit.RUST else LINE, if held then 2 else 1
			end
		end
		local h = if picked then Skills.find(seen, tier, picked) else nil
		local may = Skills.may(k, seen, tier)
		called.Text = if h then h.label else ""
		says.Text = if h then h.says
			elseif Skills.may(k, seen, 1) or Skills.may(k, seen, 2) then "There's a habit to settle on. One of the three, and that's it for good."
			else "You get better at this by doing it. At ranks " .. Skills.AT[1] .. " and " .. Skills.AT[2] .. " you settle on a habit."
		settle.Visible = h ~= nil and k.habits[Skills.slot(seen, tier)] == nil
		settle.Text = if may then "SETTLE ON THIS" else "AT RANK " .. Skills.AT[tier]
		settle.BackgroundColor3 = if may then kit.SIGN else GONE
		settle.TextColor3 = if may then kit.PAINT else kit.DIM
		settle.AutoButtonColor = may
	end
	paint()
	return function(dt: number)
		clock += dt
		if drawn ~= Learned.changed then
			paint()
		end
	end, rows[1].b
end

-- What the server has to say about it
function SkillTree.start()
	Net.listen(function(what: string, a: any, b: any, c: any)
		if what == "skills" then
			Learned.set(a)
			local t = if type(b) == "string" then Skills.by[b] else nil
			if t then
				local r = Skills.rank(Learned.known.xp[t.id] or 0)
				local choose = table.find(Skills.AT, r) ~= nil
				Hud.note(t.label .. " " .. r .. (if choose then "  ·  a habit to settle on, under SKILLS" else "  ·  " .. Skills.shows(t, r)), if choose then 6 else 3.5)
				Ear.play("Pickup", nil, { vol = 0.5, pitch = 0.8 })
			end
		elseif what == "settled" then
			local h = Skills.find(a, b, c)
			Hud.note(if h then h.label else "")
			Haptics.play("press", 0.6)
			Ear.play("Cloth", nil, { vol = 0.7 })
		end
	end)
end

return SkillTree
