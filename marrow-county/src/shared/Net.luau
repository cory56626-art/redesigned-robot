--!strict
-- The wires between server and players, in one place.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- name -> true if it may be dropped or arrive out of order (used for things that are sent constantly)
local WIRES: { [string]: boolean } = {
	Noise = true, -- player -> server: footsteps and other small sounds
	Act = false, -- player -> server: anything that must arrive (hits, doors, boards, pick-ups)
	Herd = true, -- server -> player: where the infected are
	Crew = true, -- player -> server -> the others: where your head and hands are, and the sounds you make
	Tell = false, -- server -> player: things that happened
	Report = false, -- player -> server: how the device is doing
	Command = false, -- player -> server: what's been pressed on the test panel, by anyone who has one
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

-- A message is only kept waiting for the first listener, so on a player's device there is just one: everybody else asks
-- to be told, and nothing is let through until they all have.
local ears: { (what: string, ...any) -> () } = {}
function Net.listen(f: (what: string, ...any) -> ())
	table.insert(ears, f)
end
function Net.open(guard: (where: string, f: (...any) -> ...any, ...any) -> any)
	Net.Tell.OnClientEvent:Connect(function(what: string, ...: any)
		for _, f in ears do
			guard("tell " .. tostring(what), f, what, ...)
		end
	end)
end

-- How many parts a stud a second's cut up into, on Herd. There's a byte for it, and that's 127 of them: with six to the stud
-- nothing's quicker than 21, and there's one of them that is
function Net.fine(kind: string): number
	return if kind == "wendigo" then 4 else 6
end

Net.Noise = folder:WaitForChild("Noise") :: UnreliableRemoteEvent
Net.Act = folder:WaitForChild("Act") :: RemoteEvent
Net.Herd = folder:WaitForChild("Herd") :: UnreliableRemoteEvent
Net.Crew = folder:WaitForChild("Crew") :: UnreliableRemoteEvent
Net.Tell = folder:WaitForChild("Tell") :: RemoteEvent
Net.Report = folder:WaitForChild("Report") :: RemoteEvent
Net.Command = folder:WaitForChild("Command") :: RemoteEvent

return Net
