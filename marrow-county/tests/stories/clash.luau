-- one button wanting to be two things: boards and blows at a window, doors with something behind them. TOUCH=1: with thumbs
return function(P)
	local e, V = P.e, P.V
	local process = require("@lune/process")
	local THUMB = process.env.TOUCH ~= nil
	local Body, Hands, Interact, Doors, Herd = P.client("Body"), P.client("Hands"), P.client("Interact"), P.client("Doors"), P.client("Herd")
	local People, Openings, Brain, Director = P.server("People"), P.server("Openings"), P.server("Brain"), P.server("Director")
	local me = People.all[e.player]
	Director.calm = true
	me.bornAt = 1e9
	local right, wrong = 0, 0
	local function want(ok, what, more)
		if ok then right += 1 else wrong += 1 end
		P.say(if ok then "right:" else "WRONG:", what, more or "")
	end
	local function clean() for _, w in Brain.all do Brain.remove(w) end P.run(0.2) end
	local gui = e.player.PlayerGui.Touch
	local R = P.finger(2)
	local KEY = { context = "E", shove = "V", climb = "Space" }
	local function press(name, secs)
		if THUMB then
			local f = gui[name]
			want(f.Visible, name .. " is on the screen")
			P.down(R, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2) P.run(secs or 0.08) P.up(R) P.run(0.05)
		elseif name == "use" then
			e:button(1, true) P.run(secs or 0.08) e:button(1, false) P.run(0.05)
		else
			P.tap(KEY[name], secs or 0.08)
		end
	end
	local function says(name)
		if THUMB then
			return (string.gsub(gui[name]:FindFirstChildOfClass("TextLabel").Text, "\n", " "))
		elseif name == "context" then
			return if Interact.choice then Interact.choice.verb else ""
		elseif name == "climb" then
			return if Interact.vault then Interact.vault.verb else ""
		elseif name == "shove" then
			return if Interact.second then Interact.second.verb else "SHOVE"
		end
		return Interact.use or "SWING"
	end
	local function hold(tool, planks, nails)
		me.slots, me.hand = { { name = tool, wear = 1 } }, 1
		me.counts.plank, me.counts.nails = planks or 0, nails or 0
		People.sendBag(me)
		P.run(0.7)
	end
	local function one(x, z, kind, state)
		local o = Brain.spawn(kind or "resident", if kind == "fresh" then "fresh_denim" else "resident_logger", V.new(x, 13.6, z), V.new(0, 0, -1), "stagger")
		o.burst, o.mood, o.prey, o.sure = 99, "hunt", e.player, 1
		P.run(0.6)
		return o
	end
	clean()
	-- a window, with a hammer
	local win, s = Doors.by[105], Openings.by[105]
	hold("hammer", 6, 20)
	P.put(12.5, 11.4) P.face(win.at.Position + V.new(0, 5, 0)) P.run(0.6)
	want(says("context") == "BOARD", "at a window the small button boards", says("context"))
	want(says("use") ~= "BOARD", "and the big one doesn't", says("use"))
	P.shot("at a window")
	local o = one(12.5, 17.5)
	P.face(o.pos + V.new(0, 4.5, 0)) P.run(0.3)
	press("use", 0.3) P.run(0.6)
	want(Interact.boarding == nil and Doors.count(win) == 0, "one at the glass: a swing's a swing")
	P.face(win.at.Position + V.new(0, 5, 0)) P.run(0.3)
	press("context") P.run(0.7)
	want(Interact.boarding ~= nil, "and you can still board it in their face", says("use"))
	want(says("use") == "NAIL", "with a plank up, the big one's for the nails", says("use"))
	-- something gets in
	clean()
	local i = one(12.2, 8.3)
	i.burst = 99
	P.face(i.pos + V.new(0, 4.6, 0)) P.run(0.3)
	want(says("use") ~= "NAIL", "one in the room: it's for hitting again", says("use"))
	P.shot("one in the room")
	local hp = i.hp
	for _ = 1, 2 do
		press("use", 0.35)
		P.say("swing", Hands.swing and Hands.swing.phase, Hands.swing and Hands.swing.target, "at", i.pos, "you", me.pos, "near", Herd.near, i.state)
		P.run(0.7, function() P.face(i.pos + V.new(0, 4.6, 0)) end)
		P.say("  hp", i.hp)
	end
	want(Interact.boarding == nil, "the plank's dropped")
	want(i.hp < hp, "and it's hit", string.format("%.0f to %.0f", hp, i.hp))
	want(me.counts.plank == 6, "the plank's yours again", me.counts.plank)
	clean()
	-- a shut door, and something at it
	local front, d = Doors.by[101], Openings.by[101]
	local at = front.at.Position + V.new(0, 4.4, 0)
	local out = front.at.ZVector * (if front.at:PointToObjectSpace(V.new(1.5, 14, 10)).Z > 0 then -1 else 1)
	for round = 1, 3 do
		Openings.swing(d, 0, 1)
		Doors.by[101].hitAt = -99
		hold(if round == 1 then "bat" else "hammer", if round == 3 then 4 else 0, if round == 3 then 20 else 0)
		P.put(1.5, 11) P.face(at) P.run(0.6)
		if round == 1 then
			want(says("context") == "OPEN" and says("shove") == "SHOVE", "a quiet door", says("context") .. ", " .. says("shove"))
		end
		local a, b = one(front.at.Position.X - 0.6, 17.6), one(front.at.Position.X + 0.9, 18, "fresh")
		e.cx = "server" Openings.bash(d, 13, V.new(1.5, 14, 24)) P.run(0.3)
		want(says("context") == "BRACE" and says("shove") == "OPEN", "one beating on it: both on offer", says("context") .. ", " .. says("shove"))
		want(says("use") == (if round == 3 then "BOARD" else says("use")) and (round == 3 or says("use") ~= "BOARD"), "the big button", says("use"))
		if round == 1 then P.shot("something's at the door") end
		if round == 2 then
			press("context") P.run(0.7)
			want(Interact.bracing == front and says("shove") == "OPEN", "holding it, and it can still be opened", says("shove"))
			P.shot("holding it")
		end
		local pa, pb = a.pos, b.pos
		press("shove") P.run(0.5)
		want(d.open == 1 and Interact.bracing == nil, "OPEN throws it open")
		want((a.pos - pa):Dot(out) > 1 or (b.pos - pb):Dot(out) > 1, "and them with it", string.format("%.1f, %.1f studs; %s, %s", (a.pos - pa):Dot(out), (b.pos - pb):Dot(out), a.state, b.state))
		if round == 1 then P.shot("thrown open") end
		clean()
		P.run(0.4)
		P.face(at) P.run(0.3)
		want(says("context") == "CLOSE", "and it'll shut again", says("context"))
	end
	-- up and out of a window while you've planks on you
	Openings.smash(s, V.new(0, 0, 1))
	hold("hammer", 6, 20)
	P.put(12.5, 12.2) P.face(win.at.Position + V.new(0, 4, 0)) P.run(0.8)
	P.say("an open window:", says("context"), says("climb"), says("shove"))
	want(says("context") == "BOARD" and (says("climb") == "VAULT" or says("climb") == "CLIMB") and says("shove") == "SHOVE", "board, vault, and shove are separate")
	press("climb") P.run(1.6)
	want(Body.feet.Z > 15, "out you go", string.format("z %.1f", Body.feet.Z))
	P.say(string.format("%d right, %d wrong", right, wrong))
	P.say(if wrong == 0 then "ALL RIGHT" else wrong .. " WRONG")
end
