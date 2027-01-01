-- What goes wrong with fingers and doesn't with keys.
--   PART=glass   something else speaks up while you're walking with a thumb; a button let go of and pressed again inside a
--                slow frame; one finger on a button and another looking round; menus coming up under all of that
--   PART=screen  nothing you can press is over anything else you can press, or over words, whatever you're doing (VIEW=)
local roblox = require("@lune/roblox")
return function(P)
	local e, V = P.e, P.V
	local Body, Hands, Touch, Input, Hud, Watch = P.client("Body"), P.client("Hands"), P.client("Touch"), P.client("Input"), P.client("Hud"), P.client("Watch")
	local People, Brain, Director = P.server("People"), P.server("Brain"), P.server("Director")
	local me = People.all[e.player]
	local E = roblox.Enum
	local bad = 0
	local function want(ok, ...) if not ok then bad += 1 P.say("WRONG:", ...) end end
	Director.calm = true
	for _, w in Brain.all do Brain.remove(w) end
	P.run(1)
	local pg = e.player.PlayerGui
	local gui = pg.Touch
	local function at(name) local f = gui[name] return f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2 end

	if require("@lune/process").env.PART == "glass" then
		local L, R, R2 = P.finger(1), P.finger(2), P.finger(3)
		local function start() P.put(0, 120) P.face(V.new(0, Body.cf.Position.Y, 60)) P.run(0.3) end
		-- walking, and then a key gets leant on or a stick drifts. It was full speed ahead for good, after that
		local K, T = E.KeyCode, E.UserInputType
		local function stick(x) e:fire("UserInputService", "InputChanged", { UserInputType = T.Gamepad1, KeyCode = K.Thumbstick2, Position = V.new(x, 0, 0), Delta = V.zero }, false) end
		for name, f in {
			["a key"] = function() e:key("F", true) P.run(0.1) e:key("F", false) end,
			["a stick that drifts"] = function() stick(0.3) P.run(0.1) stick(0) end,
			["a click"] = function() e:button(2, true) P.run(0.1) e:button(2, false) end,
		} do
			start()
			P.down(L, 150, 280) P.run(0.1) P.move(L, 150, 220) P.run(8)
			f() P.run(0.5)
			local still = Body.speed
			want(still > 5, name, "stopped you walking, and your thumb's still there")
			want(Input.device == "touch", name, "took the screen away from under your thumb")
			P.up(L) P.run(1.2)
			P.say(string.format("%s: walking on at %.1f with the thumb down, and %.1f with it off", name, still, Body.speed))
			want(Body.speed < 1, "you're still walking, and nobody's touching anything, after", name)
			P.down(L, 150, 280) P.run(0.1) P.up(L) P.run(0.4)
		end
		-- (and once there's no thumbs about, they can have it)
		P.run(8) e:key("F", true) P.run(0.1) e:key("F", false) P.run(0.2)
		want(Input.device == "keys", "the keyboard can't have the screen when there's nobody touching it")
		P.down(L, 150, 280) P.run(0.1) P.up(L) P.run(0.4)
		-- up and down again before the game's looked
		start()
		local x, y = at("use")
		P.down(R, x, y) P.run(0.3)
		P.up(R) P.down(R, x, y) P.run(0.1)
		want(Input.down.use, "let go and pressed again in one slow frame, and there's nobody pressing it")
		P.up(R) P.run(0.1)
		want(not Input.down.use, "and then it won't let go")
		P.run(1.2)
		local tapped = 0
		P.down(R, x, y) P.up(R) P.run(0.2, function() if Input.pressed.use then tapped += 1 end end)
		want(not Input.down.use, "down and up inside one frame, and it's stuck down")
		P.run(1.2)
		-- one on a button, and one to look with
		local function turned(f) local was = Body.yaw f() return math.deg(was - Body.yaw) end
		x, y = at("crouch")
		P.down(R, x, y) P.run(0.2)
		P.down(R2, 560, 150)
		local a = turned(function() for i = 1, 10 do P.move(R2, 560 + i * 8, 150) P.run(1 / 30) end end)
		P.up(R2) P.run(0.1)
		local b = turned(function() for i = 1, 10 do P.move(R, x - i * 4, y) P.run(1 / 30) end end)
		P.up(R) P.run(0.5)
		P.say(string.format("one finger on CROUCH: another turned you %.0f, and when that went the first turned you %.0f", a, b))
		want(a > 15, "a second finger can't look round")
		want(b < -7, "and the first can't have it back")
		x, y = at("crouch") P.down(R, x, y) P.run(0.05) P.up(R) P.run(0.5)
		-- a menu, with a thumb still walking
		start()
		P.down(L, 150, 280) P.run(0.1) P.move(L, 150, 220) P.run(1)
		P.press("≡") P.run(0.5)
		want(Hud.menu and Body.speed < 1, "still walking, under a menu", Body.speed)
		P.press("BACK") P.run(0.8)
		want(Body.speed > 5, "the menu's gone, and it doesn't know your thumb's still there")
		P.up(L) P.run(0.8)
		want(Body.speed < 1, "and now it won't stop")
		-- a menu, with something drawn back
		me.slots = { { name = "crowbar", wear = 1 } } me.hand = 1 People.sendBag(me) P.run(1)
		x, y = at("use")
		P.down(R, x, y) P.run(0.4)
		want(Hands.swing and Hands.swing.phase == "wind", "nothing's drawn back")
		P.press("≡") P.run(0.3) P.up(R) P.run(0.2) P.press("BACK") P.run(0.6)
		want(Hands.swing == nil, "the menu's gone, and it's still over your shoulder")
		P.down(R, x, y) P.run(0.1) P.up(R) P.run(0.1)
		want(Hands.swing ~= nil, "and it won't swing")
		P.run(1.2)
		-- and what's underneath a menu isn't there to be pressed
		local spots = {}
		for _, n in { "use", "crouch", "breath", "light", "watch" } do local px, py = at(n) spots[n] = { px, py } end
		P.press("≡") P.run(0.4)
		for n, p in spots do
			P.down(R, p[1], p[2]) P.run(0.1)
			want(not Input.down[n], n, "was pressed, through a menu")
			P.up(R) P.run(0.1)
		end
		P.press("BACK") P.run(0.4)
		want(not Body.held and not Body.crouched, "holding your breath, or crouched, for nothing")
		P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
		return
	end

	-- Everything there is to press, and every word there is, as boxes and rounds
	local V2 = roblox.Vector2
	local function there(g)
		while g and not g:IsA("ScreenGui") do if not g.Visible then return false end g = g.Parent end
		return g ~= nil and g.Enabled
	end
	local function chip(g)
		while g and not g:IsA("ScreenGui") do if string.find(g.Name, "ToolChip") then return true end g = g.Parent end
		return false
	end
	local function box(g)
		local p, s = g.AbsolutePosition, g.AbsoluteSize
		if g:IsA("TextLabel") then
			local size = math.min(g.TextSize, s.Y)
			local long = #g.Text * size * 0.5
			local w, h = math.min(s.X, long), math.min(s.Y, math.max(1, math.ceil(long / math.max(s.X, 1))) * size * 1.1)
			local x = if g.TextXAlignment.Name == "Left" then 0 elseif g.TextXAlignment.Name == "Right" then s.X - w else (s.X - w) / 2
			local y = if g.TextYAlignment.Name == "Top" then 0 elseif g.TextYAlignment.Name == "Bottom" then s.Y - h else (s.Y - h) / 2
			return p + V2.new(x, y), V2.new(w, h)
		end
		return p, s
	end
	local said = {}
	local function look(when)
		local function wrong(what) if not said[what] then said[what] = true want(false, when .. ":", what) end end
		local rounds, flats = {}, {}
		for _, n in { "use", "context", "shove", "climb", "crouch", "breath", "light", "watch" } do
			local f = gui[n]
			if Input.device == "touch" and there(f) then table.insert(rounds, { n = n, c = f.AbsolutePosition + f.AbsoluteSize / 2, r = f.AbsoluteSize.X / 2 }) end
		end
		for _, sg in pg:GetChildren() do
			if sg:IsA("ScreenGui") and sg.Name ~= "Touch" and sg.Enabled then
				for _, g in sg:GetDescendants() do
					-- (nothing here sets out a row, so your tools are all at the near end of it. Their row's looked at below)
					if (g:IsA("TextButton") or (g:IsA("TextLabel") and g.Text ~= "" and g.TextTransparency < 0.7)) and not chip(g) and there(g) then
						local p, s = box(g)
						table.insert(flats, { g = g, n = if g:IsA("TextButton") then g.Name else "'" .. string.sub(g.Text, 1, 24) .. "'", p = p, s = s, b = g:IsA("TextButton") })
					end
				end
			end
		end
		for i, a in rounds do
			if a.c.X - a.r < -1 or a.c.Y - a.r < -1 or a.c.X + a.r > e.view.X + 1 or a.c.Y + a.r > e.view.Y + 1 then wrong(a.n .. " is off the edge") end
			for j = i + 1, #rounds do if (a.c - rounds[j].c).Magnitude < a.r + rounds[j].r then wrong(a.n .. " is on " .. rounds[j].n) end end
			for _, b in flats do
				local near = V2.new(math.clamp(a.c.X, b.p.X, b.p.X + b.s.X), math.clamp(a.c.Y, b.p.Y, b.p.Y + b.s.Y))
				if (near - a.c).Magnitude < a.r - 1 then wrong(a.n .. " is on " .. b.n) end
			end
		end
		for _, a in flats do
			for _, b in flats do
				if a.b and a ~= b and not a.g:IsDescendantOf(b.g) and not b.g:IsDescendantOf(a.g)
					and math.min(a.p.X + a.s.X, b.p.X + b.s.X) - math.max(a.p.X, b.p.X) > 2 and math.min(a.p.Y + a.s.Y, b.p.Y + b.s.Y) - math.max(a.p.Y, b.p.Y) > 2 then
					wrong(a.n .. " is on " .. b.n)
				end
			end
		end
		P.shot(when)
	end
	me.slots = { { name = "crowbar", wear = 1 }, { name = "sledge", wear = 0.6 }, { name = "hatchet", wear = 0.2 }, { name = "gun38", wear = 1 } }
	me.counts.tape, me.counts.food, me.counts.water, me.counts.ammo38 = 2, 1, 2, 12
	me.hand = 1
	People.sendBag(me)
	P.put(4, 300) P.face(V.new(4, Body.cf.Position.Y, 280)) P.run(1.2)
	Hud.showBag(3) P.run(0.5)
	look("walking about")
	local w = Brain.spawn("fresh", "fresh_denim", Body.feet + V.new(0, 0, -5), V.new(0, 0, 1), "stagger")
	w.prey, w.sure, w.seen, w.burst = e.player, 1, 0, 99
	P.run(0.5)
	look("one in front of you")
	Brain.remove(w)
	P.server("Openings").swing(P.server("Openings").by[101], 0, 1)
	P.put(1.5, 10) P.face(P.client("Doors").by[101].at.Position + V.new(0, 4.4, 0)) P.run(1.2)
	Hud.say("County emergency band. If you can hear this, stay off the road and keep your doors shut.", 6) P.run(1)
	look("at a door, with the radio on")
	Watch.press() P.run(1.2)
	look("looking at your watch")
	-- your pack opens from the front of your tools, and they're set out from the middle of their row
	local pack, row, wide, n = pg:FindFirstChild("PackButton", true), nil, 0, 0
	want(pack, "nothing to open your pack with")
	for i = 1, 4 do
		local c = pg:FindFirstChild("ToolChip" .. i, true)
		if c then row = c.Parent wide += c.AbsoluteSize.X n += 1 end
	end
	if pack and row then
		local k = row.AbsoluteSize.X / row.Size.X.Offset
		local first = row.AbsolutePosition.X + row.AbsoluteSize.X / 2 - (wide + (n - 1) * 6 * k) / 2
		local right = pack.AbsolutePosition.X + pack.AbsoluteSize.X
		P.say(string.format("PACK is %.0f to %.0f, and your %d tools start at %.0f", pack.AbsolutePosition.X, right, n, first))
		want(right <= first, "PACK is on your tools")
		want(pack.AbsolutePosition.X >= 0, "PACK is off the edge")
	end
	Watch.press() P.run(0.8)
	me.hand = 4 People.sendBag(me) P.put(4, 300) P.face(V.new(4, Body.cf.Position.Y, 280)) P.run(1.5)
	look("a gun")
	-- and somebody who's on a path (shared/Paths): what they can do's along the bottom, and how hard it's been worked
	local PathsS = P.server("Paths")
	PathsS.may = function() return true end
	PathsS.turn(e.player, "sawyer", true) PathsS.given(e.player, "all") P.run(1)
	Hud.showBag(3) P.run(0.3)
	look("on a path")
	P.client("Sawyer").hot, PathsS.of[e.player].hot = 0.9, 0.9 P.run(0.2)
	look("on a path, and hot")
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
