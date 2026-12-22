--!strict
-- How a sound gets from one place to another: straight through whatever is in the way, or round through the best
-- opening. The player's ears and the infected's use this same answer, which is what makes rule one true:
-- if you can hear it, so can they.
--
-- Levels are decibels at one metre (3.3 studs): a held breath 15, a careful step 34, a walk 46, a run 60,
-- a door 68, a hammer 84, a gunshot 140. Every doubling of distance costs 6.
local Acoustics = {}

export type Path = { loss: number, length: number, via: Vector3? }
export type Opening = { pos: Vector3, normal: Vector3, house: number, loss: number, width: number }
export type House = { id: number, min: Vector3, max: Vector3, model: Instance? }

local METRE = 3.3

Acoustics.houses = {} :: { House }
Acoustics.openings = {} :: { Opening }

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = {}

local THROUGH: { [Enum.Material]: number } = {
	[Enum.Material.Brick] = 26, [Enum.Material.Concrete] = 30, [Enum.Material.Cobblestone] = 30, [Enum.Material.Rock] = 34, [Enum.Material.Wood] = 12, [Enum.Material.WoodPlanks] = 12,
	[Enum.Material.Plaster] = 15, [Enum.Material.Glass] = 9, [Enum.Material.Metal] = 20, [Enum.Material.CorrodedMetal] = 16, [Enum.Material.Fabric] = 4, [Enum.Material.RoofShingles] = 16,
}

-- Which parts count as walls to sound: the shell of buildings, doors and boards. Never clutter.
function Acoustics.setShell(list: { Instance })
	params.FilterDescendantsInstances = list
end

-- What a barrier takes off. A part can say with a "Loss" attribute.
local function lossOf(part: BasePart): number
	local own = part:GetAttribute("Loss")
	if type(own) == "number" then
		return own
	end
	return THROUGH[part.Material] or 14
end

-- Decibels lost going in a straight line, stopping once it's hopeless
function Acoustics.straight(from: Vector3, to: Vector3, enough: number?): number
	local limit = enough or 46
	local total = 0
	local at = from
	local d = to - from
	local len = d.Magnitude
	if len < 0.5 then
		return 0
	end
	local u = d / len
	local last: Instance? = nil
	for _ = 1, 6 do
		local left = (to - at):Dot(u)
		if left < 0.2 then
			break
		end
		local hit = workspace:Raycast(at, u * left, params)
		if not hit then
			break
		end
		if hit.Instance ~= last then
			total += lossOf(hit.Instance)
			last = hit.Instance
			if total >= limit then
				return limit
			end
		end
		at = hit.Position + u * 0.08
	end
	return total
end

function Acoustics.houseAt(p: Vector3): House?
	for _, h in Acoustics.houses do
		if p.X > h.min.X and p.X < h.max.X and p.Z > h.min.Z and p.Z < h.max.Z and p.Y > h.min.Y and p.Y < h.max.Y then
			return h
		end
	end
	return nil
end

-- The best way through. `via` is set when it comes round through an opening, and is where it will seem to come from.
function Acoustics.path(from: Vector3, to: Vector3): Path
	local direct = (to - from).Magnitude
	local loss = Acoustics.straight(from, to)
	local best: Path = { loss = loss, length = direct, via = nil }
	if loss < 5 then
		return best
	end
	local a, b = Acoustics.houseAt(from), Acoustics.houseAt(to)
	if a == b then
		-- same side of the walls: sound finds doorways between rooms; it's never worse than this
		if a then
			best.loss = math.min(loss, 7 + direct * 0.12)
		end
		return best
	end
	local score = best.loss + 20 * math.log10(math.max(direct, METRE))
	for _, o in Acoustics.openings do
		if (a and o.house == a.id) or (b and o.house == b.id) then
			local d1, d2 = (o.pos - from).Magnitude, (o.pos - to).Magnitude
			-- bending costs a little; more the sharper the turn
			local u1, u2 = (o.pos - from).Unit, (to - o.pos).Unit
			local bend = (1 - u1:Dot(u2)) * 4
			-- an opening in another room of the house costs its doorways
			local rooms = math.max(0, (if b then d2 else d1) - 14) * 0.22
			local l = o.loss + bend + rooms
			local s = l + 20 * math.log10(math.max(d1 + d2, METRE))
			if s < score then
				score = s
				local round: Path = { loss = l, length = d1 + d2, via = o.pos }
				best = round
			end
		end
	end
	return best
end

-- How loud something of this level is once it arrives
function Acoustics.arrives(level: number, path: Path): number
	return level - 20 * math.log10(math.max(path.length, METRE) / METRE) - path.loss - path.length * 0.012
end

-- Two sounds or noise floors heard together
function Acoustics.sum(a: number, b: number): number
	return 10 * math.log10(10 ^ (a / 10) + 10 ^ (b / 10))
end

-- Vibration through a building: what a footfall or a hammer sends through the frame to anything else touching it
function Acoustics.felt(level: number, carry: number, distance: number): number
	return level - 14 + 20 * math.log10(math.max(carry, 0.01)) - distance * 0.28
end

return Acoustics
