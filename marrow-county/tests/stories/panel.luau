-- The test panel, every page of it: nothing on it is under anything else, or off the side where a thumb can't get at it, and
-- each thing that's on or off goes on and off again. (+1 POINT was once drawn over the top of the switch that turned him on, and
-- pressing the switch by its name went on working.)
return function(P)
	local e = P.e
	local Brain, Director = P.server("Brain"), P.server("Director")
	local bad = 0
	local function want(ok, ...) if not ok then bad += 1 P.say("WRONG:", ...) end return ok end
	Director.calm = true
	for _, w in Brain.all do Brain.remove(w) end
	P.run(0.5)
	e.player.Chatted:Fire("/command") P.run(0.6)
	local gui = e.player.PlayerGui.Command
	local function shown(d) local o = d while o and not o:IsA("ScreenGui") do if o:IsA("GuiObject") and not o.Visible then return false end o = o.Parent end return true end
	local function look(tab)
		local n = 0
		for _, sheet in gui:GetDescendants() do
			if sheet:IsA("ScrollingFrame") and shown(sheet) then
				local list = {}
				for _, d in sheet:GetChildren() do if d:IsA("GuiButton") and d.Visible then table.insert(list, d) end end
				local a0, s0 = sheet.AbsolutePosition, sheet.AbsoluteSize
				local long = 0
				for i, d in list do
					n += 1
					local a, s = d.AbsolutePosition, d.AbsoluteSize
					want(a.X >= a0.X - 1 and a.X + s.X <= a0.X + s0.X + 1, tab, d.Text, "goes off the side")
					long = math.max(long, d.Position.Y.Offset + d.Size.Y.Offset)
					for j = 1, i - 1 do
						local b, t = list[j].AbsolutePosition, list[j].AbsoluteSize
						want(math.min(a.X + s.X, b.X + t.X) - math.max(a.X, b.X) < 1.5 or math.min(a.Y + s.Y, b.Y + t.Y) - math.max(a.Y, b.Y) < 1.5, tab .. ":", d.Text, "is over", list[j].Text)
					end
				end
				want(sheet.CanvasSize.Y.Offset >= long - 1, tab, "can't be scrolled to the end of:", sheet.CanvasSize.Y.Offset, long)
			end
		end
		P.say(tab, n, "to press")
		want(n > 3 or tab == "TESTERS", tab, "has hardly anything on it")
	end
	for _, tab in { "SPAWN", "YOU", "WORLD", "SEE", "TESTERS" } do
		if want(P.press(tab), "no", tab) then P.run(0.4) look(tab) P.shot(tab) end
	end
	-- and the one that started it
	P.press("YOU") P.run(0.3)
	local Paths, PathsS = P.client("Paths"), P.server("Paths")
	local me = P.server("People").all[e.player]
	want(P.press("PLAY AS THE SAWYER"), "no switch") P.run(0.5)
	want(Paths.on and PathsS.on(me) ~= nil, "turned on, and he isn't")
	P.press("PLAY AS THE SAWYER") P.run(0.5)
	want(not Paths.on and PathsS.on(me) == nil, "turned off, and he still is")
	want(P.press("+1 POINT"), "no point") P.run(0.5)
	want(Paths.on and PathsS.of[e.player].known.extra == 1, "a point, and he isn't on, or hasn't got it")
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
