-- runs only the server, with a stand-in player who is moved by hand, and watches what the infected make of it
local process = require("@lune/process")
local Engine = require("./engine")
local roblox = require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
local e = Engine.open("build/x.rbxl", { quiet = false })
local sss, rs = e.game:GetService("ServerScriptService").Server, e.game:GetService("ReplicatedStorage")
local Land = e:require(rs.Shared.Land, "server")
e.land, e.landMaterial = Land.height, Land.material
e:start(sss.Main, "server")
e:join()
local dt = 1 / 20
local function run(seconds, each)
	for i = 1, seconds / dt do
		e:frame(dt)
		if each then each(i * dt) end
	end
end
local t0 = os.clock()
while not e.game:GetService("Workspace"):GetAttribute("Raised") and e.now < 60 do e:frame(dt) end
run(0.5)
e:say(rs:FindFirstChild("Report", true), "ready")
run(4)
print("booted", string.format("%.1fs real", os.clock() - t0), "character", tostring(e.player.Character))
local Brain, People, Openings, Noise, Director, Nav = e:require(sss.Brain, "server"), e:require(sss.People, "server"), e:require(sss.Openings, "server"), e:require(sss.Noise, "server"), e:require(sss.Director, "server"), e:require(rs.Shared.Nav, "server")
local function list(note)
	local out = {}
	for id, w in Brain.all do
		table.insert(out, string.format("%d %s %s@%.0f,%.0f,%.0f c%d int%.0f sure%.1f hp%.0f", id, w.kind, w.state, w.pos.X, w.pos.Y, w.pos.Z, w.cell, w.interest, w.sure, w.hp))
	end
	table.sort(out)
	print("-- " .. note .. string.format(" (hour %.1f floor %.0f)", Director.hour, Noise.floor))
	for _, s in out do print("   " .. s) end
end
local function put(x, z)
	local r = People.all[e.player].root
	r.CFrame = CF.new(x, (if Nav.cell(V.new(x, 14, z)) > 0 then 13.6 else Land.height(x, z)) + 2.95, z)
end
list("start")
put(1.5, 10)
run(3)
list("stood in the hall")
Noise.emit(V.new(1.5, 15, 10), 60, 1, e.player, "step")
run(1)
list("a heavy step on the boards")
run(8)
list("eight seconds on")
print("hp", People.all[e.player].hp)
local t1 = os.clock()
run(60)
print(string.format("60 s took %.2fs real", os.clock() - t1))
list("a minute on")
for _, s in Openings.all do if #s.o.kind > 0 and (next(s.boards) or s.broken or (s.o.kind == "door" and s.health < 100)) and s.o.kind ~= "arch" then print("opening", s.o.id, s.o.kind, "open", s.open, "health", s.health, "glass", s.glass, "cost", s.way.cost) end end
for name, n in e.faults do print("FAULTS", n, name) end
