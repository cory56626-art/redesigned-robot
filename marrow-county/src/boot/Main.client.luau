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
guard("hud", Hud.loading)
guard("input", Input.start)
Diagnostics.start()

local Bank = require(Shared:WaitForChild("SoundBank"))
local Day = require(Shared:WaitForChild("Day"))
local Items = require(Shared:WaitForChild("Items"))
local Acoustics = require(Shared:WaitForChild("Acoustics"))
local Land = require(Shared:WaitForChild("Land"))
local Net = require(Shared:WaitForChild("Net"))
local Plans = require(Shared:WaitForChild("Plans"))
local Sea = require(Shared:WaitForChild("Sea"))
local Ambience = require(Client:WaitForChild("Ambience"))
local Body = require(Client:WaitForChild("Body"))
local Breath = require(Client:WaitForChild("Breath"))
local Caught = require(Client:WaitForChild("Caught"))
local Doors = require(Client:WaitForChild("Doors"))
local Ear = require(Client:WaitForChild("Ear"))
local Fx = require(Client:WaitForChild("Fx"))
local Undone = require(Shared:WaitForChild("Undone"))
local Goal = require(Client:WaitForChild("Goal"))
local Gulls = require(Client:WaitForChild("Gulls"))
local Hands = require(Client:WaitForChild("Hands"))
local Haptics = require(Client:WaitForChild("Haptics"))
local Herd = require(Client:WaitForChild("Herd"))
local Interact = require(Client:WaitForChild("Interact"))
local Measure = require(Client:WaitForChild("Measure"))
local Others = require(Client:WaitForChild("Others"))
local Own = require(Client:WaitForChild("Own"))
local Quality = require(Client:WaitForChild("Quality"))
local Radio = require(Client:WaitForChild("Radio"))
local Sky = require(Client:WaitForChild("Sky"))
local Rain = require(Client:WaitForChild("Rain"))
local Storm = require(Client:WaitForChild("Storm"))
local Street = require(Client:WaitForChild("Street"))
local Tide = require(Client:WaitForChild("Tide"))
local Touch = require(Client:WaitForChild("Touch"))
local Trees = require(Client:WaitForChild("Trees"))
local Weed = require(Client:WaitForChild("Weed"))
local Flares = require(Client:WaitForChild("Flares"))
local Fallen = require(Client:WaitForChild("Fallen"))

-- Things worth knowing, each said once, when it's about to matter -------------------------------------------------------

local function same(line: string): { touch: string, keys: string, pad: string }
	return { touch = line, keys = line, pad = line }
end
local HINTS: { [string]: { touch: string, keys: string, pad: string } } = {
	dowser = same("It's blind. It feels you walk. While it taps you can creep; when the tapping stops, stand still."),
	soft = same("Carpet, moss and mud hardly pass a footstep on. Bare boards pass it right through the house."),
	drip = same("You're dripping on the floor, and it can feel that. Bandage yourself."),
	plated = same("That one's skull and shoulders have closed over. Something heavy will crack them. And it's all top: shove it."),
	skated = same("That's plate, and it's only blunting your edge. Swing something heavy, or go for its legs and belly."),
	charge = same("It can't turn once it's running. Step aside, and let it meet a wall."),
	cold = same("You're chilled through. Your teeth give you away, and it only gets worse. Get out of the wet, and in under a roof."),
	rain = same("Rain covers the noise you make. It covers theirs just as well, so look behind you."),
	soaked = same("It's got through your clothes, and it's taking the warmth out of you. A roof stops it. Any roof."),
	numbed = same("It can't tell your feet from the rain. Every drop's a footstep to it, as long as you're both out in it."),
	thunder = same("They stop for thunder. For as long as it's rolling you could drive a nail and nothing would know."),
	count = same("You see it before you hear it. Get the nail ready on the flash, and hit it on the bang."),
	rest = same("Keep still and you'll mend. Quicker with a roof over you, and all the way in a house you've kept."),
	unaware = same("It doesn't know you're there. One good blow to the head before it does counts for two."),
	brink = same("There's an edge behind it. Shove it over. They can't swim, and at low water it's a long way down."),
	wade = same("They won't come in past their chests. You can: but you'll feel the cold of it before long."),
	surf = same("When a big one goes over, nothing on this shore can hear you. Count them, and move on the waves."),
	whistle = same("That's the shift. Everything on the Slip goes in to the cannery, and it won't look up from the line unless you make it."),
	heap = same("Weed doesn't breathe. Watch a heap before you walk by it, or put something long in it first."),
	perched = same("Gulls won't stand on anything that moves. That one's only weed."),
	flare = {
		touch = "Hold LIGHT to strike a flare. Press it again to throw it. Anything with eyes will go and stand round it.",
		keys = "Hold F to strike a flare. Press it again to throw it. Anything with eyes will go and stand round it.",
		pad = "Hold RB to strike a flare. Press it again to throw it. Anything with eyes will go and stand round it.",
	},
	caught = {
		touch = "Push your left thumb and keep pushing, any way you like, and it'll lose hold. Or hit it: swing, or STOMP.",
		keys = "Hold any direction, or E, and keep pulling till it loses hold. Or hit it: swing, or V to stomp.",
		pad = "Push the left stick and keep pushing till it loses hold. Or hit it: right trigger, or left to stomp.",
	},
	gulls = same("Gulls go up when anything comes near them. If it wasn't you, look at where they went up from."),
	ladder = {
		touch = "Push up with your left thumb to climb, and pull down to go down. LET GO, and you drop.",
		keys = "W climbs and S goes down. C to let go, and you drop.",
		pad = "Left stick climbs up and down. B to let go, and you drop.",
	},
	move = {
		touch = "Left thumb walks. Push further to go faster, and right to the edge to run. Right thumb looks.",
		keys = "WASD to walk, Shift to run, X to creep. The mouse looks.",
		pad = "Left stick walks; click it in to run. Right stick looks.",
	},
	take = { touch = "The small button does whatever is in front of you. Some things want holding.", keys = "E does whatever is in front of you. Some things want holding.", pad = "X does whatever is in front of you. Some things want holding." },
	swing = {
		touch = "Hold the big button to wind back, let go to strike. Drag as you press to choose which way it swings.",
		keys = "Hold the left button to wind back, let go to strike; move the mouse to choose which way. Right button shoves.",
		pad = "Hold the right trigger to wind back, let go to strike; push the right stick to choose which way. Left trigger shoves.",
	},
	shove = {
		touch = "SHOVE makes room. It costs you breath, and sometimes they go over.",
		keys = "V or the right button shoves. It costs you breath, and sometimes they go over.",
		pad = "Left trigger shoves. It costs you breath, and sometimes they go over.",
	},
	down = {
		touch = "It's down. STOMP on it, or swing. Everything hurts it more until it gets up.",
		keys = "It's down. V to stomp on it, or swing. Everything hurts it more until it gets up.",
		pad = "It's down. Left trigger to stomp on it, or swing. Everything hurts it more until it gets up.",
	},
	close = {
		touch = "It hasn't heard you. CROUCH and keep to the moss; leaves and gravel are loud.",
		keys = "It hasn't heard you. C to crouch. Keep to the moss; leaves and gravel are loud.",
		pad = "It hasn't heard you. B to crouch. Keep to the moss; leaves and gravel are loud.",
	},
	breath = {
		touch = "They can hear you panting. BREATH holds it, and you make no sound at all until you have to gasp.",
		keys = "They can hear you panting. Hold Q to hold your breath, and make no sound at all until you have to gasp.",
		pad = "They can hear you panting. Hold LB to hold your breath, and make no sound at all until you have to gasp.",
	},
	listen = { touch = "Face a wall and hold LISTEN. You'll feel footsteps through it.", keys = "Face a wall and hold E to listen through it.", pad = "Face a wall and hold X. You'll feel footsteps through it." },
	door = {
		touch = "Tap to open it. Hold, and you put your weight against it instead. Crouched, you open it quietly.",
		keys = "Tap E to open it. Hold E, and you put your weight against it instead. Crouched, you open it quietly.",
		pad = "Tap X to open it. Hold X, and you put your weight against it instead. Crouched, you open it quietly.",
	},
	gear = {
		touch = "Planks, nails and a hammer: enough of each and you can board up any window, or any door that's shut.",
		keys = "Planks, nails and a hammer: enough of each and you can board up any window, or any door that's shut.",
		pad = "Planks, nails and a hammer: enough of each and you can board up any window, or any door that's shut.",
	},
	loose = {
		touch = "Somebody started on this and never finished. That board only wants a hammer and one more nail.",
		keys = "Somebody started on this and never finished. That board only wants a hammer and one more nail.",
		pad = "Somebody started on this and never finished. That board only wants a hammer and one more nail.",
	},
	boardup = {
		touch = "You could board this up, with a plank, two nails and a hammer. A crowbar will do.",
		keys = "You could board this up, with a plank, two nails and a hammer. A crowbar will do.",
		pad = "You could board this up, with a plank, two nails and a hammer. A crowbar will do.",
	},
	hand = {
		touch = "You've what you need to board this up. Take the hammer in hand: tap it at the bottom of the screen.",
		keys = "You've what you need to board this up. Take the hammer in hand: 1 to 4 choose what you're holding.",
		pad = "You've what you need to board this up. Take the hammer in hand: Y changes what you're holding.",
	},
	brace = {
		touch = "BRACE holds it shut with your weight until you step back. It takes your breath.",
		keys = "E holds it shut with your weight until you step back. It takes your breath.",
		pad = "X holds it shut with your weight until you step back. It takes your breath.",
	},
	round = {
		touch = "They take the easiest way in. Board the windows, and they'll have to come to the door.",
		keys = "They take the easiest way in. Board the windows, and they'll have to come to the door.",
		pad = "They take the easiest way in. Board the windows, and they'll have to come to the door.",
	},
	board = { touch = "BOARD lifts a plank into place. Then two nails, a few blows each. Every one is heard.", keys = "Left button lifts a plank into place. Then two nails, a few blows each. Every one is heard.", pad = "Right trigger lifts a plank into place. Then two nails, a few blows each. Every one is heard." },
	knot = { touch = "A knot. It's what keeps bringing them back. Break it with something heavy and hold the house, and it's yours. Everything will hear.", keys = "A knot. It's what keeps bringing them back. Break it with something heavy and hold the house, and it's yours. Everything will hear.", pad = "A knot. It's what keeps bringing them back. Break it with something heavy and hold the house, and it's yours. Everything will hear." },
	light = {
		touch = "They can see your light from much further off than you can see by it.",
		keys = "They can see your light from much further off than you can see by it.",
		pad = "They can see your light from much further off than you can see by it.",
	},
	fallen = {
		touch = "Your left thumb drags you along, but they'll hear it. SHOUT draws them to you, and off your friend.",
		keys = "WASD drags you along, but they'll hear it. Click to shout: it draws them to you, and off your friend.",
		pad = "The left stick drags you along, but they'll hear it. RT shouts: it draws them to you, and off your friend.",
	},
	bell = {
		touch = "Everything in Tallow is walking to the church. Be somewhere else.",
		keys = "Everything in Tallow is walking to the church. Be somewhere else.",
		pad = "Everything in Tallow is walking to the church. Be somewhere else.",
	},
	dusk = { touch = "It's getting dark. Get inside and board what you can, or get very quiet.", keys = "It's getting dark. Get inside and board what you can, or get very quiet.", pad = "It's getting dark. Get inside and board what you can, or get very quiet." },
	bleed = { touch = "You're bleeding. Get clear, stop, and hold the small button to BANDAGE it.", keys = "You're bleeding. Get clear, stop, and press R to bandage it.", pad = "You're bleeding. Get clear, stop, and click the right stick to bandage it." },
	press = {
		touch = "You've nothing to wrap it with. PRESS on it, and keep still: it stops sooner.",
		keys = "You've nothing to wrap it with. R to press on it, and keep still: it stops sooner.",
		pad = "You've nothing to wrap it with. Click the right stick to press on it, and keep still: it stops sooner.",
	},
}
local told: { [string]: boolean } = {} -- and never again, however many times you come back
local URGENT: { [string]: boolean } = { shove = true, down = true, brace = true, bleed = true, press = true, close = true, breath = true, fallen = true, dowser = true, skated = true, charge = true, drip = true, unaware = true, brink = true, ladder = true, wade = true, caught = true, numbed = true, count = true }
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
local LIMITS: { [string]: { number } } = { motion = { 0, 1 }, look = { 0.3, 2.2 }, lookY = { -1, 1 }, blood = { 0, 1 }, bright = { -1, 1 } }

local function remember(x: any)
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

local function label(name: string, count: number): string
	local i = Items.all[name]
	return (if i then i.label else string.upper(name)) .. (if count > 1 then " ×" .. count else "")
end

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
				Hud.say(if asleep() then "You wake up somewhere you've slept before. What you were carrying isn't here." else "You come round at the side of the road, holding something that isn't yours.", 5)
			end
		end
	elseif what == "bag" then
		local bag = ...
		local before = Interact.bag
		Interact.bag = bag
		local t = bag.tools[bag.hand]
		Hands.torch = bag.torch
		Hands.equip(if t and not Body.fallen then t.name else "")
		Hands.wear = if t and t.name ~= "" then t.wear else 1
		Hud.bag(bag)
		if t and t.name ~= "" and #before.tools > 0 then
			hint("swing")
		end
	elseif what == "body" then
		local b = ...
		Body.hp, Body.bleed, Body.food, Body.water_, Body.ankle, Body.arm, Body.cold = b.hp, b.bleed, b.food, b.water, b.ankle, b.arm, b.cold
		if b.cold > 0.45 then
			hint("cold")
		end
		if b.bleed > 0.1 then
			hint(if (Interact.bag.counts.rags or 0) > 0 then "bleed" else "press")
		end
	elseif what == "hurt" then
		local damage: number, from: Vector3, kind: string = ...
		if kind == "claw" or kind == "slab" or kind == "ram" then
			Hud.shut("Chest")
			local nobody = Herd.unseen(from)
			if nobody then
				Diagnostics.note("unseen", nobody)
			end
			Body.struck(damage, from)
			Hud.hurt(from)
			Hands.flail = 1
			Interact.cancel()
			Ear.play(if kind == "claw" then "HitFlesh" else "HitFleshHard", nil, { vol = 0.8 })
			Ear.play("Pain", nil, { vol = 0.8, delay = 0.05 })
			Body.noise("voice", if Body.fallen then 42 else 64, 0.1) -- through your teeth, if you're lying at its feet
			Fx.blood(Body.cf * Vector3.new(0, -1.4, -1), Body.cf.LookVector, 0.35, "you")
			Fx.wet = math.min(1, Fx.wet + 0.2)
			if kind ~= "claw" then
				-- more than your feet can do anything about
				local away = (Body.feet - from) * Vector3.new(1, 0, 1)
				Body.push += (if away.Magnitude > 0.1 then away.Unit else -Body.heading(Body.yaw)) * (if kind == "ram" then 18 else 11)
				Ear.ring = 0.8
			end
		end
	elseif what == "down" then
		local secs: number = ...
		Interact.fall()
		Fallen.start(secs)
		Goal.key = ""
	elseif what == "up" then
		Fallen.stop()
		local t = Interact.bag.tools[Interact.bag.hand]
		Hands.equip(if t then t.name else "")
		Ear.play("Gasp", nil, { vol = 0.8 })
		Haptics.play("land", 0.8)
	elseif what == "died" then
		Body.alive = false
		born = false
		Hud.shut("Chest")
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
				table.insert(out, label(f.name, f.count))
			end
			Hud.note(table.concat(out, "     "), 3)
			Ear.play("Pickup")
		end
	elseif what == "took" then
		local name: string, n: number = ...
		Hud.note(label(name, n), 1.8)
		if name == "hammer" or name == "nails" or name == "plank" then
			hint("gear")
		end
	elseif what == "full" then
		local name: string = ...
		Hud.note("No room for more: " .. label(name, 1))
	elseif what == "broke" then
		local name: string = ...
		Hud.note("The " .. string.lower(label(name, 1)) .. " has had it")
		Ear.play("BoardBreak", nil, { vol = 0.8, pitch = 1.3 })
		Haptics.play("clang", 1)
	elseif what == "page" then
		remember(...)
	elseif what == "chest" then
		if Body.alive and not Body.fallen then
			Hud.chest(...)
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
				Hud.hint("Sealed. Nothing will ever get up in this house again. If you die, you'll wake here, and there's a chest for what you want to keep.", 9)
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
	elseif what == "dusk" then
		hint("dusk")
		Ear.play("Raven", Body.cf.Position + Vector3.new(60, 40, -50), { vol = 0.8 })
	end
end

-- Starting up ---------------------------------------------------------------------------------------------------------------

guard("quality", Quality.start)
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
	Hud.progress(((workspace:GetAttribute("Progress") or 0) :: number) * 0.8)
	task.wait(0.05)
end
-- the models everyone is made of, before anyone's seen
task.spawn(function()
	local kit = ReplicatedStorage:WaitForChild("Kit")
	pcall(function()
		ContentProvider:PreloadAsync({ kit:WaitForChild("People"), kit:WaitForChild("Props"), keep })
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
		Hud.progress(0.8 + 0.2 * (1 - left / math.max(all, 1)))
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
guard("sky", Sky.start)
guard("hands", Hands.start)
guard("others", Others.start)
guard("ambience", Ambience.start)
guard("trees", Trees.start)
guard("rain", Rain.start)
guard("storm", Storm.start)
guard("street", Street.start)
guard("tide", Tide.start)
guard("gulls", Gulls.start)
guard("weed", Weed.start)
guard("flares", Flares.start)
Gulls.up = function()
	hint("gulls")
end
Net.listen(tell)
Net.open(guard)

local p0 = Vector3.new(20, Land.height(20, 344) + 5.3, 344)
workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
workspace.CurrentCamera.CFrame = CFrame.new(p0)

guard("title", Hud.enter, ask("page"), function()
	return ask("over")
end)
entered = true
Net.Report:FireServer("ready")
keepSettings()
Measure.start();

(Hud.moved :: BindableEvent).Event:Connect(function(it: any, into: boolean)
	Net.Act:FireServer(if into then "put" else "fetch", it, 1000)
	Ear.play("Pickup", nil, { vol = 0.8, pitch = if into then 0.85 else 1 })
	Haptics.play("tap", 0.8)
end);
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
(Hands.struck :: BindableEvent).Event:Connect(function(what: any, power: number, at: Vector3)
	if typeof(what) == "Instance" then
		Net.Act:FireServer("strike", what, at, power)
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

-- what your watch says; and down by the water, what the water's doing
local function when(): string
	local line = "DAY " .. Sky.day .. "  ·  " .. string.upper(Day.written(Sky.hour))
	if Ambience.coast > 0.1 then
		local now, soon = Sea.tide(Sky.day, Sky.hour), Sea.tide(Sky.day, Sky.hour + 0.2)
		line ..= "  ·  " .. (if now < Sea.DRY then "TIDE'S OUT" elseif now > 2.3 then "TIDE'S IN" elseif soon < now then "TIDE GOING OUT" else "TIDE COMING IN")
	end
	return line
end

local function wield(slot: number)
	local bag = Interact.bag
	local t = bag.tools[slot]
	if slot == bag.hand or (slot ~= 0 and (not t or t.name == "")) then
		-- the same one again: put it away
		slot = if slot == bag.hand then 0 else bag.hand
	end
	if slot ~= bag.hand then
		bag.hand = slot
		local n = bag.tools[slot]
		Hands.equip(if n then n.name else "")
		Hands.wear = if n and n.name ~= "" then n.wear else 1
		Net.Act:FireServer("equip", slot)
	end
	Hud.showBag(2.6, when())
end

local function nextTool(step: number)
	local bag = Interact.bag
	for k = 1, 4 do
		local i = (bag.hand - 1 + step * k) % 4 + 1
		local t = bag.tools[i]
		if t and t.name ~= "" and i ~= bag.hand then
			wield(i)
			return
		end
	end
	Hud.showBag(2.6, when())
end

-- one of them down by your feet, and nobody else in the way: that's a boot, not a push
local function stomp(look: Vector3): boolean
	if not Interact.stomp then
		return false
	end
	local o, where, at = Herd.floored(look, 4.8)
	return o ~= nil and where ~= nil and at ~= nil and Hands.stomp(o.id, where, at)
end

local packFor = 0
-- The torch; or hold it, if you've a flare on you, and that's what comes out. Again, and it's gone
local heldFor: number? = nil
local function lighting(on: boolean?, dt: number)
	Touch.lightLabel = if Flares.mine then "THROW" else "LIGHT"
	if on and Flares.mine then
		Flares.throw()
		return
	elseif on and Flares.has() then
		heldFor = 0
		return
	elseif heldFor then
		heldFor += dt
		if (heldFor :: number) > 0.34 then
			heldFor = nil
			Flares.strike()
			return
		elseif not Input.released.light then
			return
		end
		heldFor = nil
	elseif not on then
		return
	end
	Hands.light = not Hands.light
	Ear.play("Switch", nil, { vol = 0.6 })
	Haptics.play("press", 1)
	Body.noise("item", 34, 0)
end

-- Who that's for, or else what: there may be somebody under it. The second thing says it's on the floor
local function aimed(more: number, cone: number): (Vector3?, boolean)
	local cam, far = Body.cf, Hands.long()
	local at, low = Herd.aim(cam.Position, cam.LookVector, (if Hands.item.thrust then far + 1 else 5.5 + Hands.item.head) + more, cone)
	return at or Weed.reach(cam, far + 0.5), low
end

local function act(dt: number)
	local on = Input.pressed
	if on.menu then
		Hud.settings(not Hud.menu)
	end
	if Input.down.pack then
		packFor += dt
		if packFor > 0.55 and packFor - dt <= 0.55 and Input.device == "pad" then
			Hud.settings(not Hud.menu)
		end
	else
		packFor = 0
	end
	if Hud.menu and (on.context or on.pack or on.crouch) then
		Hud.shut("Chest") -- the same button that opened it, or whichever one usually means back
	end
	if not Body.alive or Hud.menu then
		return
	elseif Body.fallen then
		Fallen.act(on)
		return
	end
	for i = 1, 4 do
		if on["slot" .. i] then
			wield(i)
		end
	end
	if on.swap then
		nextTool(1)
	elseif on.prev then
		nextTool(-1)
	end
	if on.pack then
		Hud.showBag(4, when())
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
	if on.shove then
		Interact.unbrace()
		if not stomp(look) then
			Hands.shove()
		end
	end
	if on.use then
		if not Interact.useIt() then
			Interact.unbrace()
			Interact.cancel()
			if Hands.name ~= "" or not stomp(look) then
				local at, low = aimed(0, 0.62)
				Hands.wind(Input.swipe, at, low)
			end
		end
	end
	if Input.released.use then
		local at, low = aimed(0.5, 0.7)
		Hands.release(Input.swipe, at, low)
	elseif Hands.item.thrust and Input.down.use and Hands.swing and Hands.swing.phase == "wind" then
		-- the end of it follows whoever's coming
		Hands.swing.target = aimed(0.5, 0.7)
	end
end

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
	end
	if begun > 4 then
		hint("move")
	end
	local c = Interact.choice
	if c then
		if c.key == "take" or c.key == "search" then
			hint("take")
		elseif string.sub(c.key, 1, 4) == "door" then
			hint("door")
		elseif c.verb == "BRACE" and c.label == "HOLD THE DOOR" then
			hint("brace")
		end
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
	if Interact.use == "BOARD" then
		hint("board")
	end
	if Body.effort > 0.78 then
		hint("breath")
	end
	if Body.hp < 50 and Body.bleed <= 0 and Herd.fear < 0.25 and Herd.near > 30 then
		hint("rest")
	end
	if Hands.light and Sky.dark > 0.5 then
		hint("light")
	end
	if Interact.stomp then
		hint("down")
	elseif Herd.near < 9 and Herd.fear > 0.5 then
		hint("shove")
	end
	for _, o in Herd.all do
		if o.seen and not o.dead and o.dist < 85 then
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
	if Herd.skated > 0 then
		hint("skated")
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
	if Caught.by then
		hint("caught")
	elseif not told.flare and Flares.has() and Herd.fear < 0.5 then
		hint("flare")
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
	if born or not Body.alive then
		timed("body", Body.step, dt)
	end
	timed("breath", Breath.step, dt)
	timed("sky", Sky.step, dt)
	timed("interact", Interact.step, dt)
	timed("fallen", Fallen.step, dt)
	timed("act", act, dt)
	timed("herd", Herd.step, dt)
	timed("doors", Doors.step, dt)
	timed("hands", Hands.step, dt)
	timed("own", Own.step, dt)
	timed("others", Others.step, dt)
	timed("fx", Fx.step, dt)
	-- what the state of you does to your hearing
	Ear.listening = Body.leaning * (if Body.held then 1 else 0.7)
	Ear.dull = math.clamp(Body.daze * 0.7 + Body.dying * 0.9, 0, 0.95)
	Ear.ring = math.max(0, Ear.ring - dt * 0.16)
	timed("storm", Storm.step, dt)
	timed("rain", Rain.step, dt)
	timed("trees", Trees.step, dt)
	timed("ear", Ear.step, dt, Body.cf)
	timed("ambience", Ambience.step, dt)
	timed("street", Street.step, dt)
	timed("tide", Tide.step, dt)
	timed("gulls", Gulls.step, dt)
	timed("weed", Weed.step, dt)
	timed("flares", Flares.step, dt)
	timed("radio", Radio.step, dt)
	timed("hud", Hud.step, dt, { choice = Interact.active or Interact.choice or (if Interact.stomp and Body.alive then STAMP[Input.device] else nil), progress = Interact.progress, active = Interact.active ~= nil or Caught.by ~= nil })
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
