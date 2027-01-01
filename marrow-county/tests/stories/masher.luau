-- somebody who presses whatever's there: two thumbs, no plan, and every so often a look at whether the game's still all right:
-- that they can walk, turn and swing, that nothing's stuck, and that what's in the bag is what the server says is in it.
-- SEED; WHERE: house, bench, shed, road, creek, quay; SECS: how long at it; FRIEND=1: with somebody else at it beside them,
-- whose device says anything at all; TRACE=1: everything they do. (The infected have a mind of their own, so the same seed
-- doesn't go the same way twice.)
local roblox = require("@lune/roblox")
local process = require("@lune/process")
return function(P)
	local e, V, CFR = P.e, P.V, P.CF
	local Body, Hands, Interact, Input, Hud, Touch, Toss, Flares, Gun = P.client("Body"), P.client("Hands"), P.client("Interact"), P.client("Input"), P.client("Hud"), P.client("Touch"), P.client("Toss"), P.client("Flares"), P.client("Gun")
	local People, Brain, Director, Openings, Items = P.server("People"), P.server("Brain"), P.server("Director"), P.server("Openings"), nil
	Items = e:require(e.game:GetService("ReplicatedStorage").Shared.Items, "server")
	local SEED, WHERE, SECS = tonumber(process.env.SEED) or 1, process.env.WHERE or "house", tonumber(process.env.SECS) or 90
	local s = SEED * 7919 + 13
	local function rnd(a, b) s = (s * 48271) % 2147483647 local x = s / 2147483647 return if a then a + (b - a) * x else x end
	local function pick(t) return t[1 + math.floor(rnd() * #t) % #t] end
	local me = People.all[e.player]
	Director.calm = true
	local bad, did = 0, {}
	local sane, mate, Net
	local hurt = People.hurt
	People.hurt = function(p, n, from, how, ...) if p.player == e.player then table.insert(did, string.format("%.1f hurt %.0f by %s, with %.0f left, %.0f studs off, at %.0f %.0f %.0f", P.clock, n, tostring(how), p.hp, (from - p.pos).Magnitude, p.pos.X, p.pos.Y, p.pos.Z)) end return hurt(p, n, from, how, ...) end
	local function did_(...) local t = string.format("%.1f %s", P.clock, table.concat({ ... }, " ")) table.insert(did, t) if process.env.TRACE then P.say(...) end end
	local function wrong(what)
		bad += 1
		P.say("WRONG:", what)
		print(`         device {Input.device} enabled {Input.enabled} free {Input.free} menu {Hud.menu} alive {Body.alive} fallen {Body.fallen} bed {Body.bed ~= nil} caught {me.caught ~= nil} down {me.down} hp {me.hp // 1} holding {Hands.name} active {Interact.active and Interact.active.verb} frozen {Body.frozen // 0.1 / 10} at {Body.feet}`)
		for i = math.max(1, #did - 13), #did do print("         " .. did[i]) end
	end
	local function clear() for _, w in Brain.all do Brain.remove(w) end end
	local WHERES = { house = { 1.5, 10 }, road = { 0, 104 }, bench = { 8, 6 }, shed = { 30, 40 }, creek = { -60, 120 }, quay = { 452, -20 }, waiting = { -108, -32 }, line = { -70, 12 } } -- (the last two: COUNTY=ellery)
	local TOOLS = { "crowbar", "hammer", "hatchet", "knife", "gun38", "gun12", "nailgun", "bat", "handbell" }
	local THINGS = { "plank", "nails", "rags", "beans", "water", "round38", "shell12", "bottle", "emptytin", "pebbles", "crackers", "firejar", "nailbomb", "flare", "tape", "stick" }
	-- (up the river, they come in aboard her; and come round in her, too, every time they're killed)
	local function land()
		if not me.aboard then return end
		local Boat = P.server("Boat")
		Boat.x, Boat.z, Boat.v = -20.5, 7, 0 P.run(0.4)
		e.cx = "server" Boat.ashore(me, V.new(-28, 2.6, 7)) P.run(0.8)
	end
	local function kit()
		me.slots, me.hand = {}, 1
		local n = 0
		for _ = 1, 3 do
			local t = pick(TOOLS)
			if Items.all[t] then n += 1 me.slots[n] = { name = t, wear = 1, load = if Items.all[t].gun then 3 else nil } end
		end
		for _, k in THINGS do me.counts[k] = if rnd() < 0.7 then 1 + math.floor(rnd() * 5) else 0 end
		People.sendBag(me)
	end
	local gui = e.player.PlayerGui.Touch
	local NAMES = { "use", "use", "use", "context", "context", "context", "shove", "climb", "crouch", "breath", "light", "light", "watch" }
	local R, L, X = P.finger(2), P.finger(1), P.finger(3)
	local screen = gui.AbsoluteSize
	local function mid(f) return f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2 end
	function P.gui(name) for _, d in e.player.PlayerGui:GetDescendants() do if d.Name == name then return d end end return nil end
	local downs = {}
	local function up(f) if downs[f] then downs[f] = nil P.up(f) end end
	local function down(f, x, y) up(f) downs[f] = true P.down(f, x, y) end
	-- nothing that leaves the county, starts it over or says something to somebody
	local NOT = { "LEAVE", "QUIT", "MENU", "START", "OVER", "DELETE", "FORGET", "SEND", "REPORT", "INVITE", "LET GO", "RESET" }
	-- (nothing folded away, nothing off the edge)
	local function seen(d)
		local o = d
		while o and not o:IsA("ScreenGui") do
			if o:IsA("GuiObject") and not o.Visible then return false end
			o = o.Parent
		end
		local x, y = mid(d)
		return d.AbsoluteSize.X > 4 and x > 0 and y > 0 and x < screen.X and y < screen.Y
	end
	local function sheet()
		local all = {}
		for _, g in e.player.PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "Touch" then
				for _, d in g:GetDescendants() do
					if d:IsA("GuiButton") and seen(d) then
						local text = string.upper((if d:IsA("TextButton") then d.Text else "") .. d.Name)
						local ok = true
						for _, x in NOT do if string.find(text, x, 1, true) then ok = false end end
						if ok then table.insert(all, d) end
					end
				end
			end
		end
		return all
	end
	local things = {}
	for _, d in e.wrap(e.workspace):GetDescendants() do if d:IsA("BasePart") and d:GetAttribute("Use") then things[d] = true end end
	local uses, ways = {}, {}
	for d in things do table.insert(uses, d) end
	table.sort(uses, function(a, b) local p, q = a.Position, b.Position if p.X ~= q.X then return p.X < q.X end return p.Z < q.Z end)
	for _, o in Openings.all do if o.o.kind == "window" or o.o.kind == "door" then table.insert(ways, o) end end
	table.sort(ways, function(a, b) return a.o.id < b.o.id end)
	local look
	-- SAWYER=1: and on and off a path as they go (shared/Paths), with everything on it learnt
	local PathsS, PathsC, SawyerC = P.server("Paths"), P.client("Paths"), P.client("Sawyer")
	if process.env.SAWYER then PathsS.may = function() return true end end
	local function path(on)
		did_("the Sawyer", if on then "on" else "off")
		PathsS.turn(e.player, "sawyer", on)
		PathsS.given(e.player, if rnd() < 0.3 then "again" else "all")
		if rnd() < 0.5 then PathsS.given(e.player, "ready") end
	end
	local function acts()
		if process.env.SAWYER then
			if rnd() < 0.03 then path(rnd() < 0.75) end
			if PathsC.on and not Hud.menu and rnd() < 0.08 then did_("key", "One, for Slash Burn") if rnd() < 0.5 then PathsS.given(e.player, "ready") end P.tap("One", 0.05) end
		end
		local r = rnd()
		if Hud.menu then
			local all = sheet()
			if r < 0.2 and #all > 1 then
				-- something picked up and let go of somewhere else: on another, on yourself, or over the side
				local a, b = pick(all), pick(all)
				local f, back = P.finger(P.clock * 30 // 1 + 900), e.cx
				local ax, ay = mid(a)
				local bx, by = mid(b)
				if rnd() < 0.15 then bx, by = rnd(0, screen.X), rnd(0, screen.Y) end
				did_("drags", a.Name, "to", b.Name)
				f.Position = V.new(ax, ay, 0)
				e.cx = "client"
				e.signal(e.unwrap(a), "InputBegan"):Fire(f)
				e.cx = back
				for i = 1, 5 do f.Position = V.new(ax + (bx - ax) * i / 5, ay + (by - ay) * i / 5, 0) e:fire("UserInputService", "InputChanged", f, false) P.run(1 / 30) end
				if rnd() < 0.15 then
					did_("the app goes away, half way through")
					e:fire("UserInputService", "WindowFocusReleased") P.run(0.2) e:fire("UserInputService", "WindowFocused")
				else
					e:fire("UserInputService", "InputEnded", f, false)
				end
				P.run(0.1)
				for _, g in e.player.PlayerGui:GetDescendants() do if g.Name == "Dragged" then wrong("it's let go of, and it's still there") end end
			elseif r < 0.62 and #all > 0 then
				local d = pick(all)
				did_("sheet", d.Name, if d:IsA("TextButton") then d.Text else "", tostring(d:GetAttribute("Holds") or ""))
				P.touch(d)
			elseif r < 0.8 then
				did_("shuts it")
				Hud.shut()
			end
			P.run(rnd(0.05, 0.5))
			return
		end
		if rnd() < 0.08 and not (Interact.boarding or Interact.bracing) then
			did_("into the bag")
			if rnd() < 0.3 then
				local was = e.cx
				e.cx = "client" P.client("Notebook").toggle() e.cx = was
			else
				up(R)
				local x, y = mid(gui.watch) down(R, x, y) P.run(0.1) up(R) P.run(0.5)
				local b = P.gui("PackButton")
				if b then P.touch(b) end
			end
			P.run(0.3)
			return
		elseif rnd() < 0.16 then
			-- up to something, anywhere in the county, and at it
			local to, what = nil, ""
			if rnd() < 0.35 then
				local o = pick(ways).o
				to, what = o.pos, o.kind
				me.counts.plank, me.counts.nails = 2, 8
				me.hand = math.max(1, me.hand)
				me.slots[me.hand] = { name = "hammer", wear = 1 }
				People.sendBag(me)
			else
				local d = pick(uses)
				if not d.Parent then return end
				to, what = d.Position, tostring(d:GetAttribute("Use")) .. " " .. d.Name
			end
			did_("goes to a", what)
			up(L)
			-- (somewhere there's room to stand. Nothing here pushes you out of a cupboard, and you'd go through the floor)
			local from, a = rnd(0, 6.28), nil
			for i = 0, 11 do
				local at = to + V.new(math.cos(from + i * 0.52), 0, math.sin(from + i * 0.52)) * 2.8
				-- (whatever's really underfoot there: not every floor in the county's as high as the farmhouse's)
				local floor = e.wrap(e.workspace):Raycast(V.new(at.X, to.Y + 1.5, at.Z), V.new(0, -14, 0))
				local y = if floor then floor.Position.Y + 2.95 else 0
				local room = floor ~= nil and floor.Normal.Y > 0.7
				for _, d in e.wrap(e.workspace):GetPartBoundsInBox(CFR.new(at.X, y + 0.2, at.Z), V.new(2.2, 4.4, 2.2)) do
					if d.CanCollide and not d:IsDescendantOf(e.player.Character) then
						for i = 0, 11 do
							local q = d.CFrame:PointToObjectSpace(V.new(at.X + (i % 2 - 0.5) * 1.8, y - 1.6 + (i // 4) * 1.7, at.Z + (i // 2 % 2 - 0.5) * 1.8))
							if math.abs(q.X) < d.Size.X / 2 and math.abs(q.Y) < d.Size.Y / 2 and math.abs(q.Z) < d.Size.Z / 2 then room = false end
						end
					end
				end
				if room then a = V.new(at.X, y, at.Z) break end
			end
			if not a then return end
			P.put(a.X, a.Z, a.Y)
			P.face(to)
			P.run(0.4)
			for _ = 1, 1 + math.floor(rnd() * 3) do
				local n = if rnd() < 0.75 then "context" else "use"
				local f = gui[n]
				if f.Visible and not Hud.menu then
					local secs = if rnd() < 0.5 then 0.08 else rnd(0.3, 2.5)
					did_("press", n, string.gsub(f:FindFirstChildOfClass("TextLabel").Text, "\n", "/"), string.format("%.2f", secs))
					local x, y = mid(f)
					down(R, x, y) P.run(secs) up(R)
					P.run(rnd(0.05, 0.7))
				end
			end
			return
		elseif rnd() < 0.025 then
			-- somebody rings, with their thumbs on it: and nobody ever says those thumbs came off
			did_("the app goes away, and comes back")
			down(L, 150, screen.Y * 0.7) P.run(0.05) P.move(L, 150, screen.Y * 0.7 - 70) P.run(0.3)
			table.clear(downs)
			-- (or Roblox's own menu comes up over the top, which is the same thing)
			local menu = rnd() < 0.5
			e:fire(if menu then "GuiService" else "UserInputService", if menu then "MenuOpened" else "WindowFocusReleased")
			P.run(0.5)
			e:fire(if menu then "GuiService" else "UserInputService", if menu then "MenuClosed" else "WindowFocused")
			L, R, X = P.finger(P.clock * 10 // 1), P.finger(P.clock * 10 // 1 + 1), P.finger(P.clock * 10 // 1 + 2)
			P.run(0.5)
			P.run(0.5)
			if Body.speed > 0.5 and not me.caught and P.clock - me.hurtAt > 2 then wrong("nobody's touching it, and it's walking: " .. Body.speed) end
			return
		end
		local ill = rnd()
		if (Interact.boarding or Interact.bracing or Interact.active or P.client("Guard").up or Body.bed or Hands.flare) and rnd() < 0.15 then ill = rnd(0, 0.04) end -- (in the middle of something's the time to do it)
		if ill < 0.04 then
			-- with two buttons still under their thumbs, or half way through whatever it was: something has hold of them, or it's the end
			local hands = {}
			for i, f in { L, R } do
				local g = gui[pick(NAMES)]
				if g.Visible then local x, y = mid(g) down(f, x, y) table.insert(hands, g.Name) end
			end
			P.run(rnd(0.03, 0.9))
			if ill < 0.018 then
				did_("something has hold of them, pressing", table.concat(hands, " and "))
				local Caught = P.client("Caught")
				me.caught = 99999
				e.cx = "client" Caught.seize(99999, function() return Body.feet end) e.cx = "server"
				P.run(rnd(0.3, 1.5))
				me.caught = nil
				e.cx = "client" Caught.loose() e.cx = "server"
				for _, f in { L, R } do up(f) end
				P.run(0.4)
				look()
				return
			end
			did_("it gets them, pressing", table.concat(hands, " and "))
			me.bornAt, me.graced = -99, 0
			People.hurt(me, 500, me.pos + V.new(0, 0, -3), "claw")
			P.run(rnd(0.1, 3))
			for _, f in { L, R } do up(f) end
			if me.down and mate and People.all[mate] and rnd() < 0.6 then
				did_("their friend gets them up")
				People.raise(me, People.all[mate])
				P.run(1)
			elseif me.down then
				did_("nobody comes")
				me.left = math.min(me.left, 1)
			end
			for _ = 1, 40 do if People.all[e.player] and People.all[e.player].alive and not People.all[e.player].down then break end P.run(0.5) end
			me = People.all[e.player] or me
			if not me.alive or me.down then wrong("twenty seconds, and still not come round") return end
			P.run(4.5)
			look()
			kit()
			P.run(1)
			return
		end
		if r < 0.62 then
			local n = pick(NAMES)
			local f = gui[n]
			if f.Visible then
				local x, y = mid(f)
				local secs = if rnd() < 0.55 then rnd(0.03, 0.15) else rnd(0.2, 1.6)
				local other = rnd() < 0.3
				did_("press", n, string.gsub(f:FindFirstChildOfClass("TextLabel").Text, "\n", "/"), string.format("%.2f", secs))
				down(if other then X else R, x, y)
				if rnd() < 0.3 then P.run(secs / 2) P.move(if other then X else R, x + rnd(-60, 60), y + rnd(-60, 60)) P.run(secs / 2) else P.run(secs) end
				if rnd() < 0.85 then up(if other then X else R) end
			end
		elseif r < 0.78 then
			if rnd() < 0.7 then
				local a, d = rnd(0, 6.28), rnd(30, 110)
				did_("walks", string.format("%.1f %.0f", a, d))
				down(L, 150, screen.Y * 0.7)
				P.run(0.05)
				P.move(L, 150 + math.cos(a) * d, screen.Y * 0.7 + math.sin(a) * d)
			else
				did_("stops") up(L)
			end
		elseif r < 0.9 then
			-- a look at the nearest thing there is to use, or anywhere
			local best, far = nil, 9
			for d in things do
				if d.Parent and rnd() < 0.5 then local n = (d.Position - Body.cf.Position).Magnitude if n < far then best, far = d, n end end
			end
			if best then did_("looks at", best.Name, tostring(best:GetAttribute("Use"))) P.face(best.Position) else Body.yaw += rnd(-2, 2) end
		elseif r < 0.95 then
			local k = pick({ "ONE", "TWO", "THREE", "Q", "G", "Tab", "R", "F", "Space" })
			k = if k == "ONE" then "One" elseif k == "TWO" then "Two" elseif k == "THREE" then "Three" else k
			did_("key", k)
			P.tap(k, rnd(0.03, 0.4))
			down(X, screen.X * 0.6, screen.Y * 0.3) P.run(0.05) up(X)
		else
			local at = Body.feet + V.new(rnd(-7, 7), 0, rnd(-7, 7))
			local kind = pick({ "resident", "fresh" })
			did_("here comes a", kind)
			if #People.list > 0 and #sheet() >= 0 then local n = 0 for _, w in Brain.all do n += 1 end if n < 3 then Brain.spawn(kind, if kind == "fresh" then "fresh_hoodie" else "resident_teacher", V.new(at.X, if P.server("Brain") and at.Y < 40 then at.Y else P.Land.height(at.X, at.Z), at.Z), V.new(0, 0, 1), "hunt") end end
		end
		P.run(rnd(0.03, 0.4))
	end
	local function well()
		me.hp, me.bleed, me.food, me.water, me.ankle, me.arm, me.cold = 100, 0, 1, 1, 0, 0, 0
		People.sendBody(me, true)
	end
	-- everything let go of, a breath, and then: is it all still there?
	look = function()
		clear()
		for _, f in { R, L, X } do up(f) end
		P.run(0.3)
		if Hud.menu then Hud.shut() end
		if Input.down.breath then local x, y = mid(gui.breath) down(R, x, y) P.run(0.06) up(R) end
		well()
		P.run(3)
		if Interact.boarding or Interact.bracing then
			did_("(lets go)")
			local x, y = mid(gui.context) down(R, x, y) P.run(0.08) up(R) P.run(0.8)
			if Interact.boarding or Interact.bracing then wrong("can't let go of what it's holding: " .. gui.context:FindFirstChildOfClass("TextLabel").Text) end
		end
		if not me.alive or me.down then return end
		if Toss.mine or Flares.mine then P.run(0.5) end
		if Hands.flare and not (Toss.mine or Flares.mine) then wrong("there's something in the left hand, and nothing in it") end
		if me.flare ~= (Flares.mine ~= nil) then wrong("the server thinks there's a flare lit: " .. tostring(me.flare)) end
		if Input.free or not Input.enabled or Hud.menu then wrong(`the menu's shut, and it's still got hold: free {Input.free} enabled {Input.enabled} menu {Hud.menu}`) end
		for a in Input.down do if a ~= "breath" then wrong("still held down with nothing on it: " .. a) end end
		sane(me, "you've")
		if mate and People.all[mate] then sane(People.all[mate], "the friend's") end
		-- the bag's the same bag
		for k, n in me.counts do if n ~= (Interact.bag.counts[k] or 0) then wrong(`{k}: {n} of them, and it says {Interact.bag.counts[k] or 0}`) end end
		for k, n in Interact.bag.counts do if n ~= (me.counts[k] or 0) then wrong(`{k}: {me.counts[k] or 0} of them, and it says {n}`) end if n < 0 or n % 1 ~= 0 then wrong(`{n} of {k}`) end end
		if PathsC.on ~= (PathsS.on(me) ~= nil) then wrong(`on a path: {PathsS.on(me) ~= nil}, and it thinks {PathsC.on}`) end
		if SawyerC.drawing and not (PathsS.of[e.player] and PathsS.of[e.player].it.drawn) then wrong("a bar between their hands, and the server doesn't know") end
		if Interact.bag.hand ~= me.hand then wrong(`in hand: {me.hand}, and it says {Interact.bag.hand}`) end
		for i, t in Interact.bag.tools do local o = me.slots[i] if t.name ~= (if o then o.name else "") then wrong(`slot {i}: {if o then o.name else "nothing"}, and it says {t.name}`) end end
		local item = if me.slots[me.hand] then me.slots[me.hand].name else ""
		if Hands.name ~= item and not (item == "" and Hands.name == "") and not Hands.benched then wrong(`holding {Hands.name}, and it's {item}`) end
		for _, o in Openings.all do for k, b in o.boards do if b.by and b.by ~= mate and b.nails == 0 then wrong(`a board nobody's holding, up at {o.o.id} slot {k}`) end end end
		for _, o in Openings.all do
			if o.brace[e.player] and not Interact.bracing then wrong(`the server thinks they're holding {o.o.id} shut`) end
			for k, b in o.boards do if b.by == e.player and not Interact.boarding then wrong(`the server thinks they've a board up at {o.o.id} slot {k}, {b.nails} nails in it`) end end
		end
		if me.guarding and not P.client("Guard").up then wrong("the server thinks their arms are up") end
		if me.bed and not Body.bed then wrong("the server thinks they're in bed") end
		if P.client("Caught").by and not me.caught then wrong("still held, with nothing holding them") end
		-- legs, eyes and hands
		if me.aboard then return end
		if Body.bed or Body.ladder or Body.swimming or Body.climb or me.caught then return end
		local was = Body.feet
		if process.env.COUNTY == "ellery" then P.put(-66, 26) else P.put(0, 104) end P.run(0.6)
		if Body.crouched then local x, y = mid(gui.crouch) down(R, x, y) P.run(0.06) up(R) P.run(0.5) if Body.crouched then wrong("can't stand up") end end
		local from = Body.feet
		down(L, 150, screen.Y * 0.7) P.run(0.05) P.move(L, 150, screen.Y * 0.7 - 70) P.run(1) up(L)
		if (Body.feet - from).Magnitude < 3 then wrong(string.format("legs: %.1f studs in a second. speed %.1f frozen %.2f daze %.2f", (Body.feet - from).Magnitude, Body.speed, Body.frozen, Body.daze)) end
		P.run(0.5)
		if Body.speed > 0.5 then wrong("still walking with nobody touching it: " .. Body.speed) end
		local yaw = Body.yaw
		down(X, screen.X * 0.6, screen.Y * 0.3) for i = 1, 6 do P.move(X, screen.X * 0.6 + i * 15, screen.Y * 0.3) P.run(1 / 30) end up(X)
		if math.abs(Body.yaw - yaw) < 0.1 then wrong("can't turn round") end
		P.run(0.4)
		if not (Toss.mine or Flares.mine) then
			local x, y = mid(gui.use)
			local g = Hands.item.gun
			local swung = false
			if PathsC.on and Hands.name == "" then
				-- (nothing in hand, and so it's a cut. Unless it's seized)
				if SawyerC.seized <= 0 and not P.client("Hud").way then wrong("on it, and nothing along the bottom") end
				P.run(4.5)
				-- (with Slash Burn picked it's that they'd get, and quite right)
				local way = P.client("Hud").way
				if SawyerC.drawing or (way and way.picked ~= 0) then P.tap("One", 0.05) P.run(0.5) end
				local cuts = SawyerC.cuts
				down(R, x, y) P.run(0.06) up(R) P.run(0.4)
				if SawyerC.cuts == cuts then wrong(`pressed it, and nothing cut. use {Interact.use} busy {Hands.busy} up {Hands.up} hot {SawyerC.hot} seized {SawyerC.seized}`) end
			elseif Hands.item.bell then
				-- (there's nothing to swing: it rings)
				local bell = P.client("Handbell")
				local rung = bell.rung
				P.run(1) down(R, x, y) P.run(0.06) up(R) P.run(0.2)
				if bell.rung == rung then wrong(`{Hands.name}: pressed it, and nothing rang. use {Interact.use} busy {Hands.busy} up {Hands.up}`) end
			elseif not g and not Hands.item.bow then
				down(R, x, y) P.run(0.06, function() swung = swung or Hands.swing ~= nil end) up(R) P.run(0.4, function() swung = swung or Hands.swing ~= nil end)
				if not swung then wrong(`{Hands.name}: pressed it, and nothing swung. use {Interact.use} busy {Hands.busy} up {Hands.up}`) end
			end
			P.run(1)
		end
		P.put(was.X, was.Z, was.Y + 2.95) P.run(0.3)
	end
	-- FRIEND=1: and somebody else beside them who's at everything too, whose device says whatever it likes: most of it
	-- what a real one would, and some of it nothing any device ever said
	local ACTS = { "board", "board", "board", "blow", "blow", "blow", "blow", "unhold", "pry", "pry", "brace", "door", "door", "door", "search", "search", "search", "take", "take", "loot", "chest", "put", "fetch", "drop", "discard", "dress", "doff", "shift", "pair", "split", "equip", "equip",
		"lamp", "patch", "mend", "work", "tape", "stove", "cook", "salvage", "gather", "gather", "hangLine", "hand", "bow", "drink", "shoot", "snap", "rack", "tip", "feed", "loose", "hit", "hit", "shove", "guard", "turn", "boot", "stomp", "strike", "lift", "lift", "yield", "seal", "ring", "chime", "chime", "wrench", "flare", "toss", "toss", "pull", "fall", "bed", "rise", "settle", "me", "habit", "was", "dogOffer", "dogOrder" }
	local KEYS = {}
	for k in Items.all do table.insert(KEYS, k) end
	table.sort(KEYS)
	local ODD = { 0 / 0, 1 / 0, -1, 1e9, 0.5, "", "nothing", {}, true, false, V.new(0 / 0, 0, 0), V.new(1e9, 0, 0), { { 1 } }, e.wrap(e.workspace) }
	local function close(list, far)
		local out = {}
		for _, x in list do local way = list == ways local at = if way then x.o.pos else x.Position if (way or x.Parent) and (at - Body.feet).Magnitude < far then table.insert(out, x) end end
		return if #out > 0 then pick(out) else nil
	end
	local function friend()
		local p = People.all[mate]
		if not p then return end
		if p.alive and rnd() < 0.3 then
			local a = rnd(0, 6.28)
			local at = Body.feet + V.new(math.cos(a), 0, math.sin(a)) * rnd(1.5, 5)
			p.root.CFrame = CFR.new(at.X, Body.feet.Y + 2.95, at.Z) * CFR.Angles(0, a, 0)
			for _, k in THINGS do if (p.counts[k] or 0) < 1 and rnd() < 0.3 then p.counts[k] = 3 end end
			if rnd() < 0.3 then p.slots[1 + math.floor(rnd() * 3)] = People.tool(pick({ "hammer", "crowbar", "gun38", "knife", "gun12", "bow", "handbell" }), 1, 2, pick({ false, false, "1", "2t", "3wt", "4ewt", "4dtpo", "4wdq" })) end
		end
		for _ = 1, 1 + math.floor(rnd() * 4) do
			local act = pick(ACTS)
			local way, thing = close(ways, 14), close(uses, 14)
			local w = nil
			for _, x in Brain.all do if not w or rnd() < 0.4 then w = x end end
			local function any()
				local r = rnd()
				if r < 0.12 then return pick(ODD)
				elseif r < 0.3 then return pick(KEYS)
				elseif r < 0.4 then return pick(THINGS)
				elseif r < 0.55 then return math.floor(rnd() * 9)
				elseif r < 0.65 then return rnd()
				elseif r < 0.75 then return V.new(rnd(-1, 1), rnd(-0.4, 0.4), rnd(-1, 1)).Unit
				elseif r < 0.8 then return p.bagRevision
				elseif r < 0.85 then return w and w.id
				elseif r < 0.9 then return People.all[e.player].seat
				else return rnd() < 0.5 end
			end
			local first
			if act == "board" or act == "blow" or act == "unhold" or act == "pry" or act == "brace" or act == "door" or act == "hangLine" then first = way and way.o.id
			elseif act == "search" or act == "take" or act == "loot" or act == "gather" or act == "salvage" or act == "cook" or act == "stove" or act == "drink" or act == "bed" or act == "work" or act == "ring" then first = thing
			elseif act == "put" or act == "fetch" or act == "toss" or act == "discard" or act == "hand" or act == "mend" then first = pick(THINGS)
			elseif act == "hit" or act == "stomp" then first = w and w.id
			elseif act == "lift" then first = People.all[e.player].seat
			else first = any() end
			if rnd() < 0.06 then first = any() end
			table.insert(did, string.format("%.1f     the friend: %s %s", P.clock, act, tostring(first)))
			e:say2(Net.Act, act, first, any(), any(), any(), any())
		end
	end
	sane = function(p, whose)
		for k, n in p.counts do if type(n) ~= "number" or n ~= n or n < 0 or n % 1 ~= 0 or n > 5000 then wrong(`{whose} got {n} of {k}`) end end
		for i, t in p.slots do if type(i) ~= "number" or i < 1 or i > 12 or i % 1 ~= 0 or not Items.all[t.name] or t.wear ~= t.wear then wrong(`{whose} got {t.name} in slot {i}`) end end
		for _, k in { "hp", "bleed", "food", "water", "ankle", "arm", "cold" } do if p[k] ~= p[k] or p[k] < 0 or p[k] > 100 then wrong(`{whose} {k}: {p[k]}`) end end
	end
	if process.env.FRIEND then
		mate = e:join2("Friend")
		Net = e:require(e.game:GetService("ReplicatedStorage").Shared.Net, "server")
		e:say2(Net.Report, "ready")
		P.run(0.6)
	end
	P.down(L, 150, 200) P.run(0.05) P.up(L)
	clear()
	local w = WHERES[WHERE]
	land()
	P.put(w[1], w[2])
	kit()
	P.run(1.5)
	local till, next_ = P.clock + SECS, P.clock + 16
	while P.clock < till and bad < 12 do
		if not me.alive then P.run(1) me = People.all[e.player] or me if me.alive then kit() P.run(1) end
		else
			if me.aboard then land() P.put(w[1], w[2]) end
			if me.hp < 60 then well() end
			acts()
			if mate then friend() end
			if P.clock > next_ then look() next_ = P.clock + 16 if me.alive and rnd() < 0.4 then P.put(w[1] + rnd(-6, 6), w[2] + rnd(-4, 4)) kit() P.run(1) end end
		end
	end
	for m, c in e.faults do bad += 1 P.say("WRONG: a fault, " .. c .. " times:", string.sub(m, 1, 400)) end
	P.say(string.format("%d things done, %d wrong", #did, bad))
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
