--!strict
--!optimize 2
-- What's worn, over whoever's wearing it: your own arms, what you see of yourself looking down, and your friends. Everything
-- soft is a garment with nobody in it, on the same bones as they are, and each of its bones goes where theirs of that name is.
-- What's hard, or on somebody's back, is only held to one of them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bolted = require(Shared:WaitForChild("Bolted"))
local Craft = require(Shared:WaitForChild("Craft"))
local Items = require(Shared:WaitForChild("Items"))
local Look = require(Shared:WaitForChild("EquipmentLook"))
local Rig = require(Shared:WaitForChild("Rig"))

export type Kind = "arms" | "own" | "friend"
type Bit = { mesh: BasePart, rig: Rig.Rig?, root: number, to: { number }, at: CFrame, up: { [number]: CFrame }? } -- up: bones that go a little way off theirs
export type Suit = { kind: Kind, folder: Instance, for_: Rig.Rig?, wearing: string, bits: { Bit }, shown: boolean, bare: boolean }

local Dressed = {}

-- which models each thing is, for each way of seeing it
local COAT: { [string]: { string } } = { arms = { "_s" }, own = { "_b" }, friend = { "_b", "_s" } }
local SOFT: { [string]: { [string]: { string } } } = {
	workcoat = COAT, oilskin = COAT, hidecoat = COAT,
	platevest = { own = { "" }, friend = { "" } }, deputyvest = { own = { "" }, friend = { "" } },
	wraps = { arms = { "" }, friend = { "" } }, bracers = { arms = { "" }, friend = { "" } },
	gauntlets = { arms = { "_own" }, friend = { "" } },
	chaps = { own = { "" }, friend = { "" } }, waders = { own = { "" }, friend = { "" } }, hideleggings = { own = { "" }, friend = { "" } },
	rubberboots = { own = { "" }, friend = { "" } }, feltboots = { own = { "" }, friend = { "" } }, toecaps = { own = { "" }, friend = { "" } },
}
-- whatever's on your left arm is pushed up off the watch
local PUSHED: { [string]: number } = { workcoat = 0.3, oilskin = 0.3, hidecoat = 0.36, wraps = 0.16, bracers = 0.12 }
-- and what's only held to them: by what, and where it sits (a head's own lean is taken off first, for a hat). over: what it's
-- let out by to go round a coat, and by how much
type Hard = { bone: string, at: CFrame, level: boolean, over: { [string]: Vector3 }? }
local THICK, VEST = Vector3.new(1.08, 1.04, 1.14), Vector3.new(1.05, 1.03, 1.16)
local HARD: { [string]: Hard } = {
	woolhat = { bone = "Head", at = CFrame.new(0, 0.495, 0), level = true },
	hardhat = { bone = "Head", at = CFrame.new(0, 0.245, -0.108), level = true },
	hockeyhelmet = { bone = "Head", at = CFrame.new(0, 0.218, -0.026), level = true },
	woolhatlamp = { bone = "Head", at = CFrame.new(0.01, 0.495, -0.063), level = true },
	hardhatlamp = { bone = "Head", at = CFrame.new(0, 0.245, -0.108), level = true },
	hockeyhelmetlamp = { bone = "Head", at = CFrame.new(0, 0.218, -0.075), level = true },
	rucksack = { bone = "Chest", at = CFrame.new(0, 0.121, 0.165), level = false },
	toolbelt = { bone = "Pelvis", at = CFrame.new(0, -0.069, -0.09), level = true, over = { workcoat = Vector3.new(1.07, 1, 1.35), oilskin = Vector3.new(1.07, 1, 1.35), hidecoat = Vector3.new(1.12, 1, 1.4) } },
	sling = { bone = "Chest", at = CFrame.new(0.034, 0.408, -0.058), level = false, over = { workcoat = THICK, oilskin = THICK, hidecoat = Vector3.new(1.1, 1.07, 1.16), platevest = VEST, deputyvest = VEST } },
}

-- How something long lies across somebody's back: the long way of it from the left shoulder down, the flat of it to them,
-- and whichever end does the work at the top
local function lies(size: Vector3, off: number): CFrame
	local up = Vector3.new(-math.sin(0.5), math.cos(0.5), 0)
	local back = Vector3.zAxis
	local side = up:Cross(back)
	local thin = math.min(size.X, size.Y, size.Z)
	local at = Vector3.new(0.02, 0.32, off + thin / 2)
	if size.Z > size.Y then -- (a gun, and it points along itself)
		return if size.X <= size.Y then CFrame.fromMatrix(at, back, -side, -up) else CFrame.fromMatrix(at, side, back, -up)
	end
	return if size.Z <= size.X then CFrame.fromMatrix(at, side, up, back) else CFrame.fromMatrix(at, back, up, -side)
end

function Dressed.new(kind: Kind, folder: Instance): Suit
	return { kind = kind, folder = folder, for_ = nil, wearing = "", bits = {}, shown = true, bare = false }
end

local function strip(s: Suit)
	for _, b in s.bits do
		b.mesh:Destroy()
	end
	table.clear(s.bits)
end

-- on: name by place (Outfit.read, or your own). slung: what's across their back. Only makes anything when something's changed
function Dressed.set(s: Suit, rig: Rig.Rig, on: { [string]: string }, look: string?, slung: string?, kitOf: string?)
	local key = (on.head or "") .. "," .. (on.body or "") .. "," .. (on.arms or "") .. "," .. (on.legs or "") .. "," .. (on.feet or "") .. "," .. (on.back or "") .. "," .. (on.belt or "") .. "," .. (on.strap or "") .. "," .. (slung or "")
	if s.wearing == key and s.for_ == rig then
		return
	end
	strip(s)
	s.wearing, s.for_ = key, rig
	local kit = (ReplicatedStorage :: any).Kit
	local function add(from: Instance?, hard: Hard?, pushed: number?)
		if not from or not from:IsA("BasePart") then
			return
		end
		local mesh = from:Clone() :: BasePart
		mesh.Anchored = true
		mesh.CanCollide, mesh.CanQuery, mesh.CanTouch, mesh.AudioCanCollide = false, false, false, false
		mesh.CastShadow = s.kind == "friend"
		mesh.Parent = s.folder
		if hard then
			local i = rig.index[hard.bone]
			local let: Vector3? = if hard.over then hard.over[on.body or ""] else nil
			if let then
				mesh.Size *= let
			end
			local at = if hard.level and i then rig.home[i].Rotation:Inverse() * hard.at else hard.at
			table.insert(s.bits, { mesh = mesh, rig = nil, root = i or 1, to = {}, at = at })
			return
		end
		local r = Rig.read(mesh :: MeshPart)
		local to = table.create(#r.joints, 0)
		local up: { [number]: CFrame }? = nil
		for i, j in r.joints do
			to[i] = rig.index[j.name] or 0
			if pushed and (j.name == "LoArmL" or j.name == "HandL") then
				local all = up or {}
				all[i] = CFrame.new(0, -pushed, 0)
				up = all
			end
		end
		table.insert(s.bits, { mesh = mesh, rig = r, root = 1, to = to, at = r.home[1]:Inverse(), up = up })
	end
	for _, name in on do
		local soft, hard = SOFT[name], HARD[name]
		if soft then
			for _, part in soft[s.kind] or {} do
				add(kit.People:FindFirstChild("wear_" .. name .. part), nil, PUSHED[name])
			end
		elseif hard and s.kind == "friend" then
			add(kit.Props:FindFirstChild("wear_" .. name), hard)
		end
	end
	local over = slung or ""
	local item = if s.kind == "friend" then Items.all[over] else nil
	local from = if item and item.mesh then kit.Props:FindFirstChild(item.mesh) else nil
	if item and from and from:IsA("BasePart") then
		add(from, { bone = "Chest", at = lies(from.Size, if on.back then 0.76 elseif on.body then 0.4 else 0.32), level = false })
		local all: { Bit } = s.bits
		local b = all[#all]
		local rest: { any } = {}
		if item.gun then
			Look.finish(b.mesh, over)
			rest = Look.trim(b.mesh, over, item.gun.whole)
		elseif item.made then
			rest = Craft.dress(b.mesh, over, 2, kit.Props)
		end
		for _, x in Bolted.on(b.mesh, over, kitOf) do
			table.insert(rest, x)
		end
		for _, x in rest do
			x.part.CastShadow = true
			table.insert(all, { mesh = x.part, rig = nil, root = b.root, to = {}, at = b.at * x.at })
		end
	end
	-- one of you has a hat to begin with
	local bare = if s.kind == "friend" and on.head and look then kit.People:FindFirstChild("survivor_" .. look .. "_bare") else nil
	s.bare = bare ~= nil
	add(bare)
end

-- After whoever it is has been put where they are. Nothing's moved that can't be seen
function Dressed.step(s: Suit, shown: boolean)
	local rig = s.for_
	if not rig then
		return
	end
	if shown ~= s.shown or #s.bits > 0 and (s.bits[1].mesh.LocalTransparencyModifier == 0) ~= shown then
		s.shown = shown
		for _, b in s.bits do
			b.mesh.LocalTransparencyModifier = if shown then 0 else 1
		end
	end
	if not shown then
		return
	end
	local world = rig.world
	for _, b in s.bits do
		local r = b.rig
		if r then
			local root = b.to[1]
			b.mesh.CFrame = world[if root > 0 then root else 1] * b.at
			for i, k in b.to do
				if k > 0 then
					local off = if b.up then b.up[i] else nil
					Rig.put(r, i, if off then world[k] * off else world[k])
				else
					Rig.carry(r, i)
				end
			end
		else
			b.mesh.CFrame = world[b.root] * b.at
		end
	end
end

function Dressed.drop(s: Suit)
	strip(s)
	s.for_, s.wearing = nil, ""
end

return Dressed
