-- the whole game, both halves, with somebody at the controls. Arguments: which story to play; SHOTS=1 writes pictures.
local process = require("@lune/process")
local Engine = require("./engine")
local Snapshot = require("./snapshot")
local Screen = require("./screen")
local roblox = require("@lune/roblox")
local V, V2, CF = roblox.Vector3, roblox.Vector2, roblox.CFrame

local story = process.args[1] or "walk"
local began, mark = os.clock(), 0
local function phase(name) -- PHASES=1 says where the time goes
	if process.env.PHASES then
		print(string.format("%-28s %5.1f s", name, os.clock() - began - mark))
		mark = os.clock() - began
	end
end
local touch = process.env.TOUCH ~= nil
local usage = if process.env.USAGE then { set = {}, get = {}, call = {}, event = {} } else nil
-- DATA=file: what's in the store when it starts, for somebody who's been before (tests/save.luau writes one with KEEP=file)
local data = if process.env.DATA then require("@lune/serde").decode("json", require("@lune/fs").readFile(process.env.DATA)) else nil
local e = Engine.open(process.env.PLACE or "build/x.rbxl", { studio = story == "departure", motes = process.env.SHOTS ~= nil, usage = usage, data = data, quiet = process.env.LOUD == nil, uis = if touch then nil else { TouchEnabled = false, KeyboardEnabled = true, MouseEnabled = true } })
e.identity = CF.new()
phase("read the place")
local game_ = e.game
local rs, sss = game_:GetService("ReplicatedStorage"), game_:GetService("ServerScriptService").Server
local Land = e:require(rs.Shared.Land, "server")
e.land, e.landMaterial = Land.height, Land.material

local P = { e = e, clock = 0, shots = Snapshot.new(e), Land = Land, V = V, V2 = V2, CF = CF, dt = 1 / 30 }
local function server(n) return e:require(sss[n], "server") end
local function client(n) return e:require(rs.Client[n], "client") end
P.server, P.client = server, client
e.flash = function() return client("Sky").flash end

-- in every scene: is each body near you where the server says it is, and did anything hit you that you couldn't see?
local watch = { hurts = 0, unseen = 0, worst = 0, far = 0, frames = 0, told = 0 }
local function gapOf(w)
	local o = client("Herd").all[w.id]
	if not o then return 99, "no body" end
	if o.level == 4 or o.mesh.Parent == nil then return 98, "hidden" end
	local feet = math.min(o.w.feet[1].at.Y, o.w.feet[2].at.Y)
	return math.max(((o.w.x - w.pos) * V.new(1, 0, 1)).Magnitude, math.abs(feet - w.pos.Y) - 1), string.format("body at %.1f,%.1f,%.1f", o.w.x.X, feet, o.w.x.Z)
end
function P.run(secs, each)
	local n = math.max(1, math.floor(secs / P.dt + 0.5))
	for i = 1, n do
		e:frame(P.dt)
		P.clock += P.dt
		if watch.on then
			local me = client("Body").feet
			for _, w in server("Brain").all do
				if not w.dead and (w.pos - me).Magnitude < 20 and w.state ~= "down" and w.state ~= "rise" and w.t > 0.5 and not (w.kind == "lodger" and w.state == "root") then
					local gap = gapOf(w)
					watch.frames += 1
					watch.worst = math.max(watch.worst, gap)
					if gap > 3 then
						watch.far += 1
						if process.env.STRAY and (watch.last or -9) < P.clock - (tonumber(process.env.STRAY) or 1.5) then
							watch.last = P.clock
							local o = client("Herd").all[w.id]
							if o and o.level ~= 4 and o.w.rise then
								local function f(v) return if v then string.format("%.1f,%.1f", v.X, v.Z) else "nothing" end
								P.say(string.format("STRAY %.1f: %s %s for %.2f s at %s, real %s vel %s slide %s | shown %s, going %s | body r %s rv %s d %s sway %s loose %s rise %.2f since %s, level %d of %d, dist %.0f | heights: really %.1f told %.1f feet %.1f %.1f hips %.1f", gap, w.kind, w.state, w.t, f(w.pos), f(w.real), f(w.vel), f(w.slide), f(o.pos), f(o.vel), f(o.w.r), f(o.w.rv), f(o.w.d), f(o.w.sway), tostring(o.w.pts ~= nil), o.w.rise, tostring(o.down), o.level, client("Quality").level.rate, o.dist, w.pos.Y, o.pos.Y, o.w.feet[1].at.Y, o.w.feet[2].at.Y, o.w.z or 0))
							end
						end
					end
				end
			end
		end
		if each then each(i * P.dt) end
	end
end
local screens = {}
-- how high the tide is, and a way to have it be some other time of day
function P.sea() return e:require(rs.Shared.Sea, "server").level(e.now + 1000 - (e.workspace:GetAttribute("Began") or e.now + 1000)) end
function P.shot(note, within)
	if process.env.SHOTS then
		table.insert(screens, Screen.take(e, note))
		P.shots:take(e.camera.CFrame, e.camera.FieldOfView, note, within or 150, P.sea())
	end
end
function P.say(...) print(string.format("%6.1f", P.clock), ...) end
function P.look(x, y) -- turn to face a place
	local B = client("Body")
	local eye = B.cf.Position
	local d = V.new(x, y or eye.Y, 0)
	return d
end
function P.face(at)
	local B = client("Body")
	local d = at - B.cf.Position
	B.yaw = math.atan2(-d.X, -d.Z)
	B.pitch = math.atan2(d.Y, math.sqrt(d.X * d.X + d.Z * d.Z))
end
-- the floor of the building that's there (up the river they're not all at the one height)
function P.floor(x, z)
	local near, hit = math.huge, nil
	for _, h in e:require(rs.Shared.Nav, "server").houses do
		local d = (h.at - V.new(x, 0, z)).Magnitude
		if d < near then near, hit = d, h end
	end
	return hit.cf.Y
end
-- puts the body somewhere without walking there
function P.put(x, z, y)
	local r = e.player.Character.HumanoidRootPart
	local Nav = e:require(rs.Shared.Nav, "server")
	r.CFrame = CF.new(x, y or ((if Nav.cell(V.new(x, 14, z)) > 0 then (if process.env.COUNTY == "ellery" then P.floor(x, z) else 13.6) else Land.height(x, z)) + 2.95), z) * r.CFrame.Rotation
	P.run(0.3)
end
function P.tap(key, secs)
	e:key(key, true)
	P.run(secs or 0.07)
	e:key(key, false)
	P.run(0.07)
end
function P.click(n, secs)
	e:button(n, true)
	P.run(secs or 0.07)
	e:button(n, false)
	P.run(0.07)
end
function P.has(label)
	-- (not on anything that's been put away altogether: the test panel's behind the title, with a START of its own)
	for _, g in e.player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled then
			for _, d in g:GetDescendants() do
				if d:IsA("TextButton") and d.Text == label then return d end
			end
		end
	end
	return nil
end
-- What's in the way of pressing that: another button beside it on the same sheet, put there after it, with its middle under it
function P.under(d)
	local up = d.Parent
	-- (nothing here sets out a row or a grid, so everything in one's in the same place)
	if up:FindFirstChildOfClass("UIListLayout") or up:FindFirstChildOfClass("UIGridLayout") then return nil end
	local at, size = d.AbsolutePosition, d.AbsoluteSize
	local x, y, past = at.X + size.X / 2, at.Y + size.Y / 2, false
	for _, o in up:GetChildren() do
		if o == d then past = true
		elseif o:IsA("GuiButton") and o.Visible and (o.ZIndex > d.ZIndex or (past and o.ZIndex == d.ZIndex)) then
			local a, s = o.AbsolutePosition, o.AbsoluteSize
			if x > a.X and x < a.X + s.X and y > a.Y and y < a.Y + s.Y then return o end
		end
	end
	return nil
end
function P.press(label)
	-- a button on the screen, by what's written on it
	local d = P.has(label)
	if not d then return false end
	local over = P.under(d)
	if over then
		-- (nobody could. A thumb gets whatever's on top)
		P.say("WRONG:", label, "is under", if over:IsA("TextButton") and over.Text ~= "" then over.Text else over.Name)
		return false
	end
	local was = e.cx
	e.cx = "client"
	e.signal(e.unwrap(d), "Activated"):Fire()
	e.cx = was
	return true
end
-- the square with that in it, on a sheet of the pack's kind: "Contents", "WornGear", "ON YOU", "PUT AWAY"; and a touch on it
function P.thing(name, within)
	for _, d in e.player.PlayerGui:GetDescendants() do
		if d:IsA("TextButton") and d:GetAttribute("Holds") == name and d.Visible then
			local up = d.Parent
			while up and up.Name ~= within and within do up = up.Parent end
			if up then return d end
		end
	end
	return nil
end
function P.touch(d)
	local was = e.cx
	e.cx = "client"
	e.signal(e.unwrap(d), "Activated"):Fire()
	e.cx = was
	return true
end
function P.finger(id) return { id = id, Position = V.zero, UserInputType = roblox.Enum.UserInputType.Touch, KeyCode = 0 } end
function P.down(f, x, y) f.Position = V.new(x, y, 0) e:fire("UserInputService", "TouchStarted", f, false) end
function P.move(f, x, y) f.Position = V.new(x, y, 0) e:fire("UserInputService", "TouchMoved", f, false) end
function P.up(f) e:fire("UserInputService", "TouchEnded", f, false) end
function P.herd()
	local out = {}
	for id, w in server("Brain").all do
		table.insert(out, string.format("%d %s %s@%.0f,%.0f c%d hp%.0f", id, w.kind, w.state, w.pos.X, w.pos.Z, w.cell, w.hp))
	end
	table.sort(out)
	return table.concat(out, " | ")
end

-- the pretend engine asks Land for the ground directly, so carving 130,000 cells of it is only worth it when that's
-- what's being tested (tests/world.luau, and the runs on Roblox's own servers)
if not process.env.TERRAIN then server("Build").terrain = function() end end
if story=="wall_rifle" then server("Finds").trial=true end
e:start(sss.Main, "server")
phase("server builds the world")
e:join()
do
	local Net = e:require(rs.Shared.Net, "server")
	e.signal(e.unwrap(Net.Report), "OnServerEvent"):Connect(function(_, kind, text)
		if kind == "fault" then
			P.say("CLIENT FAULT", string.sub(tostring(text), 1, 700))
		elseif process.env.NOTES then
			P.say("note", kind, string.sub(tostring(text), 1, 300))
		end
	end)
end
e:start(game_:GetService("StarterPlayer").StarterPlayerScripts.Boot.Main, "client")
local t0 = os.clock()
P.run(0.5)
P.shot("loading")
for _ = 1, 400 do
	P.run(0.1)
	if P.has("PLAY") then
		assert(not server("People").all[e.player])
		P.mode = true
		-- MENU=n: stays on the first page for a while, and takes n pictures of what's behind it
		for i = 1, tonumber(process.env.MENU) or 0 do
			P.run(tonumber(process.env.EVERY) or 2.4)
			P.shot("menu " .. i, 260)
		end
		-- MATE=1: there's somebody else here already, and it's their county
		if process.env.MATE then
			e:join2("Friend") P.run(0.3)
			e:say2(e.game:GetService("ReplicatedStorage"):FindFirstChild("Report", true), "room", true)
		end
		-- WAYS=1: a picture of every page there is on the way in
		local ways = process.env.WAYS
		local function look(note) if ways then P.shot(note, 260) end end
		P.run(if ways then 1.4 else 0.1)
		look("the menu")
		if ways then
			P.press("SETTINGS") P.run(1) look("settings, from the menu")
			P.client("Hud").shut() P.run(1.2)
		end
		P.press("PLAY")
		P.run(if ways then 1.2 else 0.1)
		look("who with")
		if ways or story == "departure" then
			P.press("SOLO")
			P.run(1.2)
			look("solo")
		end
		if story == "departure" then
			if not P.press("START") then P.press("CARRY ON") end
			P.run(.3)
			if P.has("GO IN") then P.press("GO IN") end
			P.run(1)
			assert(P.has("TRY AGAIN") and P.has("PLAY HERE") and not server("People").all[e.player])
			P.press("PLAY HERE")
		else
			if ways then P.press("BACK") P.run(1) end
			P.press("CO-OP")
			P.run(if ways then 1.4 else 0.3)
			look("co-op")
			if ways then
				local list = e.unwrap(e.player.PlayerGui):FindFirstChild("List", true)
				e.wrap(list).CanvasPosition = V2.new(0, 210)
				P.press("IT LISTENS") P.run(tonumber(process.env.WAIT) or 4) look("co-op, further down")
			end
			if process.env.MATE then P.press("START WITHOUT THEM") end
			if not P.press("START") then P.press("CARRY ON") end
		end
		for _ = 1, 60 do
			P.run(0.1)
			if P.has("GO IN") then
				P.run(if ways then 1 else 0.1)
				P.shot("the way in")
				P.press("GO IN")
			end
			if server("People").all[e.player] then break end
		end
		break
	end
end
P.run(1)
P.say(string.format("in, after %.1fs of real time; character %s", os.clock() - t0, tostring(e.player.Character)))
phase("client loads and enters")
do
	local Brain = server("Brain")
	local was = Brain.hurt
	Brain.hurt = function(player, by, damage, from, how)
		if player == e.player then
			local gap, how = gapOf(by)
			watch.hurts += 1
			if gap > 3 and e.now - (P.jumped or -9) > 2.5 then -- (just set down the other end of the county, by a test, there's nobody drawn round them yet)
				watch.unseen += 1
				if watch.told < 5 then
					watch.told += 1
					P.say("HIT BY SOMETHING NOT THERE:", by.kind, "really at", string.format("%.1f,%.1f,%.1f", by.pos.X, by.pos.Y, by.pos.Z), how)
				end
			end
		end
		return was(player, by, damage, from, how)
	end
	watch.on = true
end
local t1, c1 = os.clock(), P.clock
local ok, why = xpcall(function() require("./stories/" .. story)(P) end, function(x) return tostring(x) .. "\n" .. debug.traceback() end)
if not ok then print("STORY BROKE: " .. why) end
P.say(string.format("done: %.1fs of play took %.1fs", P.clock - c1, os.clock() - t1))
P.say(string.format("bodies near you: furthest from where it really was %.1f, more than 3 off in %d of %d looks; hurt %d times, %d of them by something not there", watch.worst, watch.far, watch.frames, watch.hurts, watch.unseen))
phase("the story")
-- what the flight recorder would have to say
for name, d in e.data do
	for k, v in d do if name == "Flight" then for _, l in game_:GetService("HttpService"):JSONDecode(v).lines do if string.find(l, "fault") then print("REC", l) end end end end
end
local n = 0
for m, c in e.faults do n += 1 if n < 12 then print("FAULT x" .. c, string.sub(m, 1, 600)) end end
if process.env.SHOTS then
	Screen.save((process.env.OUT or "build/play.json") .. ".screens", screens)
	-- MID=x,z puts the ground of the pictures round somewhere else
	local mid = string.split(process.env.MID or (if process.env.COUNTY == "ellery" then "-60,40" else "0,104"), ",")
	local tones = { Asphalt = { 0.185, 0.185, 0.19 }, Pavement = { 0.36, 0.355, 0.34 }, LeafyGrass = { 0.30, 0.24, 0.16 }, Grass = { 0.22, 0.26, 0.14 }, Ground = { 0.27, 0.22, 0.17 }, Mud = { 0.20, 0.165, 0.13 }, Rock = { 0.34, 0.34, 0.33 }, Limestone = { 0.30, 0.29, 0.26 }, Sand = { 0.42, 0.39, 0.32 }, Cobblestone = { 0.33, 0.33, 0.32 }, Basalt = { 0.20, 0.20, 0.21 }, Concrete = { 0.40, 0.39, 0.37 } }
	local fs = require("@lune/fs")
	P.shots:save(process.env.OUT or "build/play.json", Snapshot.kept("tones 5" .. mid[1] .. "," .. mid[2] .. fs.readFile("src/shared/Land.luau") .. (if process.env.COUNTY == "ellery" then fs.readFile("src/shared/Ellery/Land.luau") else "") .. fs.readFile("src/shared/Hash.luau"), function()
		return Snapshot.ground(function(x, z) return Land.height(x, z) end, function(x, z) return tones[Land.material(x, z).Name] or { 1, 0, 1 } end, tonumber(mid[1]), tonumber(mid[2]), if process.env.MID then 200 else 300, 3, function(x, z)
			return Land.water(x, z, -1e3), Land.water(x, z, 50) == 50
		end)
	end))
end
phase("saving pictures")
if usage then require("./usage")(e, usage, "build/usage.luau") end
