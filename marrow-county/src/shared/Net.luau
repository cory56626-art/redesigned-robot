--!strict
-- The wires between server and players, in one place.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- name -> true if it may be dropped or arrive out of order (used for things that are sent constantly)
local WIRES: { [string]: boolean } = {
	Noise = true, -- player -> server: footsteps and other small sounds
	Act = false, -- player -> server: anything that must arrive (hits, doors, boards, pick-ups)
	Herd = true, -- server -> player: where the infected are
	Tell = false, -- server -> player: things that happened
	Report = false, -- player -> server: how the device is doing
}

local Net = {}

local folder: Folder
if RunService:IsServer() then
	folder = Instance.new("Folder")
	folder.Name = "Net"
	for name, loose in WIRES do
		local r = Instance.new(if loose then "UnreliableRemoteEvent" else "RemoteEvent")
		r.Name = name
		r.Parent = folder
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild("Net") :: Folder
end

Net.Noise = folder:WaitForChild("Noise") :: UnreliableRemoteEvent
Net.Act = folder:WaitForChild("Act") :: RemoteEvent
Net.Herd = folder:WaitForChild("Herd") :: UnreliableRemoteEvent
Net.Tell = folder:WaitForChild("Tell") :: RemoteEvent
Net.Report = folder:WaitForChild("Report") :: RemoteEvent

return Net
