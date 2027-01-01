--!strict
-- The very first thing that runs. Anybody who's come through the fog is still in it: what was over their eyes when they left the
-- other server is over them here, from before there's anything to see till the county's ready for them (Crossing)
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TeleportService = game:GetService("TeleportService")

local ok, gui = pcall(function(): ScreenGui?
	return TeleportService:GetArrivingTeleportGui()
end)
if ok and gui and gui.Name == "InTheFog" then
	ReplicatedFirst:RemoveDefaultLoadingScreen()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end
