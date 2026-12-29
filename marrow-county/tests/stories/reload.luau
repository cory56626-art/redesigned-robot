-- one press. An empty gun loads itself when you let it down; any jam's cleared by asking once; and none of it when you've
-- said stop, or you're running, or there's something in the way. TOUCH=1: with a thumb
local process = require("@lune/process")
return function(P)
	local e, V = P.e, P.V
	local rs = e.game:GetService("ReplicatedStorage")
	local Guns = e:require(rs.Shared.Guns, "client")
	local Body, Hands, Gun, Guard = P.client("Body"), P.client("Hands"), P.client("Gun"), P.client("Guard")
	local People, Director, Brain = P.server("People"), P.server("Director"), P.server("Brain")
	local me = People.all[e.player]
	Director.calm = true
	for _, w in Brain.all do Brain.remove(w) end
	P.put(18, 330)
	P.run(2)
	P.dt = 1 / 60
	local touch = process.env.TOUCH ~= nil
	local bad = 0
	local function want(ok, ...) if not ok then bad += 1 P.say("WRONG:", ...) end end
	local thumb = P.finger(7)
	local function trigger(down)
		if touch then
			if down then
				local f = e.wrap(e.player.PlayerGui.Touch.use)
				P.down(thumb, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2)
			else P.up(thumb) end
		else e:button(1, down) end
	end
	local function press(secs) trigger(true) P.run(secs or 0.06) trigger(false) end
	local function hold(name, load, spare)
		local g = Guns.all[name]
		local t = People.tool(name, 1, load)
		t.seed, t.rev = 0, 0
		repeat
			t.seed += 1
			local good = true
			for r = 1, 24 do good = good and Guns.pull(g, 0.9, t.seed, r, 1) == "fire" end
		until good
		me.slots, me.hand = { t, { name = "hammer", wear = 1 } }, 1
		me.counts[g.ammo] = spare
		People.sendBag(me)
		P.run(1.1)
		return t, g
	end
	if touch then press(0.05) P.run(1) end
	local function till(secs, f) local from = P.clock repeat P.run(1 / 60) if f() then return P.clock - from end until P.clock - from > secs return nil end
	for _, name in (process.env.GUN and { process.env.GUN }) or { "gun38", "gun12", "rifle" } do
		-- the last one in it, fired; and then nothing at all
		local t, g = hold(name, Guns.load(1, 0, 0, 1), 3)
		press()
		local shot = till(2.5, function() return Gun.live == 0 end)
		want(shot, name, "didn't fire")
		local began = till(5, function() return Gun.busy == "load" end)
		local full = began and till(12, function() return Gun.busy == "" end)
		P.say(string.format("%-6s fired; began to load itself after %.1f s, done in %.1f, %d in it, %d left", name, began or -1, full or -1, Gun.live, me.counts[g.ammo] or 0))
		want(began and full and Gun.live >= math.min(3, g.holds) and (Guns.read(t.load)) == Gun.live, name, "didn't load by itself")
		-- said stop: it stays stopped
		t = hold(name, Guns.load(1, 0, 0, 1), 9)
		press()
		till(2.5, function() return Gun.live == 0 end)
		if till(5, function() return Gun.busy == "load" end) then
			-- hammering at it with nothing in it doesn't put you off
			for _ = 1, 3 do P.run(0.1) press() end
			want(Gun.busy == "load" or Gun.live > 0, name, "a press too many, and it stopped", Gun.busy, Gun.live)
			till(8, function() return Gun.live > 0 end)
			if Gun.busy == "load" and Gun.live < g.holds then
				press()
				till(4, function() return Gun.busy == "" end)
			elseif Gun.live >= g.holds then
				till(2, function() return Gun.busy == "" end) -- (there's only the one goes in it)
			end
			local n = Gun.live
			want(n > 0 and n < math.max(2, g.holds), name, "it didn't stop when it was told", n)
			want(not till(3, function() return Gun.busy == "load" end), name, "started again, after you'd said stop")
			P.say(name, "stopped with", n, "in it")
		end
		-- off at a run: not while you're running, and as soon as you've stopped
		if not touch then
			hold(name, Guns.load(1, 0, 0, 1), 6)
			press()
			till(2.5, function() return Gun.live == 0 end)
			e:key("W", true) e:key("LeftShift", true)
			want(not till(2.5, function() return Gun.busy == "load" end), name, "loading, at a run")
			e:key("W", false) e:key("LeftShift", false)
			local s = till(3, function() return Gun.busy == "load" end)
			want(s, name, "never got round to it after the run")
			-- a shove in the middle of it, and it picks up again
			P.run(0.4)
			e:key("V", true) P.run(0.05) e:key("V", false)
			P.run(0.5)
			local again = till(3, function() return Gun.busy == "load" end)
			till(12, function() return Gun.busy == "" end)
			want(Gun.live > 0, name, "never finished, after a shove", again)
		end
		-- jammed: one press, and it's cleared
		t = hold(name, Guns.load(2, 0, 3, 1), 0)
		want(Gun.jam > 0, "that isn't jammed")
		press()
		local clear = till(8, function() return Gun.jam == 0 and Gun.busy == "" end)
		want(clear and select(3, Guns.read(t.load)) == 0, name, "one press didn't clear it")
		P.say(string.format("%-6s jammed three deep: one press, clear in %.1f s", name, clear or -1))
		P.run(0.5)
	end
	-- nothing to put in it: nothing happens
	hold("gun38", Guns.load(1, 0, 0, 1), 0)
	press()
	want(not till(3, function() return Gun.busy == "load" end), "loading, with nothing")
	P.say(if bad == 0 then "ALL RIGHT" else bad .. " WRONG")
end
