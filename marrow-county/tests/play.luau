-- the whole game, both halves, with somebody at the controls. Arguments: which story to play; SHOTS=1 writes pictures.
local process = require("@lune/process")
local Engine = require("./engine")
local Snapshot = require("./snapshot")
local Screen = require("./screen")
local roblox = require("@lune/roblox")
local V, V2, CF = roblox.Vector3, roblox.Vector2, roblox.CFrame

local story = process.args[1] or "walk"
local touch = process.env.TOUCH ~= nil
local usage = if process.env.USAGE then { set = {}, get = {}, call = {}, event = {} } else nil
local e = Engine.open("build/x.rbxl", { usage = usage, quiet = process.env.LOUD == nil, uis = if touch then nil else { TouchEnabled = false, KeyboardEnabled = true, MouseEnabled = true } })
e.identity = CF.new()
local game_ = e.game
local rs, sss = game_:GetService("ReplicatedStorage"), game_:GetService("ServerScriptService").Server
local Land = e:require(rs.Shared.Land, "server")
e.land, e.landMaterial = Land.height, Land.material

local P = { e = e, clock = 0, shots = Snapshot.new(e), Land = Land, V = V, CF = CF, dt = 1 / 30 }
local function server(n) return e:require(sss[n], "server") end
local function client(n) return e:require(rs.Client[n], "client") end
P.server, P.client = server, client

function P.run(secs, each)
	local n = math.max(1, math.floor(secs / P.dt + 0.5))
	for i = 1, n do
		e:frame(P.dt)
		P.clock += P.dt
		if each then each(i * P.dt) end
	end
end
local screens = {}
function P.shot(note, within)
	if process.env.SHOTS then
		table.insert(screens, Screen.take(e, note))
		P.shots:take(e.camera.CFrame, e.camera.FieldOfView, note, within or 150)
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
-- puts the body somewhere without walking there
function P.put(x, z, y)
	local r = e.player.Character.HumanoidRootPart
	local Nav = e:require(rs.Shared.Nav, "server")
	r.CFrame = CF.new(x, y or ((if Nav.cell(V.new(x, 14, z)) > 0 then 13.6 else Land.height(x, z)) + 2.95), z) * r.CFrame.Rotation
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
	for _, d in e.player.PlayerGui:GetDescendants() do
		if d:IsA("TextButton") and d.Text == label then return d end
	end
	return nil
end
function P.press(label)
	-- a button on the screen, by what's written on it
	for _, d in e.player.PlayerGui:GetDescendants() do
		if d:IsA("TextButton") and d.Text == label then
			local was = e.cx
			e.cx = "client"
			e.signal(e.unwrap(d), "Activated"):Fire()
			e.cx = was
			return true
		end
	end
	return false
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

e:start(sss.Main, "server")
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
	if P.has("GO IN") then
		P.shot("the way in")
		P.press("GO IN")
		break
	end
end
P.run(1)
P.say(string.format("in, after %.1fs of real time; character %s", os.clock() - t0, tostring(e.player.Character)))
local t1, c1 = os.clock(), P.clock
local ok, why = xpcall(function() require("./stories/" .. story)(P) end, function(x) return tostring(x) .. "\n" .. debug.traceback() end)
if not ok then print("STORY BROKE: " .. why) end
P.say(string.format("done: %.1fs of play took %.1fs", P.clock - c1, os.clock() - t1))
-- what the flight recorder would have to say
for name, d in e.data do
	for k, v in d do if name == "Flight" then for _, l in game_:GetService("HttpService"):JSONDecode(v).lines do if string.find(l, "fault") then print("REC", l) end end end end
end
local n = 0
for m, c in e.faults do n += 1 if n < 12 then print("FAULT x" .. c, string.sub(m, 1, 600)) end end
if process.env.SHOTS then
	Screen.save((process.env.OUT or "build/play.json") .. ".screens", screens)
	local tones = { LeafyGrass = { 0.30, 0.24, 0.16 }, Grass = { 0.22, 0.26, 0.14 }, Ground = { 0.27, 0.22, 0.17 }, Mud = { 0.20, 0.165, 0.13 }, Rock = { 0.34, 0.34, 0.33 }, Pebble = { 0.33, 0.31, 0.28 } }
	P.shots:save(process.env.OUT or "build/play.json", Snapshot.ground(function(x, z) return Land.height(x, z) end, function(x, z) return tones[Land.material(x, z).Name] or { 1, 0, 1 } end, 0, 104, 300, 3))
end
if usage then require("./usage")(e, usage, "build/usage.luau") end
