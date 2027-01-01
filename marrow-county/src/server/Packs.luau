--!strict
-- What somebody had on them when they died. It gets up and walks off with them; and when they've been put down again it's
-- all there in the one pack, to be had back in one go. Whatever there isn't room for stays in it. It's written down with
-- them, wherever it's got to, so it's still there tomorrow.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local County = require(Shared.County)
local Items = require(Shared.Items)
local Land = require(Shared.Land)
local Net = require(Shared.Net)
local Outfit = require(Shared.Outfit)
local Brain = require(script.Parent.Brain)
local Footing = require(script.Parent.Footing)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local Save = require(script.Parent.Save)
local World = require(script.Parent.World)

export type Bag = { slots: { [number]: People.Tool }, counts: { [string]: number }, worn: Outfit.On?, spare: { Outfit.Worn }? }
-- box: nobody dropped it. It was left for them (Swell). who: by number, for they may have gone and come back. at: where it is, or was last seen. w: it's still up and about; part: it isn't
export type Pack = { who: number, name: string, bag: Bag, at: Vector3, w: Brain.Infected?, part: BasePart?, box: boolean? }

local Packs = { all = {} :: { Pack }, lay = function(_w: Outfit.Worn, _at: Vector3, _by: Player) end } -- (lay: Home fills that in)

local SEEN = 60 -- how near anybody has to come to one that's walking to have noticed which way it went
local MOST = 3 -- how many are written down for any one of you
local told: { [Player]: { at: Vector3, lying: boolean } } = {}
local sinceStep = 0
local HERE = County.land()
local QUAY = Vector3.new(463, 7, 268) -- where the river puts whatever it's brought down from Ellery: on the quay at the Slip
local elsewhere: { [Player]: { any } } = {} -- and what they've got lying about on the Coast, while they're up there

local function empty(bag: Bag): boolean
	for _ in bag.slots do
		return false
	end
	if bag.worn and next(bag.worn) or bag.spare and #bag.spare > 0 then
		return false
	end
	for _, n in bag.counts do
		if n > 0 then
			return false
		end
	end
	return true
end

-- What it says on it: how much is in there; and if it's only tools, which one's on top
local function label(x: Pack)
	local part = x.part
	if not part then
		return
	end
	local things, supplies, top = 0, 0, nil :: string?
	for i = 1, Outfit.SLOTS do
		local t = x.bag.slots[i]
		if t then
			things += 1
			top = top or t.name
		end
	end
	for _, n in x.bag.counts do
		if n > 0 then
			supplies += 1
		end
	end
	for _ in x.bag.worn or {} do
		supplies += 1
	end
	supplies += #(x.bag.spare or {})
	part:SetAttribute("Owner", x.who)
	part:SetAttribute("Whose", x.name)
	part:SetAttribute("Left", things + supplies)
	part:SetAttribute("Top", if supplies == 0 then top else nil)
end

local function drop(x: Pack)
	x.w = nil
	local at = Vector3.new(x.at.X, Footing.height(x.at), x.at.Z)
	x.at = at
	if x.box then
		local part = World.item("crate", CFrame.identity, 1)
		part.Size *= 1.9 / part.Size.Y
		part.CFrame = CFrame.new(at + Vector3.new(0, part.Size.Y / 2, 0)) * CFrame.Angles(0, math.random() * 0.4 - 0.2, 0)
		part.Name = "Box"
		part:SetAttribute("Use", "loot")
		part:SetAttribute("Box", true)
		part:SetAttribute("Item", nil)
		part:SetAttribute("Count", nil)
		x.part = part
		label(x)
		return
	end
	local part = World.item("wovenpack", CFrame.identity, 1)
	part.Size *= 1.2
	-- (on its back, with the torch in it still on)
	part.CFrame = CFrame.new(at + Vector3.new(0, part.Size.Z / 2 + 0.02, 0)) * CFrame.Angles(0, math.random() * 6.28, 0) * CFrame.Angles(-math.pi / 2 + 0.12, 0, 0)
	part.Name = "Pack"
	part:SetAttribute("Use", "loot")
	part:SetAttribute("Item", nil)
	part:SetAttribute("Count", nil)
	local l = Instance.new("PointLight")
	l.Range, l.Brightness, l.Color, l.Shadows = 9, 0.7, Color3.fromRGB(255, 226, 176), false
	l.Parent = part
	x.part = part
	label(x)
end

local function forget(x: Pack)
	local i = table.find(Packs.all, x)
	if i then
		table.remove(Packs.all, i)
	end
	if x.part then
		CollectionService:RemoveTag(x.part, "Use")
		x.part:Destroy()
		x.part = nil
	end
	if x.w then
		x.w.carrying = nil
	end
end

-- They've gone down with this on them. Nil if they'd nothing
function Packs.lost(player: Player, bag: Bag, at: Vector3): Pack?
	if empty(bag) then
		return nil
	end
	local x: Pack = { who = player.UserId, name = player.DisplayName, bag = bag, at = at, w = nil, part = nil }
	table.insert(Packs.all, x)
	return x
end

-- Something left on the step for them
function Packs.box(player: Player, bag: Bag, at: Vector3): Pack
	local x: Pack = { who = player.UserId, name = player.DisplayName, bag = bag, at = at, w = nil, part = nil, box = true }
	table.insert(Packs.all, x)
	drop(x)
	return x
end

-- and got up again. False if it isn't theirs to carry any more
function Packs.walks(x: Pack?, w: Brain.Infected)
	if x and table.find(Packs.all, x) then
		x.w = w
		w.carrying = x.bag
	end
end

-- It rolls clear of them, on whichever side there's somebody
local function beside(at: Vector3): Vector3
	local near, far = nil :: Vector3?, 14
	for _, p in People.list do
		local d = (p.pos - at) * Vector3.new(1, 0, 1)
		if p.alive and d.Magnitude < far and math.abs(p.pos.Y - at.Y) < 5 then
			near, far = d, d.Magnitude
		end
	end
	if not near or far < 2.4 then
		return at
	end
	local to = at + near.Unit * 1.8
	return if math.abs(Footing.height(to) - at.Y) < 1.5 and Brain.clear(at + Vector3.new(0, 1.2, 0), to + Vector3.new(0, 1.2, 0)) then to else at
end

function Packs.killed(w: Brain.Infected, sea: boolean)
	for _, x in Packs.all do
		if x.w == w then
			w.carrying = nil
			x.at = if sea then Land.ashore(w.pos) else beside(w.pos) -- what the sea takes off them it leaves on the beach
			drop(x)
			return
		end
	end
end

-- As much of it as there's room for, all at once. Only tools left, and nowhere to put one: the one in your hand goes in, and
-- the one on top comes out
function Packs.loot(p: People.Person, part: BasePart)
	local x: Pack? = nil
	for _, y in Packs.all do
		if y.part == part then
			x = y
		end
	end
	if not x then
		return
	end
	local bag, took = x.bag, 0
	-- (what it's all carried in, first: there's more room with that)
	if (bag.counts.wovenpack or 0) > 0 and (p.counts.wovenpack or 0) < 1 and not p.outfit.back then
		bag.counts.wovenpack, p.counts.wovenpack = 0, 1
		took += 1
	end
	-- and what you had on goes back on. If you've put something else there since, it goes in with the rest, if there's room
	-- for it, or else it's next to the pack: you'll know which of them you'd rather
	if bag.worn and next(bag.worn) then
		local others: { Outfit.Worn } = {}
		for at, w in bag.worn do
			if p.outfit[at] or at == "back" and (p.counts.wovenpack or 0) > 0 then
				table.insert(others, w)
			else
				p.outfit[at] = w
			end
			took += 1
		end
		for i, w in others do
			if People.over(p) < 0 then
				table.insert(p.spare, w)
			else
				Packs.lay(w, part.Position + Vector3.new(math.cos(i * 1.26) * 1.7, 0.05 - part.Size.Z / 2, math.sin(i * 1.26) * 1.7), p.player)
			end
		end
		bag.worn = nil
		People.sendOutfit(p, "back")
	end
	for i = 1, Outfit.SLOTS do
		local t = bag.slots[i]
		if t then
			local to = if not p.slots[i] and Outfit.fits(p.outfit, i, t.name) then i else People.free(p, t.name)
			if to then
				p.slots[to], bag.slots[i] = t, nil
				took += 1
				if not p.slots[p.hand] then
					p.hand = to
				end
			end
		end
	end
	local short: { string } = {}
	local spare = bag.spare or {}
	while #spare > 0 and People.over(p) < 0 do
		table.insert(p.spare, table.remove(spare, 1) :: Outfit.Worn)
		took += 1
	end
	People.over(p)
	for name, n in bag.counts do
		if n > 0 then
			local have = p.counts[name] or 0
			local take = math.clamp(Items.limit(name, p.counts) - have, 0, n)
			if take > 0 then
				p.counts[name], bag.counts[name] = have + take, n - take
				took += 1
			end
			if take < n then
				table.insert(short, name)
			end
		end
	end
	if took == 0 and #short == 0 and #spare == 0 then
		for i = 1, Outfit.SLOTS do
			local t = bag.slots[i]
			if t then
				local k = if p.slots[p.hand] and Outfit.fits(p.outfit, p.hand, t.name) then p.hand else 1
				-- to the bottom of it with yours, so that the next one along's on top
				local mine = p.slots[k]
				p.hand, p.slots[k] = k, t
				for j = i, Outfit.SLOTS - 1 do
					bag.slots[j] = bag.slots[j + 1]
				end
				bag.slots[Outfit.SLOTS] = mine
				took = 1
				break
			end
		end
	end
	for i = 1, Outfit.SLOTS do
		local t = bag.slots[i]
		if t then
			table.insert(short, t.name)
		end
	end
	for _, w in spare do
		table.insert(short, w.name)
	end
	if took > 0 then
		People.sendBag(p)
	end
	Net.Tell:FireClient(p.player, "looted", took, short)
	Recorder.note(p.player, "looted", string.format("%d, %d left", took, #short))
	if #short > 0 then
		label(x)
		return
	end
	forget(x)
	if x.who ~= p.player.UserId then
		for _, q in People.list do
			if q.player.UserId == x.who then
				Net.Tell:FireClient(q.player, "note", p.player.DisplayName .. (if x.box then " has your box." else " has your pack."))
			end
		end
	end
end

-- everything that's in one of them, wherever it is, that isn't walking about
function Packs.each(f: (item: string, count: number) -> ())
	for _, x in Packs.all do
		if x.part then
			for _, t in x.bag.slots do
				f(t.name, 1)
				if t.mate then
					f(t.mate.name, 1)
				end
			end
			for name, n in x.bag.counts do
				f(name, n)
			end
			for _, w in x.bag.worn or {} do
				f(w.name, 1)
			end
			for _, w in x.bag.spare or {} do
				f(w.name, 1)
			end
		end
	end
end

-- Written down with them. closing: they're off, and it goes with them
function Packs.fill(player: Player, page: Save.Page, closing: boolean?)
	local out, packs, boxes = {}, 0, 0
	for i = #Packs.all, 1, -1 do
		local x = Packs.all[i]
		if x.who ~= player.UserId then
			continue
		end
		if x.box then
			boxes += 1
		else
			packs += 1
		end
		if (if x.box then boxes <= 2 else packs <= MOST) then
			local at, tools = if x.w and not x.w.dead then x.w.pos else x.at, {}
			for k, t in x.bag.slots do
				table.insert(tools, People.row(k, t))
			end
			local counts = {}
			for name, n in x.bag.counts do
				if n > 0 then
					counts[name] = n
				end
			end
			table.insert(out, 1, { at = { math.round(at.X * 10) / 10, math.round(at.Y * 10) / 10, math.round(at.Z * 10) / 10 }, tools = tools, counts = counts, worn = if x.bag.worn then Outfit.keep(x.bag.worn) else nil, spare = if x.bag.spare and #x.bag.spare > 0 then Outfit.fold(x.bag.spare) else nil, box = x.box, land = if HERE ~= "coast" then HERE else nil })
		end
		if closing then
			forget(x)
		end
	end
	for _, y in elsewhere[player] or {} do
		table.insert(out, y)
	end
	page.packs = out
	if closing then
		elsewhere[player] = nil
		told[player] = nil
	end
end

function Packs.arrive(player: Player, page: Save.Page)
	elsewhere[player] = nil
	local washed = 0
	for _, y in page.packs or {} do
		local at = y.at
		if (y.land or "coast") ~= HERE then
			if HERE ~= "coast" then
				elsewhere[player] = elsewhere[player] or {}
				table.insert(elsewhere[player], y)
				continue
			end
			-- it was left up the river. It's come down after them
			at = { QUAY.X + washed * 2.6, QUAY.Y, QUAY.Z }
			washed += 1
		end
		if type(at) ~= "table" or type(at[1]) ~= "number" or type(at[2]) ~= "number" or type(at[3]) ~= "number" then
			continue
		end
		local bag: Bag = { slots = {}, counts = {}, worn = Outfit.kept(y.worn), spare = Outfit.unfold(y.spare) }
		for _, t in if type(y.tools) == "table" then y.tools else {} do
			local item = Items.all[t[2]]
			if item and item.kind == "tool" and type(t[1]) == "number" and t[1] >= 1 and t[1] <= Outfit.SLOTS then
				bag.slots[t[1]] = People.unrow(t)
			end
		end
		for name, n in if type(y.counts) == "table" then y.counts else {} do
			if Items.all[name] and type(n) == "number" and n > 0 then
				bag.counts[name] = math.floor(n)
			end
		end
		local x = Packs.lost(player, bag, Vector3.new(at[1], at[2], at[3]))
		if x then
			x.box = if y.box == true then true else nil
			drop(x)
		end
	end
	told[player] = nil
	if washed > 0 then
		Net.Tell:FireClient(player, "brought")
	end
end

-- a clean page
function Packs.forget(player: Player)
	for i = #Packs.all, 1, -1 do
		if Packs.all[i].who == player.UserId then
			forget(Packs.all[i])
		end
	end
end

function Packs.step()
	for _, x in table.clone(Packs.all) do
		local w = x.w
		if w then
			if Brain.all[w.id] ~= w then
				drop(x) -- gone, and nobody's put it down
			elseif not w.dead then
				for _, p in People.list do
					if p.alive and (p.pos - w.pos).Magnitude < SEEN then
						x.at = w.pos
						break
					end
				end
			end
		end
	end
	-- and whoever's it is knows whereabouts to look
	for _, p in People.list do
		local mine: Pack? = nil
		for _, x in Packs.all do
			if x.who == p.player.UserId and not x.box then
				mine = x
			end
		end
		local was = told[p.player]
		if not p.alive then
			continue
		elseif mine then
			local lying = mine.part ~= nil
			if not was or was.lying ~= lying or (was.at - mine.at).Magnitude > 5 then
				told[p.player] = { at = mine.at, lying = lying }
				Net.Tell:FireClient(p.player, "mine", mine.at, lying)
			end
		elseif was then
			told[p.player] = nil
			Net.Tell:FireClient(p.player, "mine")
		end
	end
end

function Packs.start()
	RunService.Heartbeat:Connect(function(dt: number)
		sinceStep += dt
		if sinceStep > 1 then
			sinceStep = 0
			Packs.step()
		end
	end)
end

return Packs
