--!strict
-- Ties it all together on the player's side: waits for the county, asks if they're ready, then runs every part of the
-- body, the hands, the ears and the others once a frame, in that order. If one part breaks, the rest carries on.
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")

local Client = ReplicatedStorage:WaitForChild("Client")
local Shared = ReplicatedStorage:WaitForChild("Shared")
require(Shared:WaitForChild("County")).wait() -- (most of what comes after this wants to know what the ground's like)
local Diagnostics = require(Client:WaitForChild("Diagnostics"))
local Hud = require(Client:WaitForChild("Hud"))
local Input = require(Client:WaitForChild("Input"))
local Settings = require(Client:WaitForChild("Settings"))

local opened = os.clock()
local guard = Diagnostics.guard

for _, what in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Health, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.EmotesMenu } do
	task.spawn(function()
		-- the core scripts may not be up yet
		for _ = 1, 20 do
			if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, what, false) then
				return
			end
			task.wait(0.25)
		end
	end)
end

guard("hud", Hud.start)
guard("input", Input.start)
-- (the sign goes up before anything else is so much as looked at)
local Title = require(Client:WaitForChild("Title"))
guard("title", Title.loading)
guard("crossing", function()
	require(Client:WaitForChild("Crossing")).start()
end)
local Overlook = require(Client:WaitForChild("Overlook"))
Diagnostics.start()

local Bank = require(Shared:WaitForChild("SoundBank"))
local Bench = require(Client:WaitForChild("Bench"))
local Notebook = require(Client:WaitForChild("Notebook"))
local Hearth = require(Client:WaitForChild("Hearth"))
local Pack = require(Client:WaitForChild("Pack"))
local Chest = require(Client:WaitForChild("Chest"))
local Fieldwork = require(Client:WaitForChild("Fieldwork"))
local Grades = require(Shared:WaitForChild("Grades"))
local Items = require(Shared:WaitForChild("Items"))
local Acoustics = require(Shared:WaitForChild("Acoustics"))
local Land = require(Shared:WaitForChild("Land"))
local Net = require(Shared:WaitForChild("Net"))
local Plans = require(Shared:WaitForChild("Plans"))
local Ambience = require(Client:WaitForChild("Ambience"))
local Barrels = require(Client:WaitForChild("Barrels"))
local Blaze = require(Client:WaitForChild("Blaze"))
local Body = require(Client:WaitForChild("Body"))
local Bow = require(Client:WaitForChild("Bow"))
local Breath = require(Client:WaitForChild("Breath"))
local Caught = require(Client:WaitForChild("Caught"))
local Command = require(Client:WaitForChild("Command"))
local Climb = require(Client:WaitForChild("Climb"))
local Copse = require(Client:WaitForChild("Copse"))
local Doors = require(Client:WaitForChild("Doors"))
local Ear = require(Client:WaitForChild("Ear"))
local Fx = require(Client:WaitForChild("Fx"))
local Undone = require(Shared:WaitForChild("Undone"))
local Goal = require(Client:WaitForChild("Goal"))
local Gulls = require(Client:WaitForChild("Gulls"))
local Guard = require(Client:WaitForChild("Guard"))
local Takedown = require(Client:WaitForChild("Takedown"))
local Gun = require(Client:WaitForChild("Gun"))
local Hands = require(Client:WaitForChild("Hands"))
local Handbell = require(Client:WaitForChild("Handbell"))
local Haptics = require(Client:WaitForChild("Haptics"))
local Herd = require(Client:WaitForChild("Herd"))
local Held = require(Client:WaitForChild("Held"))
local HINTS = require(Client:WaitForChild("Hints"))
local Hooves = require(Client:WaitForChild("Hooves"))
local Search = require(Client:WaitForChild("Search"))
local Interact = require(Client:WaitForChild("Interact"))
local Kennel = require(Client:WaitForChild("Kennel"))
local Lodge = require(Client:WaitForChild("Lodge"))
local Measure = require(Client:WaitForChild("Measure"))
local Need = require(Client:WaitForChild("Need"))
local Others = require(Client:WaitForChild("Others"))
local Own = require(Client:WaitForChild("Own"))
local Plaster = require(Client:WaitForChild("Plaster"))
local Quality = require(Client:WaitForChild("Quality"))
local Radio = require(Client:WaitForChild("Radio"))
local Paper = require(Client:WaitForChild("Paper"))
local Rest = require(Client:WaitForChild("Rest"))
local Shots = require(Client:WaitForChild("Shots"))
local Sky = require(Client:WaitForChild("Sky"))
local Mist = require(Client:WaitForChild("Mist"))
local Loose = require(Client:WaitForChild("Loose"))
local Strip = require(Client:WaitForChild("Strip"))
local Rain = require(Client:WaitForChild("Rain"))
local Storm = require(Client:WaitForChild("Storm"))
local Swell = require(Client:WaitForChild("Swell"))
local Horn = require(Client:WaitForChild("Horn"))
local Street = require(Client:WaitForChild("Street"))
local Tide = require(Client:WaitForChild("Tide"))
local Touch = require(Client:WaitForChild("Touch"))
local TheSet = require(Client:WaitForChild("TheSet"))
local Trees = require(Client:WaitForChild("Trees"))
local Watch = require(Client:WaitForChild("Watch"))
local Worn = require(Client:WaitForChild("Worn"))
local Weed = require(Client:WaitForChild("Weed"))
local Flares = require(Client:WaitForChild("Flares"))
local Toss = require(Client:WaitForChild("Toss"))
local Fallen = require(Client:WaitForChild("Fallen"))

local drilled = -20 -- when you were last told something about fighting
local told: { [string]: boolean } = {} -- and never again, however many times you come back
local URGENT: { [string]: boolean } = { shove = true, burst = true, down = true, brace = true, sleep = true, everyone = true, bleed = true, press = true, close = true, breath = true, fallen = true, dowser = true, shrugged = true, skated = true, they_cut = true, they_floor = true, they_shot = true, charge = true, drip = true, unaware = true, brink = true, ladder = true, wade = true, caught = true, eyes = true, numbed = true, count = true, parched = true, behind = true, timber = true, unmarked = true, gun = true, stick = true, dud = true, bind = true, dudwheel = true, late = true, reload = true, heard = true, wendigo = true, hark = true, bitten = true, snuffed = true, bellwether = true, tolling = true, rung = true, boat_grips = true, boat_helm = true }
local function hint(name: string)
	if not told[name] then
		told[name] = true
		local h = HINTS[name] :: any
		Hud.hint(h[Input.device], 7, URGENT[name], function()
			told[name] = nil
		end)
		-- long enough for it to have been read, or to have been dropped for want of time
		task.delay(20, function()
			if told[name] then
				Net.Report:FireServer("told", name)
			end
		end)
	end
end

-- What the county remembers of you ----------------------------------------------------------------------------------------

local page: any = nil -- the last one we were sent
local LIMITS: { [string]: { number } } = { aimStrength = { 0, 1 }, motion = { 0, 1 }, look = { 0.3, 2.2 }, lookY = { -1, 1 }, blood = { 0, 1 }, bright = { -1, 1 } }

local function remember(x: any)
	Notebook.remember(x.favorites, x.pinned)
	for name in x.told do
		told[name] = true
	end
	for k, v in x.chosen do
		local mine = (Settings :: any)[k]
		if type(mine) == type(v) then
			local l = LIMITS[k];
			(Settings :: any)[k] = if l then math.clamp(v, l[1], l[2]) else v
		end
	end
	page = x
end

-- Asks for the page, or for a clean one, and waits until it's here. Nothing, if it never comes
local function ask(kind: string): any
	page = nil
	Net.Report:FireServer(kind)
	local from = os.clock()
	while not page and os.clock() - from < 25 do
		task.wait()
	end
	return page
end

local function keepSettings()
	Net.Report:FireServer("chosen", table.clone(Settings))
end

-- What the server tells us ----------------------------------------------------------------------------------------------

local entered, born = false, false

-- anywhere of yours to wake up in
local function asleep(): boolean
	for _, state in Interact.house do
		if state == "sealed" then
			return true
		end
	end
	return false
end

local function label(name: string, count: number, kit: string?): string
	return Grades.label(name, kit) .. (if count > 1 then " ×" .. count else "")
end

-- Something's hit you, and you've something on: what stopped how much of it, or where it found you with nothing there
local bared = -99
local function struck(by: string?, at: string, saved: number, got: number)
	if by and saved >= 1 then
		Hud.note(string.format("Your %s stopped %d of %d.", string.lower(label(by, 1)), math.round(saved), math.round(saved + got)), 1.8)
	elseif not by and os.clock() - bared > 12 then
		bared = os.clock()
		Hud.note(if at == "body" then "It got you in the chest. There's nothing on it." elseif at == "head" then "It got you in the head. There's nothing on it." else "It got you in the " .. at .. ". There's nothing on them.", 2.2)
	end
end

-- handles, and what goes on the end of them
local HALF: { [string]: boolean } = { leg = true, pipe = true, haft = true, pole = true, weight = true, saw = true, knife = true }

local function tell(what: string, ...: any)
	if what == "born" then
		local model: Model?, at: CFrame, again: boolean = ...
		local t0 = os.clock()
		while not model and os.clock() - t0 < 8 do
			model = Players.LocalPlayer.Character
			task.wait()
		end
		if model then
			Body.born(model, at)
			Fx.ignore(model)
			local mine = (model:GetAttribute("Look") or "a") :: string
			guard("hands", Hands.dress, mine)
			guard("own", Own.dress, mine)
			born = true
			Fallen.stop()
			Hud.fade(0, if again then 2.4 else 3.5)
			Hands.light = false
			if again then
				Goal.again()
			end
			if again and not require(Client.River).on then
				Hud.say(if asleep() then "You wake up somewhere you've slept before. What you were carrying isn't here." else "You come round at the side of the road, holding something that isn't yours.", 5)
			end
		end
	elseif what == "bag" then
		local bag = ...
		local before = Interact.bag
		Items.rooms[bag.counts] = bag.room -- (whatever asks how many more you could carry goes by this)
		Items.chests[bag.counts] = Items.chests[before.counts] -- (and whatever asks what there is to make things out of, by this)
		Interact.bag = bag
		Worn.carrying(bag.tools)
		local t = bag.tools[bag.hand]
		Hands.torch = bag.torch
		if t and t.load and Items.all[t.name] and Items.all[t.name].made then
			Hands.tied(t.load)
		end
		Hands.equip(if t and not Body.fallen and not Body.bed then t.name else "", if t then t.kit else nil)
		Hands.wear = if t and t.name ~= "" then t.wear else 1
		Gun.bag(bag)
		Bow.bag(bag)
		Handbell.bag(bag)
		Hud.bag(bag)
		if t and t.name ~= "" and not Gun.g and not Bow.active and not Handbell.active and #before.tools > 0 then
			hint("swing")
		end
	elseif what == "stock" then
		-- what's in your chest, while you're in the house with it; or that you aren't any more
		Items.chests[Interact.bag.counts] = ... :: any
		Interact.bag = table.clone(Interact.bag) -- (so that whatever's open has another look)
		local there: any = ...
		if there and next(there) then
			hint("stock")
		end
	elseif what == "body" then
		local b = ...
		Body.poultice = b.poultice == true
		Body.hp, Body.bleed, Body.food, Body.water_, Body.ankle, Body.arm, Body.cold = b.hp, b.bleed, b.food, b.water, b.ankle, b.arm, b.cold
		Body.set, Body.raw, Body.stayed = b.set or 0, b.raw == true, b.stayed == true
		Body.hurts, Body.gash = b.hurts or {}, b.cut
		if b.cold > 0.45 then
			hint("cold")
		elseif b.cold > 0.2 and Sky.day > Worn.first - (if Sky.hour < 12 then 0 else 1) and Sky.dark > 0.5 and Worn.sum.warm < Worn.enough then
			hint("nights")
		end
		if b.bleed > 0.1 then
			hint(if (Interact.bag.counts.rags or 0) + (Interact.bag.counts.plantbandage or 0) > 0 then "bleed" else "press")
		end
	elseif what == "outfit" then
		-- what you've got on, and what's just become of some of it
		local on: any, how: string?, _: string?, name: string? = ...
		Worn.set(on, Body.cold)
		if how == "on" or how == "off" then
			Ear.play("Cloth", nil, { vol = 0.8 })
			Haptics.play("tap", 0.6)
			Hud.note((if how == "on" then "On: " else "Off: ") .. string.lower(label(name or "", 1)), 1.6)
			if how == "on" and not Hud.menu then
				hint("wearing")
			end
		elseif how == "lamp" then
			Ear.play("Cloth", nil, { vol = 0.7, pitch = 1.15 })
			Haptics.play("tap", 0.6)
			local hat = Worn.piece[name or ""]
			Hud.note(if hat and hat.plain then "The lamp's on your " .. string.lower(label(hat.plain, 1)) .. "." else "The lamp's off it.", 2)
		elseif how == "mended" then
			Ear.play("Cloth", nil, { vol = 0.8, pitch = 1.1 })
			Hud.note("Mended the " .. string.lower(label(name or "", 1)), 2)
		elseif how == "hit" or how == "thin" then
			local tin = name == "platevest" or name == "bracers"
			Ear.play(if tin then "HitMetal" else "HitCloth", nil, { vol = if tin then 0.45 else 0.8 })
			if how == "thin" then
				Hud.note("Your " .. string.lower(label(name or "", 1)) .. " is coming apart. Mend it in your pack.", 4)
			end
		elseif how == "torn" then
			Ear.play("Tear", nil, { vol = 0.9 })
			Hud.note("Your " .. string.lower(label(name or "", 1)) .. " is in rags. Mend it in your pack.", 4)
			hint("torn")
		end
	elseif what == "hurt" then
		Hud.shut("Hearth")
		Hud.shut("Pack")
		Hud.shut("Craft")
		if Interact.active and (Interact.active.key == "hand" or Interact.active.key == "hang") then Interact.cancel() end
		Notebook.interrupt()
		local damage: number, from: Vector3, kind: string, stopped: number?, by: string?, at: string? = ...
		local saved = stopped or 0
		local share = saved / math.max(saved + damage, 0.01)
		if at then
			struck(by, at, saved, damage)
			if at == "head" and Worn.lamp then
				Hands.jarred = 0.95
			end
		end
		if kind == "guard" then
			-- what got past whatever you had up (Guard sees to the rest of it, when it hears)
			Body.pain = math.min(1, Body.pain + 0.08 + damage / 80)
			Hud.hurt(from)
			Hud.shut("Chest")
			Hud.shut("Bench")
		elseif kind == "claw" or kind == "slab" or kind == "ram" or kind == "rake" then
			Hud.shut("Chest")
			Hud.shut("Bench")
			local nobody = Herd.unseen(from)
			if nobody then
				Diagnostics.note("unseen", nobody)
			end
			Body.struck(damage, from)
			Hud.hurt(from)
			Watch.lower()
			Hands.flail = 1
			Interact.cancel()
			Gun.shaken()
			Bow.cancel()
			Ear.play(if kind == "claw" or kind == "rake" then "HitFlesh" else "HitFleshHard", nil, { vol = 0.8 - 0.7 * share })
			Ear.play("Pain", nil, { vol = 0.8 - 0.3 * share, delay = 0.05 })
			Body.noise("voice", if Body.fallen then 42 else 64, 0.1) -- through your teeth, if you're lying at its feet
			Fx.blood(Body.cf * Vector3.new(0, -1.4, -1), Body.cf.LookVector, 0.35 * (1 - share), "you")
			Fx.wet = math.min(1, Fx.wet + 0.2 * (1 - share))
			if kind ~= "claw" then
				-- more than your feet can do anything about
				local away = (Body.feet - from) * Vector3.new(1, 0, 1)
				Body.push += (if away.Magnitude > 0.1 then away.Unit else -Body.heading(Body.yaw)) * (if kind == "ram" then 18 elseif kind == "rake" then 14 else 11)
				Ear.ring = 0.8
			end
		elseif kind == "snatch" or kind == "drag" then
			-- through a window, or over the ground
			Hud.shut("Chest")
			Hud.shut("Bench")
			Hud.hurt(from)
			Watch.lower()
			Hands.flail = 1
			Interact.cancel()
			Gun.shaken()
			Body.pain = math.min(1, Body.pain + (if kind == "snatch" then 0.6 else 0.35))
			Body.jolt((math.random() - 0.4) * 2, (math.random() - 0.5) * 2.4, (math.random() - 0.5) * 2.4)
			Ear.play("Pain", nil, { vol = if kind == "snatch" then 1 else 0.75 })
			Ear.play(if kind == "snatch" then "HitFleshHard" else "HitCloth", nil, { vol = 0.8 })
			Body.noise("voice", 66, 0.1)
			Fx.blood(Body.cf * Vector3.new(0, -1.2, -1), Body.cf.LookVector, 0.3, "you")
			Fx.wet = math.min(1, Fx.wet + 0.15)
			Haptics.play("hurt", 1)
		elseif kind == "press" then
			-- its thumbs. It isn't trying to hurt you; it only wants you to stop looking
			Hud.shut("Chest")
			Hud.shut("Bench")
			Lodge.press()
			Gun.shaken()
			Body.pain = math.min(1, Body.pain + 0.22)
			Body.jolt(0.8, (math.random() - 0.5) * 2, (math.random() - 0.5) * 2.4)
			Ear.play("Pain", nil, { vol = 0.55 })
			Ear.play("LodgerJoint", nil, { vol = 0.8 })
			Haptics.play("hurt", 0.7)
			Body.noise("voice", 58, 0.1)
		elseif kind == "fire" then
			-- a little at a time, for as long as you stand there
			Hud.hurt(from)
			Interact.cancel()
			Body.pain = math.min(1, Body.pain + 0.09)
			Body.jolt(-0.3, (math.random() - 0.5) * 0.7, (math.random() - 0.5) * 0.7)
			Haptics.play("hurt", 0.4)
			if math.random() < 0.3 then
				Ear.play("Pain", nil, { vol = 0.6 })
				Body.noise("voice", 58, 0.1)
			end
		elseif kind == "blast" then
			Hud.shut("Chest")
			Hud.shut("Bench")
			Body.struck(damage, from)
			Hud.hurt(from)
			Watch.lower()
			Interact.cancel()
			Gun.shaken()
			Bow.cancel()
			Ear.play("Pain", nil, { vol = 0.8, delay = 0.12 })
			Ear.ring = 1
		end
	elseif what == "blocked" then
		local id: number, who: Player, how: string, damage: number = ...
		if who == Players.LocalPlayer then
			Guard.met(id, how, damage)
		elseif who.Character and who.Character.PrimaryPart then
			Ear.play("HitWood", who.Character.PrimaryPart.Position, { vol = 0.8, pitch = 1.1 })
		end
	elseif what == "down" then
		Hud.shut("Hearth")
		Hud.shut("Pack")
		local secs: number = ...
		Interact.fall()
		Fallen.start(secs)
		Goal.key = ""
	elseif what == "up" then
		Fallen.stop()
		local t = Interact.bag.tools[Interact.bag.hand]
		Hands.equip(if t then t.name else "", if t then t.kit else nil)
		Ear.play("Gasp", nil, { vol = 0.8 })
		Haptics.play("land", 0.8)
	elseif what == "died" then
		Hud.shut("Hearth")
		Hud.shut("Pack")
		Body.alive = false
		born = false
		Hud.shut("Chest")
		Hud.shut("Bench")
		Interact.cancel()
		Hud.hush()
		Ear.play(if Body.fallen then "OutCold" else "Pain", nil, { vol = 1 })
		if not Body.fallen then
			Ear.play("BodyFall", nil, { vol = 1, delay = 0.7 })
		end
		task.delay(1.6, Hud.fade, 1, 2.6)
		local how: string, why: any = ...
		task.delay(3, Hud.epitaph, Undone.said(how, why), if how == "cold" then "" else "Your body gets up without you, wearing what you were wearing.", 4)
	elseif what == "loot" then
		local list: { any } = ...
		if #list == 0 then
			Hud.note("Nothing left in here")
		else
			local out = {}
			for _, f in list do
				table.insert(out, label(f.name, f.count, f.kit))
				if f.kit then
					hint("grades")
				elseif HALF[f.name] then
					hint("parts")
				end
			end
			Hud.note(table.concat(out, "     "), 3)
			Ear.play("Pickup")
		end
	elseif what == "stripped" then
		Strip.gone(...)
	elseif what == "apart" then
		-- what came of it
		local out = {}
		for _, f in (...) :: any do
			table.insert(out, label(f.name, f.count))
		end
		Hud.note(table.concat(out, "     "), 3)
		Ear.play("Pickup")
		Hud.showBag(2.6)
	elseif what == "took" then
		local name: string, n: number, on: string? = ...
		Hud.note(label(name, n, on), 1.8)
		if on then
			hint("grades")
		elseif name == "hammer" or name == "nails" or name == "plank" then
			hint("gear")
		elseif HALF[name] then
			hint("parts")
		elseif Worn.piece[name] and #(Interact.bag.spare or {}) > 0 then
			hint("folded")
		end
	elseif what == "slipped" then
		Takedown.slipped(...)
	elseif what == "queue" then
		require(Client.River).heard(...)
	elseif what == "brought" then
		Hud.hint("What you left up at Ellery's come down the river after you. It's on the quay at the Slip.", 9)
	elseif what == "owed" then
		Hud.hint(if (...) then "You weren't here for the seventh night. It's waited for you. It's tonight." else "You weren't here for the seventh night. It's waited for you. It'll be tomorrow, when it's dark.", 10, true)
	elseif what == "swell" then
		-- (the morning after)
		Hud.hint("Somebody's left a box on the front step. It's got your name on it.", 8)
	elseif what == "mine" then
		Goal.lost(...)
	elseif what == "looted" then
		local took: number, short: { string } = ...
		if #short == 0 then
			Hud.note("That's all of it.")
		elseif took > 0 or #short > 0 then
			local out = {}
			for i, name in short do
				if i <= 3 then
					table.insert(out, label(name, 1))
				end
			end
			Hud.note("Still in it, for want of room: " .. table.concat(out, ", ") .. (if #short > 3 then string.format(" and %d more", #short - 3) else ""), 3.5)
		end
	elseif what == "full" then
		local name: string = ...
		-- (none at all, or only no more of that)
		local held = Interact.bag.counts[name] or 0
		if held == 0 and Items.all[name] and Items.all[name].kind ~= "tool" then
			Hud.note("Your pack's full. Drop something, or wear something with more room in it.", 3)
			hint("fullpack")
		else
			Hud.note("No room for more: " .. label(name, 1))
		end
	elseif what == "note" then
		local text: string = ...
		Hud.note(text)
	elseif what == "broke" then
		local name: string = ...
		Hud.note("The " .. string.lower(label(name, 1)) .. " has had it")
		Ear.play("BoardBreak", nil, { vol = 0.8, pitch = 1.3 })
		Haptics.play("clang", 1)
	elseif what == "flew" then
		Bench.flew(...)
	elseif what == "made" then
		local name: string, how: string, amount: number?, on: string? = ...
		if how == "hand" then Notebook.finished(name) end
		if name == "" then
			Hud.note("You're short of something")
		else
			Ear.play("Pickup", nil, { vol = 1, pitch = 0.85 })
			Haptics.play("press", 1)
			Hud.showBag(2.6)
			if how=="hand" then
				Hud.stamp(label(name,amount or 1,on))
				if on then
					hint("grades")
				end
			elseif how ~= "tape" then
				local part = Grades.by[how]
				Hud.note(if part then part.label .. (if Grades.has(on, how) then " ON THE " else " OFF THE ") .. label(name, 1) else label(name, amount or 1, on))
			end
			if Items.all[name] and Items.all[name].made then
				hint("made")
			end
		end
	elseif what == "tripFailed" then
		Title.failed(...)
	elseif what == "lobby" then
		Title.lobby(...)
	elseif what == "page" then
		remember(...)
	elseif what == "chest" then
		if Body.alive and not Body.fallen then
			Chest.show(...)
		end
	elseif what == "boat" then
		require(Client.Boat).heard(...)
	elseif what == "crossing" then
		require(Client.Crossing).heard(...)
	elseif what == "robbed" then
		-- since you last had the lid up
		Hud.hint("There's white dust on the lid, and things missing. Something's been in your chest.", 7)
	elseif what == "evicted" then
		local plan = Plans[(...) :: number]
		if plan then
			Hud.hint("Nothing's breathing in the walls of " .. Goal.called((...) :: number) .. " now. Whatever it had of anybody's, it had on it.", 7)
		end
	elseif what == "holding" then
		Interact.holding(...)
	elseif what == "nail" then
		Interact.nailed(...)
	elseif what == "slam" then
		local _, force: number = ...
		Interact.slam(force)
	elseif what == "knock" then
		local _, id: number, n: number = ...
		local w = Doors.by[id]
		if w then
			local at = w.at * Vector3.new(0, 4.6, 0)
			Ear.play("Knock", at, { delay = 0.24, vol = 1.1 + 0.15 * n })
			task.delay(0.26, function()
				w.rattlev += 0.7
				w.moving = true
				Fx.dust(at, w.at.ZVector, Color3.fromRGB(150, 142, 128), 0.4, 0.4)
				local d = (at - Body.cf.Position).Magnitude
				if d < 40 then
					Haptics.play("knock", math.clamp(1.2 - d / 40, 0.3, 1))
				end
			end)
		end
	elseif what == "bell" then
		Ear.play("Bell", Land.TOWN + Vector3.new(0, 45, -95), { vol = 1 })
		local d = (Body.feet - Land.TOWN).Magnitude
		if d < 260 then
			Haptics.play("knock", math.clamp(1.3 - d / 300, 0.2, 1))
			hint("bell")
		end
	elseif what == "flare" then
		Flares.told(...)
	elseif what == "toss" then
		Toss.told(...)
	elseif what == "smash" then
		Toss.over(...)
	elseif what == "blaze" then
		Blaze.told(...)
	elseif what == "alight" then
		Blaze.caught(...)
	elseif what == "blast" then
		Blaze.blast(...)
	elseif what == "timberPush" then
		Body.push += (...) * 22
	elseif what == "timber" then
		Trees.fell(...)
	elseif what == "shot" then
		local seat: number, gun: string, way: Vector3, ends: { Vector3 }, suppressed: boolean?, left: boolean? = ...
		for _, m in Others.all do
			if m.seat == seat then
				Shots.theirs(gun, m.w.rig.world[m.w.rig.index[if left then "HandL" else "HandR"]], way, ends, Acoustics.houseAt(m.pos + Vector3.new(0, 3, 0)) ~= nil, suppressed, left)
			end
		end
	elseif what == "plaster" then
		local _, at, out, gone, size, color, material, through = ...
		Plaster.fall(at, out, gone, size, color, material, through)
	elseif what == "whistle" then
		local at: Vector3 = ...
		Ear.play("Whistle", at, { vol = 1 })
		local d = (Body.feet - at).Magnitude
		if d < 150 then
			-- it goes right through you
			Haptics.play("drag", math.clamp(1.2 - d / 160, 0.2, 1))
			Body.jolt(0.25 * (1 - d / 150), 0, 0)
		end
		if Land.country(Body.feet) == "slip" then
			hint("whistle")
		end
	elseif what == "knot" then
		local which: number, left: number = ...
		local k: BasePart? = nil
		for _, x in CollectionService:GetTagged("Knot") do
			if x:GetAttribute("House") == which then
				k = x :: BasePart
			end
		end
		if k and (k.Position - Body.cf.Position).Magnitude < 200 then
			local eye = Body.cf.Position
			local at = k.Position:Lerp(eye, 0.35)
			Fx.dust(at, (eye - at), Fx.CHALK, 1.4, 1.6)
			Fx.bits(at, eye - at, 14, 16, 0.7, Vector3.new(0.34, 0.12, 0.26), Fx.CHALK, Enum.Material.Plaster)
			Ear.play("SetCrack", at, { vol = 1.4, pitch = 0.75 })
			Ear.play("GroanBig", at, { vol = 1, pitch = 0.6 })
			Body.jolt(0.5, 0, (math.random() - 0.5) * 1.4)
			Ambience.siege = math.max(Ambience.siege, 0.6)
			Goal.struck[which] = true
			if left <= 0 then
				-- it goes, all at once, and the whole county answers
				Ear.play("DoorBreak", at, { vol = 1.5, pitch = 0.7 })
				Fx.dust(at, Vector3.yAxis, Fx.CHALK, 4, 4)
				Fx.bits(at, Vector3.yAxis, 40, 22, 1, Vector3.new(0.6, 0.2, 0.5), Fx.CHALK, Enum.Material.Plaster)
				Haptics.play("slam", 1)
				Body.jolt(2, 0.6, 1.6)
				Ear.ring = 0.6
			end
		end
	elseif what == "house" then
		local id: number, state: string, n: number = ...
		if state == "inside" then
			Hud.hint(if n == 1 then "They've stopped coming, but one of them is still in here with you." else "They've stopped coming, but " .. n .. " of them are still in here with you.", 5)
			return
		end
		if state == "packing" then
			-- (sweeping up, dragging things about: it goes dark, and there it all is)
			if Ambience.house == id then
				Hud.fade(1, 0.5)
				Ear.play("Cloth", nil, { vol = 1, delay = 0.3 })
				Ear.play("Drawer", nil, { vol = 0.6, delay = 0.9 })
				Ear.play("BoardPlace", nil, { vol = 0.6, delay = 1.35 })
				task.delay(1.9, function()
					if Body.alive then
						Hud.fade(0, 1.1)
					end
				end)
			end
			return
		end
		local was = Interact.house[id]
		Interact.house[id] = state
		if state == "siege" then
			Goal.siege(n)
			Ambience.siege = 1
			if was ~= "siege" then
				Hud.hint("They all felt that. Keep them out until it goes quiet.", 7)
			end
		elseif state == "open" and was then
			Ambience.siege = 0
			local plan = Plans[id]
			Hud.hint("It's gone quiet. Go back to " .. (if plan and plan.lair then plan.lair.room else "the knot") .. " and pack the crack before they come round again.", 9)
		elseif state == "sealed" then
			Ambience.siege = 0
			if was == "knot" then
				-- somebody's come in who had it already
				Hud.hint("A friend's come in who's kept " .. Goal.called(id) .. " before. It's yours too, while they're here.", 8)
			elseif was then
				task.delay(1.8, function()
					Hud.hint("Sealed. Nothing will ever get up in this house again. There's a chest for what you want to keep, and somewhere to sleep. If you die, you'll wake here.", 9)
				end)
			end
		end
	elseif what == "radio" then
		local where: string, lines: { string } = ...
		local at = Vector3.new(26, Land.height(26, 364) + 3, 364)
		if where == "house" then
			-- there's one in the farmhouse, one in the sheriff's office and one on the harbour: whichever you're nearest
			local far = 1e9
			for _, name in { "harlan", "sheriff", "office" } do
				local shell = (workspace :: any).World.Shell:FindFirstChild(name)
				if shell then
					local mid = (shell:GetAttribute("Min") :: Vector3):Lerp(shell:GetAttribute("Max") :: Vector3, 0.5)
					local d = (mid - Body.feet).Magnitude
					if d < far then
						at, far = mid, d
					end
				end
			end
		end
		Radio.play(at, lines)
	elseif what == "bed" or what == "lids" then
		Rest.tell(what, ...)
	elseif what == "report" then
		Paper.show(...)
	elseif what == "dusk" then
		if not Swell.tonight() then
			hint("dusk")
		end
		Ear.play("Raven", Body.cf.Position + Vector3.new(60, 40, -50), { vol = 0.8 })
	elseif what == "dogTamed" then
		local d = ...
		if type(d) == "table" then
			Kennel.tamed(d)
			Hud.note((d.name or "DOG") .. " trusts you now.", 3.5)
			hint("dogTamed")
			Ear.play("Pickup", nil, { vol = 0.65, pitch = 1.1 })
		end
	elseif what == "dogReleased" then
		local name = ...
		Kennel.died()
		Hud.note("You let "..name.." go.")
	elseif what == "dogDied" then
		local d = ...
		Kennel.died()
		if type(d) == "table" then
			Hud.say((d.name or "Your dog") .. " didn't make it.", 4.5)
		end
	elseif what == "kennel" then
		Kennel.watch(...)
	elseif what == "kennelBark" then
		local o = Herd.all[...]
		if o then
			Kennel.bark(o.pos)
		end
	elseif what == "washed" then
		local had: boolean, left: number = ...
		Hud.note(if not had then "It stings. It's as clean as you'll get it." elseif left > 0 then "That's pushed it back. It'll keep till tomorrow." else "The feeling's coming back into your fingers.", 4.5)
	elseif what == "nosed" then
		-- a whimper, close to, and not for anybody else
		local at: Vector3 = ...
		Ear.play("DogDie", at, { vol = 0.28, pitch = 1.25, hush = true })
		hint("set_nose")
	elseif what == "uneasy" then
		local _, kind: string? = ...
		hint(if kind == "bellwether" then "troubled" else "uneasy")
	elseif what == "led" then
		Handbell.told(...)
	elseif what == "dogGrip" then
		local dog, _, how = ...
		if (how == "arm" or how == "drag") and Kennel.active and Kennel.active.id == dog then
			hint("lunge")
		end
	elseif what == "dogState" then
		local d = ...
		if type(d) == "table" then
			Kennel.update(d)
			if d.wounded then
				hint("dogHurt")
			end
		end
	end
end

-- Starting up ---------------------------------------------------------------------------------------------------------------

guard("quality", Quality.start)
task.spawn(guard, "surfaces", require(Shared:WaitForChild("Finish")).start)
guard("haptics", Haptics.start)
guard("ear", Ear.start)
guard("touch", Touch.start)

-- the packed sound files, kept loaded for good
local keep = Instance.new("Folder")
keep.Name = "Keep"
keep.Parent = SoundService
do
	local seen: { [number]: boolean } = {}
	local function hold(c: Bank.Clip)
		if c.b and not seen[c.id] then
			seen[c.id] = true
			local p = Instance.new("AudioPlayer")
			p.AutoPlay = false
			p.Asset = "rbxassetid://" .. c.id
			p.Parent = keep
		end
	end
	for _, s in Bank.sounds do
		for _, l in s.layers do
			for _, c in l.clips do
				hold(c)
			end
		end
	end
	for _, c in Bank.beds do
		hold(c)
	end
end

while not workspace:GetAttribute("Raised") do
	Title.progress(((workspace:GetAttribute("Progress") or 0) :: number) * 0.8)
	task.wait(0.05)
end
-- the models everyone is made of, before anyone's seen
task.spawn(function()
	local kit = ReplicatedStorage:WaitForChild("Kit")
	pcall(function()
		ContentProvider:PreloadAsync({ kit:WaitForChild("People"), kit:WaitForChild("Props"), ReplicatedStorage:WaitForChild("Beasts"), ReplicatedStorage:WaitForChild("Folk"), keep })
	end)
	Diagnostics.note("loaded", string.format("%.1fs", os.clock() - opened))
end)
do
	local from = os.clock()
	while os.clock() - from < 9 do
		local left, all = 0, 0
		for _, p in keep:GetChildren() do
			all += 1
			if not (p :: AudioPlayer).IsReady then
				left += 1
			end
		end
		Title.progress(0.8 + 0.2 * (1 - left / math.max(all, 1)))
		if left == 0 then
			break
		end
		task.wait(0.1)
	end
end

guard("fx", Fx.start)
guard("herd", Herd.start)
Doors.asker = Herd.where
guard("doors", Doors.start)
guard("interact", Interact.start)
guard("notebook", Notebook.start)
guard("hearth", Hearth.start)
guard("pack", Pack.start)
guard("chest", Chest.start)
guard("boat", require(Client.Boat).start)
guard("river", require(Client.River).start)
guard("kennel", Kennel.start)
guard("sky", Sky.start)
guard("swell", Swell.start)
guard("horn", Horn.start)
guard("hands", Hands.start)
guard("gun", Gun.start)
guard("shots", Shots.start)
guard("watch", Watch.start)
guard("command", Command.start)
guard("others", Others.start)
guard("ambience", Ambience.start)
guard("trees", Trees.start)
guard("mist", Mist.start)
guard("loose", Loose.start)
guard("rain", Rain.start)
guard("storm", Storm.start)
guard("street", Street.start)
guard("tide", Tide.start)
guard("barrels", Barrels.start)
guard("need", Need.start)
guard("theset", TheSet.start);
(TheSet.tip :: BindableEvent).Event:Connect(hint)
guard("gulls", Gulls.start)
guard("weed", Weed.start)
guard("copse", Copse.start)
guard("plaster", Plaster.start)
guard("flares", Flares.start)
guard("toss", Toss.start)
guard("blaze", Blaze.start)
guard("path", function()
	require(Client.Sawyer).start()
	require(Client.Paths).start()
end)
guard("rest", Rest.start)
Rest.out = function()
	local t = Interact.bag.tools[Interact.bag.hand]
	Hands.equip(if t and Body.alive and not Body.fallen then t.name else "", if t then t.kit else nil)
end
Gulls.up = function()
	hint("gulls")
end
Net.listen(tell)
Net.open(guard)

local p0 = Vector3.new(20, Land.height(20, 344) + 5.3, 344)
workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
workspace.CurrentCamera.CFrame = CFrame.new(p0)

-- Behind the way in there's the harbour, and what's going on in it. As much of the county as you can see and hear from up
-- there goes on as it would; nothing that's yours does, till you're in
Sky.pose = Overlook.DARK
RunService:BindToRenderStep("Overlook", Enum.RenderPriority.Camera.Value, function(dt: number)
	dt = math.min(dt, 0.1)
	guard("overlook", Overlook.step, dt)
	local cam = workspace.CurrentCamera
	cam.CFrame, cam.FieldOfView = Overlook.cf, Overlook.fov
	Body.cf = Overlook.cf -- (what's near enough to bother with, and what can be heard, go by where you are)
	Ear.dull = Overlook.dull
	guard("sky", Sky.step, dt)
	guard("mist", Mist.step, dt, cam.CFrame)
	guard("fx", Fx.step, dt)
	guard("shots", Shots.step, dt)
	guard("storm", Storm.step, dt)
	guard("rain", Rain.step, dt)
	guard("trees", Trees.step, dt)
	guard("ear", Ear.step, dt, Body.cf)
	guard("ambience", Ambience.step, dt)
	guard("street", Street.step, dt)
	guard("tide", Tide.step, dt)
	guard("gulls", Gulls.step, dt)
	Quality.step(dt)
end)
task.spawn(guard, "overlook", Overlook.start)
Title.keep = keepSettings
guard("title", Title.enter, ask("page"), function()
	return ask("over")
end)
RunService:UnbindFromRenderStep("Overlook")
Overlook.stop()
Sky.pose = nil
Hud.county = Title.county
entered = true
Net.Report:FireServer("ready")
keepSettings()
Measure.start();

(Hud.closed :: BindableEvent).Event:Connect(function(which: string)
	if which == "Settings" then
		keepSettings()
	elseif which == "Chest" then
		Ear.play("Cabinet", nil, { vol = 0.7, pitch = 0.85 })
	end
end);

(Breath.exhaled :: BindableEvent).Event:Connect(function(much: number)
	Fx.breathe(Body.cf, much, Breath.cold, Body.vel)
end);
(Hands.struck :: BindableEvent).Event:Connect(function(what: any, power: number, at: Vector3, big: boolean?)
	if typeof(what) == "Instance" then
		Net.Act:FireServer("strike", what, at, power, big == true)
		local cuts, cut = what:GetAttribute("Cuts"), what:GetAttribute("Notch") or 0
		if cuts and cut / cuts > 0.6 then
			Ear.play("FloorCreak", at, { vol = 0.5 + 0.5 * cut / cuts, pitch = 0.8 }) -- it's thinking about it
		end
		if what.Name == "KnotCore" and Hands.item.blunt + Hands.item.blade * 0.3 < 15 then
			Hud.note("It doesn't even mark it. Something heavier.")
		end
	end
end);
local spentAt = -20;
(Hands.spent :: BindableEvent).Event:Connect(function()
	if os.clock() - spentAt > 14 then
		spentAt = os.clock()
		Hud.note("Nothing left behind it. Get your breath back.")
	end
end);
(Hud.chosen :: BindableEvent).Event:Connect(function(slot: number)
	Input.press("slot" .. slot)
	Input.release("slot" .. slot)
end);
(Interact.hint :: BindableEvent).Event:Connect(function(text: string)
	Hud.note(text)
end)

-- Every frame ----------------------------------------------------------------------------------------------------------------

local function wield(slot: number)
	local bag = Interact.bag
	local t = bag.tools[slot]
	local no = require(Client.Paths).refuses(t)
	if no then
		Hud.note(no)
		return
	end
	if slot == bag.hand or (slot ~= 0 and (not t or t.name == "")) then
		-- the same one again: put it away
		slot = if slot == bag.hand then 0 else bag.hand
	end
	if slot ~= bag.hand then
		bag.hand = slot
		Gun.bag(bag)
		Bow.bag(bag)
		Handbell.bag(bag)
		local n = bag.tools[slot]
		Hands.equip(if n then n.name else "", if n then n.kit else nil)
		Hands.wear = if n and n.name ~= "" then n.wear else 1
		if n and n.load and Items.all[n.name] and Items.all[n.name].made then
			Hands.tied(n.load)
		end
		Net.Act:FireServer("equip", slot)
	end
	Hud.showBag(2.6)
end

require(Client.Paths).away = function()
	if Interact.bag.hand ~= 0 then
		wield(0)
	end
end

local function nextTool(step: number)
	local bag = Interact.bag
	local places = Worn.places()
	local from = table.find(places, bag.hand) or if step > 0 then 0 else 1
	for k = 1, #places do
		local i = places[(from - 1 + step * k) % #places + 1]
		local t = bag.tools[i]
		if t and t.name ~= "" and i ~= bag.hand then
			wield(i)
			return
		end
	end
	Hud.showBag(2.6)
end

-- one of them down by your feet, and nobody else in the way: that's a boot, not a push
local function stomp(look: Vector3): boolean
	if not Interact.stomp then
		return false
	end
	local o, where, at = Herd.floored(look, 4.8)
	return o ~= nil and where ~= nil and at ~= nil and Hands.stomp(o.id, where, at)
end

local lookFor = 0
-- The torch; or hold it, if you've a flare on you, or a tin, or a pebble, and that's what comes out. Again, and it's gone
local function lighting(on: boolean?, dt: number)
	Touch.lightLabel = Toss.label()
	local tap = Toss.tap(on, dt)
	if not tap then
		return
	elseif Hands.both and not Worn.lamp then
		Hud.note("There's a gun in each hand. A headlamp on your hat would do it.", 3)
		return
	end
	Hands.light = not Hands.light
	Ear.play("Switch", nil, { vol = 0.6 })
	Haptics.play("press", 1)
	Body.noise("item", 34, 0)
end

-- Who that's for, or else what: there may be somebody under it, or in it. The second thing says it's on the floor, and the
-- third that it's only a wall
local function aimed(more: number, cone: number): (Vector3?, boolean, boolean)
	local cam, far = Body.cf, Hands.long()
	-- (it's harder to look straight at anything with a thumb. Whichever's closest is the one you'll be wanting)
	local thumb = Input.device == "touch"
	local at, low = Herd.aim(cam.Position, cam.LookVector, (if Hands.item.thrust then far + 1 else 5.5 + Hands.item.head) + more, cone * (if thumb then 1.3 else 1), if thumb then 0.045 else 0.03)
	at = at or Weed.reach(cam, far + 0.5)
	if at then
		return at, low, false
	end
	local surface = Interact.resource()
	if surface then return surface + cam.LookVector*.12, cam.LookVector.Y < -.35, true end
	local wall = Plaster.reach(cam, 5.5, Hands.item.head)
	return wall, false, wall ~= nil
end

local swapTime = 0
local function act(dt: number)
	local on = Input.pressed
	if on.pack or (Watch.up and Input.device=="pad" and on.context) then
		Pack.toggle()
		return
	end
	if on.craft then Notebook.toggle() return end
	if Input.device == "pad" then
		if on.swap then swapTime = 0 end
		if Input.down.swap then
			swapTime += dt
			if swapTime >= .46 and swapTime-dt < .46 then Notebook.toggle() return end
		end
	end
	if on.menu then
		Hud.settings(not Hud.menu)
	end
	if Input.down.watch then
		lookFor += dt
		if lookFor > 0.55 and lookFor - dt <= 0.55 and Input.device == "pad" then
			Watch.lower()
			Hud.settings(not Hud.menu)
		end
	else
		lookFor = 0
	end
	if Input.released.watch then
		Watch.release()
	end
	if Hud.menu and (on.context or on.watch or on.crouch) then
		Hud.shut("Craft")
		Hud.shut("Hearth")
		Hud.shut("Pack")
		Hud.shut("Bench")
		Hud.shut("Chest") -- the same button that opened it, or whichever one usually means back
	end
	if not Body.alive or Hud.menu or Body.fallen or Body.bed then
		-- (nor's whatever you had drawn back. Nobody'd be told when you let go of it, and there it'd stay)
		if Hands.swing and Hands.swing.phase == "wind" and not Hands.swing.nail then
			Hands.swing, Hands.set = nil, 0
		end
	end
	if not Body.alive or Hud.menu then
		Gun.lower()
		Bow.cancel()
		return
	elseif Body.fallen then
		Fallen.act(on)
		return
	elseif Body.bed then
		return
	end
	for i = 1, 9 do
		if on["slot" .. i] and not require(Client.Paths).slot(i) then
			wield(i)
		end
	end
	if (on.swap and Input.device ~= "pad") or (Input.device == "pad" and Input.released.swap and swapTime < .46) then
		nextTool(1)
	elseif on.prev then
		nextTool(-1)
	end
	if on.watch and Gun.up and Input.device == "touch" then
		Gun.lower() -- (that's what it says on it, while you're looking down the thing)
	elseif on.watch then
		Gun.lower()
		Watch.press()
	end
	Hud.aside = Watch.up
	if Watch.up then
		Hud.showBag(0.3) -- and a hand over your pockets while you're at it
	end
	lighting(on.light, dt)
	if on.drop then
		Net.Act:FireServer("drop")
	end
	if on.mend then
		Interact.see()
	end
	local look = Body.cf.LookVector
	if on.climb then
		-- nothing to climb and one of them in your face: that's what you meant
		if not Interact.climb() and Herd.facing then
			on.shove = true
		end
	end
	-- up to your eye, if it's a gun. If it isn't, or something's got hold of you, that button gets them off you
	if on.aim then
		if Gun.g and not Caught.by and Body.gripped <= 0 then
			Watch.lower()
			Interact.unbrace()
			Interact.cancel()
			Gun.raise()
		else
			on.shove = true
		end
	end
	if Input.released.aim and Gun.drop() then
		on.shove = true
	end
	local from = if on.aim and not Gun.g then "aim" else "shove"
	if on.shove and Guard.catch() then
		-- just as it came: that's what that was for, whatever else it might have been
		Gun.lower()
		Interact.unbrace()
		Interact.cancel()
		Guard.hold(from)
		on.shove = false
	end
	if on.shove and not Interact.stomp and not Caught.by and Interact.also() then
		Gun.lower()
		on.shove = false
	end
	if on.shove then
		Gun.lower()
		Interact.unbrace()
		if not Caught.jab() and not stomp(look) and not Guard.hold(from) then
			Hands.shove()
		end
	end
	if require(Client.Paths).act(on, Input.released) then
		return
	end
	if Gun.g then
		if on.use and (Hands.item.nails or 0) > 0 and Interact.useIt() then
			Watch.lower() -- (a board to put up, and that's what this one's for)
		elseif on.use then
			Watch.lower()
			Interact.unbrace()
			Interact.cancel()
			Gun.press()
		end
		if Input.released.use then
			Gun.release()
		end
		return
	end
	if Bow.active then
		if on.shove or on.watch then
			Bow.cancel()
		end
		if on.use then
			Watch.lower()
			Interact.unbrace()
			Interact.cancel()
			Bow.press()
		end
		if Input.released.use then
			Bow.release()
		end
		return
	end
	if Handbell.active then
		if on.use and not Interact.useIt() then
			Watch.lower()
			Interact.unbrace()
			Interact.cancel()
			Handbell.press()
		end
		return
	end
	if on.use and Takedown.press() then
		Interact.unbrace()
		Interact.cancel()
	elseif on.use then
		if not Interact.useIt() then
			Interact.unbrace()
			Interact.cancel()
			if Hands.name ~= "" or not stomp(look) then
				local at, low, wall = aimed(0, 0.62)
				Hands.wind(Input.swipe, at, low, wall)
			end
		end
	end
	if Input.released.use then
		local at, low, wall = aimed(0.5, 0.7)
		Hands.release(Input.swipe, at, low, wall)
	elseif Hands.item.thrust and Input.down.use and Hands.swing and Hands.swing.phase == "wind" then
		-- the end of it follows whoever's coming
		Hands.swing.target = aimed(0.5, 0.7)
	end
end

-- What it's just done, and what there is to say about that
(Gun.said :: BindableEvent).Event:Connect(function(what: string)
	if what=="worn" or what=="parts" then
		Pack.inspect(Interact.bag.hand)
	elseif what == "hold" then
		Hud.showBag(3)
		hint("gun")
	elseif what == "fired" then
		hint("heard")
	elseif what == "empty" then
		Hud.showBag(2.6)
		hint("reload")
	elseif what == "out" then
		Hud.showBag(2.6)
		Hud.note("Empty, and nothing on you that'll go in it")
	elseif what == "loaded" then
		Hud.showBag(1.6)
	elseif what == "pair" then
		Hud.showBag(3)
		hint("pair")
	elseif what ~= "clear" then
		hint(what)
	end
end);
(Bow.said :: BindableEvent).Event:Connect(function(what: string)
	if what == "noarrows" then
		Hud.showBag(2.6)
		Hud.note("Out of arrows")
	end
	hint(what)
end);
(Handbell.said :: BindableEvent).Event:Connect(function(how: string, n: number, had: number)
	if how == "rang" and n > had then
		Hud.note(if n == 1 then "One of them behind you" else n .. " of them behind you", 1.6)
	elseif how == "seen" then
		Hud.note("They've already seen you. They're not listening to that", 2.6)
	elseif how == "rang" and n == 0 then
		Hud.note("Nobody comes", 1.6)
	elseif how == "out" then
		Hud.note("It's stopped. They're looking round", 2.4)
		hint("rung")
	elseif how == "ran" then
		Hud.note("You ran, and they've lost the step", 2.4)
	elseif how == "hit" then
		Hud.note("That's woken them", 2.4)
	end
end);
Gun.arrow = Bow.off -- (they both throw the same arrows)
Net.Crew.OnClientEvent:Connect(function(_seat: any, kind: any, origin: any, dir: any, draw: any)
	if kind == "arrow" and typeof(origin) == "Vector3" and typeof(dir) == "Vector3" and type(draw) == "number" then
		Bow.other(origin, dir, draw)
	end
end)

local clock, slow, dripIn = 0, 0, 2
local begun, bracedAt = 0, -99
local function watch(dt: number)
	-- when to say what
	slow += dt
	if slow < 0.4 then
		return
	end
	slow = 0
	begun += 0.4
	if not Body.alive then
		return
	elseif Body.fallen then
		if Fallen.since > 7 then
			hint("fallen")
		end
		return
	elseif Body.bed then
		if Body.bed.up then
			return
		elseif Rest.waited > 5 and not Rest.night and Rest.others() then
			hint("everyone")
		elseif Rest.since > 1.2 and not Rest.trying then
			hint(if Sky.hour > 18.6 or Sky.hour < 5 then "sleep" else "doze")
		end
		return
	end
	if Horn.going then
		return -- (it's no time to be told how to creep past them)
	end
	if begun > 4 then
		hint("move")
	end
	if begun > 16 and Herd.fear < 0.25 and Herd.near > 30 then
		hint("watch")
	end
	local c = Interact.choice
	if c then
		if c.key == "take" or c.key == "search" then
			hint("take")
		elseif c.key == "bed" then
			hint("bed")
		elseif c.key == "bench" then
			hint("bench")
		elseif c.key == "butcher" then
			hint("butcher")
		elseif c.key == "stove" then
			hint("stove")
		elseif c.key == "gather" then
			hint("forage")
		elseif c.key == "strip" then
			hint("strip")
		elseif string.sub(c.key, 1, 4) == "door" then
			hint("door")
		elseif c.verb == "BRACE" and c.label == "HOLD THE DOOR" then
			hint("brace")
		end
	end
	if Strip.lack and begun > 90 and Herd.near > 30 then
		hint("stripwith")
	end
	if Interact.bracing then
		bracedAt = begun
	end
	if not told.round and begun - bracedAt < 10 then
		for _, o in Herd.all do
			if o.state == 7 and not o.dead and o.dist < 40 then -- coming through a window
				hint("round")
				break
			end
		end
	end
	local lack = Interact.lack
	if lack and Herd.near > 25 then
		if lack == "hand" or lack == "loose" then
			hint(lack)
		elseif lack ~= "shut" then
			hint("boardup")
		end
	end
	if Interact.use == "BOARD" or (Interact.choice and Interact.choice.verb == "BOARD") then
		hint("board")
	elseif Interact.choice and Interact.choice.verb == "TAKE DOWN" then
		hint("unboard")
	elseif Interact.second and Interact.second.verb == "OPEN" then
		hint("burst")
	end
	if Body.effort > 0.78 then
		hint("breath")
	end
	local quiet = Herd.fear < 0.25 and Herd.near > 30
	for _, tip in Need.tips(Interact.bag.counts, quiet) do
		hint(tip)
	end
	if quiet then
		for _, tip in TheSet.tips(Interact.bag.counts) do
			hint(tip)
		end
	end
	if Body.hp < 50 and Body.bleed <= 0 and quiet and math.min(Body.food, Body.water_) > 0.2 then
		hint("rest")
	end
	if quiet and Barrels.far < 9 and c and c.key == "drink" and c.label ~= "THE CREEK" then
		hint("barrel")
	end
	if Hands.wear < 0.35 and Hands.name ~= "" and not Gun.g then
		hint("slack")
	end
	if Worn.lamp then
		hint("lamped")
	elseif (Interact.bag.counts.headlamp or 0) > 0 then
		hint("headlamp")
	end
	if quiet and (Interact.bag.counts.fuel or 0) > 0 and not Horn.going then
		hint("fuel")
	end
	if (Interact.bag.counts.reed or 0) > 0 then
		hint("reed")
	end
	if (Interact.bag.counts.clapper or 0) > 0 then
		hint("clapper")
	end
	if Handbell.active and Handbell.rung == 0 then
		hint("ring")
	end
	if Hands.light and Sky.dark > 0.5 then
		hint("light")
	end
	if Interact.stomp then
		hint("down")
	elseif Herd.near < 9 and Herd.fear > 0.5 then
		hint(if Gun.small() then "small" else "shove")
	end
	if Gun.g and Gun.g == Hands.item.gun and Herd.fear < 0.4 then
		local name = Gun.g.name
		if name == "nailgun" or name == "flaregun" or name == "lever" or name == "crossbow" then
			hint(name)
		elseif name == "pipe38" then
			hint("pipegun")
		end
		if Gun.partnered(Interact.bag) then
			hint("couldpair")
		end
	end
	if Takedown.mark then
		hint("behind")
	end
	if Guard.turned > 0 and Herd.near < 12 then
		hint("guarded")
	end
	if told.shove and Herd.near < 26 and Herd.fear > 0.35 and not Gun.up and not Bow.active then
		-- (one thing at a time, and time to try it)
		local n = if Gun.small() then nil elseif not told.block then "block" elseif not told.parry then "parry" elseif not told.heavy and told.swing and not Gun.g then "heavy" else nil
		if n and os.clock() - drilled > 14 then
			drilled = os.clock()
			hint(n)
		end
	end
	for _, o in Herd.all do
		if o.seen and not o.dead and not o.lodge and not o.hoof and o.dist < 85 then
			if o.kind == "dowser" then
				if o.dist < 60 then
					hint("dowser")
				end
			elseif o.kind == "crusted" then
				if o.mood == "charge" then
					hint("charge")
				elseif o.dist < 45 then
					hint("plated")
				end
			elseif o.mood ~= "hunt" and o.mood ~= "attack" then
				hint("close")
			end
			if o.known and o.dist < 34 then
				-- what this one's learnt, and what's wrong with it
				for id in o.known do
					if id == "shot" then
						if Hands.item.gun and o.dist < 26 then
							hint("they_shot")
						end
					elseif id == "floor" then
						if o.state == 11 then
							hint("they_floor")
						end
					elseif id == "none" then
						if o.mood == "hunt" then
							hint("they_none")
						end
					elseif id == "arrow" then
						if o.mood == "hunt" and (Hands.item.bow or Hands.name == "crossbow") then
							hint("they_arrow")
						end
					else
						hint("they_" .. id)
					end
				end
			end
			if o.mood == "idle" and o.dist < 12 and told.close and Hands.name ~= "" and Hands.name ~= "torch" and Herd.fear < 0.3 then
				hint("unaware")
			end
		end
	end
	if told.dowser and Herd.tapping < 40 and Body.speed > 7 then
		hint("soft")
	end
	if Herd.tapping < 26 and Body.bleed > 0.1 then
		hint("drip")
	end
	if Herd.shrugged > 0 then
		hint("shrugged")
	end
	if Herd.skated > 0 then
		hint("skated")
	end
	if Herd.scabbed > 0 then
		hint("they_cut")
	end
	if Body.ladder then
		hint("ladder")
	elseif Body.water > 2.4 and Herd.near < 45 then
		hint("wade")
	elseif not told.brink and Herd.near < 13 and Body.feet.Y > 6 and Body.feet.Z > 286 and Body.feet.Z < 450 and Body.feet.X > 413 and Body.feet.X < 641 then
		hint("brink")
	end
	if Tide.near < 70 and Tide.surf > 0.55 and Body.speed > 1 then
		hint("surf")
	end
	for _, tip in Storm.tips(Herd.tapping, Interact.use == "BOARD" or Interact.use == "NAIL") do
		hint(tip)
	end
	for _, tip in Copse.tips(Hands.name == "axe" or Hands.name == "hatchet") do
		hint(tip)
	end
	for _, tip in Climb.tips() do
		hint(tip)
	end
	for _, tip in Lodge.tips() do
		hint(tip)
	end
	for _, tip in Hooves.tips() do
		hint(tip)
	end
	for _, tip in require(Client.Repeat).tips() do
		hint(tip)
	end
	for _, tip in require(Client.Toll).tips() do
		hint(tip)
	end
	for _, tip in require(Client.Boat).tips() do
		hint(tip)
	end
	for _, tip in Search.tips() do
		hint(tip)
	end
	if Body.leash then
		hint("caught")
	elseif not told.flare and Flares.has() and Herd.fear < 0.5 then
		hint("flare")
	elseif not told.firejar and (Interact.bag.counts.firejar or 0) > 0 and Herd.near < 70 then
		hint("firejar")
	elseif not told.toss and Toss.thrown == 0 and Toss.has() and Herd.near < 60 and Herd.fear < 0.35 then
		hint("toss")
	elseif not told.heap and Weed.look(Body.cf, 28, false) then
		hint("heap")
	elseif told.heap and not told.perched and Weed.look(Body.cf, 34, true) then
		hint("perched")
	end
	if not told.listen then
		for _, h in Acoustics.houses do
			local d = Body.feet:Max(h.min):Min(h.max) - Body.feet
			if d.Magnitude < 9 and d.Magnitude > 0.5 then
				hint("listen")
			end
		end
	end
	if not told.knot then
		local k, whose = Interact.knotBy(Body.cf.Position, 13)
		if k and Interact.house[whose] == "knot" and Body.cast(Body.cf.Position, (k.Position - Body.cf.Position) * 0.7) == nil then
			hint("knot")
		end
	end
	Diagnostics.extra.herd = Herd.count
	Diagnostics.extra.shown = Herd.shown
	Diagnostics.extra.voices = Ear.count()
	Diagnostics.extra.hour = Sky.hour
	Diagnostics.extra.spd = Body.speed
	Diagnostics.extra.dev = Input.device
	Diagnostics.extra.at = string.format("%.0f,%.0f,%.0f", Body.feet.X, Body.feet.Y, Body.feet.Z)
end

-- what the prompt says when there's one on the floor and nothing else to do
local STAMP: { [string]: any } = { keys = { button = "V", verb = "STOMP", label = "", low = true }, pad = { button = "LT", verb = "STOMP", label = "", low = true } }

-- and the other thing: the shove button's, the big one's at a door, or climbing. (A thumb's got it written on the button)
local function also(): { button: string, verb: string }?
	if Input.device == "touch" or not Body.alive or Gun.aimed > 0.4 or Interact.active then
		return nil
	end
	local pad = Input.device == "pad"
	if Takedown.mark then
		return { button = if pad then "RT" else "LMB", verb = "END IT" }
	elseif Interact.second and not Interact.stomp then
		return { button = if pad then "LT" else "V", verb = Interact.second.verb }
	elseif Interact.use == "BOARD" then
		return { button = if pad then "RT" else "LMB", verb = "BOARD" }
	elseif Interact.vault and Interact.choice then
		return { button = if pad then "A" else "SPACE", verb = Interact.vault.verb }
	end
	return nil
end

local function primary(): any
	if Gun.aimed > 0.4 then
		return nil
	elseif Interact.active or Interact.choice then
		return Interact.active or Interact.choice
	elseif Interact.vault and Body.alive then
		return { button = if Input.device == "pad" then "A" else "SPACE", verb = Interact.vault.verb, label = "", at = Interact.vault.at }
	elseif Interact.stomp and Body.alive then
		return STAMP[Input.device]
	elseif Body.alive and not Hud.menu and Hands.name ~= "" and not Hands.item.bell then
		local at, verb, label = Interact.resource()
		if at then return {button=if Input.device=="pad" then "RT" else "LMB",verb=verb,label=label,at=at} end
	end
	return nil
end

local costs: { [string]: number } = {}
local function timed(name: string, f: (...any) -> ...any, ...: any)
	local t = os.clock()
	guard(name, f, ...)
	costs[name] = (costs[name] or 0) * 0.98 + (os.clock() - t) * 0.02
end

RunService:BindToRenderStep("Marrow", Enum.RenderPriority.Camera.Value, function(dt: number)
	dt = math.min(dt, 0.1)
	clock += dt
	local cam = workspace.CurrentCamera
	local view = cam.ViewportSize
	timed("touch", Touch.step, dt)
	timed("input", Input.step, dt, view)
	timed("caught", Caught.step, dt)
	timed("rest", Rest.step, dt)
	timed("boat", require(Client.Boat).move, dt)
	timed("river", require(Client.River).step, dt)
	if born or not Body.alive then
		timed("body", Body.step, dt)
	end
	timed("breath", Breath.step, dt)
	timed("swell", Swell.step, dt)
	timed("horn", Horn.step, dt)
	timed("sky", Sky.step, dt)
	timed("mist", Mist.step, dt, Body.cf)
	timed("interact", Interact.step, dt)
	timed("fallen", Fallen.step, dt)
	timed("act", act, dt)
	timed("herd", Herd.step, dt)
	timed("doors", Doors.step, dt)
	timed("lodge", Lodge.step, dt)
	timed("gun", Gun.step, dt)
	timed("guard", Guard.step, dt)
	timed("takedown", Takedown.step, dt)
	timed("bow", Bow.step, dt)
	timed("path", require(Client.Paths).step, dt)
	Handbell.step(dt)
	Touch.fill = Handbell.share()
	timed("hands", Hands.step, dt)
	timed("held", Held.step, dt)
	timed("theset", TheSet.step, dt)
	timed("fieldwork", Fieldwork.step)
	timed("notebook", Notebook.step)
	timed("hearth", Hearth.step,dt)
	timed("pack", Pack.step, dt)
	timed("chest", Chest.step)
	timed("wrist", Watch.step, dt, Interact.active ~= nil or Interact.bracing ~= nil or Interact.boarding ~= nil or Caught.by ~= nil or Hud.menu)
	timed("gun", Gun.show)
	timed("own", Own.step, dt)
	timed("others", Others.step, dt)
	timed("fx", Fx.step, dt)
	timed("loose", Loose.step, dt)
	timed("shots", Shots.step, dt)
	-- what the state of you does to your hearing
	Ear.listening = Body.leaning * (if Body.held then 1 else 0.7)
	Ear.dull = math.clamp(Body.daze * 0.7 + Body.dying * 0.9 + Rest.dull + Worn.sum.muffle, 0, 0.95)
	Ear.ring = math.max(0, Ear.ring - dt * 0.16)
	timed("storm", Storm.step, dt)
	timed("rain", Rain.step, dt)
	timed("trees", Trees.step, dt)
	timed("ear", Ear.step, dt, Body.cf)
	timed("ambience", Ambience.step, dt)
	timed("street", Street.step, dt)
	timed("tide", Tide.step, dt)
	timed("afloat", require(Client.Boat).step, dt)
	timed("barrels", Barrels.step, dt)
	timed("need", Need.step, dt)
	timed("gulls", Gulls.step, dt)
	timed("weed", Weed.step, dt)
	timed("copse", Copse.step, dt)
	timed("plaster", Plaster.step, dt)
	timed("flares", Flares.step, dt)
	timed("toss", Toss.step, dt)
	timed("blaze", Blaze.step, dt)
	timed("radio", Radio.step, dt)
	Hud.rounds(if Gun.g then Gun.right else nil, if Gun.two then Gun.left else nil)
	timed("report", Paper.step, dt, Body.alive and not Hud.menu and Rest.lid < 0.2)
	timed("hud", Hud.step, dt, { also = also(), choice = primary(), progress = if not Interact.active and not Caught.by and Input.device ~= "touch" and Handbell.left > 0 then Handbell.share() else Interact.progress, active = Interact.active ~= nil or Caught.by ~= nil or Handbell.left > 0 })
	timed("kennel", Kennel.step, dt)
	if Body.bleed > 0.05 and Body.alive then
		dripIn -= dt * (0.5 + Body.bleed * 1.6)
		if dripIn < 0 then
			dripIn = 0.9 + math.random() * 1.4
			Fx.drip(Body.feet + Vector3.new(math.random() - 0.5, 2.6, math.random() - 0.5))
		end
	end
	if entered then
		cam.CFrame = Body.cf
		cam.FieldOfView = Body.fov
	end
	local sight: Vector3? = nil
	local spread = 0
	if entered and Body.alive and not Body.fallen and not Body.bed and not Body.ladder and not Body.climb
		and not Body.swimming and not Caught.by and not Interact.active and not Interact.boarding and not Hands.benched then
		if Bow.active and Hands.item.bow then
			sight, spread = -Vector3.zAxis, 1-Bow.draw
		elseif Gun.g and not Gun.g.fault and Gun.g == Hands.item.gun and Gun.busy == "" then
			sight, spread = Gun.sight(Gun.g), 1-Gun.aimed
		end
	end
	timed("sight", Hud.sight, sight, spread)
	timed("bench", Bench.step, dt)
	timed("command", Command.step, dt)
	timed("watch", watch, dt)
	if entered then
		timed("goal", Goal.step, dt)
	end
	Quality.step(dt)
	Diagnostics.step(dt)
end)

task.delay(75, Diagnostics.memory)
-- which part of the frame costs what, for the flight recorder
task.spawn(function()
	while true do
		task.wait(45)
		local list = {}
		for k, v in costs do
			if v > 5e-5 then
				table.insert(list, string.format("%s %.2f", k, v * 1000))
			end
		end
		table.sort(list)
		Diagnostics.note("cost", "ms: " .. table.concat(list, " "))
	end
end)

local _ = Settings
