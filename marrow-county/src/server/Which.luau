--!strict
-- Which county this server's going to be, before there's anything of it. A public one's the Coast, and it can be got up before
-- anybody's through the door. A private one might be either: it waits for the first of them in, who's got it written on them
-- where they're going (Crossing). Nothing that knows the shape of the ground may be asked for until this has answered (Land).
local Players = game:GetService("Players")
local County = require(game:GetService("ReplicatedStorage").Shared.County)

local Which = { id = nil :: string?, after = 0 } -- what this server's called, if whoever opened it said; and how long it took to find out

-- What they had with them when they joined, if it's ours
function Which.label(player: Player): any
	local ok, data: any = pcall(function(): any
		return player:GetJoinData().TeleportData
	end)
	return if ok and type(data) == "table" and type(data.terms) == "string" then data else nil
end

function Which.settle()
	local from = os.clock()
	local here = "coast"
	if game.PrivateServerId ~= "" then
		local first: Player? = Players:GetPlayers()[1]
		-- (one of Roblox's own for trying things on is private as well, and nobody ever comes. tests/cloud says which it is, there)
		while not first and not workspace:GetAttribute("County") do
			task.wait()
			first = Players:GetPlayers()[1]
		end
		local data = if first then Which.label(first) else nil
		if data then
			here = County.read(data.county)
			Which.id = if type(data.id) == "string" then data.id else nil
		end
	end
	Which.after = os.clock() - from
	if not workspace:GetAttribute("County") then -- (the tests have said already)
		workspace:SetAttribute("County", here)
	end
end

return Which
