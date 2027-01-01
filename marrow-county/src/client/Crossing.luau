--!strict
-- What you see of going from one server to another: the fog comes in over everything, and it's still there when you get where
-- you're going, until there's somewhere to be. What's over your eyes at each end is the same picture (src/first puts it up again
-- at the far end, before anything else is running). Then what came with you, counted.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared:WaitForChild("Items"))
local Ear = require(script.Parent.Ear)
local Hud = require(script.Parent.Hud)
local Settings = require(script.Parent.Settings)
local Sky = require(script.Parent.Sky)
local Title = require(script.Parent.Title)

local ME = Players.LocalPlayer
local PALE, DARK = Color3.fromRGB(176, 182, 182), Color3.fromRGB(24, 29, 33)
local make, text = Hud.kit.make, Hud.kit.text
local NAME = "InTheFog"

local Crossing = {
	thick = 0, -- how much of it's over your eyes, 0 to 1
}
local gui: ScreenGui?
local want, secs, since = 0, 1, 0
local told = false -- the other end's said you're in

-- day or night, it's the colour it would be out there
local function colour(): Color3
	local h = Sky.hour
	local light = math.clamp(math.min((h - 5.5) / 2, (20 - h) / 2), 0, 1)
	return DARK:Lerp(PALE, light)
end

local function build(): ScreenGui
	local c = colour()
	local light = (c.R + c.G + c.B) / 3 > 0.4
	local g = make("ScreenGui", nil :: any, { Name = NAME, ResetOnSpawn = false, DisplayOrder = 900, ScreenInsets = Enum.ScreenInsets.None, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }) :: ScreenGui
	local back = make("Frame", g, { Name = "Back", Size = UDim2.fromScale(1, 1), BackgroundColor3 = c, BorderSizePixel = 0 })
	for i = 1, 3 do
		-- banks of it, going across at their own pace
		local b = make("Frame", back, { Name = "Bank" .. i, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.25 + i * 0.17), Size = UDim2.fromScale(1.5, 0.5), Rotation = i * 5 - 10, BackgroundColor3 = c:Lerp(if i == 2 then Color3.new(0, 0, 0) else Color3.new(1, 1, 1), 0.16), BorderSizePixel = 0 })
		make("UIGradient", b, { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 1) }) })
	end
	local ink = if light then Color3.fromRGB(44, 50, 52) else Color3.fromRGB(190, 194, 188)
	local u = math.max(1, Hud.unit())
	text(back, 34 * u, Hud.CHALK, { Name = "Words", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -12 * u), Size = UDim2.new(1, -40, 0, 44 * u), Text = "INTO THE FOG", TextColor3 = ink, TextStrokeTransparency = 1, ZIndex = 4 })
	text(back, 17 * u, Hud.kit.ROAD, { Name = "Line", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 24 * u), Size = UDim2.new(1, -60, 0, 44 * u), Text = "Keep her pointing the way she's pointing.", TextWrapped = true, TextColor3 = ink, TextStrokeTransparency = 1, ZIndex = 4 })
	return g
end

local function show(g: ScreenGui, k: number)
	local back = g:FindFirstChild("Back") :: Frame?
	if not back then
		return
	end
	back.BackgroundTransparency = 1 - k
	for _, x in back:GetChildren() do
		if x:IsA("TextLabel") then
			x.TextTransparency = 1 - math.clamp(k * 2 - 1, 0, 1)
		elseif x:IsA("Frame") then
			x.BackgroundTransparency = 1 - k
			local i = tonumber(string.sub(x.Name, 5)) or 1
			if Settings.motion > 0 then
				x.Position = UDim2.fromScale(0.5 + 0.2 * math.sin(os.clock() * (0.09 + i * 0.04) + i * 2), x.Position.Y.Scale)
			end
		end
	end
	g.Enabled = k > 0.002
end

local function lift(over: number)
	want, secs = 0, over
end

-- It's coming in
function Crossing.off()
	local g = gui or build()
	gui = g
	g.Parent = ME:WaitForChild("PlayerGui")
	want, secs, since, told = 1, 1.3, os.clock(), false
	Hud.shut()
	Ear.play("BuoyBell", nil, { vol = 0.5, pitch = 0.8, dry = true }) -- (the last there is of the bay)
	local carried = build()
	show(carried, 1)
	carried.Parent = ReplicatedStorage
	pcall(function()
		(TeleportService :: any):SetTeleportGui(carried)
	end)
end

-- and it isn't letting you through
function Crossing.back(why: string)
	lift(1.6)
	Hud.hint(
		if why == "stay" then "There's no getting back to the server you came from. You're in a new one, and it's all here: carry on, or leave and come in again."
			else "The fog's put you back where you were. Roblox wouldn't open the way. Nothing's lost: try it again in a minute.", 9, true)
end

-- "plank 2", said properly
local function called(what: string): string
	local name, n = string.match(what, "^(.-) (%d+)$")
	local item = name and Items.all[name]
	return if item and n then string.lower(item.label) .. " " .. n else what
end

local function seconds(x: any): string
	local n = if type(x) == "number" then math.round(x) else 0
	return if n > 1 then n .. " seconds" else "no time at all"
end

local function missing(list: { string }): string
	if #list == 0 then
		return "Everything you had is here"
	end
	local out = {}
	for i, x in list do
		if i <= 4 then
			table.insert(out, called(x))
		end
	end
	return "MISSING: " .. table.concat(out, ", ") .. (if #list > 4 then " and more" else "")
end

-- You're through. x: how long it took, what came with you
function Crossing.there(x: any)
	told = true
	lift(2.2)
	if not x.test then
		Hud.hint(if #x.missing > 0 then "It isn't the sea any more: there are banks. " .. missing(x.missing) .. "." else "It isn't the sea any more. There are banks, and trees, and it's running against you.", 8, true)
		return
	end
	local g = make("ScreenGui", ME:WaitForChild("PlayerGui"), { Name = "OtherSide", ResetOnSpawn = false, DisplayOrder = 30, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }) :: ScreenGui
	local f = make("Frame", g, { Name = "Card", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 52), Size = UDim2.fromOffset(330, 104), BackgroundColor3 = Hud.kit.BLACK, BackgroundTransparency = 0.12, BorderSizePixel = 0 })
	make("UICorner", f, { CornerRadius = UDim.new(0, 6) })
	make("UIScale", f, { Scale = math.clamp(Hud.unit(), 0.9, 1.5) })
	text(f, 22, Hud.CHALK, { Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -32, 0, 28), Text = "THE OTHER SIDE", TextColor3 = Hud.kit.PAINT, TextXAlignment = Enum.TextXAlignment.Left })
	local t = text(f, 15, Hud.kit.ROAD, { Name = "Said", Position = UDim2.fromOffset(16, 38), Size = UDim2.new(1, -32, 1, -46), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
	local from = os.clock()
	task.spawn(function()
		while g.Parent do
			local left = math.max(0, 9 - math.floor(os.clock() - from))
			t.Text = string.format("This is a different server. It took %s. %s: %d things. %s", seconds(x.took[1]), missing(x.missing), x.things or 0, if left > 0 then "Going back in " .. left .. "." else "Going back.")
			if want == 1 or os.clock() - from > 40 then
				break
			end
			task.wait(0.2)
		end
		g:Destroy()
	end)
end

function Crossing.home(x: any)
	told = true
	lift(2.2)
	if not x.test then
		Hud.hint(if #x.missing > 0 then "There's the buoy, and the light on the Point. " .. missing(x.missing) .. "." else "There's the buoy, and the light on the Point. You're home.", 8, true)
		return
	end
	local p = Hud.kit.sheet("Crossing", "There and back", 236)
	local good = #x.missing == 0
	text(p, 22, Hud.CHALK, { Position = UDim2.fromOffset(24, 62), Size = UDim2.new(1, -48, 0, 30), Text = if good then "IT WORKS" else "SOMETHING WENT ASTRAY", TextColor3 = if good then Hud.kit.PAINT else Hud.kit.RUST, TextXAlignment = Enum.TextXAlignment.Left })
	text(p, 17, Hud.kit.ROAD, {
		Name = "Said", Position = UDim2.fromOffset(24, 98), Size = UDim2.new(1, -48, 1, -112), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		Text = string.format("Out: %s. Back: %s.\n%s: %d things.\n%s\nIt's all been written down, so there's nothing to copy out.", seconds(x.took[1]), seconds(x.took[2]), missing(x.missing), x.things or 0, if x.same then "This is the server you started from." else "This is a new server. The one you started from had shut."),
	})
end

function Crossing.heard(what: string, x: any)
	if what == "off" then
		Crossing.off()
	elseif what == "back" then
		Crossing.back(x)
	elseif what == "there" then
		Crossing.there(x)
	elseif what == "home" then
		Crossing.home(x)
	end
end

-- Whoever's come through it opens their eyes in it
function Crossing.start()
	local home = ME:WaitForChild("PlayerGui")
	local g = home:FindFirstChild(NAME)
	if g and g:IsA("ScreenGui") then
		gui = g
		Crossing.thick, want, since = 1, 1, os.clock()
		show(g, 1)
	end
	RunService.Heartbeat:Connect(function(dt: number)
		local on = gui
		if not on then
			return
		end
		Crossing.thick += math.clamp(want - Crossing.thick, -dt / secs, dt / secs)
		show(on, Crossing.thick)
		if want == 1 then
			-- (never for good: if nobody's said anything, or there's a question being asked behind it, it goes)
			local up = os.clock() - since
			if Title.asking or up > 100 or (not told and up > 12 and ME:GetAttribute("In") and g) then
				lift(1)
			end
		elseif Crossing.thick <= 0 then
			on:Destroy()
			gui, g = nil, nil
		end
	end)
end

return Crossing
