-- ground.luau PLACE X Z HALF STEP OUTLAND OUTMATS : the ground somewhere, and what it's made of
local fs, serde, process = require("@lune/fs"), require("@lune/serde"), require("@lune/process")
local Engine, Snapshot = require("./engine"), require("./snapshot")
local a = process.args
local e = Engine.open(a[1], { quiet = true })
local Land = e:require(e.game:GetService("ReplicatedStorage").Shared.Land, "server")
local tones = { Asphalt = { 0.185, 0.185, 0.19 }, Pavement = { 0.36, 0.355, 0.34 }, LeafyGrass = { 0.30, 0.24, 0.16 }, Grass = { 0.22, 0.26, 0.14 }, Ground = { 0.27, 0.22, 0.17 }, Mud = { 0.20, 0.165, 0.13 }, Rock = { 0.34, 0.34, 0.33 }, Limestone = { 0.30, 0.29, 0.26 }, Sand = { 0.42, 0.39, 0.32 }, Cobblestone = { 0.33, 0.33, 0.32 }, Basalt = { 0.20, 0.20, 0.21 }, Concrete = { 0.40, 0.39, 0.37 } }
local mats = {}
local land = Snapshot.ground(function(x, z) return Land.height(x, z) end, function(x, z) local m = Land.material(x, z).Name table.insert(mats, m) return tones[m] or { 1, 0, 1 } end, tonumber(a[2]), tonumber(a[3]), tonumber(a[4]), tonumber(a[5]))
fs.writeFile(a[6], serde.encode("json", land)) fs.writeFile(a[7], serde.encode("json", mats))
