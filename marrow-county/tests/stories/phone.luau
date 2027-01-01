-- Everything that's ever up at once, on a small screen: nothing off the edge of it, and no button under anything else you read
-- or press. VIEW=474x419 TOUCH=1, unless you say. COVER=1: with that setting on. DUMP=1: and where everything is
return function(P)
	local process = require("@lune/process")
	local e, V = P.e, P.V
	local People, Director, Brain = P.server("People"), P.server("Director"), P.server("Brain")
	local Hud, Body, Watch = P.client("Hud"), P.client("Body"), P.client("Watch")
	local me = People.all[e.player]
	Director.calm = true
	P.client("Settings").coverScreen = process.env.COVER ~= nil
	for _, w in Brain.all do Brain.remove(w) end
	local bad = 0
	local function want(ok, what) if not ok then bad += 1 P.say("WRONG:", what) end end
	local W, H = nil, nil
	local function shown(d)
		local p = d
		while p and not p:IsA("ScreenGui") do if p:IsA("GuiObject") and not p.Visible then return false end p = p.Parent end
		return p ~= nil and p.Enabled
	end
	-- a thumb on one of the round ones
	local R, round = P.finger(2), e.player.PlayerGui.Touch
	local function thumb(name)
		local f = round[name]
		P.down(R, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2) P.run(0.08) P.up(R) P.run(0.05)
	end
	-- (nothing in these checks sets out a row, so here's where everything in one would be)
	local function row(d)
		local list = d.Parent and d.Parent:FindFirstChildOfClass("UIListLayout")
		if not list or list.FillDirection.Name ~= "Horizontal" then return nil end
		local all, wide, gap = {}, 0, list.Padding.Offset * d.AbsoluteSize.X / math.max(1, d.Size.X.Offset)
		for _, x in d.Parent:GetChildren() do if x:IsA("GuiObject") and x.Visible then table.insert(all, x) wide += x.AbsoluteSize.X end end
		table.sort(all, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
		local p, s = d.Parent.AbsolutePosition.X, d.Parent.AbsoluteSize.X
		local at = p + s / 2 - (wide + gap * (#all - 1)) / 2
		for _, x in all do
			if x == d then return at end
			at += x.AbsoluteSize.X + gap
		end
		return nil
	end
	local function look(what)
		local all = {}
		for _, g in e.player.PlayerGui:GetChildren() do
			if not g:IsA("ScreenGui") or not g.Enabled then continue end
			for _, d in g:GetDescendants() do
				local button = d:IsA("TextButton") or g.Name == "Touch" and d:IsA("Frame") and d.Parent == g and d:FindFirstChildOfClass("TextLabel") ~= nil
				local words = d:IsA("TextLabel") and string.find(d.Text, "%w") ~= nil and not d:FindFirstAncestor("Marks") and d.TextTransparency < 0.9 and not (d.Parent:IsA("TextButton") or g.Name == "Touch")
				if (button or words) and shown(d) then
					local p, s = d.AbsolutePosition, d.AbsoluteSize
					local left = row(d) or p.X
					local x0, x1, y0, y1 = left, left + s.X, p.Y, p.Y + s.Y
					if words and not d.TextWrapped and not d.TextScaled then
						-- (the box may be a good deal wider than what's written in it)
						local wide = math.min(s.X, #d.Text * d.TextSize * 0.5)
						if d.TextXAlignment.Name == "Center" then x0, x1 = (x0 + x1) / 2 - wide / 2, (x0 + x1) / 2 + wide / 2 elseif d.TextXAlignment.Name == "Right" then x0 = x1 - wide else x1 = x0 + wide end
					end
					table.insert(all, { d = d, button = button, name = g.Name .. "." .. d.Name .. " '" .. string.gsub(string.sub(if d:IsA("Frame") then d:FindFirstChildOfClass("TextLabel").Text else d.Text, 1, 26), "\n", "/") .. "'", x0 = x0, x1 = x1, y0 = y0, y1 = y1 })
				end
			end
		end
		if process.env.DUMP then print("-- " .. what) for _, a in all do print(string.format("   %4.0f-%4.0f %4.0f-%4.0f %s", a.x0, a.x1, a.y0, a.y1, a.name)) end end
		for i, a in all do
			if a.button and a.x1 > a.x0 then
				if a.x0 < -1 or a.y0 < -1 or a.x1 > W + 1 or a.y1 > H + 1 then bad += 1 P.say("WRONG", what .. ": off the edge:", a.name, string.format("%.0f to %.0f, %.0f to %.0f", a.x0, a.x1, a.y0, a.y1)) end
				for j, b in all do
					if (j > i or not b.button) and i ~= j and not a.d:IsDescendantOf(b.d) and not b.d:IsDescendantOf(a.d) then
						local x, y = math.min(a.x1, b.x1) - math.max(a.x0, b.x0), math.min(a.y1, b.y1) - math.max(a.y0, b.y0)
						if x > 3 and y > 3 then bad += 1 P.say("WRONG", what .. ":", a.name, "is over", b.name, string.format("by %.0f x %.0f", x, y)) end
					end
				end
			end
		end
	end
	local view = string.split(process.env.VIEW or "1280x720", "x")
	W, H = tonumber(view[1]), tonumber(view[2])
	local four = { "crowbar", "sledge", "hatchet", "gun38" }
	local function pack(n, left)
		me.slots = {}
		for i = 1, n do me.slots[i] = People.tool(four[i], 1) end
		if left then me.slots[4].mate = People.tool("gun38", 1) end
		me.hand = 1
		for name, k in { tape = 2, food = 1, water = 2, plank = 6, nails = 40, rags = 3, metal = 4, wire = 2, round38 = 12 } do me.counts[name] = k end
		People.sendBag(me) P.run(0.6)
	end
	for _, n in { 1, 4 } do
		pack(n) look(n .. " of them") P.shot(n .. " of them")
		thumb("watch") P.run(1.2) want(Watch.up, "WATCH didn't lift your wrist") look(n .. " of them and your wrist up") P.shot(n .. " and your wrist up")
		thumb("watch") P.run(1)
	end
	-- six, so that there's the one that turns them over as well
	pack(4) for i, n in { "wrench", "bat" } do me.slots[4 + i] = People.tool(n, 1) end People.sendBag(me) P.run(0.6)
	look("six of them") thumb("watch") P.run(1.2) look("six of them and your wrist up") P.shot("six and your wrist up") thumb("watch") P.run(1)
	Hud.say("County emergency band. If you can hear this, stay off the road and keep your doors shut.", 6) P.run(3.4)
	look("the radio") P.shot("the radio")
	thumb("watch") P.run(1.2) look("the radio and your wrist up") P.shot("the radio and your wrist up")
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
