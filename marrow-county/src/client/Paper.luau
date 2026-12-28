--!strict
-- The coroner's report, on paper: how many went, and of what; and what the rest have made of it. It comes in at the side
-- first thing in the morning and doesn't stop anybody doing anything. A tap puts it away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lessons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Lessons"))
local Ear = require(script.Parent.Ear)
local Hud = require(script.Parent.Hud)
local Input = require(script.Parent.Input)
local Settings = require(script.Parent.Settings)

local Paper = {} -- (not "Report": there's a remote called that)

local make, text = Hud.kit.make, Hud.kit.text
local ROAD, TYPED = Hud.kit.ROAD, Font.new("rbxasset://fonts/families/SpecialElite.json")
local PAPER, TYPE, FAINT, STAMP = Color3.fromRGB(211, 202, 176), Color3.fromRGB(43, 38, 33), Color3.fromRGB(112, 102, 84), Color3.fromRGB(156, 46, 34)
local WIDE, IN = 262, 14
local LEFT = 84 -- clear of the button for your watch, where there is one
local HOW = { "SOME OF THEM NOW", "MOST OF THEM NOW", "NEARLY ALL OF THEM NOW" }
local STAYS = 15
local ROWS = 4

local due: { day: number, v: Lessons.Verdict }? = nil
local card: TextButton? = nil
local mark: Frame? = nil
local size: UIScale? = nil
local high, came, leaving, stamped = 0, 0, -1, false
local clock = 0

local function away()
	if card and leaving < 0 then
		leaving = clock
		Ear.play("Paper", nil, { vol = 0.4, pitch = 1.1 })
	end
end

local function write(day: number, v: Lessons.Verdict)
	if card then
		card:Destroy()
	end
	local p = make("TextButton", Hud.paper(), { Name = "Paper", Text = "", AutoButtonColor = false, BackgroundColor3 = PAPER, BorderSizePixel = 0, Rotation = -1.2, ZIndex = 4 })
	local y = 11
	local function line(size: number, font: Font, said: string, color: Color3, h: number, right: string?): TextLabel
		local t = text(p, size, font, { Position = UDim2.fromOffset(IN, y), Size = UDim2.fromOffset(WIDE - 2 * IN - (if right then 34 else 0), h), Text = said, TextColor3 = color, TextStrokeTransparency = 1, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5 })
		if right then
			text(p, size, font, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -IN, 0, y), Size = UDim2.fromOffset(80, h), Text = right, TextColor3 = color, TextStrokeTransparency = 1, TextXAlignment = Enum.TextXAlignment.Right, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5 })
		end
		y += h
		return t
	end
	local function rule(thick: number)
		make("Frame", p, { Position = UDim2.fromOffset(IN, y), Size = UDim2.new(1, -2 * IN, 0, thick), BackgroundColor3 = TYPE, BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 5 })
		y += thick + 6
	end
	line(11, TYPED, "MARROW COUNTY", FAINT, 14, "DAY " .. day)
	line(19, TYPED, "Coroner's report", TYPE, 23)
	rule(2)
	local rest = v.n
	for i, r in v.rows do
		if i <= ROWS then
			line(15, TYPED, (Lessons.by[r.id] or Lessons.ODD[r.id]).row, TYPE, 18, tostring(r.n))
			rest -= r.n
		end
	end
	if rest > 0 then
		line(15, TYPED, if #v.rows == 0 then "Nobody's doing" else "Other causes", TYPE, 18, tostring(rest))
	elseif v.n == 0 then
		line(15, TYPED, "Nobody was lost", TYPE, 18, "0")
	end
	y += 3
	rule(1)
	local l = if v.learnt then Lessons.by[v.learnt] else nil
	if l then
		line(12, ROAD, HOW[math.clamp(v.level, 1, 3)], STAMP, 15)
		line(18, TYPED, l.now, TYPE, if #l.now > 25 then 40 else 21)
		line(15, ROAD, l.cost, TYPE, if #l.cost > 36 then 34 else 18)
	else
		line(15, TYPED, if v.n > 0 then "They haven't made up their minds." else "Nothing to learn from.", TYPE, 36)
	end
	if v.pick then
		local p = Lessons.by.pick
		y += 2
		line(12, ROAD, "FROM WHAT YOU WEAR: " .. HOW[math.clamp(v.pick, 1, 3)], STAMP, 15)
		line(15, TYPED, p.now, TYPE, 18)
		line(14, ROAD, p.cost, TYPE, 17)
	end
	for _, id in v.forgot do
		line(13, ROAD, "Forgotten: " .. Lessons.by[id].now, FAINT, 17)
	end
	high = y + 9
	p.Size = UDim2.fromOffset(WIDE, high)
	size = make("UIScale", p, {})
	if l then
		-- somebody's been down the mortuary with a rubber stamp
		local m = make("Frame", p, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -54, 0, 36), Size = UDim2.fromOffset(80, 23), Rotation = -7, BackgroundTransparency = 1, Visible = false, ZIndex = 6 })
		make("UIStroke", m, { Color = STAMP, Thickness = 2, Transparency = 0.2 })
		make("UICorner", m, { CornerRadius = UDim.new(0, 3) })
		text(m, 15, ROAD, { Size = UDim2.fromScale(1, 1), Text = "THEY KNOW", TextColor3 = STAMP, TextTransparency = 0.12, TextStrokeTransparency = 1, ZIndex = 6 })
		mark = m
	else
		mark = nil
	end
	p.Activated:Connect(away)
	card, came, leaving, stamped = p, clock, -1, false
	Ear.play("Paper", nil, { vol = 0.6 })
end

function Paper.show(day: number, v: Lessons.Verdict)
	due = { day = day, v = v }
end

-- ready: eyes open, on your feet, and nothing else in front of them
function Paper.step(dt: number, ready: boolean)
	clock += dt
	local d = due
	if d and ready then
		due = nil
		write(d.day, d.v)
	end
	local p = card
	if not p then
		return
	end
	local t = clock - came
	if leaving < 0 and (t > STAYS or (Hud.pressing and t > 5)) then
		away()
	end
	local out = if leaving >= 0 then math.clamp((clock - leaving) / 0.3, 0, 1) else 1 - math.clamp(t / 0.45, 0, 1)
	out = if leaving >= 0 then out * out else out ^ 3
	local left = if Input.device == "touch" then (if Settings.coverScreen then 68 else LEFT) else 14
	p.Position = UDim2.new(0, left - (WIDE + left + 20) * out, 0, if Settings.coverScreen then 16 else 12)
	if size then
		-- on a small screen there's only so much between one thumb and the other
		local paperW = Hud.paper().AbsoluteSize.X / Hud.unit()
		local paperH = Hud.paper().AbsoluteSize.Y / Hud.unit()
		local wScale = (paperW - left - (if Settings.coverScreen then 110 else 150)) / WIDE
		local s = if Settings.coverScreen then math.min(wScale, (paperH - 36) / math.max(high, 1)) else wScale
		size.Scale = math.clamp(s, if Settings.coverScreen then 0.62 else 0.78, 1)
	end
	Hud.reading = leaving < 0 and not Hud.menu
	if mark and not stamped and t > 1.1 then
		stamped = true
		mark.Visible = true
		Ear.play("Stamp", nil, { vol = 0.8 })
	end
	if mark and stamped then
		local k = math.clamp((t - 1.1) / 0.1, 0, 1)
		mark.Size = UDim2.fromOffset(80 + 30 * (1 - k), 23 + 9 * (1 - k))
	end
	p.Visible = Hud.menu ~= true
	if leaving >= 0 and out >= 1 then
		p:Destroy()
		card, mark = nil, nil
	end
end

return Paper
