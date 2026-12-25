-- vaulting/climbing near walls never clips through, and stays separate from searching and boarding. TOUCH=1: with thumbs
local roblox = require("@lune/roblox")
return function(P)
	local e, V = P.e, P.V
	local process = require("@lune/process")
	local THUMB = process.env.TOUCH ~= nil
	local Body, Interact, Doors = P.client("Body"), P.client("Interact"), P.client("Doors")
	local Openings, Director, Brain, People = P.server("Openings"), P.server("Director"), P.server("Brain"), P.server("People")
	local tags = e.game:GetService("CollectionService")
	local me = People.all[e.player]
	Director.calm = true
	me.bornAt = 1e9
	for _, w in Brain.all do Brain.remove(w) end
	local right, wrong = 0, 0
	local function want(ok, what, more)
		if ok then right += 1 else wrong += 1 end
		P.say(if ok then "right:" else "WRONG:", what, more or "")
	end
	local gui = e.player.PlayerGui.Touch
	local R = P.finger(2)
	local function press(name, secs)
		if THUMB then
			local f = gui[name]
			want(f.Visible, name .. " is on the screen")
			P.down(R, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2) P.run(secs or 0.08) P.up(R) P.run(0.05)
		else
			P.tap(if name == "context" then "E" else "Space", secs or 0.08)
		end
	end
	local created = {}
	local function block(name, size, pos, canQuery)
		e.cx = "server"
		local p = e.wrap(roblox.Instance.new("Part"))
		p.Name = name
		p.Anchored = true
		p.CanCollide = true
		p.CanQuery = if canQuery == nil then true else canQuery
		p.Size = size
		p.CFrame = roblox.CFrame.new(pos.X, pos.Y, pos.Z)
		p.Parent = e.workspace
		table.insert(created, p)
		return p
	end
	local function clearRig()
		for _, p in created do
			p:Destroy()
		end
		table.clear(created)
	end

	-- 1. Open ground away from ledges: touch climb button stays hidden
	P.put(4, 240) P.face(V.new(4, Body.cf.Position.Y, 220)) P.run(0.8)
	if THUMB then
		want(not gui.climb.Visible, "climb button is hidden away from ledges")
	else
		want(Interact.vault == nil, "no vault prompt away from ledges")
	end

	-- 2. Objects of depth 1.2, 1.6, 1.9 studs flush against a solid wall (must reject both vault and climb)
	local base = V.new(0, 120, 0)
	local floor = block("TestFloor", V.new(80, 1, 80), base + V.new(0, -0.5, 0))
	local wall = block("TestWall", V.new(12, 10, 0.8), base + V.new(0, 5, -5))
	for _, depth in { 1.2, 1.6, 1.9 } do
		local obj = block("Crate" .. depth, V.new(4, 2.5, depth), base + V.new(0, 1.25, -4.6 + depth / 2))
		P.put(base.X, base.Z - 4.6 + depth + 2.0, base.Y + 0.1)
		P.face(base + V.new(0, 2.2, -5))
		P.run(0.35)
		local l = Body.ledge()
		want(l == nil, string.format("depth %.1f flush to wall rejects ledge", depth), if l then string.format("over=%s land=%s", tostring(l.over), tostring(l.land)) else "")
		obj:Destroy()
	end

	-- 3. Deeper object (2.6 studs) flush to wall: allowed to CLIMB onto it, never VAULT through wall
	local deep = block("CrateDeep", V.new(4, 2.5, 2.6), base + V.new(0, 1.25, -4.6 + 1.3))
	P.put(base.X, base.Z - 4.6 + 2.6 + 2.0, base.Y + 0.1)
	P.face(base + V.new(0, 2.2, -5))
	P.run(0.45)
	local dl = Body.ledge()
	want(dl ~= nil and not dl.over, "depth 2.6 flush to wall allows climb, not vault", if dl then string.format("over=%s", tostring(dl.over)) else "nil")
	want(Interact.vault ~= nil and Interact.vault.verb == "CLIMB", "Interact.vault says CLIMB")
	press("climb")
	P.run(1.2)
	want(Body.feet.Z > -4.6, "climbing deep object keeps player on front side of wall", string.format("z %.2f", Body.feet.Z))

	-- 4. Searchable prop on/by a climbable counter: E/context searches, Space/climb climbs
	deep:Destroy()
	wall:Destroy()
	local counter = block("crate", V.new(5, 2.6, 3.0), base + V.new(0, 1.3, -4))
	counter:SetAttribute("Use", "search")
	e.cx = "server"
	tags:AddTag(counter, "Use")
	P.put(base.X, base.Z - 0.6, base.Y + 0.1)
	P.face(base + V.new(0, 2.0, -4))
	P.run(0.5)
	want(Interact.choice ~= nil and Interact.choice.verb == "SEARCH", "context offers SEARCH", if Interact.choice then Interact.choice.verb else "nil")
	want(Interact.vault ~= nil and (Interact.vault.verb == "CLIMB" or Interact.vault.verb == "VAULT"), "vault stays on its own button alongside SEARCH", if Interact.vault then Interact.vault.verb else "nil")
	if THUMB then
		want(gui.climb.Visible, "touch climb button appears alongside SEARCH")
	end
	if THUMB then
		local f = gui.context
		want(f.Visible, "context is on the screen")
		P.down(R, f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2)
		P.run(0.4)
		want(Interact.active ~= nil and Interact.active.key == "search", "pressing context starts SEARCH, not climbing")
		want(Body.climb == nil, "pressing context did not start climb")
		P.up(R)
		P.run(0.05)
	else
		e:key("E", true)
		P.run(0.4)
		want(Interact.active ~= nil and Interact.active.key == "search", "pressing context starts SEARCH, not climbing")
		want(Body.climb == nil, "pressing context did not start climb")
		e:key("E", false)
		P.run(0.05)
	end
	P.run(0.2)
	clearRig()
	floor:Destroy()

	-- 5. Open (smashed) window: Body.ledge() returns over=true (VAULT) and exits cleanly
	local win, s = Doors.by[105], Openings.by[105]
	Openings.smash(s, V.new(0, 0, 1))
	P.put(12.5, 12.2) P.face(win.at.Position + V.new(0, 4, 0)) P.run(0.8)
	local wl = Body.ledge()
	want(wl ~= nil and wl.over, "open window detects over=true VAULT")
	press("climb")
	P.run(1.6)
	want(Body.feet.Z > 15, "vaulting open window exits cleanly", string.format("z %.1f", Body.feet.Z))

	P.say(string.format("%d right, %d wrong", right, wrong))
	P.say(if wrong == 0 then "ALL RIGHT" else wrong .. " WRONG")
end
