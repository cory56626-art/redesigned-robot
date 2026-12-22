-- a house that's been kept: its lamp, and the chest that's yours. DATA=build/kept.json comes back to one
return function(P)
	local e, V = P.e, P.V
	local rs = e.game:GetService("ReplicatedStorage")
	local Body, Hud, Interact, Input, Settings = P.client("Body"), P.client("Hud"), P.client("Interact"), P.client("Input"), P.client("Settings")
	local People, Director, World, Brain, Save = P.server("People"), P.server("Director"), P.server("World"), P.server("Brain"), P.server("Save")
	local touch = require("@lune/process").env.TOUCH ~= nil
	local bad = 0
	local function want(ok, what) if not ok then bad += 1 P.say("WRONG:", what) end end
	local function press(label) -- a chest's button is known by the label on top of it; and it's the ones on your own side that are wanted
		for _, d in e.player.PlayerGui:GetDescendants() do
			if d:IsA("TextLabel") and d.Text == label and d.Parent:IsA("TextButton") and d.Parent.Parent.Name == "Chest" and d.Parent.Position.X.Offset < 240 then
				local was = e.cx e.cx = "client" e.signal(e.unwrap(d.Parent), "Activated"):Fire() e.cx = was
				return true
			end
		end
		return false
	end
	local me = People.all[e.player]
	Director.calm = true
	e.cx = "server"
	for _, w in Brain.all do Brain.remove(w) end
	if Director.houses[1].state == "knot" then
		Director.strike(1, 500, World.houses[1].Position)
		Director.houses[1].state = "open"
		Director.seal(1)
	end
	People.give(me, "hammer", 1, 0.8) People.give(me, "crowbar", 1, 0.2) People.give(me, "nails", 40) People.give(me, "plank", 5) People.give(me, "food", 2)
	local k = World.knots[1]
	want(k.chest ~= nil, "a chest in the bedroom")
	P.put(k.chest.Position.X - 1, k.chest.Position.Z - 5.5)
	P.face(k.chest.Position)
	P.run(1.2)
	P.shot("the chest and its lamp", 60)
	local c = Interact.choice
	want(c and c.key == "chest" and c.verb == "OPEN", "it's offered: " .. (if c then c.verb .. " " .. c.label else "nothing"))
	if touch then
		c.start()
	else
		P.tap("E")
	end
	P.run(0.2) P.shot("a hand on it", 60)
	P.run(0.6)
	want(Hud.menu and P.has("BACK") ~= nil, "the panel's open")
	P.shot("your chest", 60)
	press("PLANKS") P.run(0.4) press("NAILS") P.run(0.4) press("CROWBAR") P.run(0.4)
	local chest = Save.pages[e.player].chest
	want((chest.counts.plank or 0) >= 5 and me.counts.plank == 0, string.format("planks in it: %d in there, %d on you", chest.counts.plank or 0, me.counts.plank))
	want(#chest.tools >= 1, "and the crowbar")
	P.shot("things put away", 60)
	-- the button that opened it closes it, and doesn't open it again
	if touch then P.press("BACK") else P.tap("E") end
	P.run(0.8)
	want(not Hud.menu, "closed, and it stays closed")
	-- being hit shuts it
	c = Interact.choice
	want(c and c.key == "chest", "offered again")
	if c then c.start() end
	P.run(0.6)
	want(Hud.menu, "open again")
	e.cx = "server"
	People.hurt(me, 10, me.pos + V.new(3, 0, 0), "claw")
	P.run(0.3)
	want(not Hud.menu and Input.enabled and not Input.free, "a blow shuts it, and your thumbs are your own again")
	Hud.settings(true) P.run(0.3)
	P.shot("settings", 60)
	Settings.captions = false
	Hud.settings(false) P.run(0.3)
	want(Save.pages[e.player].chosen.captions == false, "what they chose is on their page")
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " wrong")
end
