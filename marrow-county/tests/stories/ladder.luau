-- down an iron ladder off the quay, hang there, let go, and back up it
return function(P)
	local e, V, Land = P.e, P.V, P.Land
	local env = require("@lune/process").env
	local Body, Interact = P.client("Body"), P.client("Interact")
	local Sea = e:require(e.game:GetService("ReplicatedStorage").Shared.Sea, "server")
	P.server("Director").calm = true
	local want = tonumber(env.LEVEL or "-2")
	local at = 0
	for t = 0, 1400, 5 do
		if math.abs(Sea.level(t) - want) < 0.12 then at = t break end
	end
	e.workspace:SetAttribute("Began", e.now + 1000 - at)
	if env.PART == "mate" then
		-- the same again as a friend sees it: yours is recorded, then theirs plays it back alongside
		local rs = e.game:GetService("ReplicatedStorage")
		local Net, People, Others = e:require(rs.Shared.Net, "server"), P.server("People"), P.client("Others")
		P.run(1)
		local mate = e:join2("Friend")
		local tape
		e.toMate = function(name, _, what) if name == "Crew" and typeof(what) == "buffer" and tape then table.insert(tape, { t = P.clock, what = what, root = e.player.Character.HumanoidRootPart.CFrame }) end end
		e:say2(Net.Report, "ready")
		P.run(0.6)
		local other, me = People.all[mate], People.all[e.player]
		other.bornAt, me.bornAt = P.clock + 999, P.clock + 999
		local function record(secs, each)
			tape = {}
			local t0 = P.clock
			P.run(secs, each)
			local out = { from = t0, long = secs, tape = tape }
			tape = nil
			return out
		end
		local function play(r, shift, name, every)
			local t0, i, n = P.clock, 1, 1
			while P.clock - t0 < r.long do
				local t = P.clock - t0
				while r.tape[i] and r.tape[i].t - r.from <= t do
					e:say2(Net.Crew, r.tape[i].what)
					other.root.CFrame = r.tape[i].root + shift
					i += 1
				end
				P.run(1 / 30)
				if P.clock - t0 >= n * every then
					local m = Others.all[mate]
					P.face(m.pos + V.new(0, 3, 0))
					P.run(0.001)
					P.say(string.format("%s %.2f: they're at %.1f,%.2f,%.1f, drawn %.1f,%.2f,%.1f %s%s", name, t, other.root.CFrame.X, other.root.CFrame.Y - 2.95, other.root.CFrame.Z, m.w.pose.Pelvis.X, m.w.pose.Pelvis.Y, m.w.pose.Pelvis.Z, if m.said.swimming then "SWIMS" else "", if m.said.ladder then "LADDER" else ""))
					P.shot(string.format("%s %.1f", name, t), 130)
					n += 1
				end
			end
		end
		P.put(467, 298.6)
		Body.yaw, Body.pitch = math.pi, -0.9
		P.run(0.6)
		local began = P.clock
		local down = record(4.6, function()
			local t = P.clock - began
			e:key("E", t > 0.2 and t < 0.3)
			e:key("S", t > 1.6)
		end)
		e:key("S", false)
		P.put(521, 309, (if want > 1 then want - 1.7 else nil))
		P.run(0.5)
		play(down, V.new(61, 0, 0), "down", 0.6)
		if want > 1 then
			-- and swimming past
			P.put(500, 330, want - 1.7)
			Body.yaw, Body.pitch = math.pi / 2, -0.1
			P.run(1)
			local t1 = P.clock
			local swim = record(5, function()
				local t = P.clock - t1
				e:key("W", t > 1 and t < 4)
			end)
			e:key("W", false)
			P.put(494, 336, want - 1.7)
			P.run(0.5)
			play(swim, V.new(0, 0, 0), "swim", 0.6)
		end
		return
	end
	local x, z, y, yaw = 467, 298.6, nil, math.pi
	if env.PART == "boat" then x, z, y, yaw = 479.6, 443.6, 9.95, math.pi end
	P.put(x, z, y)
	Body.yaw, Body.pitch = yaw, -0.9
	P.run(1.2)
	local function how(note)
		local c, l = Interact.choice, Body.ladder
		P.say(string.format("%-16s at %.1f,%.2f,%.1f  %s%s  down %.2f  in %.2f effort %.2f  offers %s", note, Body.feet.X, Body.feet.Y, Body.feet.Z, if Body.climb then "CLIMBING " elseif l then "ON IT " elseif Body.swimming then "SWIMS " elseif Body.grounded then "stands " else "in the air ", "", if l then l.at else -1, Body.water, Body.effort, if c then c.verb .. " " .. c.label else "-"))
	end
	how("at the top")
	P.shot("at the top", 400)
	local function press(k) e:key(k, true) P.run(0.1) e:key(k, false) end
	press("E")
	for i = 1, 5 do P.run(0.2) P.shot("over " .. i, 400) end
	how("over the edge")
	P.run(0.4)
	Body.pitch = -0.2
	P.run(0.2)
	how("on it")
	P.shot("on it", 400)
	e:key("S", true)
	for i = 1, 4 do P.run(0.3) P.shot("down " .. i, 400) end
	e:key("S", false)
	P.run(0.5)
	how("part way")
	Body.pitch = -1.2
	P.run(0.2)
	P.shot("looking down", 400)
	Body.pitch = -0.1
	e:key("S", true)
	for i = 1, 14 do
		P.run(0.25)
		if not Body.ladder then break end
	end
	e:key("S", false)
	how("at the bottom")
	P.run(1)
	how("a second later")
	P.shot("at the bottom", 400)
	Body.pitch = 0.3
	P.run(0.3)
	how("looking up")
	press("E")
	P.run(0.7)
	how("back on")
	P.shot("back on", 400)
	e:key("W", true)
	for i = 1, 30 do
		P.run(0.25)
		if i % 3 == 0 then how("going up") end
		if i == 4 then P.shot("going up", 400) end
		if not Body.ladder and not Body.climb and Body.grounded then break end
		if Body.climb then P.shot("over the top " .. i, 400) end
	end
	e:key("W", false)
	P.run(0.6)
	how("at the top again")
	P.shot("at the top again", 400)
end
