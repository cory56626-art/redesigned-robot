--!strict
-- What's the matter with you, and what it does to you besides. When something starts to matter, or gets bad, your watch
-- chirps and there's a word beside it for as long as it takes to read. After that you'll have to look at the watch.
local Body = require(script.Parent.Body)
local Breath = require(script.Parent.Breath)
local Ear = require(script.Parent.Ear)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Hud = require(script.Parent.Hud)
local Input = require(script.Parent.Input)
local Touch = require(script.Parent.Touch)
local Watch = require(script.Parent.Watch)

local Need = {}

local PAINT, RUST, BLACK = Color3.fromRGB(206, 198, 172), Color3.fromRGB(214, 104, 62), Color3.fromRGB(9, 10, 11)
local ROAD = Font.new("rbxasset://fonts/families/HighwayGothic.json")
local TALL = 21 -- a line of it
local FRESH = 5.5 -- seconds a word stays up

-- each trouble: how bad it is just now, from 0; the word for it past the first mark, and past the second
type Trouble = { mild: string, bad: string, at: number, worse: number, get: () -> number }
local TROUBLES: { Trouble } = {
	{ mild = "BLEEDING", bad = "BLEEDING FAST", at = 0.05, worse = 0.8, get = function() return Body.bleed end },
	{ mild = "THIRSTY", bad = "PARCHED", at = 0.65, worse = 0.85, get = function() return 1 - Body.water_ end },
	{ mild = "HUNGRY", bad = "STARVING", at = 0.65, worse = 0.85, get = function() return 1 - Body.food end },
	{ mild = "COLD", bad = "FREEZING", at = 0.4, worse = 0.75, get = function() return Body.cold end },
	{ mild = "BAD ANKLE", bad = "BAD ANKLE", at = 0.3, worse = 9, get = function() return Body.ankle end },
	{ mild = "BAD ARM", bad = "BAD ARM", at = 0.3, worse = 9, get = function() return Body.arm end },
	{ mild = "STIFF HANDS", bad = "SETTING", at = 0.14, worse = 0.8, get = function() return Body.set end },
}
type Line = { label: TextLabel, how: number, since: number, alpha: number, y: number }
local lines: { Line } = {}
local clock, coughIn = 0, 12
local column: Frame? = nil

function Need.start()
	local page = Hud.paper()
	local f = Instance.new("Frame")
	f.Name = "Need"
	f.BackgroundTransparency = 1
	f.Position, f.Size = UDim2.fromOffset(14, 88), UDim2.fromOffset(170, TALL * #TROUBLES)
	f.Parent = page
	column = f
	for i, _ in TROUBLES do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.BorderSizePixel = 0
		t.Size = UDim2.new(1, 0, 0, TALL)
		t.FontFace = ROAD
		t.TextSize = 17
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.TextColor3, t.TextStrokeColor3 = PAINT, BLACK
		t.TextTransparency, t.TextStrokeTransparency = 1, 1
		t.Text = ""
		t.Visible = false
		t.Parent = f
		lines[i] = { label = t, how = 0, since = 0, alpha = 0, y = 0 }
	end
end

local function words(dt: number)
	local shown = Body.alive and not Body.fallen and not Hud.menu
	local y, ping = 0, 0
	for i, x in TROUBLES do
		local l = lines[i]
		local much = x.get()
		-- (a bit of give, so a word doesn't come and go on the line)
		local how = if much > x.worse or (l.how == 2 and much > x.worse - 0.05) then 2 elseif much > x.at or (l.how >= 1 and much > x.at - 0.05) then 1 else 0
		if how ~= l.how then
			if how > l.how then
				l.since = clock
				Watch.chirp(how == 2)
			end
			l.how = how
			if how > 0 then
				l.label.Text = if how == 2 then x.bad else x.mild
			end
		end
		local old = clock - l.since
		local want = if not shown or l.how == 0 or old > FRESH then 0 elseif l.how == 2 then 0.8 + 0.2 * math.sin(clock * 5) else 1
		ping = math.max(ping, want)
		l.alpha += (want - l.alpha) * math.min(1, dt * (if want == 0 or old < 1 then 6 else 2))
		if l.alpha > 0.02 then
			l.y += (y - l.y) * (if l.label.Visible then math.min(1, dt * 10) else 1)
			l.label.Position = UDim2.fromOffset(0, l.y)
			l.label.TextColor3 = PAINT:Lerp(RUST, if l.how == 2 then 1 else 0)
			l.label.TextTransparency = 1 - 0.92 * l.alpha
			l.label.TextStrokeTransparency = 1 - 0.3 * l.alpha
			l.label.Visible = true
			y += TALL
		else
			l.label.Visible = false
		end
	end
	Touch.ping = ping
	local f = column
	if f then
		f.Visible = y > 0
		if y > 0 then
			-- beside the button, where there is one
			f.Position = if Input.device == "touch" then UDim2.new(0, 0.225 * Touch.span / Hud.unit(), 1, -0.75 * Touch.span / Hud.unit() - TALL / 2) else UDim2.fromOffset(14, 88)
		end
	end
end

-- A dry throat. It isn't loud, but it isn't up to you when
local function cough(dt: number)
	if Body.water_ > 0.22 or not Body.alive or Body.swimming then
		coughIn = math.max(coughIn, 8)
		return
	end
	coughIn -= dt
	if coughIn > 0 then
		return
	elseif Breath.holding then
		coughIn = 0.6 -- it'll wait for as long as you can
		return
	end
	coughIn = 22 + math.random() * 26
	local bad = math.clamp(1 - Body.water_ / 0.22, 0, 1)
	Ear.play("DryCough", nil, { vol = 0.75 + 0.25 * bad })
	Body.noise("cough", 52 + 5 * bad, 0.3)
	Body.jolt(-0.35 - 0.25 * bad, 0, 0.1)
	Haptics.play("step", 0.6)
	if Hands.free.L then
		-- into your fist, for what that's worth
		Hands.reach("L", "cough", function()
			local c = Body.cf
			return CFrame.new(c * Vector3.new(-0.08, -0.5, -0.62)) * c.Rotation * CFrame.fromMatrix(Vector3.zero, Vector3.new(0.05, 0.75, 0.65).Unit, Vector3.new(0.95, 0.2, -0.25).Unit)
		end, "fist", 0.16, 0.75)
	end
end

function Need.step(dt: number)
	clock += dt
	words(dt)
	cough(dt)
end

-- What's worth saying about it, given what's in your bag
function Need.tips(bag: { [string]: number }, quiet: boolean): { string }
	local out = {}
	if Body.water_ < 0.2 then
		table.insert(out, "parched")
	end
	if quiet then
		if Body.water_ < 0.35 then
			table.insert(out, if (bag.water or 0) > 0 then "thirsty" else "dry")
		end
		if Body.food < 0.35 then
			table.insert(out, if (bag.food or 0) > 0 then "hungry" else "unfed")
		end
		if Body.hp < 70 and Body.bleed <= 0 and math.min(Body.food, Body.water_) < 0.2 then
			table.insert(out, "empty")
		end
	end
	return out
end

return Need
