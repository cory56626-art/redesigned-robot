--!strict
-- Holding LIGHT takes out something to throw. With one sort of thing on you it's in your hand straight away; with more, their
-- names go by while you hold, and you let go on the one you want. Then once more, and it's gone; or hold, and it's put away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Flight = require(Shared:WaitForChild("Flight"))
local Kinds = require(Shared:WaitForChild("Toss"))
local Land = require(Shared:WaitForChild("Land"))
local Net = require(Shared:WaitForChild("Net"))
local Sea = require(Shared:WaitForChild("Sea"))
local Surfaces = require(Shared:WaitForChild("Surfaces"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Flares = require(script.Parent.Flares)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Hud = require(script.Parent.Hud)
local Input = require(script.Parent.Input)
local Interact = require(script.Parent.Interact)
local Others = require(script.Parent.Others)
local Tide = require(script.Parent.Tide)
local Touch = require(script.Parent.Touch)

type One = { id: string, part: BasePart, path: Flight.Path?, t: number, arc: number, off: Vector3, spin: number, gone: number }

local Toss = { mine = nil :: One?, all = {} :: { [number]: One }, pick = 0, choices = {} :: { string }, thrown = 0 }

local HOLD, EACH = 0.34, 0.62 -- how long is holding it; and how long each name's up for
local UP = Vector3.yAxis
local INK, DIM, DARK = Color3.fromRGB(226, 224, 214), Color3.fromRGB(150, 147, 138), Color3.fromRGB(18, 19, 20)
local LOCAL = Players.LocalPlayer
local max, min, clamp = math.max, math.min, math.clamp
local folder: Folder
local held: number? = nil -- since the button went down
local flying: One? = nil -- gone from your hand, and the server hasn't said so yet
local throwIn: number? = nil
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
	return { id = id, part = part, path = nil, t = 0, arc = 1, off = Vector3.zero, spin = math.random() * 6.28, gone = 0 }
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
		Ear.play("Cloth", nil, { vol = 0.5 })
		if id == "emptytin" then
			Ear.play("TinSet", nil, { vol = 0.7, delay = 0.12 })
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
			Toss.choices, Toss.pick = l, 1
			Haptics.play("press", 0.4)
		end
	else
		local n = 1 + math.floor((t - HOLD) / EACH) % #Toss.choices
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
		local l = Instance.new("UIListLayout")
		l.FillDirection = Enum.FillDirection.Horizontal
		l.VerticalAlignment = Enum.VerticalAlignment.Center
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.Padding = UDim.new(0, 6)
		l.Parent = f
		for i = 1, 1 + #Kinds.LIST do
			local t = Instance.new("TextLabel")
			t.LayoutOrder = i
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
	local wide = -6
	for i, t in names do
		local id = Toss.choices[i]
		t.Visible = id ~= nil
		if id then
			local on = i == Toss.pick
			t.Text = (if id == "flare" then "FLARE" else Kinds.by[id].name) .. "  " .. count(id)
			t.TextSize = math.floor(high * 0.62)
			local w = math.floor(high * (if id == "pebbles" then 3.5 else 2.7))
			wide += w + 6
			t.Size = UDim2.fromOffset(w, high)
			t.TextColor3 = if on then DARK else DIM
			t.BackgroundColor3 = if on then INK else DARK
			t.BackgroundTransparency = if on then 0 else 0.15
		end
	end
	r.Size = UDim2.fromOffset(wide, high)
end

local function send(o: One, path: Flight.Path, t: number)
	local was = o.part.Position
	o.path, o.t = path, t
	local at, _, n = Flight.at(path, t)
	o.arc = n
	o.off = if (was - at).Magnitude < 9 then was - at else Vector3.zero
end

-- The server's word on where it went
function Toss.told(id: number, by: Player, kind: string, path: Flight.Path)
	local o = flying
	if by == LOCAL and o and o.id == kind then
		flying = nil
		send(o, path, o.t)
	else
		o = make(kind)
		local m = Others.all[by];
		(o :: One).part.CFrame = if m then m.grip else CFrame.new(path.arcs[1].at)
		send(o :: One, path, 0)
	end
	Toss.all[id] = o :: One
end

local function lands(o: One, at: Vector3, speed: number)
	local hard = clamp(speed / 34, 0.12, 1)
	if at.Y < Land.water(at.X, at.Z, Sea.now()) then
		Tide.splash(at, 0.3)
		Ear.play("Splash", at, { vol = 0.25, pitch = 1.8 })
		return
	end
	local hit = workspace:Raycast(at + UP * 0.4, -UP * 1.6, Body.params)
	local s = if hit then Surfaces.of(hit.Material, hit.Instance) else Surfaces.all.dirt
	if o.id == "emptytin" then
		Ear.play("HitMetal", at, { vol = 0.34 * hard * (1 - 0.6 * s.soft), pitch = 1.75 })
		if o.arc <= 3 then
			Ear.play("TinFlap", at, { vol = 0.75 * hard * (1 - 0.6 * s.soft), pitch = 1.45 })
		end
	else
		Ear.play(if s.soft > 0.4 then s.hit else "HitStone", at, { vol = 0.5 * hard, pitch = 1.7 })
	end
end

local function fly(o: One, path: Flight.Path, dt: number)
	o.t += dt
	local at, vel, n = Flight.at(path, o.t)
	o.off *= math.exp(-dt * 9)
	while o.arc < n do
		local a, b = path.arcs[o.arc], path.arcs[o.arc + 1]
		o.arc += 1
		lands(o, if b then b.at else path.rest, if a.sinks then 0 else (a.vel - UP * (Flight.PULL * ((if b then b.t else path.till) - a.t))).Magnitude)
	end
	if o.t < path.till then
		local w = clamp(vel.Magnitude / 3, 0, 15)
		o.part.CFrame = CFrame.new(at + o.off) * CFrame.Angles(0, o.spin, 0) * CFrame.Angles(o.t * w, 0, 0.6)
	else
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
		mine.part.CFrame = Hands.flareAt * CFrame.new(0, if mine.id == "emptytin" then 0.24 else 0.3, 0)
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
			local far = if Kinds.by[o.id].keeps then 0.12 else 6
			if o.gone > far then
				o.part:Destroy()
				Toss.all[id] = nil
			end
		end
	end
end

return Toss
