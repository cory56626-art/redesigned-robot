--!strict
-- Only correct a shot within the existing device-specific sight cone.
-- Herd.lead filters cover, hidden enemies, dogs and goats. Never move the camera.
local Flight = require(game:GetService("ReplicatedStorage").Shared.ArrowFlight)
local Herd = require(script.Parent.Herd)
local Input = require(script.Parent.Input)
local Settings = require(script.Parent.Settings)

local Aim = {}
local HELP: { [string]: { number } } = { touch = { .044, .105 }, pad = { .035, .08 }, keys = { 0, .03 } }

function Aim.strength(): number
	return if Settings.aimAssist then math.clamp(Settings.aimStrength,0,1) else 0
end

function Aim.shot(eye: Vector3, way: Vector3, raised: number, draw: number?): (Vector3, number)
	local strength = Aim.strength()
	if strength <= 0 then return way, 0 end
	local angles = HELP[Input.device]
	local cone = angles[2] + (angles[1]-angles[2])*raised
	if draw then cone = math.max(cone,angles[2]*.76) end
	if cone <= 0 then return way, 0 end
	local to = Herd.lead(eye,way,cone)
	if not to then return way, 0 end
	local delta = to-eye
	local want = if draw then Flight.aim(delta,draw) else delta.Unit
	if not want then return way, 0 end
	return way:Lerp(want,strength).Unit, strength
end

return Aim
