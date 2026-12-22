-- the new buttons under thumbs (TOUCH=1) or on a pad (PAD=1): brace, let go, board, nail, shove, stomp
local roblox = require("@lune/roblox")
return function(P)
	local e, V = P.e, P.V
	local process = require("@lune/process")
	local PAD = process.env.PAD ~= nil
	local Body, Hands, Interact, Doors, Herd, Touch, Input = P.client("Body"), P.client("Hands"), P.client("Interact"), P.client("Doors"), P.client("Herd"), P.client("Touch"), P.client("Input")
	local People, Openings, Brain, Director = P.server("People"), P.server("Openings"), P.server("Brain"), P.server("Director")
	local me = People.all[e.player]
	Director.calm = true
	local bad = 0
	local function want(ok, what) if not ok then bad += 1 P.say("WRONG:", what) end end
	local function clean() for _, w in Brain.all do Brain.remove(w) end P.run(0.1) end
	local K = roblox.Enum.KeyCode
	local function pad(event, key, x, y, z) e:fire("UserInputService", event, { UserInputType = roblox.Enum.UserInputType.Gamepad1, KeyCode = K[key], Position = V.new(x or 0, y or 0, z or 0), Delta = V.zero }, false) end
	local KEY = { context = "ButtonX", use = "ButtonR2", shove = "ButtonL2" }
	local R = P.finger(2)
	local gui = e.player.PlayerGui.Touch
	local function tap(name, secs)
		if PAD then
			pad("InputBegan", KEY[name], 0, 0, 1) P.run(secs or 0.08) pad("InputEnded", KEY[name]) P.run(0.05)
		else
			local f = gui[name]
			want(f.Visible, name .. " isn't on the screen")
			P.down(R, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2) P.run(secs or 0.08) P.up(R) P.run(0.05)
		end
	end
	local function text(name) return string.gsub(gui[name]:FindFirstChildOfClass("TextLabel").Text, "\n", "/") end
	local function hold(tool, planks, nails)
		me.slots = if tool then { { name = tool, wear = 1 } } else {}
		me.hand = 1
		me.counts.plank, me.counts.nails = planks or 0, nails or 0
		People.sendBag(me)
		P.run(0.7)
	end
	clean()
	if PAD then pad("InputChanged", "Thumbstick2", 0.3, 0) P.run(0.1) pad("InputChanged", "Thumbstick2", 0, 0) P.run(0.2) end
	P.say("device", Input.device)
	hold(nil)
	local front, s = Doors.by[101], Openings.by[101]
	local at = front.at.Position + V.new(0, 4.4, 0)
	Openings.swing(s, 0, 1)
	P.put(1.5, 10) P.face(at) P.run(1)
	local function thump(f) if s.health > 0 then s.health = 100 end e.cx = "server" Openings.bash(s, f or 13, V.new(1.5, 14, 24)) end
	P.say("calm:", text("context"), Touch.context)
	thump() P.run(0.3)
	P.say("hit:", text("context")) P.shot("something's at the door", 130)
	tap("context") P.run(0.5)
	want(Interact.bracing == front, "one tap didn't brace")
	thump() P.run(0.25)
	P.say("holding:", text("context")) P.shot("holding it", 130)
	P.run(3)
	P.say("quiet again:", text("context")) P.shot("quiet again", 130)
	Body.effort = 1 thump() P.run(0.2) P.shot("worn out", 130)
	P.say("worn out:", text("context"))
	P.run(3) tap("context") P.run(0.4)
	want(Interact.bracing == nil, "LET GO didn't")
	-- boards
	hold("hammer", 2, 6) P.face(at) P.run(0.4)
	P.say("with a hammer:", text("use"), Interact.use) P.shot("ready to board", 130)
	tap("use") P.run(0.6)
	P.say("holding a plank:", text("use"), Interact.boarding ~= nil) P.shot("holding a plank", 130)
	want(Interact.boarding ~= nil, "BOARD didn't lift a plank")
	want(PAD or text("context") == "LET GO", "nothing to put the plank down with: " .. text("context"))
	tap("context") P.run(0.5)
	want(Interact.boarding == nil and me.counts.plank == 2 and Doors.count(front) == 0, "couldn't put the plank down again")
	P.run(0.5) tap("use") P.run(0.6)
	want(Interact.boarding ~= nil, "BOARD didn't lift it a second time")
	for _ = 1, 9 do
		local b = Interact.boarding if not b then break end
		for _, x in front.boards do if x.slot == b.slot then P.face(Doors.nailAt(x, b.which)) end end
		tap("use") P.run(0.5)
	end
	want(Doors.count(front) == 1 and Interact.boarding == nil, "couldn't nail it up")
	P.face(at) thump() P.run(0.3)
	P.say("boarded and hit:", text("context"), "|", text("use")) P.shot("boards and something behind them", 130)
	tap("context") P.run(0.6)
	want(Interact.bracing == front, "one tap didn't hold the boards")
	P.shot("holding the boards", 130)
	e:key("S", true) P.run(0.4) e:key("S", false)
	-- four tools in the bag, and the radio talking over all of it
	me.slots = { { name = "crowbar", wear = 1 }, { name = "sledge", wear = 0.6 }, { name = "hatchet", wear = 0.2 }, { name = "wrench", wear = 1 } }
	me.counts.tape, me.counts.food, me.counts.water = 2, 1, 2
	People.sendBag(me) P.run(0.5)
	P.client("Hud").say("County emergency band. If you can hear this, stay off the road and keep your doors shut.", 6) P.run(3.4)
	P.shot("a full bag and the radio", 130)
	-- one in front of you, and then on its back
	hold("crowbar")
	P.put(4, 300) P.face(V.new(4, Body.cf.Position.Y, 280)) P.run(0.4)
	local w = Brain.spawn("fresh", "fresh_denim", Body.feet + V.new(0, 0, -5), V.new(0, 0, 1), "stagger")
	w.prey, w.sure, w.seen, w.burst = e.player, 1, 0, 99
	P.run(0.5)
	P.say("one in front of you:", text("shove"), Touch.danger) P.shot("one in front of you", 130)
	e.cx = "server" Brain.shoved(w, V.new(0, 0, -1), 1, 1, e.player)
	P.run(1.2)
	-- walk up to it, looking where you're going rather than at it
	P.put(w.pos.X, w.pos.Z + 3.4) P.face(V.new(w.pos.X, Body.cf.Position.Y - 1, w.pos.Z)) P.run(0.4)
	P.say("on the ground:", w.state, text("shove"), Touch.danger) P.shot("on the ground", 130)
	local hp = w.hp
	tap("shove") P.run(1)
	P.say(string.format("after a boot: hp %.0f to %.0f", hp, w.hp))
	want(w.hp < hp - 10, "the boot did nothing")
	P.run(0.4) P.shot("after a boot", 130)
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
