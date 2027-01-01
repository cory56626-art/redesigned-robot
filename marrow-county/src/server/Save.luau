--!strict
-- What the county remembers. Everyone has a page of their own: the houses they've kept and how they left them, what they
-- were carrying and what they'd put away, where they were standing, and what day it was. One server at a time has a page
-- open, so going from one straight into another can't lose anything.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local Recorder = require(script.Parent.FlightRecorder)

export type Things = { tools: { any }, counts: { [string]: number }, clothes: { any }?, pair: { number }? } -- tools: { slot, name, wear, what's in it }; clothes: { name, wear }; pair: which two slots go together
-- What there is to remember about somewhere else: what's been had out of it, and when
export type Ground = { gone: { [string]: number }, equipment: { seed: number, placed: { [string]: string } }?, stripped: { [string]: number }, seen: number }
export type Page = {
	v: number,
	at: string, beat: number, -- the server that has it open, and when it last wrote anything
	day: number, hour: number,
	kept: { [string]: any }, -- by the name of the building: how its doors and windows are, and what's lying about in it
	gone: { [string]: number }, -- what's been searched, or taken, or put down for good, and on which day
	bag: Things?, hand: number, timber: {[string]:any}?, mining: {[string]:any}?,  body: { [string]: number }?, place: { number }?,
	chest: Things, -- what they've put away
	taken: Things, -- and what something's had out of it since
	told: { [string]: boolean }, -- the tips they've already had
	favorites: { [string]: boolean }?, pinned: string?,
	chosen: { [string]: any }, -- their settings
	learnt: { [string]: any }, -- what the infected have made of them (Coroner)
	dogs: { any }?, -- saved kennel dogs (up to 3)
	skills: any, -- what they've got better at (Skills.keep), and that's theirs whatever happens to them
	outfit: { [string]: any }?, spare: { any }?, -- what they've got on; and what there is to wear in their pack
	packs: { any }?, -- what they had on them when they last died, and where it's got to
	equipment: {seed: number, placed: {[string]:string}}?,
	fittings: { [string]: number }?, -- fixed to the county workbenches
	terms: string?, -- what sort of county they asked for (Terms)
	path: any, -- which path they're on, if they've ever been on one, and how far down it (Paths.keep)
	boat: any, -- the one in the shed: how far on she is, what she's called, what's in her and where she is (Boat)
	lands: { [string]: Ground }?, -- and everywhere that isn't the Coast, by the name of it
	owed: { on: number?, n: number }?, -- one of those nights that they weren't at home for: which of them it was, and which night it's to be instead (Swell)
	stripped: { [string]: number }?, -- furniture that's been taken apart, and on which day (Stripping)
}

-- Keep the storage limit without splitting the last UTF-8 character.
local function dogName(name: string): string
	if not utf8.len(name) then return "" end
	if #name <= 18 then return name end
	return name:sub(1, (utf8.offset(name, 0, 19) or 19) - 1)
end

local Save = { dogName = dogName, pages = {} :: { [Player]: Page }, state = {} :: { [Player]: string } }

-- the main script writes the county onto the page
Save.fill = function(_player: Player, _page: Page, _closing: boolean?) end

local HERE = if game.JobId ~= "" then game.JobId else "here"
local TRIES = 8
local STALE = 100 -- a server that hasn't written for this long isn't coming back
local EVERY = 70

local store: DataStore?
local wrote: { [Player]: number } = {}
local busy: { [Player]: boolean } = {}
local closing_: { [number]: number } = {} -- by UserId: they've gone, and their page is still being written up

local function empty(): Things
	return { tools = {}, counts = {} }
end

-- Whatever comes out of the store, made whole
local function tidy(old: any): Page
	local x = if type(old) == "table" then old else {}
	local function tab(v: any): any
		return if type(v) == "table" then v else {}
	end
	local function n(v: any, or_: number): number
		return if type(v) == "number" and v == v then v else or_
	end
	local dogs: { any }? = nil
	if type(x.dogs) == "table" then
		local out = {}
		for i = 1, math.min(3, #x.dogs) do
			local d = x.dogs[i]
			if type(d) == "table" and type(d.breed) == "string" then
				table.insert(out, {
					uid = if type(d.uid) == "string" then d.uid else "",
					name = if type(d.name) == "string" then dogName(d.name) else "",
					breed = d.breed,
					coat = if type(d.coat) == "string" then d.coat else "tan",
					seed = n(d.seed, 1000 + i),
					trust = math.clamp(n(d.trust, 0.25), 0, 1),
					scar = math.clamp(n(d.scar, 0), 0, 0.35),
					hp = math.max(1, n(d.hp, 80)),
					active = d.active == true,
				})
			end
		end
		if #out > 0 then
			dogs = out
		end
	end
	local lands: { [string]: Ground } = {}
	for name, l in tab(x.lands) do
		if type(name) == "string" and type(l) == "table" then
			lands[name] = { gone = tab(l.gone), equipment = if type(l.equipment) == "table" then l.equipment else nil, stripped = tab(l.stripped), seen = n(l.seen, 0) }
		end
	end
	local late = if type(x.owed) == "table" and n(x.owed.n, 0) >= 1 then { n = math.floor(n(x.owed.n, 1)), on = if type(x.owed.on) == "number" then x.owed.on else nil } else nil
	local chest, taken = tab(x.chest), tab(x.taken)
	return {
		fittings = tab(x.fittings),
		equipment = if type(x.equipment)=="table" then x.equipment else nil,
		v = 1, at = if type(x.at) == "string" then x.at else "", beat = n(x.beat, 0), day = math.max(1, n(x.day, 1)), hour = n(x.hour, 17) % 24,
		favorites = tab(x.favorites), pinned = if type(x.pinned)=="string" then x.pinned else nil,
		timber = tab(x.timber), mining = tab(x.mining), kept = tab(x.kept), gone = tab(x.gone), hand = n(x.hand, 1), told = tab(x.told), chosen = tab(x.chosen), learnt = tab(x.learnt),
		bag = if type(x.bag) == "table" then { tools = tab(x.bag.tools), counts = tab(x.bag.counts), pair = if type(x.bag.pair) == "table" and #x.bag.pair == 2 then { n(x.bag.pair[1], 0), n(x.bag.pair[2], 0) } else nil } else nil,
		body = if type(x.body) == "table" then x.body else nil, place = if type(x.place) == "table" and #x.place >= 3 then x.place else nil,
		chest = { tools = tab(chest.tools), counts = tab(chest.counts), clothes = tab(chest.clothes) }, taken = { tools = tab(taken.tools), counts = tab(taken.counts) },
		skills = if type(x.skills) == "table" then x.skills else nil,
		boat = if type(x.boat) == "table" then x.boat else nil,
		path = if type(x.path) == "table" then x.path else nil,
		lands = lands, owed = late,
		terms = if type(x.terms) == "string" then x.terms else nil, stripped = tab(x.stripped),
		dogs = dogs, packs = tab(x.packs), outfit = if type(x.outfit) == "table" then x.outfit else nil, spare = if type(x.spare) == "table" then x.spare else nil,
	}
end

-- Has anything happened on it yet?
function Save.begun(page: Page): boolean
	-- A first-night death clears the spawn point, but the same county
	-- must still remember which rolled finds have already been taken.
	-- (and it clears it for whoever leaves while they're down, as well. In a friend's county there's no equipment written
	-- down for them either: so it's what they'd got on them that says so, or what they'd on them when they died)
	return page.day > 1 or page.place ~= nil or next(page.kept) ~= nil or page.equipment ~= nil or page.bag ~= nil or (page.packs ~= nil and next(page.packs) ~= nil)
end

local function open(player: Player): Page?
	if not store then
		return nil
	end
	local key = "p" .. player.UserId
	while closing_[player.UserId] do
		task.wait(0.1) -- out of the door and straight back in
	end
	for try = 1, TRIES do
		local page: Page? = nil
		local ok, err = pcall(function()
			(store :: DataStore):UpdateAsync(key, function(old: any): any
				page = nil
				local x = tidy(old)
				if x.at ~= "" and x.at ~= HERE and os.time() - x.beat < STALE and try < TRIES then
					return nil -- the last place they were hasn't finished writing it up
				end
				x.at, x.beat = HERE, os.time()
				page = x
				return x
			end)
		end)
		if page then
			return page
		elseif not ok then
			Recorder.note(player, "save", "couldn't read: " .. string.sub(tostring(err), 1, 200))
			if try >= 4 then
				return nil
			end
		end
		if not player.Parent then
			return nil
		end
		task.wait(if ok then 2 else try)
	end
	return nil
end

-- Finds somebody's page. Until it's found, or it's plain that it can't be, state is nil
function Save.load(player: Player)
	if Save.state[player] or busy[player] then
		return
	end
	busy[player] = true
	local t0 = os.clock()
	local page = open(player)
	busy[player] = nil
	if not player.Parent then
		return
	end
	local mine = page or tidy(nil)
	Save.pages[player] = mine
	wrote[player] = os.clock()
	Save.state[player] = if not page then "none" elseif Save.begun(mine) then "back" else "new"
	Recorder.note(player, "page", string.format("%s, day %d, %.1fs", Save.state[player], mine.day, os.clock() - t0))
end

-- The page, once there is one
function Save.page(player: Player): Page?
	while player.Parent and not Save.state[player] do
		task.wait(0.1)
	end
	return Save.pages[player]
end

-- The county, written onto their page. If something's wrong with it, what's there already is better than nothing
local function fill(player: Player, page: Page, closing: boolean?)
	local ok, err = pcall(Save.fill, player, page, closing)
	if not ok then
		Recorder.note(player, "fault", "filling a page: " .. string.sub(tostring(err), 1, 300))
	end
end

function Save.write(player: Player, closing: boolean?)
	local page = Save.pages[player]
	if not page then
		return
	end
	local id = player.UserId
	if closing then
		-- once, whoever asks first
		fill(player, page, true)
		Save.pages[player] = nil
		closing_[id] = (closing_[id] or 0) + 1
	elseif busy[player] then
		return
	end
	local real = Save.state[player] ~= "none" and store ~= nil
	if closing then
		Save.state[player] = nil
	end
	local function done()
		if closing then
			local n = (closing_[id] or 1) - 1
			closing_[id] = if n > 0 then n else nil
			wrote[player] = nil
		end
	end
	if not real then
		done()
		return
	end
	while busy[player] do
		task.wait()
	end
	busy[player] = true
	wrote[player] = os.clock()
	if not closing then
		fill(player, page)
	end
	page.beat, page.at = os.time(), if closing then "" else HERE
	-- as it is this minute, whatever happens while the store's thinking about it
	local ok, err
	local good, text = pcall(function()
		return HttpService:JSONEncode(page)
	end)
	if good then
		for try = 1, if closing then 4 else 1 do
			local lost = false
			ok, err = pcall(function()
				(store :: DataStore):UpdateAsync("p" .. id, function(old: any): any
					lost = type(old) == "table" and type(old.at) == "string" and old.at ~= "" and old.at ~= HERE
					return if lost then nil else HttpService:JSONDecode(text)
				end)
			end)
			if lost then
				Recorder.note(player, "save", "somebody else has the page")
			end
			if ok then
				break
			end
			task.wait(try)
		end
	else
		ok, err = false, text
	end
	if not ok then
		Recorder.note(player, "save", "couldn't write: " .. string.sub(tostring(err), 1, 200))
	end
	busy[player] = nil
	done()
end

-- Something worth keeping has just happened
function Save.soon(player: Player?)
	for p in Save.pages do
		if not player or p == player then
			wrote[p] = -1e6
		end
	end
end

-- A clean page. What they've learned, and how they like things, stays
function Save.wipe(player: Player)
	local old = Save.pages[player]
	if old then
		local x = tidy(nil)
		x.told, x.chosen = old.told, old.chosen
		Save.pages[player] = x
		if Save.state[player] ~= "none" then
			Save.state[player] = "new"
		end
		Save.soon(player)
		Recorder.note(player, "page", "started again")
	end
end

function Save.start()
	local ok, err = pcall(function()
		store = DataStoreService:GetDataStore("County")
	end)
	if not ok then
		Recorder.note(nil, "save", "no store: " .. string.sub(tostring(err), 1, 200))
	end
	Players.PlayerAdded:Connect(Save.load)
	for _, p in Players:GetPlayers() do
		task.spawn(Save.load, p)
	end
	task.spawn(function()
		while true do
			task.wait(3)
			for p in Save.pages do
				if os.clock() - (wrote[p] or 0) > EVERY then
					task.spawn(Save.write, p, false)
				end
			end
		end
	end)
	game:BindToClose(function()
		local left = 0
		for p in Save.pages do
			left += 1
			task.spawn(function()
				Save.write(p, true)
				left -= 1
			end)
		end
		local t0 = os.clock()
		while (left > 0 or next(busy)) and os.clock() - t0 < 25 do
			task.wait()
		end
	end)
end

Save.empty = empty

return Save
