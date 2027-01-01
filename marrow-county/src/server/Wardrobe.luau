--!strict
-- Getting dressed. What goes on and what comes off it, and putting it right again. What it does for you is Outfit's.
local Shared = game:GetService("ReplicatedStorage").Shared
local Items = require(Shared.Items)
local Net = require(Shared.Net)
local Outfit = require(Shared.Outfit)
local Home = require(script.Parent.Home)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)
local Save = require(script.Parent.Save)
local Workshop = require(script.Parent.Workshop)

local Wardrobe = {}

local function able(p: People.Person): boolean
	return p.alive and not p.down and not p.caught and not p.bed
end

-- At your feet, a bit to the front, where you can't help but see it
function Wardrobe.lay(p: People.Person, w: Outfit.Worn, at: Vector3?)
	Home.lay(w.name, at or p.pos + p.root.CFrame.LookVector * 1.8 + Vector3.new(0, 0.05, 0), 1, w.wear, nil, nil, p.player)
end

-- Made, or handed to you: on it goes, if there's nothing there, or into your pack. If there's neither, that's for you to say
function Wardrobe.got(p: People.Person, name: string, wear: number?)
	local x = Outfit.all[name]
	if not x then
		return
	elseif People.over(p) >= 0 and (p.outfit[x.place] or x.place == "back" and (p.counts.wovenpack or 0) > 0) then
		Wardrobe.lay(p, { name = name, wear = wear or 1 })
	else
		People.give(p, name, 1, wear)
	end
end

-- Out of the pack, and on. What was there goes where it came from
function Wardrobe.dress(p: People.Person, n: any, revision: any)
	local w = if type(n) == "number" then p.spare[n] else nil
	local x = if w then Outfit.all[w.name] else nil
	if not w or not x or not able(p) or revision ~= p.bagRevision then
		return
	end
	local old = p.outfit[x.place]
	local lost = if old then Outfit.all[old.name].holds elseif x.place == "back" and (p.counts.wovenpack or 0) > 0 then Items.WOVEN else 0
	-- (it's giving up its own place in there, and the other one's having it; but not a woven pack, that won't fold)
	if People.over(p) - (if old then 0 else 1) + lost - x.holds > 0 and lost > x.holds then
		Net.Tell:FireClient(p.player, "note", "There's too much in the other. Make some room first.")
		return
	end
	table.remove(p.spare, n)
	local off = People.wear(p, w.name, w.wear)
	if off and Outfit.all[off.name] then
		table.insert(p.spare, math.min(n, #p.spare + 1), off)
		People.sendBag(p)
	elseif off then
		Home.lay(off.name, p.pos + p.root.CFrame.LookVector * 1.8 + Vector3.new(0, 0.05, 0), 1, 1, nil, nil, p.player)
	end
	Noise.emit(p.pos, 38, 0.1, p.player, "item")
	Recorder.note(p.player, "on", w.name)
	Save.soon(p.player)
end

-- Off, and into the pack; or on to the floor
function Wardrobe.doff(p: People.Person, at: any, down: boolean)
	local w = if type(at) == "string" then p.outfit[at] else nil
	if not w or not able(p) then
		return
	elseif not down and People.over(p) + Outfit.all[w.name].holds >= 0 then
		Net.Tell:FireClient(p.player, "note", if Outfit.all[w.name].holds > 0 then "There's too much in it. Make some room first." else "No room in your pack for it.")
		return
	elseif not People.bare(p, at) then
		return
	end
	if not down then
		table.insert(p.spare, w)
	end
	People.sendOutfit(p, "off", at, w.name)
	if down then
		Wardrobe.lay(p, w)
	end
	Noise.emit(p.pos, 38, 0.1, p.player, "item")
	Recorder.note(p.player, "off", w.name)
	Save.soon(p.player)
end

-- Cloth and hide you can see to anywhere. Plate wants a bench. at: where it is on you, or which one of those in your pack
local last: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
function Wardrobe.patch(p: People.Person, at: any)
	local w = if type(at) == "string" then p.outfit[at] elseif type(at) == "number" then p.spare[at] else nil
	local x = if w then Outfit.all[w.name] else nil
	if not w or not x or not able(p) or w.wear > 0.99 or os.clock() - (last[p.player] or 0) < 1.2 then
		return
	elseif x.mend.bench and not Workshop.near(p) then
		Net.Tell:FireClient(p.player, "note", "That wants a workbench.")
		return
	elseif not People.use(p, x.mend.name, x.mend.count, true) then
		Net.Tell:FireClient(p.player, "note", "It wants " .. string.lower(Items.all[x.mend.name].label) .. ".")
		return
	end
	last[p.player] = os.clock()
	w.wear = math.min(1, w.wear + Outfit.MENDS * p.sk.mend)
	People.learn(p, "hands", 6)
	if type(at) == "string" then
		People.sendOutfit(p, "mended", at, w.name)
	else
		People.sendBag(p)
		Net.Tell:FireClient(p.player, "outfit", p.outfit, "mended", nil, w.name)
	end
	Noise.emit(p.pos, if x.mend.bench then 62 else 36, if x.mend.bench then 0.4 else 0.1, p.player, "item")
	Recorder.note(p.player, "patch", string.format("%s, %.2f", w.name, w.wear))
	Save.soon(p.player)
end

-- A headlamp round a hat; or off it again. at: "head", or which of those in your pack. It's the same hat, and as worn as it was
function Wardrobe.lamp(p: People.Person, at: any, revision: any)
	local w = if at == "head" then p.outfit.head elseif type(at) == "number" then p.spare[at] else nil
	local x = if w then Outfit.all[w.name] else nil
	if not w or not x or not able(p) or revision ~= p.bagRevision then
		return
	end
	if x.lamped then
		if (p.counts.headlamp or 0) < 1 then
			return
		end
		p.counts.headlamp -= 1
		w.name = x.lamped
	elseif x.plain then
		w.name = x.plain
		if Items.limit("headlamp", p.counts) > (p.counts.headlamp or 0) then
			p.counts.headlamp = (p.counts.headlamp or 0) + 1
		else
			Home.lay("headlamp", p.pos + p.root.CFrame.LookVector * 1.8 + Vector3.new(0, 0.05, 0), 1, nil, nil, nil, p.player)
			Net.Tell:FireClient(p.player, "note", "No room in your pack. The lamp's at your feet.")
		end
	else
		return
	end
	if at == "head" then
		People.sendOutfit(p, "lamp", "head", w.name)
	else
		People.sendBag(p)
		Net.Tell:FireClient(p.player, "outfit", p.outfit, "lamp", nil, w.name)
	end
	Noise.emit(p.pos, 36, 0.1, p.player, "item")
	Recorder.note(p.player, "lamp", w.name)
	Save.soon(p.player)
end

return Wardrobe
