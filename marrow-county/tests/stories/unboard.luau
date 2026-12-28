-- Two ways side by side, and taking boards down. DEVICE as usual
local process = require("@lune/process")
return function(P)
	local e, V = P.e, P.V
	local Openings, Brain, People = P.server("Openings"), P.server("Brain"), P.server("People")
	local Doors, Interact, Body, Hands = P.client("Doors"), P.client("Interact"), P.client("Body"), P.client("Hands")
	local me = People.all[e.player]
	local Acoustics = e:require(e.game:GetService("ReplicatedStorage").Shared.Acoustics, "client")
	P.server("Director").calm = true
	for _, w in Brain.all do Brain.remove(w) end
	local wrong = 0
	local function want(ok, what, ...)
		if not ok then wrong += 1 P.say("WRONG: " .. what, ...) end
	end
	local function c() return if Interact.choice then Interact.choice.verb .. " " .. Interact.choice.label else "-" end
	local function second() return if Interact.second then Interact.second.verb else "-" end
	local function hold(tool, planks, nails, more)
		me.slots, me.hand = { People.tool(tool or "torch", 1), more and People.tool(more, 1) or nil }, if tool then 1 else 0
		if not tool then me.slots = { nil, more and People.tool(more, 1) or nil } end
		me.counts.plank, me.counts.nails = planks or 0, nails or 0
		e.cx = "server" People.sendBag(me)
		P.run(0.7)
	end
	local function nailUp(s, n)
		e.cx = "server"
		for _ = 1, n do local slot = Openings.hold(s, me.pos) for _ = 1, 4 do Openings.blow(s, slot, 1, 1) end end
		P.run(0.3)
	end
	-- every door in the county with a window close by it in the same wall, seen from indoors
	local pairs_ = {}
	for _, d in Doors.list do
		if d.kind ~= "door" then continue end
		for _, w in Doors.list do
			if w.kind == "window" and w.house == d.house and math.abs(w.at.ZVector:Dot(d.at.ZVector)) > 0.99 then
				local p = d.at:PointToObjectSpace(w.at.Position)
				if math.abs(p.Z) < 0.5 and math.abs(p.Y) < 2 then
					table.insert(pairs_, { d = d, w = w, gap = math.abs(p.X) - d.width / 2 - w.width / 2 })
				end
			end
		end
	end
	table.sort(pairs_, function(a, b) return a.gap < b.gap end)
	P.say("doors with a window beside them", #pairs_, "closest", pairs_[1] and pairs_[1].gap)
	local tried = 0
	for i = 1, #pairs_ do
		if tried >= 7 then break end
		local d, w = pairs_[i].d, pairs_[i].w
		local sd, sw = Openings.by[d.id], Openings.by[w.id]
		-- which side's indoors
		local side = 1
		for _, s in { 1, -1 } do
			if Acoustics.houseAt(d.at * V.new(0, 3, 3 * s)) then side = s end
		end
		local mid = (d.at.Position + w.at.Position) / 2
		if process.env.PART == "down" then break end
		local stand = mid + d.at.ZVector * (3.4 * side)
		me.hp, me.bleed = 1e4, 0
		P.put(stand.X, stand.Z)
		if math.abs(Body.feet.Y - d.at.Position.Y) > 2 then continue end
		if math.abs(mid.X) < 40 and tried >= 3 and i < #pairs_ - 6 then continue end
		tried += 1
		for _ = 1, 6 do -- (whoever lives here)
			P.run(0.15)
			for _, o in Brain.all do Brain.remove(o) end
		end
		me.hp, me.bleed = 1e4, 0
		e.cx = "server" Openings.swing(sd, 0, 1)
		for k in sd.boards do Openings.drop(sd, k, false) end
		for k in sw.boards do Openings.drop(sw, k, false) end
		hold("hammer", 6, 20)
		P.face(d.at.Position + V.new(0, 4, 0)) P.run(0.4)
		P.say("pair", i, d.id, w.id, "stood", Body.feet - stand, "house", d.house, c(), sd.broken, sd.open, "alive", me.alive, me.hp, Body.alive, Body.bed ~= nil, Body.ladder ~= nil, Body.climb ~= nil, Body.fallen, P.client("Caught").by)
		nailUp(sd, 2)
		local over = V.new(0, (w.sill + w.head) / 2, 0)
		local function at(what)
			P.face(w.at.Position + over) P.run(0.4)
			want(Interact.choice and Interact.choice.way == w and Interact.choice.verb == "BOARD", i .. " " .. what .. ": looking at the window", c(), Interact.choice and Interact.choice.way and Interact.choice.way.id, w.id)
			P.face(d.at.Position + V.new(0, 4, 0)) P.run(0.4)
			want(Interact.choice and (Interact.choice.way == d or Interact.choice.key == "search"), i .. " " .. what .. ": looking at the door", c())
			if Interact.choice and Interact.choice.key == "search" then return end -- (a cupboard's in the way of it)
			return c(), Interact.use
		end
		local calm, big = at("all quiet")
		want(not calm or calm == "TAKE DOWN 2 BOARDS" and big == "BOARD", i .. " a boarded door, nobody about", calm, big)
		-- and with something hammering on the door
		e.cx = "server" Openings.bash(sd, 6, d.at * V.new(0, 3, -6 * side)) P.run(0.2)
		local hot = at("with one at the door")
		want(not hot or hot == "BRACE HOLD THE BOARDS", i .. " a boarded door being hit", hot)
		-- the button that says BOARD boards the window
		P.face(w.at.Position + over) P.run(0.4)
		if i == 1 then P.shot("both", 60) end
		P.tap("E") P.run(0.7)
		if not Interact.boarding then P.say("  why", me.counts.plank, me.counts.nails, next(sw.boards) ~= nil, Openings.free(sw), sw.o.kind, Brain.inTheWay(sw), c(), (me.pos - sw.o.pos).Magnitude, Interact.lack) end
		want(Interact.boarding and Interact.boarding.way == w, i .. " BOARD at the window lifted a plank to", Interact.boarding and Interact.boarding.way.id)
		P.tap("E") P.run(0.5)
		e.cx = "server"
		for k in sd.boards do Openings.drop(sd, k, false) end
		for k in sw.boards do Openings.drop(sw, k, false) end
		P.run(0.2)
	end
	P.say("doors tried", tried)
	want(tried >= 3 or process.env.PART == "down", "somewhere to try it", tried)

	if process.env.PART == "pairs" then
		P.say(if wrong == 0 then "unboard ALL RIGHT" else wrong .. " WRONG")
		return
	end
	-- boarded in, and out again: the farmhouse's front door, with everything you might or might not have on you
	local front, s = Doors.by[101], Openings.by[101]
	local Noise = P.server("Noise")
	local loudest = 0
	local emit = Noise.emit
	Noise.emit = function(at_, level, ...) if (at_ - s.o.pos).Magnitude < 8 then loudest = math.max(loudest, level) end return emit(at_, level, ...) end
	for _, how in { { "crowbar" }, { "hammer" }, { nil }, { "bat", "hammer" } } do
		P.put(1.5, 11.3) P.face(front.at.Position + V.new(0, 4.2, 0))
		e.cx = "server" Openings.swing(s, 0, 1)
		hold("hammer", 5, 10)
		nailUp(s, 5)
		e.cx = "server"
		hold(how[1], 0, 0, how[2])
		front.hitAt = -99
		P.run(0.4)
		want(c() == "TAKE DOWN 5 BOARDS", "offered with " .. tostring(how[1]), c())
		loudest = 0
		local t0 = P.clock
		e:key("E", true)
		local shot = false
		while next(s.boards) and P.clock - t0 < 20 do
			P.run(1 / 30)
			if not shot and Interact.active and Interact.progress > 0.5 then shot = true P.shot("taking them down, " .. tostring(how[1]), 60) end
		end
		local took = P.clock - t0
		e:key("E", false)
		P.run(0.4)
		P.say(tostring(how[1]) .. (how[2] and " and a " .. how[2] or ""), string.format("%.1f s for five, loudest %d, planks %d nails %d", took, loudest, me.counts.plank, me.counts.nails), c())
		want(not next(s.boards) and me.counts.plank == 5 and me.counts.nails == 10, "all of it back", me.counts.plank, me.counts.nails)
		want(loudest <= 48, "quietly", loudest)
		want(c() == "OPEN DOOR", "and the door opens", c())
		want(not Hands.reaching("pry"), "hands back")
	end
	-- let go halfway and only what's down is down
	hold("hammer", 5, 10) nailUp(s, 3)
	hold("crowbar", 0, 0) P.run(0.3)
	e:key("E", true) P.run(1.25) e:key("E", false) P.run(0.4)
	want(Doors.count(front) == 2 and me.counts.plank == 1, "let go after one", Doors.count(front), me.counts.plank)
	-- somebody starts on the door while you're at it: you stop, and you can hold it
	e:key("E", true) P.run(0.3)
	e.cx = "server" Openings.bash(s, 6, s.o.cf * V.new(0, 3, 6)) P.run(1.2)
	e:key("E", false) P.run(0.3)
	want(c() == "BRACE HOLD THE BOARDS" and Doors.count(front) >= 1, "it's being hit now", c(), Doors.count(front))
	-- at a window with a hammer up, the small button goes on boarding, and the shove button takes them down
	front.hitAt = -99
	local win, ws = Doors.by[105], Openings.by[105]
	hold("hammer", 3, 20)
	P.put(12.5, 11.4) P.face(win.at.Position + V.new(0, 5, 0)) P.run(0.5)
	nailUp(ws, 2)
	want(c() == "BOARD ANOTHER BOARD" and second() == "TAKE DOWN", "a window with two up", c(), second())
	local had = me.counts.plank
	P.tap("V") P.run(3.4)
	want(Doors.count(win) == 0 and me.counts.plank == had + 2, "TAKE DOWN by itself", Doors.count(win), me.counts.plank)
	-- somebody else's boards, from outside: only with something to lever with
	hold("hammer", 6, 20) nailUp(ws, 1)
	P.put(12.5, 16.5) P.face(win.at.Position + V.new(0, 5, 0))
	hold(nil, 0, 0)
	P.run(0.5)
	P.say("from outside, bare hands", c())
	want(string.sub(c(), 1, 9) ~= "TAKE DOWN", "bare hands through a window", c())
	hold("crowbar", 0, 0)
	want(c() == "TAKE DOWN THE BOARD", "with a crowbar", c())
	Noise.emit = emit
	P.say(if wrong == 0 then "unboard ALL RIGHT" else wrong .. " WRONG")
end
