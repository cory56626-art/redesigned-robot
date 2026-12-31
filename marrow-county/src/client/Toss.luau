--!strict
-- Holding LIGHT takes out something to throw. With one sort of thing on you it's in your hand straight away; with more, their
-- names go by while you hold, and you let go on the one you want: it starts at whatever you had last. Then once more, and
-- it's gone; or hold, and it's put away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Flight = require(Shared:WaitForChild("Flight"))
local Kinds = require(Shared:WaitForChild("Toss"))
local Land = require(Shared:WaitForChild("Land"))
local Net = require(Shared:WaitForChild("Net"))
local Sea = require(Shared:WaitForChild("Sea"))
local Rules = require(Shared:WaitForChild("Repeater"))
local Surfaces = require(Shared:WaitForChild("Surfaces"))
local Blaze = require(script.Parent.Blaze)
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Flares = require(script.Parent.Flares)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Herd = require(script.Parent.Herd)
local Hud = require(script.Parent.Hud)
local Input = require(script.Parent.Input)
local Interact = require(script.Parent.Interact)
local Others = require(script.Parent.Others)
local Repeat = require(script.Parent.Repeat)
local Tide = require(script.Parent.Tide)
local Touch = require(script.Parent.Touch)

type One = { id: string, part: BasePart, path: Flight.Path?, t: number, arc: number, off: Vector3, spin: number, gone: number, broke: boolean, popped: number, wick: any?, says: string?, by: Player? }

local Toss = { mine = nil :: One?, all = {} :: { [number]: One }, pick = 0, choices = {} :: { string }, thrown = 0 }

local HOLD, EACH = 0.34, 0.5 -- how long is holding it; and how long each name's up for
local UP = Vector3.yAxis
local INK, DIM, DARK = Color3.fromRGB(226, 224, 214), Color3.fromRGB(150, 147, 138), Color3.fromRGB(18, 19, 20)
local LOCAL = Players.LocalPlayer
local max, min, clamp = math.max, math.min, math.clamp
local folder: Folder
local held: number? = nil -- since the button went down
local flying: One? = nil -- gone from your hand, and the server hasn't said so yet
local throwIn: number? = nil
local lastOne, first = "", 1 -- what you had out last; and where in the row that put you
local row: Frame?
local names: { TextLabel } = {}

local function count(id: string): number
	return (Interact.bag.counts[id] or 0) :: number
end

-- What you've got on you that could be
local function list(): { string }
	local out = {}
	if Flares.has() then
		table.insert(out, "flare")
	end
	for _, k in Kinds.LIST do
		if count(k.id) > 0 then
			table.insert(out, k.id)
		end
	end
	return out
end

function Toss.has(): boolean
	for _, k in Kinds.LIST do
		if count(k.id) > 0 then
			return true
		end
	end
	return false
end

local function make(id: string): One
	local kit = (ReplicatedStorage :: any).Kit.Props
	local part = (if id == "pebbles" then kit.stone else kit[id]):Clone() :: BasePart
	if id == "pebbles" then
		part.Size *= 0.24 / max(part.Size.X, part.Size.Y, part.Size.Z)
	else
		part.Size *= 0.78 -- (what's lying about is made to be seen from standing up)
	end
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Parent = folder
	return { id = id, part = part, path = nil, t = 0, arc = 1, off = Vector3.zero, spin = math.random() * 6.28, gone = 0, broke = false, popped = 0, wick = nil, says = nil, by = nil }
end

local function able(): boolean
	return Body.alive and not Body.swimming and not Body.ladder and not Body.fallen and not Body.bed and not Body.leash
end

local function take(id: string)
	if id == "flare" then
		Flares.strike()
	elseif not Toss.mine and not Hands.flare and not flying and able() and count(id) > 0 then
		Hands.flare = { t = 0, fling = nil, plain = true }
		Toss.mine = make(id)
		lastOne = id
		Ear.play("Cloth", nil, { vol = 0.5 })
		if id == "emptytin" or id == "echotin" then
			Ear.play("TinSet", nil, { vol = 0.7, delay = 0.12 })
		elseif id == "nailbomb" then
			Ear.play("TinFlap", nil, { vol = 0.5, delay = 0.12 })
		elseif id == "bottle" or id == "firejar" then
			Ear.play("TapGlass", nil, { vol = 0.4, delay = 0.1, hush = true })
		end
		Haptics.play("press", 0.5)
		Body.noise("item", 28, 0)
	end
end

local function away()
	local o = Toss.mine
	if o then
		o.part:Destroy()
		Toss.mine, throwIn = nil, nil
		Hands.flare = nil
	end
end

local function throw()
	local o, h = Toss.mine, Hands.flare
	if o and h and h.t > 0.26 and not h.fling then
		h.fling = 0
		throwIn = 0.17
		Ear.play("Cloth", nil, { vol = 0.6 })
		if Kinds.by[o.id].ends and o.id ~= "bottle" and o.id ~= "echotin" then
			o.wick = Blaze.wick(o.part, o.id == "firejar")
			Ear.play("FlareStrike", nil, { vol = 0.35, pitch = 1.5 })
		end
	end
end

local function shut()
	Toss.pick, Toss.choices = 0, {}
	if row then
		(row :: Frame).Visible = false
	end
end

-- The light button. True when that was only a tap, and it's the light they want
function Toss.tap(on: boolean?, dt: number): boolean
	if on then
		if Flares.mine then
			Flares.throw()
			return false
		elseif Input.released.light then
			-- (down and up again before anyone noticed)
			throw()
			return Toss.mine == nil
		elseif Toss.mine or #list() > 0 then
			held = 0
			return false
		end
		return true
	elseif not held then
		return false
	end
	local t = (held :: number) + dt
	held = t
	if Input.released.light then
		held = nil
		if Toss.mine then
			throw()
			return false
		elseif Toss.pick > 0 then
			local id = Toss.choices[Toss.pick]
			shut()
			take(id)
			return false
		end
		return true
	elseif t <= HOLD then
		return false
	elseif Toss.mine then
		held = nil
		if not (Hands.flare and Hands.flare.fling) then
			Ear.play("Cloth", nil, { vol = 0.5 })
			away()
		end
	elseif Toss.pick == 0 then
		local l = list()
		if #l < 2 then
			held = nil
			if l[1] then
				take(l[1])
			end
		else
			first = table.find(l, lastOne) or 1
			Toss.choices, Toss.pick = l, first
			Haptics.play("press", 0.4)
		end
	else
		local n = 1 + (first - 1 + math.floor((t - HOLD) / EACH)) % #Toss.choices
		if n ~= Toss.pick then
			Toss.pick = n
			Haptics.play("press", 0.4)
		end
	end
	return false
end

function Toss.label(): string
	return if Flares.mine or Toss.mine then "THROW" else "LIGHT"
end

-- The names, beside the button your thumb's on; or under the middle of the screen
local function write()
	if Toss.pick == 0 then
		return
	end
	local f = row
	if not f then
		f = Instance.new("Frame")
		f.Name = "Throwing"
		f.BackgroundTransparency = 1
		f.ZIndex = 8
		for i = 1, 1 + #Kinds.LIST do
			local t = Instance.new("TextLabel")
			t.FontFace = Font.new("rbxasset://fonts/families/HighwayGothic.json")
			t.BorderSizePixel = 0
			t.ZIndex = 8
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0, 4)
			c.Parent = t
			t.Parent = f
			names[i] = t
		end
		local gui = Instance.new("ScreenGui")
		gui.Name = "Thrown"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 6
		gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		gui.Parent = LOCAL:WaitForChild("PlayerGui")
		f.Parent = gui
		row = f
	end
	local r = f :: Frame
	local h = if Input.device == "touch" then Touch.span / 390 else Hud.unit()
	local high = max(20, math.floor(27 * h))
	if Input.device == "touch" then
		-- (clear of the thumb that's holding it)
		local at, across = Touch.spot("light")
		r.AnchorPoint = Vector2.new(1, 0.5)
		r.Position = at - UDim2.fromOffset(math.floor(across * 0.72 + 6), 0)
	else
		r.AnchorPoint = Vector2.new(0.5, 0.5)
		r.Position = UDim2.fromScale(0.5, 0.64)
	end
	r.Visible = true
	-- no more than three across, or on a phone they'd be under your other thumb
	local n = #Toss.choices
	local rows = math.ceil(n / 3)
	local each = math.ceil(n / rows)
	local wide, x = 0, 0
	for i, t in names do
		local id = Toss.choices[i]
		t.Visible = id ~= nil
		if id then
			if (i - 1) % each == 0 then
				x = 0
			end
			local on = i == Toss.pick
			local name = if id == "flare" then "FLARE" else Kinds.by[id].name
			t.Text = name .. "  " .. count(id)
			t.TextSize = math.floor(high * 0.62)
			local w = math.floor(high * (1.35 + 0.34 * #name))
			t.Position = UDim2.fromOffset(x, (i - 1) // each * (high + 5))
			t.Size = UDim2.fromOffset(w, high)
			x += w + 6
			wide = max(wide, x - 6)
			t.TextColor3 = if on then DARK else DIM
			t.BackgroundColor3 = if on then INK else DARK
			t.BackgroundTransparency = if on then 0 else 0.15
		end
	end
	r.Size = UDim2.fromOffset(wide, rows * (high + 5) - 5)
	-- (and each row up against the button, not the longest one)
	if Input.device == "touch" then
		for i = 1, n, each do
			local last = names[min(n, i + each - 1)]
			local short = wide - last.Position.X.Offset - last.Size.X.Offset
			for j = i, min(n, i + each - 1) do
				names[j].Position += UDim2.fromOffset(short, 0)
			end
		end
	end
end

local function send(o: One, path: Flight.Path, t: number)
	local was = o.part.Position
	o.path, o.t = path, t
	local at, _, n = Flight.at(path, t)
	o.arc = n
	o.off = if (was - at).Magnitude < 9 then was - at else Vector3.zero
end

-- The server's word on where it went
function Toss.told(id: number, by: Player, kind: string, path: Flight.Path, says: string?)
	local o = flying
	if by == LOCAL and o and o.id == kind then
		flying = nil
		send(o, path, o.t)
	else
		o = make(kind)
		if Kinds.by[kind].ends and kind ~= "bottle" and kind ~= "echotin" then
			(o :: One).wick = Blaze.wick((o :: One).part, kind == "firejar")
		end
		local m = Others.all[by];
		(o :: One).part.CFrame = if m then m.grip else CFrame.new(path.arcs[1].at)
		send(o :: One, path, 0)
	end
	(o :: One).says, (o :: One).by = says, by
	Toss.all[id] = o :: One
end

-- That's glass. There's nothing left of it but the noise
local function breaks(o: One, at: Vector3)
	if not o.broke then
		o.broke = true
		o.part.Transparency = 1
		if o.wick then
			o.wick.flame.Enabled = false
		end
		Blaze.smash(at, o.id)
	end
end

-- The server's word that it's done whatever it does. Nothing for the kind: it went out
function Toss.over(id: number, at: Vector3, kind: string)
	local o = Toss.all[id]
	if o then
		Toss.all[id] = nil
		if kind ~= "" and Kinds.brittle(Kinds.by[kind]) then
			breaks(o, at)
		end
		task.delay(0.6, o.part.Destroy, o.part)
		o.part.Transparency = 1
		if o.wick then
			o.wick.flame.Enabled, o.wick.spark.Enabled = false, false
		end
	end
end

local function lands(o: One, at: Vector3, speed: number)
	local hard = clamp(speed / 34, 0.12, 1)
	if at.Y < Land.water(at.X, at.Z, Sea.now()) and o.wick then
		o.wick.flame.Enabled, o.wick.spark.Enabled = false, false
	end
	if at.Y < Land.water(at.X, at.Z, Sea.now()) then
		Tide.splash(at, 0.3)
		Ear.play("Splash", at, { vol = 0.25, pitch = 1.8 })
		return
	end
	local hit = workspace:Raycast(at + UP * 0.4, -UP * 1.6, Body.params)
	local s = if hit then Surfaces.of(hit.Material, hit.Instance) else Surfaces.all.dirt
	if Kinds.brittle(Kinds.by[o.id]) then
		breaks(o, at)
	elseif o.id == "crackers" then
		Ear.play("HitCloth", at, { vol = 0.5 * hard, pitch = 1.3 })
	elseif o.id == "emptytin" or o.id == "nailbomb" or o.id == "echotin" then
		Ear.play("HitMetal", at, { vol = 0.34 * hard * (1 - 0.6 * s.soft), pitch = 1.75 })
		if o.arc <= 3 then
			Ear.play("TinFlap", at, { vol = 0.75 * hard * (1 - 0.6 * s.soft), pitch = 1.45 })
		end
	else
		Ear.play(if s.soft > 0.4 then s.hit else "HitStone", at, { vol = 0.5 * hard, pitch = 1.7 })
	end
end

local function fly(o: One, path: Flight.Path, dt: number)
	if o.broke then
		return
	end
	local was = Flight.at(path, o.t)
	o.t += dt
	local at, vel, n = Flight.at(path, o.t)
	o.off *= math.exp(-dt * 9)
	if o.t < path.till and Kinds.brittle(Kinds.by[o.id]) and Herd.between(was, at) and at.Y > Land.water(at.X, at.Z, Sea.now()) then
		breaks(o, at)
		return
	end
	while o.arc < n do
		local a, b = path.arcs[o.arc], path.arcs[o.arc + 1]
		o.arc += 1
		lands(o, if b then b.at else path.rest, if a.sinks then 0 else (a.vel - UP * (Flight.PULL * ((if b then b.t else path.till) - a.t))).Magnitude)
	end
	if o.t < path.till then
		local w = clamp(vel.Magnitude / 3, 0, 15)
		o.part.CFrame = CFrame.new(at + o.off) * CFrame.Angles(0, o.spin, 0) * CFrame.Angles(o.t * w, 0, 0.6)
	else
		if o.id == "crackers" and o.t > path.till + 0.3 + o.popped * Kinds.POP and o.popped * Kinds.POP < Kinds.POPS - 0.3 then
			o.popped += 1
			if path.rest.Y > Land.water(path.rest.X, path.rest.Z, Sea.now()) then
				Blaze.pop(path.rest)
				o.spin += (math.random() - 0.5) * 3
				o.part.CFrame += Vector3.new(math.random() - 0.5, 0.5 + math.random() * 0.8, math.random() - 0.5) * 0.7
			end
		end
		if o.says and o.popped < Kinds.CALLS and o.t > path.till + Kinds.AFTER + o.popped * Kinds.CALL and path.rest.Y > Land.water(path.rest.X, path.rest.Z, Sea.now()) then
			o.popped += 1
			Repeat.start(o, nil, o.part, { { 0, o.says :: string, if o.by then (o.by :: Player).UserId else 0 } }, "say")
		end
		o.part.CFrame = o.part.CFrame:Lerp(CFrame.new(path.rest + UP * (o.part.Size.Y / 2 - 0.07)) * CFrame.Angles(0, o.spin, 0), min(1, dt * 18))
	end
end

function Toss.start()
	folder = workspace:WaitForChild("Fx") :: Folder
end

function Toss.step(dt: number)
	write()
	local mine = Toss.mine
	if held and not Input.down.light then
		-- (something else came up while their thumb was on it)
		held = nil
		shut()
	end
	if mine then
		if not able() then
			away()
			return
		end
		mine.part.CFrame = Hands.flareAt * (if mine.id == "crackers" then CFrame.new(0, -0.22, 0) * CFrame.Angles(math.pi / 2, 0, 0) else CFrame.new(0, if mine.id == "emptytin" or mine.id == "echotin" then 0.24 elseif mine.id == "nailbomb" then 0.27 else 0.3, 0))
		mine.part.LocalTransparencyModifier = if Hands.visible then 0 else 1
		if throwIn then
			throwIn -= dt
			if (throwIn :: number) <= 0 then
				throwIn = nil
				local look = Body.cf.LookVector
				Net.Act:FireServer("toss", mine.id, look)
				Toss.mine, flying = nil, mine
				Toss.thrown += 1
				Ear.play("WhooshLight", nil, { vol = 0.5, pitch = 1.1 })
				Haptics.play("press", 0.6)
				send(mine, Flares.flight(mine.part.Position, Flight.away(look, Body.vel)), 0)
			end
		end
	end
	local f = flying
	if f then
		fly(f, f.path :: Flight.Path, dt)
		if f.t > 3 then
			-- nobody ever heard about it
			flying = nil
			f.part:Destroy()
		end
	end
	for id, o in table.clone(Toss.all) do
		local path = o.path :: Flight.Path
		fly(o, path, dt)
		if o.t > path.till then
			o.gone += dt
			-- (a tin's back to being a thing on the ground by now; a pebble's one more among the rest)
			local k = Kinds.by[o.id]
			local far = if k.ends == "calls" and path.rest.Y > Land.water(path.rest.X, path.rest.Z, Sea.now()) then Kinds.AFTER + Rules.BREATH + (Kinds.CALLS - 1) * Kinds.CALL + 1.5 elseif k.keeps then 0.12 elseif k.ends then Kinds.POPS + 1 else 6
			if o.gone > far then
				o.part:Destroy()
				Toss.all[id] = nil
			end
		end
	end
end

return Toss
