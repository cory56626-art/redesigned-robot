--!strict
-- The Marrow Packing Company still runs to time. At six and at six the whistle goes by itself, and anybody can pull it who
-- can get to the foreman's office; and everything on the Slip that used to work there, which is everything on the Slip,
-- walks in and stands at the line until the shift's over. For as long as that lasts the harbour's empty.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Day = require(Shared.Day)
local Land = require(Shared.Land)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Sea = require(Shared.Sea)
local Brain = require(script.Parent.Brain)
local Director = require(script.Parent.Director)
local Footing = require(script.Parent.Footing)
local Harbour = require(script.Parent.Harbour)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)

local SHIFT = 105 -- seconds, and some of that's spent getting there
local AGAIN = 160 -- before there's the pressure for another
local FLAT = Vector3.new(1, 0, 1)

local Works = { over = 0, places = {} :: { Harbour.Place } }

local rng = Random.new()
local clock, ready, hour, chalked, steam = 0, 0, -1, -1, 0

-- Where there's room to stand at the line, with everything else that's in there
function Works.start()
	for _, p in Harbour.line do
		local at = Footing.clear(p.at, Vector3.zero, Nav.cell(p.at), 1.05)
		if ((at - p.at) * FLAT).Magnitude < 0.9 then
			table.insert(Works.places, { at = Vector3.new(at.X, p.at.Y, at.Z), face = p.face })
		end
	end
end

-- Is there anybody near enough for any of it to matter?
local function witness(): boolean
	for _, p in People.list do
		if Land.country(p.pos) == "slip" or ((p.pos - Harbour.whistle) * FLAT).Magnitude < 340 then
			return true
		end
	end
	return false
end

function Works.blow(who: Player?): boolean
	if clock < ready then
		return false
	end
	ready, Works.over, steam = clock + AGAIN, clock + SHIFT, clock + 6.5
	Harbour.pull:SetAttribute("Ready", false)
	Harbour.steam.Enabled = true
	Net.Tell:FireAllClients("whistle", Harbour.whistle)
	Recorder.note(who, "whistle", if who then "pulled" else "by itself")
	if Noise.also then
		(Noise.also :: any)(Harbour.whistle, 126, nil) -- it's nobody's doing, as far as the gulls are concerned
	end
	-- every head in the county comes round to it
	for _, w in Brain.all do
		Brain.heed(w, Harbour.whistle)
	end
	if not witness() then
		return true
	end
	-- the ones lying about in the houses get up for it, and lie down again afterwards. The ones who never left the line
	-- start where they are
	local beds = Director.rouse("slip")
	Director.shift = os.clock() + SHIFT
	local free = table.clone(Works.places)
	for w, r in beds do
		if Nav.cell(r.at) // 100 == Harbour.cannery then
			for i, p in free do
				if ((p.at - r.at) * FLAT).Magnitude < 2.7 then
					table.remove(free, i)
					Brain.work(w, w.pos, w.face, SHIFT, { at = w.pos, face = w.face })
					break
				end
			end
		end
	end
	local rest: { Brain.Infected } = {}
	for _, w in Brain.all do
		local where = Land.country(w.pos)
		if not w.shift and not w.k.apart and (where == "slip" or (where == "point" and Sea.now() < 0.8)) then
			table.insert(rest, w)
		end
	end
	table.sort(rest, function(a: Brain.Infected, b: Brain.Infected): boolean
		return (a.pos - Harbour.whistle).Magnitude < (b.pos - Harbour.whistle).Magnitude
	end)
	for _, w in rest do
		if #free == 0 then
			break
		end
		local i = rng:NextInteger(1, #free)
		local bed = beds[w]
		if Brain.work(w, free[i].at, free[i].face, SHIFT + rng:NextNumber(-6, 6), if bed then { at = bed.at, face = bed.face } else nil) then
			table.remove(free, i)
		end
	end
	return true
end

local function digits(h: number): string
	local m = math.floor(h * 12 + 0.5) * 5
	return string.format("%d.%02d", m // 60 % 24, m % 60)
end

-- The board in the harbour office. Somebody used to do this every morning, and something in the building still does
function Works.tides(day: number): string
	local high, low, dry = {}, {}, {}
	for _, t in Sea.turns(day) do
		table.insert(if t.low then low else high, digits(t.hour))
	end
	local from: number? = nil
	for h = 0, 24, 1 / 12 do
		local on = h < 24 and Sea.tide(day, h) < Sea.DRY
		if on and not from then
			from = h
		elseif from and not on then
			table.insert(dry, digits(from) .. " to " .. digits(h))
			from = nil
		end
	end
	return string.format("TIDES   DAY %d\nHIGH   %s\nLOW   %s\nBAR DRY\n%s", day, table.concat(high, "   "), table.concat(low, "   "), table.concat(dry, "\n"))
end

function Works.step(dt: number)
	clock += dt
	if steam > 0 and clock > steam then
		steam = 0
		Harbour.steam.Enabled = false
	end
	if ready > 0 and clock > ready then
		ready = 0
		Harbour.pull:SetAttribute("Ready", true)
	end
	if Director.began == 0 then
		return
	end
	if Director.day ~= chalked then
		chalked = Director.day
		Harbour.tides.Text = Works.tides(chalked)
	end
	local now = Day.at(workspace:GetServerTimeNow() - Director.began)
	if hour >= 0 and #People.list > 0 and ((hour < 6 and now >= 6 and now < 7) or (hour < 18 and now >= 18 and now < 19)) then
		Works.blow(nil)
	end
	hour = now
end

return Works
