--!strict
-- Something out of your bag, in your left hand for as long as it takes to use it: a jug, a tin.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Hands = require(script.Parent.Hands)

local Held = {}

local props: Instance? = nil
local kept: { [string]: BasePart } = {}
local it: BasePart? = nil
local rel = CFrame.identity -- where it is from the wrist: it goes where the hand does, on the way up as well as when it's there

-- mesh: which thing. at: where it should be this instant, and where the wrist that's holding it should
function Held.show(mesh: string, at: () -> (CFrame, CFrame), pose: string, time: number, hold: number)
	Held.hide()
	props = props or ReplicatedStorage:WaitForChild("Kit"):WaitForChild("Props")
	local p = kept[mesh]
	if not p then
		p = (props :: any)[mesh]:Clone() :: BasePart
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		kept[mesh] = p
	end
	it = p
	Hands.reach("L", "held", function()
		local thing, wrist = at()
		rel = wrist:ToObjectSpace(thing)
		return wrist
	end, pose, time, hold)
end

function Held.hide()
	Hands.letGo("held")
end

function Held.step(_dt: number)
	local p = it
	if not p then
		return
	elseif not Hands.reaching("held") and Hands.reached("held") < 0.35 then
		-- down out of sight, and away
		it = nil
		p.Parent = nil
		return
	end
	p.CFrame = Hands.wrist("L") * rel
	if not p.Parent then
		p.Parent = workspace:FindFirstChild("Fx") or workspace
	end
end

return Held
