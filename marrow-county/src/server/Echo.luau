--!strict
-- What people did last that was loud enough to be worth giving back to them. A Repeater's after that, and so's the tin you
-- can make out of one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Acoustics = require(Shared.Acoustics)
local Rules = require(Shared.Repeater)
local Brain = require(script.Parent.Brain)
local Noise = require(script.Parent.Noise)
local People = require(script.Parent.People)

local Echo = {
	now = nil :: Rules.Said?, -- the noise that's going round this moment, if it's one of those
	last = setmetatable({}, { __mode = "k" }) :: { [Player]: string }, -- the last one each of them made
}

local FLAT = Vector3.new(1, 0, 1)
local BESIDE = 13 -- hammers and doors don't say who it was: it's whoever's as near as that

local function beside(at: Vector3): Player?
	local best: Player?, far = nil, BESIDE
	for _, p in People.list do
		local d = (p.pos - at).Magnitude
		if p.alive and not p.ghost and d < far then
			best, far = p.player, d
		end
	end
	return best
end

local function dogs(at: Vector3): boolean
	for _, w in Brain.all do
		if w.companion and not w.dead and ((w.pos - at) * FLAT).Magnitude < 1.5 then
			return true
		end
	end
	return false
end

local function named(at: Vector3, level: number, what: string, who: Player?)
	Echo.now = nil
	if level < 58 or what == "step" or what == "copy" then
		return
	end
	local dog = what == "voice" and not who and dogs(at)
	local key = Rules.key(what, level, who ~= nil, Noise.with, dog, Acoustics.houseAt(at) == nil)
	if not key then
		return
	end
	local by = who
	if not by and (key == "tree" or key == "bang" or key == "bark" or key == "glass") then
		-- (thrown, or dropped, or it's run on ahead: it's still theirs, from a good way further off)
		local far = 90
		for _, p in People.list do
			local d = (p.pos - at).Magnitude
			if p.alive and not p.ghost and d < far then
				by, far = p.player, d
			end
		end
	elseif not by then
		by = beside(at)
	end
	if by then
		Echo.now = { key = key, who = by, at = os.clock() }
		Echo.last[by] = key
	end
end

-- That again, from there. Nobody made it, as far as they know; it's only somewhere to go
function Echo.copy(at: Vector3, key: string)
	local k = Rules.KINDS[key]
	if k then
		Noise.emit(at, k.level, 0.1, nil, "copy")
	end
end

function Echo.start()
	Noise.named = named
end

return Echo
