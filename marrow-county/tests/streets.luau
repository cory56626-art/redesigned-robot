-- Whether they can get about out of doors. A crowd of them, each sent from one place to another over and over in every part
-- of the county; and wherever one of them stops getting anywhere is counted, with what it was up against.
--   KINDS=resident N=30 SECS=60 WHERE=town,slip,woods,point PLACE=build/x.rbxl  lune run tests/streets
local process = require("@lune/process")
local Engine = require("./engine")
local V = require("@lune/roblox").Vector3
local env = process.env
local kind, N, SECS = env.KINDS or "resident", tonumber(env.N or "30"), tonumber(env.SECS or "60")
math.randomseed(tonumber(env.SEED or "7"))
local e = Engine.open(env.PLACE or "build/x.rbxl", { quiet = true })
local sss, rs = e.game:GetService("ServerScriptService").Server, e.game:GetService("ReplicatedStorage")
local Land = e:require(rs.Shared.Land, "server")
e.land, e.landMaterial = Land.height, Land.material
e:start(sss.Main, "server")
while not e.workspace:GetAttribute("Raised") do e:frame(1 / 20) end
e.cx = "server"
local Nav, Brain, Director, Footing, Sea = e:require(rs.Shared.Nav, "server"), e:require(sss.Brain, "server"), e:require(sss.Director, "server"), e:require(sss.Footing, "server"), e:require(rs.Shared.Sea, "server")
Director.calm = true
local FLAT = V.new(1, 0, 1)
local LOOK = { resident = "resident_logger", fresh = "fresh_denim", crusted = "crusted_pumps", dowser = "dowser_usher" }
local AREA = { town = { 250, -110, 660, 120 }, slip = { 330, 150, 690, 330 }, woods = { -60, -60, 90, 330 }, point = { 330, 480, 440, 590 } }
-- half way out, so there's a beach, and it stays put
for t = 0, 1400, 5 do
	if math.abs(Sea.level(t) - 0.4) < 0.15 then e.workspace:SetAttribute("Began", e.now + 1000 - t) break end
end
local total, blockedAll = 0, 0
for _, where in string.split(env.WHERE or "town,slip,woods,point", ",") do
	local a = AREA[where]
	for id, w in Brain.all do Brain.remove(w) end
	local function spot(near)
		for _ = 1, 400 do
			local x, z = a[1] + (a[3] - a[1]) * math.random(), a[2] + (a[4] - a[2]) * math.random()
			if near then
				local t, r = math.random() * 6.283, 24 + math.random() * 90
				x, z = near.X + math.cos(t) * r, near.Z + math.sin(t) * r
			end
			local p = V.new(x, Land.height(x, z), z)
			if x > a[1] and x < a[3] and z > a[2] and z < a[4] and not Nav.close(x, z, 2) and Land.outside(x, z) <= 0 and Footing.deep(p, p.Y) < 0.6 and p.Y < 42 and ((Footing.clear(p, V.zero, 0, 1.05) - p) * FLAT).Magnitude < 0.05 then
				return p
			end
		end
		return nil
	end
	local crowd = {}
	for i = 1, N do
		local p = spot()
		if p then
			local w = Brain.spawn(kind, LOOK[kind], p, V.new(0, 0, 1))
			w.think = 1e9
			table.insert(crowd, { w = w, tries = 0, at = 0, went = 0, trips = 0 })
		end
	end
	local snags, trips, walked = {}, 0, 0
	for step = 1, SECS * 20 do
		for _, c in crowd do
			local w = c.w
			w.interest, w.sure, w.prey = 0, 0, nil
			if not w.target or step - c.went > 20 * 45 then
				if c.went > 0 and w.target then c.lost = true else if c.went > 0 then trips += 1 end end
				local to = spot(w.pos)
				if to then
					w.state, w.mood = "wander", "idle"
					Brain.go(w, to)
					c.went = step
				end
			end
			if w.tries > c.tries then
				local leg = w.legs[w.leg]
				local d = if leg then (leg.at - w.pos) * FLAT else V.zero
				local key = string.format("%d,%d", math.floor(w.pos.X / 4 + 0.5) * 4, math.floor(w.pos.Z / 4 + 0.5) * 4)
				local s = snags[key]
				if not s then s = { n = 0, who = {}, to = {} } snags[key] = s end
				s.n += 1
				if #s.to < 3 then table.insert(s.to, string.format("%.1f,%.1f>%.0f,%.0f", w.pos.X, w.pos.Z, if leg then leg.at.X else 0, if leg then leg.at.Z else 0)) end
			end
			c.tries = w.tries
		end
		e:frame(1 / 20)
		e.cx = "server"
	end
	local list, sum = {}, 0
	for k, s in snags do table.insert(list, { k = k, s = s }) sum += s.n end
	table.sort(list, function(x, y) return x.s.n > y.s.n end)
	print(string.format("%s: %d of them, %d trips done in %d s, %d times stuck in %d places", where, #crowd, trips, SECS, sum, #list))
	for i = 1, math.min(#list, tonumber(env.MOST or "14")) do print(string.format("   %3d at %-10s %s", list[i].s.n, list[i].k, table.concat(list[i].s.to, "  "))) end
	total += sum
end
print("stuck " .. total)
