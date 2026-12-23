-- a night in a house you've kept. PART: quiet (right through), early (woken half way by yourself), lodger (with one in the wall, all
-- the way), wake (open your eyes with it stood over you), window, knock, noise, day, refuse, friend (two of you); HOUSE, BED=n of the beds there; DEVICE=keys|touch|pad
return function(P)
	local e, V, CF = P.e, P.V, P.CF
	local env = require("@lune/process").env
	local part, device = env.PART or "quiet", env.DEVICE or "keys"
	local rs = e.game:GetService("ReplicatedStorage")
	local Body, Hands, Herd, Ear, Hud, Haptics, Rest, Interact, Touch, Lodge = P.client("Body"), P.client("Hands"), P.client("Herd"), P.client("Ear"), P.client("Hud"), P.client("Haptics"), P.client("Rest"), P.client("Interact"), P.client("Touch"), P.client("Lodge")
	local Lodgers, Hollows, Brain, People, Director, World, Sleep, Noise = P.server("Lodgers"), P.server("Hollows"), P.server("Brain"), P.server("People"), P.server("Director"), P.server("World"), P.server("Sleep"), P.server("Noise")
	local Abed, Net = e:require(rs.Shared.Abed, "server"), e:require(rs.Shared.Net, "client")
	local FLAT = V.new(1, 0, 1)
	Director.calm = true
	local me = People.all[e.player]
	local bad = 0
	local function want(ok, ...) if not ok then bad += 1 P.say("WRONG:", ...) end end
	local function clock(t) e.workspace:SetAttribute("Began", e.now + 1000 - t) Director.began = e.now + 1000 - t end
	local hint, note, play, buzz = Hud.hint, Hud.note, Ear.play, Haptics.play
	Hud.hint = function(line, ...) P.say("   tip:", line) return hint(line, ...) end
	local said = ""
	Hud.note = function(line, ...) said = line P.say("   note:", line) return note(line, ...) end
	local heard, felt = {}, {}
	Ear.play = function(name, ...) heard[name] = (heard[name] or 0) + 1 return play(name, ...) end
	Haptics.play = function(name, ...) felt[name] = (felt[name] or 0) + 1 return buzz(name, ...) end
	local function sounds(title)
		local out, f = {}, {}
		for n, c in heard do if not string.find(n, "^Step") then table.insert(out, n .. " " .. c) end end
		for n, c in felt do table.insert(f, n .. " " .. c) end
		table.sort(out) table.sort(f)
		P.say(title .. ": " .. table.concat(out, ", ") .. " | felt " .. table.concat(f, ", "))
		heard, felt = {}, {}
	end
	local id = tonumber(env.HOUSE or "1")
	local house = World.houses[id]
	e.cx = "server"
	for _, w in Brain.all do Brain.remove(w) end
	if Director.houses[id].state == "knot" then
		Director.strike(id, 500, house.Position)
		Director.houses[id].state = "open"
		if part == "seal" then
			-- by hand, stood just where the cot's going to go
			me.bornAt = -99
			e:require(rs.Shared.Net, "server").Tell:FireAllClients("house", id, "open", 0)
			P.run(1)
			local berth = e:require(rs.Shared.Plans, "server")[id].berths[1]
			local spot = (house * CF.new(berth.x, 0, berth.z)).Position
			P.put(spot.X, spot.Z, house.Position.Y + 2.95)
			local crack = Interact.knotBy(me.pos, 14)
			local over = nil
			for _, x in e.player.PlayerGui.Over:GetChildren() do if x:IsA("Frame") and not over then over = x end end
			P.face(World.knots[id].prop.CFrame.Position)
			P.run(0.5)
			P.say("offered:", Interact.choice and Interact.choice.verb, crack ~= nil)
			P.shot("about to")
			e:key("E", true) P.run(3) e:key("E", false)
			for k = 1, 8 do
				P.run(0.4)
				local c, box
				for _, x in e.workspace.World.Dress:GetChildren() do
					if (x.Name == berth.prop or x.Name == "Block") and ((x.CFrame.Position - spot) * FLAT).Magnitude < 1 then if x.Name == "Block" then box = x else c = x end end
				end
				P.say(string.format("%s | cot %s, solid %s | dark %.2f", Director.houses[id].state, tostring(c ~= nil), tostring(box and box.CanCollide), 1 - over.BackgroundTransparency))
				P.shot("after " .. k)
			end
			want(Director.houses[id].state == "sealed", "it's sealed")
			P.face(spot + V.new(0, 4, 9)) e:key("W", true) P.run(1.2) e:key("W", false) P.run(0.6)
			P.say("walked off to", house:PointToObjectSpace(me.pos))
			for _, x in e.workspace.World.Dress:GetChildren() do
				if x.Name == "Block" and ((x.CFrame.Position - spot) * FLAT).Magnitude < 1 then want(x.CanCollide, "it's solid, now you're off it") end
			end
			P.shot("off it")
			P.say(if bad == 0 then "ALL RIGHT" else bad .. " wrong")
			return
		end
		Director.seal(id)
	end
	clock(tonumber(env.CLOCK or (if part == "day" then "2600" else "3170"))) -- the third night, once the evening's rain's gone over
	for _, w in Brain.all do Brain.remove(w) end
	me.hp, me.bleed, me.arm, me.ankle, me.bornAt, me.food, me.water = 62, 0, 0, 0, -99, 0.8, 0.8
	P.run(0.3)
	Sleep.luck = if part == "window" or part == "knock" then part else "quiet"
	-- which one
	local beds = {}
	for _, p in e.workspace.World.Dress:GetChildren() do
		if p:GetAttribute("Bed") and ((p.CFrame.Position - house.Position) * FLAT).Magnitude < 40 then table.insert(beds, p) end
	end
	table.sort(beds, function(a, b) return a.CFrame.X + a.CFrame.Z * 0.01 < b.CFrame.X + b.CFrame.Z * 0.01 end)
	local names = {}
	for k, p in beds do local at = house:PointToObjectSpace(p.CFrame.Position) table.insert(names, string.format("%d %s %.1f,%.1f", k, p.Name, at.X, at.Z)) end
	P.say("beds: " .. table.concat(names, "; "))
	local bed = beds[tonumber(env.BED or "2")]
	local place = Abed.places(bed)[1]
	-- stood by it
	local function by(p, off)
		local at = p.CFrame
		for _, d in { at.RightVector, -at.RightVector, -at.LookVector, at.LookVector } do
			local far = math.abs(d:Dot(at.RightVector)) * p.Size.X / 2 + math.abs(d:Dot(at.LookVector)) * p.Size.Z / 2 + (off or 2)
			local spot = at.Position + d * far
			local Footing, Nav = P.server("Footing"), e:require(rs.Shared.Nav, "server")
			local clear = Footing.clear(V.new(spot.X, at.Y - p.Size.Y / 2, spot.Z), V.new(0, 0, 0), Nav.near(at.Position), 1)
			if ((clear - spot) * FLAT).Magnitude < 0.6 and Nav.near(spot) == Nav.near(at.Position) then return spot end
		end
		return p.CFrame.Position + V.new(0, 0, 4)
	end
	local g
	if part == "lodger" or part == "wake" then
		g = Lodgers.lodge(id, tonumber(env.ROOM or "1"))
		want(g ~= nil, "one moves in")
		g.after, g.peep, g.want = 1e9, 1e9, 1e9 -- it's nothing better to do than wait for this
	end
	local spot = by(bed)
	bed:SetAttribute("Searched", true) -- (or it'd want looking through first)
	P.put(spot.X, spot.Z, house.Position.Y + 2.95)
	P.face(bed.CFrame.Position + V.new(0, 1, 0))
	P.run(0.6)
	local Enum = require("@lune/roblox").Enum
	local R, L = P.finger(1), P.finger(2)
	local function press() -- the one button, whatever it's on
		if device == "touch" then
			local f = e.player.PlayerGui.Touch.context
			want(f.Visible, "the button's there")
			P.down(R, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2) P.run(0.12) P.up(R)
		elseif device == "pad" then
			local k = { UserInputType = Enum.UserInputType.Gamepad1, KeyCode = Enum.KeyCode.ButtonX, Position = V.zero, Delta = V.zero }
			e:fire("UserInputService", "InputBegan", k, false) P.run(0.12) e:fire("UserInputService", "InputEnded", k, false)
		else
			P.tap("E", 0.12)
		end
	end
	local function line(title)
		local n = Sleep.night
		P.say(string.format("%-18s hour %.1f lid %.2f %s%s| night %s | bed %s u %.2f | hp %.0f food %.2f water %.2f | dull %.2f doze %.2f | %s", title, Director.hour, Rest.lid, Rest.trying and "trying " or "", Rest.night and "asleep " or "", n and (n.round .. "/" .. n.of .. (n.shut and " shut" or " half") .. " " .. n.trouble) or "-", tostring(me.bed ~= nil), Body.bed and Body.bed.u or -1, me.hp, me.food, me.water, P.client("Ear").dull, P.client("Sky").doze, tostring(Interact.choice and (Interact.choice.verb .. " " .. Interact.choice.label))))
	end
	line("by it") P.say(string.format("   stood at %.1f,%.1f cell %d; %s use %s searched %s", house:PointToObjectSpace(me.pos).X, house:PointToObjectSpace(me.pos).Z, me.cell, bed.Name, tostring(bed:GetAttribute("Use")), tostring(bed:GetAttribute("Searched"))))
	want(Interact.choice and Interact.choice.key == "bed", "it offers it:", Interact.choice and Interact.choice.key)
	P.shot("by it")
	if part == "refuse" then
		me.bleed = 0.3
		press() P.run(0.3)
		want(me.bed == nil and string.find(said, "bleeding"), "not while you're bleeding:", said)
		me.bleed = 0
		local w = Brain.spawn("fresh", "fresh_denim", spot + V.new(9, 0, 0), V.new(-1, 0, 0), "wander")
		w.cell = me.cell
		Brain.hush(9)
		P.run(0.05) said = "" press() P.run(0.3)
		want(me.bed == nil and said ~= "", "nor with one of them there:", said)
		P.say(if bad == 0 then "ALL RIGHT" else bad .. " wrong")
		return
	end
	local mate, other
	if part == "friend" then
		mate = e:join2("Friend")
		e.toMate = function(name, _, what) if name == "Crew" and typeof(what) == "buffer" then e:say2(Net.Crew, what) end end
		e:say2(Net.Report, "ready")
		P.run(0.8)
		other = People.all[mate]
		other.bornAt = -99
		local s = by(beds[tonumber(env.BED2 or "1")])
		mate.Character.HumanoidRootPart.CFrame = CF.new(s + V.new(0, 1.5, 0))
		P.run(0.4)
	end
	local fed, hour0 = me.food, Director.hour
	press()
	for k = 1, 5 do P.run(0.35) line("down " .. k) P.shot("down " .. k) end
	want(me.bed ~= nil and Body.bed and Body.bed.u >= 1, "lying down")
	local root = Body.root.Position
	want(((root - me.bed.by) * FLAT).Magnitude < 0.6, "your feet stay beside it", root, me.bed and me.bed.by)
	if part == "day" then
		local hp = me.hp
		P.run(6) line("a while")
		P.shot("by day")
		want(not Rest.trying and Rest.lid < 0.95, "no sleeping through the day")
		want(me.hp > hp + 8, "but it mends you:", hp, me.hp)
		press() P.run(1.2) line("up")
		want(me.bed == nil and Body.bed == nil, "and you can get up")
		P.say(if bad == 0 then "ALL RIGHT" else bad .. " wrong")
		return
	end
	-- looking about, and keeping still
	if device == "keys" then e:mouse(300, -40) P.run(0.1) P.shot("a look to the side") e:mouse(-300, 40) P.run(0.3) end
	if part == "friend" then
		P.run(7) line("your friend's up")
		want(Rest.trying and not Sleep.night, "it doesn't go by while your friend's up")
		e:say2(Net.Act, "bed", e.wrap(beds[tonumber(env.BED2 or "1")]))
		P.run(0.5)
		want(other.bed ~= nil, "they lie down")
		press() P.run(0.6)
		want(not Rest.trying, "you open your eyes")
		local head = other.bed.at
		local mid = head.Position + head.LookVector * 1.6 - V.new(0, 0.6, 0)
		local s = if (other.bed.by - head.Position):Dot(head.RightVector) > 0 then 1 else -1
		for k, d in { V.new(5, 3.2, 0), V.new(1.5, 5, 2.4), V.new(3, 1.6, 3) } do
			local eye = mid + head.RightVector * d.X * s + V.new(0, d.Y, 0) + head.LookVector * d.Z
			P.shots:take(CF.lookAt(eye, mid), 55, "your friend " .. k, 40, P.sea())
		end
		P.run(0.3)
	end
	local t = 0
	local last, stages, seen = "", {}, 0
	local wakeAt = if part == "early" then 3 elseif part == "wake" then 5 else 99
	local done, peeped = false, false
	local function where()
		if not g then return "" end
		local o = Herd.all[g.w.id]
		local d = me.bed and (g.w.pos - me.bed.at.Position) * FLAT
		return string.format("lodger %s stage %d %s/%s at %.1f,%.1f, %.1f off, mode %s", g.plan, g.stage, g.w.state, g.w.mood, house:PointToObjectSpace(g.w.pos).X, house:PointToObjectSpace(g.w.pos).Z, d and d.Magnitude or -1, o and o.lodge and o.lodge.body.mode or "?")
	end
	if part == "friend" then
		P.run(4.8)
		e:say2(Net.Act, "settle", true)
	end
	while t < 75 and not done do
		P.run(1 / 30) t += 1 / 30
		local n = Sleep.night
		local now = if n then n.round .. (if n.shut then "s" else "h") else (if Rest.trying then "trying" else "awake")
		if part == "noise" and n and n.round == 2 and not n.shut then
			Noise.emit(house.Position + V.new(0, 0, 30), 92, 0, nil, "x")
		end
		if now ~= last then
			last = now
			line(now)
			if g then P.say("   " .. where()) end
			if n and not n.shut then
				P.run(0.75) t += 0.75
				P.shot("blink " .. n.round .. string.format(" %.1f", Director.hour), 45)
				if g then
					P.say("   " .. where())
					stages[n.round] = g.stage
					local o = Herd.all[g.w.id]
					want(o and ((o.pos - g.w.pos) * FLAT).Magnitude < 0.8, "drawn where it is", o and o.pos, g.w.pos)
				end
				if n.who then
					P.say(string.format("   %s %s at %.1f,%.1f", n.who.kind, n.who.state, house:PointToObjectSpace(n.who.pos).X, house:PointToObjectSpace(n.who.pos).Z))
					local first = part == "window" and not peeped
					peeped = true
					if first and env.STARE then
						-- and you sit up
						if device == "keys" then P.tap("W", 0.1) else press() end
						local o, sp = n.who.pos, house:PointToObjectSpace(n.who.pos)
						P.say(string.format("   it's a %s, at %.1f,%.1f, ground %.1f under the floor", n.who.kind, sp.X, sp.Z, -sp.Y))
						for k, d in { V.new(5, 5, 6), V.new(-4, 6, -5) } do
							local mid = o + V.new(0, 5.6, 0)
							P.shots:take(CF.lookAt(mid + n.who.face * d.Z + n.who.face:Cross(V.new(0, 1, 0)) * d.X + V.new(0, d.Y - 5, 0), mid), 60, "it " .. k, 40, P.sea())
						end
						for k = 1, 6 do P.run(0.35) P.shot("stare " .. k, 45) P.say("   " .. n.who.state .. "/" .. n.who.mood .. " " .. tostring(n.who.prey)) end
						done = true
					end
				end
				if part == "friend" and n.round == 2 then
					e:say2(Net.Act, "rise")
					P.run(0.4)
					want(string.find(said, "Friend woke you") ~= nil, "it says who woke you:", said)
					want(not Rest.trying and Rest.lid < 0.4, "and you're awake")
					done = true
				elseif n.round == wakeAt then
					if g then P.shot("just before") end
					if device == "keys" then P.tap("W", 0.1) else press() end
					done = true
				end
			elseif n then
				P.run(0.9) t += 0.9
				if n.round < 3 then P.shot("shut") end
				want(Rest.lid > 0.98, "they're shut", Rest.lid)
			elseif last == "awake" and t > 6 then
				done = true
			end
		end
		if me.caught then done = true end
	end
	line("over")
	sounds("so far")
	if part == "lodger" then
		want(me.caught == g.w.id, "it has you:", tostring(me.caught), where())
		P.run(0.9) P.shot("its hands") line("caught") P.say("   " .. where())
		want(Body.bed == nil and me.bed == nil, "off the bed")
		if device == "touch" then
			P.down(L, 120, 280) P.run(0.05) P.move(L, 190, 190) P.run(3) P.up(L)
		else
			e:key("W", true) P.run(3) e:key("W", false)
		end
		want(me.caught == nil, "and you can pull it off")
		P.run(0.4) P.shot("free") P.say("   " .. where()) line("free")
	elseif part == "wake" then
		for k = 1, 6 do P.run(0.3) P.say("   " .. where()) P.shot("awake " .. k, 45) end
		want(not me.caught, "it hasn't got you")
		want(g.plan == "bolt" or g.plan == "back" or g.plan == "in", "it goes back in the wall:", g.plan)
		P.run(3) P.say("   " .. where())
		want(g.plan == "back" or g.plan == "in", "and it's in it", g.plan)
	elseif part == "quiet" then
		want(Director.hour > 5.2 and Director.hour < 5.7, "it's morning:", Director.hour)
		want(me.hp > 95, "mended:", me.hp)
		want(me.food < fed - 0.02 and me.food > 0.4, "hungrier:", me.food)
	elseif part == "early" then
		want(Director.hour ~= hour0 and not Sleep.night, "it stops there:", Director.hour)
	elseif part == "window" then
		want(peeped, "there was somebody at the window")
	elseif part == "knock" then
		for k = 1, 5 do P.run(0.7) line("knock " .. k) for _, w in Brain.all do P.say(string.format("   %s %s knocks %s at %.1f,%.1f", w.kind, w.state, tostring(w.knocks), house:PointToObjectSpace(w.pos).X, house:PointToObjectSpace(w.pos).Z)) end end
	elseif part == "noise" then
		want(string.find(said, "Something woke you"), "it wakes you:", said)
	end
	if Body.bed then
		P.run(1)
		P.shot("awake")
		press() P.run(0.3)
		if not Body.bed.up then press() end -- (that only opened your eyes)
		P.run(1.2)
		line("up")
	end
	want(me.bed == nil and Body.bed == nil, "up again")
	want(Rest.lid < 0.02, "eyes open", Rest.lid)
	P.run(0.5)
	P.shot("on your feet")
	local p0 = me.pos
	if device == "keys" then
		local far = 0
		for _, k in { "S", "W", "D" } do e:key(k, true) P.run(0.7) e:key(k, false) far = math.max(far, (me.pos - p0).Magnitude) end
		want(far > 1.5, "and you can walk", far)
	end
	sounds("after")
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " wrong")
end
