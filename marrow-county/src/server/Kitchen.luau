--!strict
-- Gas stoves inside houses that still have a propane line outside. Cooking turns raw goat meat into something that keeps
-- you standing, but the burner hisses and meat spits, and anything listening outside knows a house isn't empty.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Items = require(ReplicatedStorage.Shared.Items)
local Net = require(ReplicatedStorage.Shared.Net)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)
local Recorder = require(script.Parent.FlightRecorder)

type Burner = {
	by: People.Person,
	light: PointLight?,
	flame: BasePart?,
	at: number,
	noiseAt: number,
}

local Kitchen = {}
local active: { [BasePart]: Burner } = {}
local clock = 0

local function extinguish(stove: BasePart)
	local b = active[stove]
	if not b then
		return
	end
	active[stove] = nil
	stove:SetAttribute("Cooking", nil)
	if b.light then
		b.light:Destroy()
	end
	if b.flame then
		b.flame:Destroy()
	end
end

-- Light or kill the burner while holding to cook
function Kitchen.burner(p: People.Person, stove: BasePart, on: boolean)
	if not stove.Parent or stove:GetAttribute("Use") ~= "stove" then
		return
	end
	if not on then
		local b = active[stove]
		if b and b.by == p then
			extinguish(stove)
		end
		return
	end
	if not p.alive or p.down or (p.pos - stove.Position).Magnitude > 12 then
		return
	end
	if active[stove] then
		if active[stove].by ~= p then Net.Tell:FireClient(p.player,"note","Somebody’s using that burner.") end
		return
	end
	local gas = (stove:GetAttribute("Gas") or 0) :: number
	if gas <= 0 then
		Net.Tell:FireClient(p.player, "note", "No gas on the line.")
		extinguish(stove)
		return
	end
	if (p.counts.meat or 0) < 1 then
		Net.Tell:FireClient(p.player, "note", "Nothing to cook.")
		return
	end
	if (p.counts.cooked or 0) >= ((Items.all.cooked and Items.all.cooked.stack) or 6) then
		Net.Tell:FireClient(p.player, "full", "cooked")
		return
	end
	extinguish(stove)
	local flame: BasePart? = nil
	local light: PointLight? = nil
	local ok, made = pcall(function()
		local ring = Instance.new("Part")
		ring.Name = "BurnerFlame"
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.08, 0.52, 0.52)
		ring.Material = Enum.Material.Neon
		ring.Color = Color3.fromRGB(95, 165, 255)
		ring.Transparency = 0.28
		ring.Anchored = true
		ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.CastShadow = false, false, false, false
		ring.CFrame = stove.CFrame * CFrame.new(0.45, stove.Size.Y * 0.5 + 0.04, 0.35) * CFrame.Angles(0, 0, math.pi / 2)
		ring.Parent = stove
		local pl = Instance.new("PointLight")
		pl.Range = 7
		pl.Brightness = 0.85
		pl.Color = Color3.fromRGB(115, 175, 255)
		pl.Parent = ring
		return ring, pl
	end)
	if ok and made then
		flame = made
		light = (made :: Instance):FindFirstChildOfClass("PointLight")
	end
	stove:SetAttribute("Cooking", true)
	active[stove] = { by = p, flame = flame, light = light, at = clock, noiseAt = clock + 1.4 }
	Noise.emit(stove.Position, 48, 0.2, p.player, "item")
end

-- Finish cooking one cut of raw goat meat into cooked meat
function Kitchen.cook(p: People.Person, stove: BasePart): boolean
	local b = active[stove]
	if not b or b.by ~= p or clock - b.at < 4.6 then return false end
	if not p.alive or p.down or not stove.Parent or stove:GetAttribute("Use") ~= "stove" or (p.pos - stove.Position).Magnitude > 12 then
		extinguish(stove)
		return false
	end
	local gas = (stove:GetAttribute("Gas") or 0) :: number
	if gas <= 0 then
		Net.Tell:FireClient(p.player, "note", "No gas on the line.")
		extinguish(stove)
		return false
	end
	local most = (Items.all.cooked and Items.all.cooked.stack) or 6
	if (p.counts.cooked or 0) >= most then
		Net.Tell:FireClient(p.player, "full", "cooked")
		extinguish(stove)
		return false
	end
	if not People.use(p, "meat", 1) then
		extinguish(stove)
		return false
	end
	local left = math.max(0, gas - 1)
	stove:SetAttribute("Gas", left)
	People.give(p, "cooked", 1)
	extinguish(stove)
	Noise.emit(stove.Position, 54, 0.35, p.player, "item")
	Net.Tell:FireClient(p.player, "took", "cooked", 1)
	if left == 0 then
		Net.Tell:FireClient(p.player, "note", "The tank outside runs dry.")
	end
	Recorder.note(p.player, "cook", string.format("gas left %d", left))
	return true
end

function Kitchen.step(dt: number)
	clock += dt
	for stove, b in active do
		if not stove.Parent or not b.by.alive or b.by.down or (b.by.pos - stove.Position).Magnitude > 13 or clock - b.at > 15 then
			extinguish(stove)
		elseif b.light and clock < b.noiseAt then
			if b.flame then
				b.light.Brightness = .72 + .09*math.sin(21*clock)
				b.flame.Transparency = .35 + .08*math.cos(16*clock)
			end
		elseif clock >= b.noiseAt then
			b.noiseAt = clock + 1.6
			Noise.emit(stove.Position, 52, 0.3, b.by.player, "item")
		end
	end
end

return Kitchen
