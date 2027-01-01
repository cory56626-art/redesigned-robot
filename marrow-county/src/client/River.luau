--!strict
-- The river at Ellery, and how little you can see of it. Nothing that's out in it is there till you're close: about three
-- lengths of the boat, or getting on for twice that with somebody in her holding a light up. And what there is to do when
-- you've got up it. On the Coast none of this is any concern of anybody's.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local County = require(Shared:WaitForChild("County"))
local Hash = require(Shared:WaitForChild("Hash"))
local Hull = require(Shared:WaitForChild("Hull"))
local Body = require(script.Parent.Body)
local Ear = require(script.Parent.Ear)
local Hands = require(script.Parent.Hands)
local Haptics = require(script.Parent.Haptics)
local Hud = require(script.Parent.Hud)
local Others = require(script.Parent.Others)
local Worn = require(script.Parent.Worn)

local River = {
	on = County.land() == "ellery",
	sight = 1e3, -- how far you can see
	thick = 0, -- and how much of that there is in the air (Sky.fog)
	lit = false, -- somebody in her has a light up
	queue = "", -- what they're doing about you: "turn", "come"
}
local clamp, min, abs = math.clamp, math.min, math.abs
local FLAT = Vector3.new(1, 0, 1)
type Loom = { part: BasePart, gui: SurfaceGui?, k: number }
local looms: { [Instance]: Loom } = {}
local due, clock, cameAt = 0, 0, -99
local stood = 0 -- how long you've been out of her and on the landing
local been = { ashore = false, line = false, waiting = false, lock = false }

local function smooth(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- how much of something you can't make out, that far off
function River.veil(far: number): number
	return if River.on then smooth((far - 0.8 * River.sight) / (0.38 * River.sight)) else 0
end

local function add(x: Instance)
	if x:IsA("BasePart") and not looms[x] then
		looms[x] = { part = x, gui = x:FindFirstChildOfClass("SurfaceGui"), k = -1 }
	end
end

function River.start()
	if not River.on then
		return
	end
	for _, x in CollectionService:GetTagged("Looms") do
		add(x)
	end
	CollectionService:GetInstanceAddedSignal("Looms"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("Looms"):Connect(function(x: Instance)
		looms[x] = nil
	end)
end

function River.step(dt: number)
	if not River.on then
		return
	end
	clock += dt
	local eye = Body.cf.Position
	local lit = Hands.light and (Worn.lamp or Hands.item.lamp == true or Hands.torch and not Hands.both) == true
	for _, m in Others.all :: any do
		lit = lit or m.lit and m.dist < 16
	end
	River.lit = lit
	local want = Hull.sight(eye.X, eye.Z, lit)
	River.sight = if River.sight > 900 then want else River.sight + (want - River.sight) * min(1, dt * 1.6)
	River.thick = math.max(Hull.fog(eye.X, eye.Z), clamp(0.985 - (River.sight - 40) / 200, 0.05, 0.96))
	due -= dt
	if due <= 0 then
		due = 0.1
		for _, l in looms do
			local k = River.veil(((l.part.Position - eye) * FLAT).Magnitude)
			if abs(k - l.k) > 0.015 or (k ~= l.k and (k == 0 or k == 1)) then
				l.k = k
				l.part.LocalTransparencyModifier = k
				if l.gui then
					l.gui.Enabled = k < 0.45
				end
			end
		end
	end
	-- where you've been, for what there is left to do
	local p = Body.feet
	if not Body.seat and not Body.swimming and p.Z < 150 then
		-- (you're on it for a moment when you first get here, before you're put in her)
		stood += dt
		been.ashore = been.ashore or stood > 2
		local line = workspace:GetAttribute("Line") :: Vector3?
		been.line = been.line or line ~= nil and ((p - line) * FLAT).Magnitude < 60 and p.X < line.X - 6
		been.waiting = been.waiting or abs(p.X + 104) < 13 and abs(p.Z + 32) < 11
	end
end

-- What's to be done about it, if you're in her (seat) or if you aren't
function River.goal(seat: boolean, late: boolean): (string, string, string)
	local z = Body.feet.Z
	if River.queue == "come" and clock - cameAt < 40 then
		return if seat then "flee" else "aside", if seat then "GET HER AWAY" else "KEEP OUT OF THEIR WAY", if seat then "It's the boat they want. Shove off whatever gets hold of her, and keep her moving." else "It's the boat they want, and they'll go by you for it if you let them."
	elseif seat then
		if been.ashore and z < 300 then
			return "homeward", "HOME'S DOWN THE RIVER", "Back the way you came, and into the fog. It'll put you out at the Slip, and everybody with you."
		elseif z > 640 then
			return "upriver", "UP THE RIVER", "Ellery's at the end of it. Keep to the middle, and mind the trees: they were on the bank once."
		elseif z > 190 then
			return "upriver", "UP THE RIVER", "Not far now. Read the boards: somebody's been this way before you."
		end
		return "tieup", "BRING HER IN", "The jetty's on your left. Let her come in beside it slowly, and get out on the boards."
	elseif late then
		return "upnight", "SOMEWHERE FOR THE NIGHT", "The waiting room, or the lock-keeper's house by the gate. Board what you can, lie down, and keep still."
	elseif not been.line then
		return "cases", "GO THROUGH THEIR LUGGAGE", "One case each, and it's good stuff. Go quietly, don't shine anything in their faces, and never stand in front of one."
	elseif not been.waiting then
		return "waiting", "TRY THE WAITING ROOM", "The long green building by the road, on the river side. There's a left luggage office in it."
	end
	return "homeward", "HOME'S DOWN THE RIVER", "When you've got what you came for. They've waited a long time for that boat, and they'll see it go."
end

-- What they've just done, all together
function River.heard(what: string, ...: any)
	if what == "turn" then
		local line: Vector3, n: number = ...
		River.queue = "turn"
		for i = 1, 3 do
			Ear.play("Creak", line + Vector3.new(-8 * i, 4, 0), { vol = 0.5, pitch = 1.2 + 0.2 * Hash.at(i, 3), delay = 0.4 + 0.35 * i })
		end
		Hud.hint(if n > 8 then "They've all looked round at you. Not one of them's moved. They don't want to lose their place." else "There are eight of them, and they've all looked round at you. Not one's moved. They don't want to lose their place.", 8, true)
	elseif what == "pushing" then
		Haptics.play("knock", 0.4)
		Hud.hint("You're standing in front of it, and it doesn't like that. Get out of the line.", 4, true)
	elseif what == "come" then
		River.queue, cameAt = "come", clock
		Ear.play("Whistle", (...) :: any, { vol = 0.7, pitch = 0.8 })
		Haptics.play("drag", 0.7)
		Hud.hint(if Body.seat then "They've seen her go without them. They're coming, all of them, in order." else "She's going, and they've seen it. They're coming for her, all of them, in order.", 6, true)
	end
end

return River
