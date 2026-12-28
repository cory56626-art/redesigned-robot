--!strict
--!optimize 2
-- What's worn, over whoever's wearing it: your own arms, what you see of yourself looking down, and your friends. Everything
-- soft is a garment with nobody in it, on the same bones as they are, and each of its bones goes where theirs of that name is.
-- What's hard, or on somebody's back, is only held to one of them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rig"))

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
-- and what's only held to them: by what, and where it sits (a head's own lean is taken off first, for a hat)
local HARD: { [string]: { bone: string, at: CFrame, level: boolean } } = {
	woolhat = { bone = "Head", at = CFrame.new(0, 0.495, 0), level = true },
	hardhat = { bone = "Head", at = CFrame.new(0, 0.245, -0.108), level = true },
	hockeyhelmet = { bone = "Head", at = CFrame.new(0, 0.218, -0.026), level = true },
	rucksack = { bone = "Chest", at = CFrame.new(0, 0.121, 0.165), level = false },
}

function Dressed.new(kind: Kind, folder: Instance): Suit
	return { kind = kind, folder = folder, for_ = nil, wearing = "", bits = {}, shown = true, bare = false }
end

local function strip(s: Suit)
	for _, b in s.bits do
		b.mesh:Destroy()
	end
	table.clear(s.bits)
end

-- on: name by place (Outfit.read, or your own). Only makes anything when something's changed
function Dressed.set(s: Suit, rig: Rig.Rig, on: { [string]: string }, look: string?)
	local key = (on.head or "") .. "," .. (on.body or "") .. "," .. (on.arms or "") .. "," .. (on.legs or "") .. "," .. (on.feet or "") .. "," .. (on.back or "")
	if s.wearing == key and s.for_ == rig then
		return
	end
	strip(s)
	s.wearing, s.for_ = key, rig
	local kit = (ReplicatedStorage :: any).Kit
	local function add(from: Instance?, hard: any?, pushed: number?)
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
